//! Gnomon rollup batch model shared by the zkVM guest and the host.
//!
//! State = sparse Merkle tree (depth `DEPTH`, SHA-256) of TimeVault-like leaves.
//! A tx moves `amount` from `from` to `to` only after the sender's time lock
//! (`unlock_at`) has passed, with a strict nonce, authorised by one of several
//! signature schemes. Signatures and public keys are *witness only*: they are
//! verified inside the proof and never posted to L1 data availability.
#![no_std]
extern crate alloc;

use alloc::vec::Vec;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

pub const DEPTH: usize = 32;
pub const DOMAIN: &[u8; 16] = b"GNOMON-L2-TX-v01";

/// Signature scheme ids (match Gnomon v0.3 CryptoClock labels in spirit).
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Scheme {
    /// No signature (state-transition cost only; baseline).
    None = 0,
    /// secp256k1 ECDSA (classical; SP1 precompile).
    Ecdsa = 1,
    /// ML-DSA-44 (FIPS 204).
    MlDsa44 = 2,
    /// ECDSA + ML-DSA-44 (Gnomon v0 daily-account hybrid).
    Hybrid = 3,
    /// SLH-DSA-SHA2-128s (FIPS 205; Gnomon recovery/guardian keys).
    SlhDsa128s = 4,
    /// Lamport one-time signature over SHA-256 (Gnomon v0.2 council).
    Lamport = 5,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Leaf {
    /// sha256(scheme || ecdsa_pk || pq_pk): commits to the account's keys.
    pub key_hash: [u8; 32],
    pub balance: u64,
    pub nonce: u64,
    /// TimeVault-style lock: outgoing transfers allowed only when `now >= unlock_at`.
    pub unlock_at: u64,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
pub struct Tx {
    pub from: u32,
    pub to: u32,
    pub amount: u64,
    pub nonce: u64,
    pub scheme: u8,
}

#[derive(Serialize, Deserialize, Clone, Debug)]
pub struct TxWitness {
    pub tx: Tx,
    pub sender_leaf: Leaf,
    pub sender_path: Vec<[u8; 32]>,
    pub receiver_leaf: Leaf,
    pub receiver_path: Vec<[u8; 32]>,
    pub ecdsa_pk: Vec<u8>,
    pub ecdsa_sig: Vec<u8>,
    pub pq_pk: Vec<u8>,
    pub pq_sig: Vec<u8>,
}

#[derive(Serialize, Deserialize, Clone, Debug)]
pub struct BatchInput {
    pub old_root: [u8; 32],
    /// Batch timestamp (seconds). In a real rollup this is bounded by L1 time.
    pub now: u64,
    pub txs: Vec<TxWitness>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Eq)]
pub struct BatchOutput {
    pub old_root: [u8; 32],
    pub new_root: [u8; 32],
    /// sha256 over the DA bytes (txs without signatures). L1 checks this
    /// against the blob / calldata the sequencer posted.
    pub da_commitment: [u8; 32],
    pub now: u64,
    pub n_txs: u32,
}

pub fn sha256(data: &[u8]) -> [u8; 32] {
    Sha256::digest(data).into()
}

pub fn hash2(a: &[u8; 32], b: &[u8; 32]) -> [u8; 32] {
    let mut h = Sha256::new();
    h.update(a);
    h.update(b);
    h.finalize().into()
}

pub fn leaf_hash(l: &Leaf) -> [u8; 32] {
    let mut buf = [0u8; 56];
    buf[..32].copy_from_slice(&l.key_hash);
    buf[32..40].copy_from_slice(&l.balance.to_le_bytes());
    buf[40..48].copy_from_slice(&l.nonce.to_le_bytes());
    buf[48..56].copy_from_slice(&l.unlock_at.to_le_bytes());
    sha256(&buf)
}

/// Hash of an all-empty subtree at each height (height 0 = empty leaf = zero bytes).
pub fn empty_hashes() -> [[u8; 32]; DEPTH + 1] {
    let mut z = [[0u8; 32]; DEPTH + 1];
    for i in 1..=DEPTH {
        z[i] = hash2(&z[i - 1], &z[i - 1]);
    }
    z
}

/// Root from a leaf hash and its sibling path (bottom-up). Bit i of `index` = side at height i.
pub fn root_from_path(index: u32, leaf: [u8; 32], path: &[[u8; 32]]) -> [u8; 32] {
    assert_eq!(path.len(), DEPTH, "bad path length");
    let mut h = leaf;
    for (i, sib) in path.iter().enumerate() {
        h = if (index >> i) & 1 == 0 { hash2(&h, sib) } else { hash2(sib, &h) };
    }
    h
}

/// Compact DA encoding of a tx: what must be published so anyone can rebuild state.
/// 4 + 4 + 8 + 8 + 1 = 25 bytes. Signatures are NOT included.
pub fn tx_da_bytes(tx: &Tx) -> [u8; 25] {
    let mut b = [0u8; 25];
    b[0..4].copy_from_slice(&tx.from.to_le_bytes());
    b[4..8].copy_from_slice(&tx.to.to_le_bytes());
    b[8..16].copy_from_slice(&tx.amount.to_le_bytes());
    b[16..24].copy_from_slice(&tx.nonce.to_le_bytes());
    b[24] = tx.scheme;
    b
}

/// Message each account signs: sha256(DOMAIN || da_bytes(tx)).
pub fn signing_message(tx: &Tx) -> [u8; 32] {
    let mut h = Sha256::new();
    h.update(DOMAIN);
    h.update(tx_da_bytes(tx));
    h.finalize().into()
}

pub fn key_hash(scheme: u8, ecdsa_pk: &[u8], pq_pk: &[u8]) -> [u8; 32] {
    let mut h = Sha256::new();
    h.update([scheme]);
    h.update(ecdsa_pk);
    h.update(pq_pk);
    h.finalize().into()
}

/// Lamport over SHA-256: pk = 256 pairs of hashes (16 KiB). We store only
/// sha256(pk). Verification: for each message bit b_i, sha256(sig_i) must equal
/// pk[i][b_i]; the witness carries the *other* half so the full pk hash can be rebuilt.
/// `pq_pk` = 256 * 32 bytes of the unrevealed half, `pq_sig` = 256 * 32 preimages.
pub fn lamport_pk_hash_from_sig(msg: &[u8; 32], sig: &[u8], other_half: &[u8]) -> Option<[u8; 32]> {
    if sig.len() != 256 * 32 || other_half.len() != 256 * 32 {
        return None;
    }
    let mut h = Sha256::new();
    for i in 0..256 {
        let bit = (msg[i / 8] >> (7 - (i % 8))) & 1;
        let revealed = sha256(&sig[i * 32..i * 32 + 32]);
        let other = &other_half[i * 32..i * 32 + 32];
        if bit == 0 {
            h.update(revealed);
            h.update(other);
        } else {
            h.update(other);
            h.update(revealed);
        }
    }
    Some(h.finalize().into())
}
