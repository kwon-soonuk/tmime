"""Combine measured and cited numbers into one comparison table.

  python3 -I analysis/costs.py            (run from the pq-sig-bench folder)

Inputs (all produced by this repo, see README):
  results/native.jsonl          native sizes + speed (bench_sig, liboqs 0.17.0, libsecp256k1)
  evm/results/gas_exec.csv      EVM execution gas of our Solidity verifiers (forge)
  evm/results/e2e_prague.json   receipts of real txs on a local anvil chain (prague)
  evm/results/e2e_amsterdam.json  same txs under amsterdam (Glamsterdam) rules, anvil >= 1.10 (optional)
  evm/results/state_costs.json  one-time costs: deploy a verifier, register a key (optional)
Cited numbers live in CITED below, each with its source and the date we read it.

Every row says where its gas number comes from:
  measured  = produced by code in this folder, reproducible with run_all.sh
  cited     = copied from a public source, not reproduced here
  proposal  = gas price written in a draft EIP; not live on any network
"""
import csv
import json
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# ---------------------------------------------------------------------------
# Gas rules. "now" = Prague/Osaka mainnet (EIP-7623 floor). "glamsterdam" =
# EIP-7976 (64 gas/byte floor) + EIP-2780 (15,000 base for a no-value call),
# both Scheduled for Inclusion in EIP-7773 and in Last Call, read 2026-12-15.
# Checked against anvil 1.10.1 --hardfork amsterdam receipts (see main()).
# Glamsterdam also brings EIP-8037 (new state: 1,530 gas per code byte, 97,920 per
# new storage slot) and EIP-8038 (cold account access 2,600 -> 3,000, EXTCODECOPY
# pays one more warm read). Those hit key registration and key reads, not verify.
# ---------------------------------------------------------------------------
RULES = {
    "now": dict(base=21_000, std_per_token=4, floor_per_token=10, floor_tokens="eip7623"),
    "glamsterdam": dict(base=15_000, std_per_token=4, floor_per_token=16, floor_tokens="eip7976"),
}


def tx_gas(rule: str, nbytes: int, exec_gas: int, zero_frac: float = 1 / 256) -> int:
    r = RULES[rule]
    zeros = round(nbytes * zero_frac)
    nonzero = nbytes - zeros
    tokens = zeros + 4 * nonzero
    floor_tokens = tokens if r["floor_tokens"] == "eip7623" else 4 * nbytes
    return r["base"] + max(r["std_per_token"] * tokens + exec_gas, r["floor_per_token"] * floor_tokens)


