//! Gnomon rollup proving-cost bench (host side).
//!
//! Builds a sparse-Merkle state of TimeVault-like accounts, makes a batch of
//! signed txs, then (a) executes the zkVM program to count RISC-V cycles per tx
//! for each signature scheme, (b) optionally proves a batch with the SP1
//! Hypercube CPU prover and records wall time and proof size.
#![allow(deprecated)]

use std::{collections::HashMap, fs, path::PathBuf, time::Instant};

use anyhow::{anyhow, Context, Result};
use clap::{Parser, Subcommand};
use gnomon_types::*;
use rand::{seq::SliceRandom, Rng, RngCore, SeedableRng};
use rand_chacha::ChaCha20Rng;
use serde::Serialize;
use sp1_sdk::blocking::{ProveRequest, Prover, ProverClient};
use sp1_sdk::{Elf, HashableKey, ProvingKey, SP1Stdin};

const SCHEMES: [(u8, &str); 6] = [
    (0, "none"),
    (1, "ecdsa"),
    (2, "mldsa44"),
    (3, "hybrid"),
    (4, "slhdsa128s"),
    (5, "lamport"),
];

#[derive(Parser)]
struct Cli {
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Execute only (exact cycle counts) for every scheme x batch size x ELF.
    Execute {
        #[arg(long, value_delimiter = ',', default_value = "1,9")]
        sizes: Vec<usize>,
        #[arg(long, value_delimiter = ',', default_value = "gnomon-soft,gnomon-kp")]
        elfs: Vec<String>,
        #[arg(long, value_delimiter = ',', default_value = "0,1,2,3,4,5")]
        schemes: Vec<u8>,
        #[arg(long, default_value = "../elf")]
        elf_dir: PathBuf,
        #[arg(long, default_value = "../results/execute.jsonl")]
        out: PathBuf,
    },
    /// Tamper with each scheme's signature and check the program rejects it.
    Negative {
        #[arg(long, default_value = "../elf/gnomon-kp")]
        elf: PathBuf,
    },
    /// Prove one batch with the CPU prover.
    Prove {
        #[arg(long, default_value_t = 3)]
        scheme: u8,
        #[arg(long, default_value_t = 4)]
        n: usize,
        #[arg(long, default_value = "../elf/gnomon-kp")]
        elf: PathBuf,
        /// core | compressed | groth16 | plonk
        #[arg(long, default_value = "compressed")]
        mode: String,
        #[arg(long, default_value = "../results/prove.jsonl")]
        out: PathBuf,
        /// Where to save the proof (for on-chain verification tests).
        #[arg(long)]
        save: Option<PathBuf>,
    },
}

// ---------------------------------------------------------------- state tree
struct Smt {
    nodes: HashMap<(usize, u32), [u8; 32]>,
    empty: [[u8; 32]; DEPTH + 1],
}

impl Smt {
    fn new() -> Self {
        Self { nodes: HashMap::new(), empty: empty_hashes() }
    }
    fn node(&self, h: usize, i: u32) -> [u8; 32] {
        *self.nodes.get(&(h, i)).unwrap_or(&self.empty[h])
    }
    fn root(&self) -> [u8; 32] {
        self.node(DEPTH, 0)
    }
    fn path(&self, index: u32) -> Vec<[u8; 32]> {
        (0..DEPTH).map(|h| self.node(h, (index >> h) ^ 1)).collect()
    }
    fn set(&mut self, index: u32, leaf: [u8; 32]) {
        self.nodes.insert((0, index), leaf);
        let mut idx = index;
        let mut cur = leaf;
        for h in 0..DEPTH {
            let sib = self.node(h, idx ^ 1);
            cur = if idx & 1 == 0 { hash2(&cur, &sib) } else { hash2(&sib, &cur) };
            idx >>= 1;
            // after DEPTH shifts of a u32 idx is 0 at the root
            self.nodes.insert((h + 1, idx), cur);
        }
    }
}

