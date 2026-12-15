# stark-cost: Gnomon ZK-rollup proving and settlement cost bench

What does it cost to run Gnomon as a ZK rollup (STARK-family proofs, settled on
Ethereum L1)? This folder measures it and turns it into a break-even fee per tx.

- Prover: **SP1 v6.10.0 (Hypercube)**, a hash-based zkVM (multilinear, jagged PCS,
  KoalaBear field). Proof wrapped to Groth16 / PLONK for L1.
- Workload: a Gnomon-like batch. State = sparse Merkle tree (depth 32, SHA-256) of
  TimeVault-like leaves. Each tx: signature check, nonce, time lock (`now >= unlock_at`),
  balance, 2 leaf updates, DA commitment. Signatures and public keys are witness only:
  checked inside the proof, never posted to L1.
- Signature schemes per tx: none, ECDSA (secp256k1), ML-DSA-44, hybrid (ECDSA + ML-DSA-44),
  SLH-DSA-SHA2-128s, Lamport (SHA-256).
- L1: real transactions on anvil 1.10.1, `--hardfork prague` (mainnet rules today) and
  `--hardfork amsterdam` (Glamsterdam: EIP-7976 calldata floor, EIP-2780, EIP-8037 state pricing).

Not production code. Not audited. Learning and portfolio use.

## Layout

| Path | What |
|---|---|
| `types/` | Shared batch types and hashing (guest + host) |
| `program/` | zkVM guest: proves one batch |
| `patches/keccak/` | RustCrypto `keccak` 0.2.3 + 15-line patch: Keccak-f[1600] -> SP1 precompile (feature `sp1`) |
| `script/` | Host: builds state, signs txs, executes (cycle counts), proves |
| `evm/` | `GnomonRollup.sol` settlement model, SP1 verifier contracts (copied from succinctlabs/sp1-contracts, MIT), `measure_gas.py` |
| `analysis/model.py` | Break-even fee model; every constant tagged M (measured) / C (cited) / A (assumed) |
| `results/` | Raw outputs (`execute.jsonl`, `prove.jsonl`, `onchain_gas.json`, `fee_model.csv`, `summary.json`) |

## Reproduce (Linux or WSL2 Ubuntu; ~20 GB disk)

Execution (cycle counts) and L1 gas need little memory. Proving needs about 14 GB RAM.

```bash
# 1. toolchains
curl -L https://sp1up.succinct.xyz | bash && ~/.sp1/bin/sp1up --version 6.10.0
curl -L https://foundry.paradigm.xyz | bash && ~/.foundry/bin/foundryup --install v1.10.1
sudo apt-get install -y protobuf-compiler

# 2. build guest (two ELFs: software Keccak, Keccak precompile)
cd program
cargo prove build --output-directory ../elf --elf-name gnomon-soft
cargo prove build --features keccak-precompile --output-directory ../elf --elf-name gnomon-kp

# 3. host: negative tests, then cycle counts (n=1 and n=9 per scheme)
cd ../script && cargo build --release
./target/release/gnomon-bench negative
./target/release/gnomon-bench execute --sizes 1,9

# 4. one real proof (core = STARK shards; compressed = one recursive STARK)
source ../lowmem.env   # only on machines with < 32 GB RAM
./target/release/gnomon-bench prove --scheme 0 --n 1 --mode core

# 5. L1 gas (prague vs amsterdam), then the fee model
cd ../evm && forge build && python3 measure_gas.py --anvil $(which anvil) --cast $(which cast) --out ../results/onchain_gas.json
cd .. && python3 analysis/model.py --results results
```

## Notes

- `cycles` = RISC-V instructions. `gas` in `execute.jsonl` = SP1 prover gas units (PGU),
  the unit the Succinct prover network bills in; it also counts precompile work, so it tracks
  proving cost better than cycles.
- Per-tx numbers are slopes between n=1 and n=9; the intercept is the per-batch fixed part.
- The Groth16/PLONK settlement measurement verifies the real SP1 v6 fixture proof from
  sp1-contracts (`evm/fixtures-v6.0.0.json`) inside the Gnomon settlement call, because a
  Groth16 wrap of the Gnomon program needs ~14 GB for the wrap alone. The extra 96 bytes of
  fixture public values are reported.
- Groth16 and PLONK on BN254 are **not post-quantum**. See the report for the PQ settlement options.

## Run log (this bench, 2026-12-15, 4 vCPU / ~14 GB cloud VM)

- `prove --scheme 0 --n 1 --mode core`: default settings, OK (62 s, 10.2 GB peak).
- `--mode compressed`: OOM-killed with defaults; OK with `lowmem.env` + 16 GB swap (208 s, 13.3 GB peak).
- `prove --scheme 3 --n 8 --mode core`: OOM-killed even with `lowmem.env`.
- `prove --scheme 3 --n 4 --mode core`: OK with `lowmem.env` + smaller shards (477 s, 13.3 GB peak, some swap).
  The CPU throughput from this run (~13.6K PGU/s) is a pessimistic lower bound: the box is memory-starved.
- Groth16 wrap of the Gnomon program: not run. The gnark Docker image host is blocked here and the wrap needs
  ~14 GB on top of the prover. L1 verification gas uses the real SP1 v6 fixture proof instead.