# ---------------------------------------------------------------------------
# Cited / proposed EVM verification gas (execution only, no calldata).
# ---------------------------------------------------------------------------
CITED = {
    "falcon512_sol_nist_main": dict(gas=3_800_000, kind="cited", what="Falcon-512 NIST-compliant, Solidity (ZKNox main)",
        src="https://github.com/ZKNoxHQ/ETHFALCON README, read 2026-12-15"),
    "falcon512_sol_eth_main": dict(gas=1_400_000, kind="cited", what="ETHFALCON (Keccak PRNG, not NIST), Solidity (ZKNox main)",
        src="https://github.com/ZKNoxHQ/ETHFALCON README, read 2026-12-15"),
    "falcon512_sol_exp": dict(gas=447_047, kind="cited", what="Falcon-512, experimental branch exp/pq-verifier-gas (ZKNox)",
        src="https://github.com/ZKNoxHQ/ETHFALCON README, read 2026-12-15"),
    "falcon512_precompile": dict(gas=3_000, kind="proposal", what="EIP-8052 precompile (Draft)",
        src="https://eips.ethereum.org/EIPS/eip-8052"),
    "mldsa44_sol_nist": dict(gas=735_126, kind="cited", what="ML-DSA-44 NIST, Solidity, branch perf/dot-kernels 5b9a6b4 (2026-12-13)",
        src="https://github.com/ZKNoxHQ/ETHDILITHIUM README, read 2026-12-15"),
    "mldsa44_sol_nist_main": dict(gas=8_100_000, kind="cited", what="ML-DSA-44 NIST, Solidity (ZKNox main)",
        src="https://github.com/ZKNoxHQ/ETHDILITHIUM README; reproduced 8,128,360 by arXiv 2611.08108"),
    "mldsa44_sol_eth": dict(gas=532_703, kind="cited", what="ETHDilithium (Keccak, not NIST), perf/dot-kernels 5b9a6b4",
        src="https://github.com/ZKNoxHQ/ETHDILITHIUM README, read 2026-12-15"),
    "mldsa44_precompile_8051": dict(gas=4_500, kind="proposal", what="EIP-8051 (Draft; needs 20,512-byte expanded key)",
        src="https://eips.ethereum.org/EIPS/eip-8051 via arXiv 2611.08108 / EIP-8355 text"),
    "mldsa44_precompile_8355": dict(gas=6_500 + 6, kind="proposal", what="EIP-8355 precompile (Draft), 32-byte message",
        src="https://eips.ethereum.org/EIPS/eip-8355"),
    "mldsa65_sol_nist": dict(gas=885_906, kind="cited", what="ML-DSA-65 NIST, Solidity, perf/dot-kernels 5b9a6b4",
        src="https://github.com/ZKNoxHQ/ETHDILITHIUM README, read 2026-12-15"),
    "mldsa65_precompile_8355": dict(gas=9_000 + 6, kind="proposal", what="EIP-8355 precompile (Draft)",
        src="https://eips.ethereum.org/EIPS/eip-8355"),
    "slh128s_sol_skale": dict(gas=2_000_000, kind="cited", what="SLH-DSA-SHA2-128s, skalenetwork/slhdsa-solidity",
        src="https://github.com/skalenetwork/slhdsa-solidity README, read 2026-12-15"),
    "leansphincs_native": dict(gas=21_200, kind="proposal", what="leanSPHINCS native verify in EIP-8141 Frames draft",
        src="https://pq.ethereum.org/updates (14 Dec 2026)"),
    "leansphincs_yul": dict(gas=114_600, kind="cited", what="leanSPHINCS (EthLib params) Yul verifier, CruzMolina/lean-sphincs-evm",
        src="https://github.com/CruzMolina/lean-sphincs-evm repo description, read 2026-12-15"),
    "leansphincs_agg": dict(gas=3_000, kind="proposal", what="EIP-8288 in-mempool aggregation (Draft)",
        src="https://eips.ethereum.org/EIPS/eip-8288"),
}

# Wire sizes (bytes). PQ sizes are the liboqs 0.17.0 sizes measured by bench_sig
# (identical to FIPS 204/205 and the Falcon spec); leanSPHINCS is cited.
SIZES = {
    "ecdsa": dict(pk=33, sig=65),
    "falcon512": dict(pk=897, sig=666),      # padded encoding, fixed size
    "mldsa44": dict(pk=1312, sig=2420),
    "mldsa65": dict(pk=1952, sig=3309),
    "slh128s": dict(pk=32, sig=7856),
    "slh128f": dict(pk=32, sig=17088),
    "leansphincs": dict(pk=40, sig=5646),    # devnet/Frames params; 14 Dec revision: 6,772 B
    "lamport": dict(pk=32, sig=16384),       # gnomon council: 256 revealed + 256 other halves
}


def load_native():
    rows = {}
    for line in (ROOT / "results" / "native.jsonl").read_text().splitlines():
        d = json.loads(line)
        rows[d["alg"]] = d
    return rows


def load_exec():
    by = {}
    with open(ROOT / "evm" / "results" / "gas_exec.csv") as f:
        for r in csv.DictReader(f):
            key = r["vector"].rsplit("_", 1)[0]
            by.setdefault(key, []).append(int(r["exec_gas"]))
    return {k: dict(mean=round(statistics.mean(v)), min=min(v), max=max(v)) for k, v in by.items()}