// ---------------------------------------------------------------- accounts
struct Keys {
    scheme: u8,
    ecdsa_sk: Option<k256::ecdsa::SigningKey>,
    ecdsa_pk: Vec<u8>,
    mldsa: Option<ml_dsa::SigningKey<ml_dsa::MlDsa44>>,
    slh: Option<slh_dsa::SigningKey<slh_dsa::Sha2_128s>>,
    lamport_sk: Option<Vec<[u8; 32]>>, // 512 preimages: [i*2 + bit]
    pq_pk: Vec<u8>,                     // committed pq public key (lamport: sha256 of the 16 KiB pk)
}

fn gen_keys(scheme: u8, rng: &mut ChaCha20Rng) -> Keys {
    let mut k = Keys {
        scheme,
        ecdsa_sk: None,
        ecdsa_pk: vec![],
        mldsa: None,
        slh: None,
        lamport_sk: None,
        pq_pk: vec![],
    };
    if scheme == 1 || scheme == 3 {
        let sk = k256::ecdsa::SigningKey::random(rng);
        k.ecdsa_pk = sk.verifying_key().to_encoded_point(true).as_bytes().to_vec();
        k.ecdsa_sk = Some(sk);
    }
    if scheme == 2 || scheme == 3 {
        let mut seed = [0u8; 32];
        rng.fill_bytes(&mut seed);
        let kp = ml_dsa::SigningKey::<ml_dsa::MlDsa44>::from_seed(&seed.into());
        k.pq_pk = kp.expanded_key().verifying_key().encode().as_slice().to_vec();
        k.mldsa = Some(kp);
    }
    if scheme == 4 {
        let mut s = [0u8; 48];
        rng.fill_bytes(&mut s);
        let sk = slh_dsa::SigningKey::<slh_dsa::Sha2_128s>::slh_keygen_internal(&s[..16], &s[16..32], &s[32..]);
        let vk: &slh_dsa::VerifyingKey<slh_dsa::Sha2_128s> = sk.as_ref();
        k.pq_pk = vk.to_vec();
        k.slh = Some(sk);
    }
    if scheme == 5 {
        let mut sk = Vec::with_capacity(512);
        let mut pk_all = Vec::with_capacity(512 * 32);
        for _ in 0..512 {
            let mut p = [0u8; 32];
            rng.fill_bytes(&mut p);
            pk_all.extend_from_slice(&sha256(&p));
            sk.push(p);
        }
        k.pq_pk = sha256(&pk_all).to_vec();
        k.lamport_sk = Some(sk);
    }
    k
}

fn account_key_hash(k: &Keys) -> [u8; 32] {
    match k.scheme {
        0 => key_hash(0, &[], &[]),
        1 => key_hash(1, &k.ecdsa_pk, &[]),
        2 => key_hash(2, &[], &k.pq_pk),
        3 => key_hash(3, &k.ecdsa_pk, &k.pq_pk),
        4 => key_hash(4, &[], &k.pq_pk),
        5 => key_hash(5, &[], &k.pq_pk),
        _ => unreachable!(),
    }
}

/// Returns (ecdsa_sig, pq_pk_witness, pq_sig).
fn sign(k: &Keys, msg: &[u8; 32]) -> (Vec<u8>, Vec<u8>, Vec<u8>) {
    use k256::ecdsa::signature::hazmat::PrehashSigner;
    let mut ecdsa_sig = vec![];
    let mut pq_pk = k.pq_pk.clone();
    let mut pq_sig = vec![];
    if let Some(sk) = &k.ecdsa_sk {
        let s: k256::ecdsa::Signature = sk.sign_prehash(msg).expect("ecdsa sign");
        ecdsa_sig = s.to_bytes().to_vec();
    }
    if let Some(kp) = &k.mldsa {
        let s = kp.expanded_key().sign_deterministic(msg, &[]).expect("mldsa sign");
        pq_sig = s.encode().as_slice().to_vec();
    }
    if let Some(sk) = &k.slh {
        let s = sk.try_sign_with_context(msg, &[], None).expect("slh sign");
        pq_sig = s.to_vec();
    }
    if let Some(sk) = &k.lamport_sk {
        // reveal preimage for each bit; witness the hashes of the other half
        let mut other = Vec::with_capacity(256 * 32);
        for i in 0..256 {
            let bit = ((msg[i / 8] >> (7 - (i % 8))) & 1) as usize;
            pq_sig.extend_from_slice(&sk[i * 2 + bit]);
            other.extend_from_slice(&sha256(&sk[i * 2 + (1 - bit)]));
        }
        pq_pk = other;
    }
    (ecdsa_sig, pq_pk, pq_sig)
}

