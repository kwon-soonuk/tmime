//! Gnomon rollup batch: the program whose execution the STARK proves.
#![no_main]
sp1_zkvm::entrypoint!(main);

use gnomon_types::*;

fn verify_ecdsa(pk: &[u8], sig: &[u8], msg: &[u8; 32]) -> bool {
    use k256::ecdsa::{signature::hazmat::PrehashVerifier, Signature, VerifyingKey};
    let Ok(vk) = VerifyingKey::from_sec1_bytes(pk) else { return false };
    let Ok(s) = Signature::from_slice(sig) else { return false };
    vk.verify_prehash(msg, &s).is_ok()
}

fn verify_mldsa44(pk: &[u8], sig: &[u8], msg: &[u8; 32]) -> bool {
    use ml_dsa::{EncodedVerifyingKey, MlDsa44, Signature, VerifyingKey};
    let Ok(enc) = EncodedVerifyingKey::<MlDsa44>::try_from(pk) else { return false };
    let vk = VerifyingKey::<MlDsa44>::decode(&enc);
    let Ok(s) = Signature::<MlDsa44>::try_from(sig) else { return false };
    vk.verify_with_context(msg, &[], &s)
}

fn verify_slhdsa128s(pk: &[u8], sig: &[u8], msg: &[u8; 32]) -> bool {
    use slh_dsa::{Sha2_128s, Signature, VerifyingKey};
    let Ok(vk) = VerifyingKey::<Sha2_128s>::try_from(pk) else { return false };
    let Ok(s) = Signature::<Sha2_128s>::try_from(sig) else { return false };
    vk.try_verify_with_context(msg, &[], &s).is_ok()
}

/// Check the tx is authorised by the keys committed in the sender leaf.
fn authorise(w: &TxWitness, msg: &[u8; 32]) {
    let scheme = w.tx.scheme;
    let ok = match scheme {
        0 => key_hash(0, &[], &[]) == w.sender_leaf.key_hash,
        1 => {
            key_hash(1, &w.ecdsa_pk, &[]) == w.sender_leaf.key_hash
                && verify_ecdsa(&w.ecdsa_pk, &w.ecdsa_sig, msg)
        }
        2 => {
            key_hash(2, &[], &w.pq_pk) == w.sender_leaf.key_hash
                && verify_mldsa44(&w.pq_pk, &w.pq_sig, msg)
        }
        3 => {
            key_hash(3, &w.ecdsa_pk, &w.pq_pk) == w.sender_leaf.key_hash
                && verify_ecdsa(&w.ecdsa_pk, &w.ecdsa_sig, msg)
                && verify_mldsa44(&w.pq_pk, &w.pq_sig, msg)
        }
        4 => {
            key_hash(4, &[], &w.pq_pk) == w.sender_leaf.key_hash
                && verify_slhdsa128s(&w.pq_pk, &w.pq_sig, msg)
        }
        5 => match lamport_pk_hash_from_sig(msg, &w.pq_sig, &w.pq_pk) {
            Some(pkh) => key_hash(5, &[], &pkh) == w.sender_leaf.key_hash,
            None => false,
        },
        _ => false,
    };
    assert!(ok, "authorisation failed");
}

pub fn main() {
    let input: BatchInput = sp1_zkvm::io::read();
    let mut root = input.old_root;
    let mut da = sha2::Sha256::new_with_prefix(b"GNOMON-DA");
    use sha2::Digest;

    for w in &input.txs {
        let tx = &w.tx;
        assert!(tx.from != tx.to, "self transfer");
        // 1. authorise (signature verified in-proof; never posted to L1)
        println!("cycle-tracker-report-start: auth");
        let msg = signing_message(tx);
        authorise(w, &msg);
        println!("cycle-tracker-report-end: auth");
        println!("cycle-tracker-report-start: state");

        // 2. sender: membership, nonce, time lock, balance
        let s = w.sender_leaf;
        assert_eq!(root_from_path(tx.from, leaf_hash(&s), &w.sender_path), root, "sender path");
        assert_eq!(s.nonce, tx.nonce, "nonce");
        assert!(input.now >= s.unlock_at, "time lock not expired");
        assert!(s.balance >= tx.amount, "balance");
        let s2 = Leaf { balance: s.balance - tx.amount, nonce: s.nonce + 1, ..s };
        root = root_from_path(tx.from, leaf_hash(&s2), &w.sender_path);

        // 3. receiver: membership against the intermediate root, credit
        let r = w.receiver_leaf;
        assert_eq!(root_from_path(tx.to, leaf_hash(&r), &w.receiver_path), root, "receiver path");
        let r2 = Leaf { balance: r.balance.checked_add(tx.amount).expect("overflow"), ..r };
        root = root_from_path(tx.to, leaf_hash(&r2), &w.receiver_path);
        println!("cycle-tracker-report-end: state");

        // 4. DA commitment over the compact tx bytes
        da.update(tx_da_bytes(tx));
    }

    let out = BatchOutput {
        old_root: input.old_root,
        new_root: root,
        da_commitment: da.finalize().into(),
        now: input.now,
        n_txs: input.txs.len() as u32,
    };
    sp1_zkvm::io::commit(&out);
}