def main() -> None:
    native = load_native()
    ex = load_exec()
    e2e = json.loads((ROOT / "evm" / "results" / "e2e_prague.json").read_text())

    # 1) validate the tx formula against real receipts
    exec_by_vec = {}
    with open(ROOT / "evm" / "results" / "gas_exec.csv") as f:
        for r in csv.DictReader(f):
            exec_by_vec[r["vector"]] = int(r["exec_gas"])
    worst = 0
    for row in e2e:
        pred = 21_000 + max(4 * row["calldata_tokens"] + exec_by_vec[row["vector"]], 10 * row["calldata_tokens"])
        worst = max(worst, abs(pred - row["tx_gas_used"]))
    formula_check = f"prague formula vs {len(e2e)} anvil receipts: max abs error {worst} gas"
    ams_path = ROOT / "evm" / "results" / "e2e_amsterdam.json"
    if ams_path.exists():
        ams = json.loads(ams_path.read_text())
        worst = 0
        for row in ams:
            pred = 15_000 + max(4 * row["calldata_tokens"] + exec_by_vec[row["vector"]], 64 * row["calldata_bytes"])
            worst = max(worst, abs(pred - row["tx_gas_used"]))
        formula_check += f"; glamsterdam formula vs {len(ams)} anvil amsterdam receipts: max abs error {worst} gas"

    # 2) one table: scheme x verification path, tx gas under both rule sets.
    #    payload = signature + public key + 32-byte message (key sent with every tx).
    paths = [
        ("ECDSA secp256k1 (ecrecover)", "ecdsa", ex["ecrecover"]["mean"], "measured"),
        ("Falcon-512 / Solidity NIST (main)", "falcon512", CITED["falcon512_sol_nist_main"]["gas"], "cited"),
        ("Falcon-512 / Solidity (exp. branch)", "falcon512", CITED["falcon512_sol_exp"]["gas"], "cited"),
        ("Falcon-512 / EIP-8052 precompile", "falcon512", CITED["falcon512_precompile"]["gas"], "proposal"),
        ("ML-DSA-44 / Solidity NIST (best branch)", "mldsa44", CITED["mldsa44_sol_nist"]["gas"], "cited"),
        ("ML-DSA-44 / EIP-8355 precompile", "mldsa44", CITED["mldsa44_precompile_8355"]["gas"], "proposal"),
        ("ML-DSA-65 / Solidity NIST (best branch)", "mldsa65", CITED["mldsa65_sol_nist"]["gas"], "cited"),
        ("SLH-DSA-SHA2-128s / Solidity (this repo)", "slh128s", ex["sha2_128s"]["mean"], "measured"),
        ("SLH-DSA-SHA2-128s / Solidity (skale)", "slh128s", CITED["slh128s_sol_skale"]["gas"], "cited"),
        ("SLH-DSA-SHA2-128f / Solidity (this repo)", "slh128f", ex["sha2_128f"]["mean"], "measured"),
        ("SLH-DSA-KECCAK-128s* / Solidity (this repo)", "slh128s", ex["keccak_128s"]["mean"], "measured"),
        ("leanSPHINCS / Yul verifier", "leansphincs", CITED["leansphincs_yul"]["gas"], "cited"),
        ("leanSPHINCS / EIP-8141 native", "leansphincs", CITED["leansphincs_native"]["gas"], "proposal"),
        ("Lamport one-time (Gnomon council)", "lamport", ex["lamport"]["mean"], "measured"),
    ]
    table = []
    for name, sz, g, kind in paths:
        payload = SIZES[sz]["pk"] + SIZES[sz]["sig"] + 32
        # Variant: key registered once on chain. Model: a key of 64 bytes or less costs one cold
        # SLOAD (2,100); a larger key is read with EXTCODECOPY from an SSTORE2 blob
        # (cold account 2,600 now / 3,000 + 100 under EIP-8038, + 3 gas per word).
        # Only the signature + message travel per tx. (Both variants also need the
        # account's key commitment slot; that read is the same on both sides, so it is left out.)
        pk = SIZES[sz]["pk"]
        words = -(-pk // 32)
        read_now = 2_100 if pk <= 64 else 2_600 + 3 * words
        read_glam = 2_100 if pk <= 64 else 3_100 + 3 * words
        p2 = SIZES[sz]["sig"] + 32
        table.append(dict(path=name, source=kind, sig_bytes=SIZES[sz]["sig"], pk_bytes=pk,
                          payload_bytes=payload, verify_exec_gas=g,
                          tx_gas_now=tx_gas("now", payload, g),
                          tx_gas_glamsterdam=tx_gas("glamsterdam", payload, g),
                          tx_gas_now_pk_stored=tx_gas("now", p2, g + read_now),
                          tx_gas_glamsterdam_pk_stored=tx_gas("glamsterdam", p2, g + read_glam)))

    # 2b) one-time state costs (measured on anvil) and when registering a key pays off.
    st_path = ROOT / "evm" / "results" / "state_costs.json"
    state_rows, breakeven = [], []
    if st_path.exists():
        state_rows = json.loads(st_path.read_text())
        meas = {(r["fork"], r["what"]): r["tx_gas_used"] for r in state_rows}
        blob_of = {"falcon512": "falcon512_pk", "mldsa44": "mldsa44_pk", "mldsa65": "mldsa65_pk"}
        for r in table:
            sz = next(k for k, v in SIZES.items() if v["pk"] == r["pk_bytes"] and v["sig"] == r["sig_bytes"])
            if sz not in blob_of:
                continue
            for rule, fork in (("now", "prague"), ("glamsterdam", "amsterdam")):
                blob = meas.get((fork, blob_of[sz]))
                if blob is None:
                    continue
                saving = r[f"tx_gas_{rule}"] - r[f"tx_gas_{rule}_pk_stored"]
                breakeven.append(dict(path=r["path"], rule=rule, register_once_gas=blob,
                                      saving_per_tx=saving,
                                      breakeven_uses=(-(-blob // saving) if saving > 0 else None)))

    # 3) native summary
    nat = []
    order = ["ECDSA-secp256k1 (recover)", "Ed25519", "ML-DSA-44", "ML-DSA-65", "ML-DSA-87", "Falcon-512",
             "Falcon-padded-512", "Falcon-1024", "SLH_DSA_PURE_SHA2_128S", "SLH_DSA_PURE_SHA2_128F",
             "SLH_DSA_PURE_SHAKE_128S", "SLH_DSA_PURE_SHAKE_128F", "SLH_DSA_PURE_SHA2_192S", "SLH_DSA_PURE_SHA2_256S"]
    for a in order:
        d = native[a]
        nat.append(dict(alg=a, impl=d["impl"], pk_bytes=d["pk_bytes"], sig_bytes=d["sig_bytes_max"],
                        sig_bytes_mean=d["sig_bytes_mean"], keygen_us=d["keygen_us"]["median"],
                        sign_us=d["sign_us"]["median"], sign_p90_us=d["sign_us"]["p90"],
                        verify_us=d["verify_us"]["median"], iters=d["iters"]))

    out = ROOT / "results"
    with open(out / "evm_tx_costs.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(table[0]))
        w.writeheader()
        w.writerows(table)
    if state_rows:
        with open(out / "state_costs.csv", "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(state_rows[0]))
            w.writeheader()
            w.writerows(state_rows)
        with open(out / "key_registration_breakeven.csv", "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(breakeven[0]))
            w.writeheader()
            w.writerows(breakeven)
    with open(out / "native_summary.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(nat[0]))
        w.writeheader()
        w.writerows(nat)
    (out / "summary.json").write_text(json.dumps(dict(formula_check=formula_check, evm_exec_measured=ex,
                                                      evm_tx=table, native=nat, cited=CITED, rules=RULES,
                                                      state_costs=state_rows, key_registration_breakeven=breakeven), indent=1))
    print(formula_check)
    print(f"\n{'path':46s} {'src':9s} {'sig':>6s} {'payload':>8s} {'verify':>10s} {'tx now':>10s} {'tx glam':>10s} {'glam pk-st':>10s}")
    for r in table:
        print(f"{r['path']:46s} {r['source']:9s} {r['sig_bytes']:6d} {r['payload_bytes']:8d} "
              f"{r['verify_exec_gas']:10,d} {r['tx_gas_now']:10,d} {r['tx_gas_glamsterdam']:10,d} {r['tx_gas_glamsterdam_pk_stored']:10,d}")
    if breakeven:
        print(f"\n{'register key once (SSTORE2)':46s} {'rule':12s} {'register':>10s} {'save/tx':>9s} {'break-even uses':>16s}")
        for b in breakeven:
            print(f"{b['path']:46s} {b['rule']:12s} {b['register_once_gas']:10,d} {b['saving_per_tx']:9,d} {str(b['breakeven_uses']):>16s}")
    print(f"\n{'alg':28s} {'pk':>6s} {'sig':>6s} {'keygen us':>11s} {'sign us':>11s} {'verify us':>10s}")
    for r in nat:
        print(f"{r['alg']:28s} {r['pk_bytes']:6d} {r['sig_bytes']:6d} {r['keygen_us']:11,.1f} "
              f"{r['sign_us']:11,.1f} {r['verify_us']:10,.1f}")


if __name__ == "__main__":
    main()