/// Build a state with `n` senders of `scheme` + `n` receivers, and a batch of n transfers.
fn make_batch(scheme: u8, n: usize, seed: u64) -> (BatchInput, BatchOutput) {
    let mut rng = ChaCha20Rng::seed_from_u64(seed ^ ((scheme as u64) << 32) ^ (n as u64));
    let now: u64 = 1_800_000_000; // ~2027-01-15
    let mut smt = Smt::new();
    let mut indices: Vec<u32> = Vec::new();
    while indices.len() < 2 * n {
        let i: u32 = rng.gen();
        if !indices.contains(&i) {
            indices.push(i);
        }
    }
    indices.shuffle(&mut rng);
    let (senders, receivers) = indices.split_at(n);
    let mut leaves: HashMap<u32, Leaf> = HashMap::new();
    let mut keys: Vec<Keys> = Vec::new();
    for &i in senders {
        let k = gen_keys(scheme, &mut rng);
        let leaf = Leaf {
            key_hash: account_key_hash(&k),
            balance: 1_000_000 + rng.gen_range(0..1000),
            nonce: rng.gen_range(0..5),
            unlock_at: now - rng.gen_range(1..86_400), // time lock already expired
        };
        smt.set(i, leaf_hash(&leaf));
        leaves.insert(i, leaf);
        keys.push(k);
    }
    for &i in receivers {
        let leaf = Leaf { key_hash: key_hash(0, &[], &[]), balance: rng.gen_range(0..1000), nonce: 0, unlock_at: 0 };
        smt.set(i, leaf_hash(&leaf));
        leaves.insert(i, leaf);
    }
    let old_root = smt.root();
    let mut txs = Vec::with_capacity(n);
    let mut da: Vec<u8> = b"GNOMON-DA".to_vec();
    for j in 0..n {
        let (from, to) = (senders[j], receivers[j]);
        let s = leaves[&from];
        let tx = Tx { from, to, amount: rng.gen_range(1..10_000), nonce: s.nonce, scheme };
        let msg = signing_message(&tx);
        let (ecdsa_sig, pq_pk, pq_sig) = sign(&keys[j], &msg);
        let sender_path = smt.path(from);
        let s2 = Leaf { balance: s.balance - tx.amount, nonce: s.nonce + 1, ..s };
        smt.set(from, leaf_hash(&s2));
        leaves.insert(from, s2);
        let r = leaves[&to];
        let receiver_path = smt.path(to);
        let r2 = Leaf { balance: r.balance + tx.amount, ..r };
        smt.set(to, leaf_hash(&r2));
        leaves.insert(to, r2);
        da.extend_from_slice(&tx_da_bytes(&tx));
        txs.push(TxWitness {
            tx,
            sender_leaf: s,
            sender_path,
            receiver_leaf: r,
            receiver_path,
            ecdsa_pk: keys[j].ecdsa_pk.clone(),
            ecdsa_sig,
            pq_pk,
            pq_sig,
        });
    }
    let expected = BatchOutput { old_root, new_root: smt.root(), da_commitment: sha256(&da), now, n_txs: n as u32 };
    (BatchInput { old_root, now, txs }, expected)
}

fn witness_bytes(input: &BatchInput) -> usize {
    bincode::serialize(input).map(|v| v.len()).unwrap_or(0)
}

#[derive(Serialize)]
struct ExecRow {
    elf: String,
    scheme: String,
    n: usize,
    cycles: u64,
    gas: Option<u64>,
    auth_cycles: u64,
    state_cycles: u64,
    syscalls: u64,
    syscall_counts: HashMap<String, u64>,
    witness_bytes: usize,
    exec_ms: u128,
    output_ok: bool,
}

fn scheme_name(s: u8) -> &'static str {
    SCHEMES.iter().find(|x| x.0 == s).map(|x| x.1).unwrap_or("?")
}

fn append_jsonl<T: Serialize>(path: &PathBuf, row: &T) -> Result<()> {
    use std::io::Write;
    if let Some(p) = path.parent() {
        fs::create_dir_all(p)?;
    }
    let mut f = fs::OpenOptions::new().create(true).append(true).open(path)?;
    writeln!(f, "{}", serde_json::to_string(row)?)?;
    Ok(())
}

fn main() -> Result<()> {
    sp1_sdk::utils::setup_logger();
    let cli = Cli::parse();
    match cli.cmd {
        Cmd::Execute { sizes, elfs, schemes, elf_dir, out } => {
            let client = ProverClient::builder().mock().build();
            for &scheme in &schemes {
                for &n in &sizes {
                    let (input, expected) = make_batch(scheme, n, 42);
                    let wb = witness_bytes(&input);
                    for elf_name in &elfs {
                        let bytes = fs::read(elf_dir.join(elf_name)).context("read elf")?;
                        let mut stdin = SP1Stdin::new();
                        stdin.write(&input);
                        let t = Instant::now();
                        let (mut pv, report) = client
                            .execute(Elf::from(bytes), stdin)
                            .calculate_gas(true)
                            .run()
                            .map_err(|e| anyhow!("execute failed: {e}"))?;
                        let exec_ms = t.elapsed().as_millis();
                        let got: BatchOutput = pv.read();
                        let mut sc = HashMap::new();
                        for (k, v) in report.syscall_counts.iter() {
                            if *v > 0 {
                                sc.insert(format!("{k:?}"), *v);
                            }
                        }
                        let row = ExecRow {
                            elf: elf_name.clone(),
                            scheme: scheme_name(scheme).into(),
                            n,
                            cycles: report.total_instruction_count(),
                            gas: report.gas(),
                            auth_cycles: *report.cycle_tracker.get("auth").unwrap_or(&0),
                            state_cycles: *report.cycle_tracker.get("state").unwrap_or(&0),
                            syscalls: report.total_syscall_count(),
                            syscall_counts: sc,
                            witness_bytes: wb,
                            exec_ms,
                            output_ok: got == expected,
                        };
                        println!(
                            "{:<12} {:<11} n={:<3} cycles={:>12} gas={:>12?} auth={:>12} state={:>10} ok={}",
                            row.elf, row.scheme, n, row.cycles, row.gas, row.auth_cycles, row.state_cycles, row.output_ok
                        );
                        if !row.output_ok {
                            return Err(anyhow!("public output mismatch"));
                        }
                        append_jsonl(&out, &row)?;
                    }
                }
            }
        }
        Cmd::Negative { elf } => {
            let client = ProverClient::builder().mock().build();
            let bytes = fs::read(&elf)?;
            for &(scheme, name) in SCHEMES.iter().skip(1) {
                let (mut input, _) = make_batch(scheme, 1, 7);
                // flip one byte in the signature the scheme relies on
                let w = &mut input.txs[0];
                if scheme == 1 {
                    w.ecdsa_sig[10] ^= 1;
                } else {
                    w.pq_sig[10] ^= 1;
                }
                let mut stdin = SP1Stdin::new();
                stdin.write(&input);
                let res = client.execute(Elf::from(bytes.clone()), stdin).run();
                let rejected = match &res {
                    Err(_) => true,
                    Ok((_, r)) => r.exit_code != 0,
                };
                println!("negative {name:<11} tampered sig rejected = {rejected}");
                if !rejected {
                    return Err(anyhow!("{name}: tampered signature accepted"));
                }
                // hybrid: also tamper only the ECDSA half
                if scheme == 3 {
                    let (mut input, _) = make_batch(scheme, 1, 7);
                    input.txs[0].ecdsa_sig[10] ^= 1;
                    let mut stdin = SP1Stdin::new();
                    stdin.write(&input);
                    let res = client.execute(Elf::from(bytes.clone()), stdin).run();
                    let rejected = match &res {
                        Err(_) => true,
                        Ok((_, r)) => r.exit_code != 0,
                    };
                    println!("negative hybrid(ecdsa half) rejected = {rejected}");
                    if !rejected {
                        return Err(anyhow!("hybrid: tampered ecdsa half accepted"));
                    }
                }
            }
            // time lock: make the sender's lock end in the future
            let (mut input, _) = make_batch(0, 1, 7);
            input.now = input.txs[0].sender_leaf.unlock_at - 1;
            let mut stdin = SP1Stdin::new();
            stdin.write(&input);
            let res = client.execute(Elf::from(bytes.clone()), stdin).run();
            let rejected = match &res {
                Err(_) => true,
                Ok((_, r)) => r.exit_code != 0,
            };
            println!("negative time-lock not expired rejected = {rejected}");
            if !rejected {
                return Err(anyhow!("time lock bypass accepted"));
            }
        }
        Cmd::Prove { scheme, n, elf, mode, out, save } => {
            let (input, expected) = make_batch(scheme, n, 42);
            let bytes = fs::read(&elf)?;
            let t0 = Instant::now();
            let client = ProverClient::builder().cpu().build();
            let build_ms = t0.elapsed().as_millis();
            let t1 = Instant::now();
            let pk = client.setup(Elf::from(bytes.clone())).map_err(|e| anyhow!("setup: {e}"))?;
            let setup_ms = t1.elapsed().as_millis();
            let mut stdin = SP1Stdin::new();
            stdin.write(&input);
            let (_, report) = client
                .execute(Elf::from(bytes), stdin.clone())
                .calculate_gas(true)
                .run()
                .map_err(|e| anyhow!("execute: {e}"))?;
            let t2 = Instant::now();
            let mut req = client.prove(&pk, stdin);
            req = match mode.as_str() {
                "core" => req.core(),
                "compressed" => req.compressed(),
                "groth16" => req.groth16(),
                "plonk" => req.plonk(),
                m => return Err(anyhow!("unknown mode {m}")),
            };
            let mut proof = req.run().map_err(|e| anyhow!("prove: {e}"))?;
            let prove_ms = t2.elapsed().as_millis();
            let t3 = Instant::now();
            client.verify(&proof, pk.verifying_key(), None).map_err(|e| anyhow!("verify: {e}"))?;
            let verify_ms = t3.elapsed().as_millis();
            let got: BatchOutput = proof.public_values.read();
            let proof_bytes = bincode::serialize(&proof).map(|v| v.len()).unwrap_or(0);
            let onchain_bytes = if mode == "groth16" || mode == "plonk" { proof.bytes().len() } else { 0 };
            let row = serde_json::json!({
                "scheme": scheme_name(scheme), "n": n, "mode": mode,
                "elf": elf.file_name().unwrap().to_string_lossy(),
                "cycles": report.total_instruction_count(), "gas": report.gas(),
                "client_build_ms": build_ms, "setup_ms": setup_ms, "prove_ms": prove_ms, "verify_ms": verify_ms,
                "proof_bytes_bincode": proof_bytes, "onchain_proof_bytes": onchain_bytes,
                "vkey": pk.verifying_key().bytes32(),
                "public_values_hex": hex::encode(proof.public_values.as_slice()),
                "output_ok": got == expected,
                "threads": std::thread::available_parallelism().map(|x| x.get()).unwrap_or(0),
            });
            println!("{}", serde_json::to_string_pretty(&row)?);
            append_jsonl(&out, &row)?;
            if let Some(p) = save {
                proof.save(&p).map_err(|e| anyhow!("save: {e}"))?;
                if mode == "groth16" || mode == "plonk" {
                    let fixture = serde_json::json!({
                        "vkey": pk.verifying_key().bytes32(),
                        "publicValues": format!("0x{}", hex::encode(proof.public_values.as_slice())),
                        "proof": format!("0x{}", hex::encode(proof.bytes())),
                    });
                    fs::write(p.with_extension("fixture.json"), serde_json::to_string_pretty(&fixture)?)?;
                }
            }
        }
    }
    Ok(())
}
