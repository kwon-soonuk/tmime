#!/usr/bin/env python3
"""Gnomon ZK-rollup break-even fee model.

Reads the measured data (execute.jsonl, prove.jsonl, onchain_gas.json) and the
cited constants below, and writes results/fee_model.csv + results/summary.json.

Every number is tagged:
  M = measured in this bench (this repo, this machine)
  C = cited from a public source (see SOURCES)
  A = assumption (a scenario knob; change it and re-run)
  D = derived from M/C/A by arithmetic shown here

Run:  python3 -I analysis/model.py --results results
"""
import argparse, csv, json, math, os

# ----------------------------------------------------------------- cited / assumed
ETH_USD = 1380.0            # C: FXStreet, 2026-12-15 ("Ethereum price today: $1,380")
BASE_FEE_NOW_GWEI = 0.08    # C: chaingate gas tracker, 2026-12-15 (0.080109 gwei)
POINT_EVAL_GAS = 50_000     # C: EIP-4844 POINT_EVALUATION_PRECOMPILE_GAS (blob <-> proof link)
GAS_PER_BLOB = 131_072      # C: EIP-4844
BLOB_USABLE_BYTES = 126_976 # C: 4096 field elements x 31 bytes (standard rollup packing)
BLOB_RESERVE_RATIO = 8192 / 131_072  # C: EIP-7918 reserve = BLOB_BASE_COST*base_fee/GAS_PER_BLOB
CALLDATA_FLOOR_GLAMSTERDAM = 64      # C: EIP-7976 floor gas per calldata byte (all bytes)
WHIR_DIRECT_VERIFY_GAS = 5_646_080   # C: ethresear.ch 2026-05-19, WHIR/KoalaBear 2^22, 100-bit Johnson, software
WHIR_PROOF_BYTES = 54_436            # C: same post
FRI_STARK_TRAIN_GAS = 6_000_000      # C: Starknet community forum 2024-04-04, ~6M gas per SHARP train
GPU_HOUR_USD = (0.37, 0.47)          # C: Ethproofs RTX 5090 index (Vast.ai quarterly median), Dec 2025
GPU_CLUSTER = 16                     # C: Succinct 2026-02-19: 16x RTX 5090 prove 99.7% of blocks < 12 s
BLOCK_PGU = (300e6, 500e6)           # C: Succinct network FAQ: average Ethereum block 300-500M PGU
BLOCK_SECONDS = 12.0                 # C: same claim (<12 s)
CPU_VM_HOUR_USD = 0.20               # A: 4 vCPU / 16 GB on-demand cloud VM (order of AWS c7i.xlarge)
DA_BYTES_PER_TX = 25                 # M: tx_da_bytes() in gnomon-types (from,to,amount,nonce,scheme)
SECURITY_SHARE = 0.20                # A: Gnomon v0 litepaper: 20% of margin to security budget

SCENARIOS_GAS_GWEI = {"today 0.08": 0.08, "busy 1": 1.0, "stress 20": 20.0}  # C (today) / A
SCENARIOS_BLOB_GWEI = {"floor(7918)": None, "1 gwei": 1.0, "6 gwei": 6.0}    # None = reserve floor; 6 ~ C: Blokz 2026-06-23 (5.69)
SCENARIOS_TPS = [0.01, 0.1, 1.0, 10.0]                                        # A
BATCH_SECONDS = 3600                                                          # A: settle hourly (time-themed chain)
MIX = {"hybrid": 0.98, "slhdsa128s": 0.02}  # A: daily hybrid accounts + rare hash-based recovery/guardian txs


def load_jsonl(p):
    return [json.loads(l) for l in open(p) if l.strip()]


def marginal(rows, elf, scheme, key):
    r = {x["n"]: x[key] for x in rows if x["elf"] == elf and x["scheme"] == scheme}
    ns = sorted(r)
    lo, hi = ns[0], ns[-1]
    m = (r[hi] - r[lo]) / (hi - lo)
    return m, r[lo] - m * lo  # per-tx slope, fixed intercept


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--results", default="results")
    a = ap.parse_args()
    R = a.results
    ex = load_jsonl(os.path.join(R, "execute.jsonl"))
    pr = load_jsonl(os.path.join(R, "prove.jsonl")) if os.path.exists(os.path.join(R, "prove.jsonl")) else []
    oc = json.load(open(os.path.join(R, "onchain_gas.json")))

    schemes = ["none", "ecdsa", "mldsa44", "hybrid", "slhdsa128s", "lamport"]
    per_tx = {}
    for s in schemes:
        for elf in ("gnomon-soft", "gnomon-kp"):
            cyc, cyc0 = marginal(ex, elf, s, "cycles")
            pgu, pgu0 = marginal(ex, elf, s, "gas")
            wit, _ = marginal(ex, elf, s, "witness_bytes")
            per_tx[(s, elf)] = {"cycles": cyc, "cycles_fixed": cyc0, "pgu": pgu, "pgu_fixed": pgu0, "witness_bytes": wit}
    none = per_tx[("none", "gnomon-kp")]
    sig_only = {s: {k: per_tx[(s, "gnomon-kp")][k] - none[k] for k in ("cycles", "pgu")} for s in schemes}

    # --- prover price per PGU
    gpu_lo = GPU_HOUR_USD[0] * GPU_CLUSTER / 3600 * BLOCK_SECONDS / BLOCK_PGU[1]  # D: cheapest
    gpu_hi = GPU_HOUR_USD[1] * GPU_CLUSTER / 3600 * BLOCK_SECONDS / BLOCK_PGU[0]  # D: dearest
    core_runs = [x for x in pr if x["mode"] == "core"]
    cpu = None
    if core_runs:
        best = max(core_runs, key=lambda x: x["gas"])  # largest run = closest to steady-state throughput
        pgu_per_s = best["gas"] / (best["prove_ms"] / 1000)
        cpu = {"run": f'{best["scheme"]} n={best["n"]}', "pgu": best["gas"], "prove_s": best["prove_ms"] / 1000,
               "pgu_per_s": pgu_per_s, "usd_per_pgu": CPU_VM_HOUR_USD / 3600 / pgu_per_s}
    usd_per_pgu = {"gpu_cited_low": gpu_lo, "gpu_cited_high": gpu_hi}
    if cpu:
        usd_per_pgu["cpu_measured"] = cpu["usd_per_pgu"]

    # --- L1 settlement gas (measured, steady state batch 3)
    am = oc["runs"]["amsterdam"]; pg = oc["runs"]["prague"]
    fixture_extra_calldata = 96  # bytes of the fixture's public values that a real Gnomon proof would not send
    def steady(run, key):
        return run[key]["batch3"]["gasUsed"]
    settle = {
        "groth16_amsterdam": steady(am, "settle_groth16_overwrite"),
        "groth16_prague": steady(pg, "settle_groth16_overwrite"),
        "plonk_amsterdam": steady(am, "settle_plonk_overwrite"),
        "groth16_append_amsterdam": steady(am, "settle_groth16_append"),
        # D: direct hash-based (PQ) verify = cited WHIR verifier tx + measured Gnomon bookkeeping (mock run minus its 21k intrinsic)
        "whir_direct_pq": WHIR_DIRECT_VERIFY_GAS + (steady(am, "settle_mock_overwrite") - 21_000),
    }

    rows = []
    for tps in SCENARIOS_TPS:
        n = max(1, round(tps * BATCH_SECONDS))
        for gname, gwei in SCENARIOS_GAS_GWEI.items():
            for bname, bgwei in SCENARIOS_BLOB_GWEI.items():
                blob_fee = (gwei * BLOB_RESERVE_RATIO) if bgwei is None else max(bgwei, gwei * BLOB_RESERVE_RATIO)
                for vname in ("groth16_amsterdam", "whir_direct_pq"):
                    for pname, upg in usd_per_pgu.items():
                        gas_usd = gwei * 1e-9 * ETH_USD
                        # DA: whole blobs (pay full blob even if partly used) vs calldata at the Glamsterdam floor
                        da_bytes = n * DA_BYTES_PER_TX
                        blobs = math.ceil(da_bytes / BLOB_USABLE_BYTES)
                        da_blob_usd = blobs * GAS_PER_BLOB * blob_fee * 1e-9 * ETH_USD + POINT_EVAL_GAS * gas_usd
                        da_calldata_usd = da_bytes * CALLDATA_FLOOR_GLAMSTERDAM * gas_usd
                        da_usd, da_mode = min((da_blob_usd, f"{blobs} blob"), (da_calldata_usd, "calldata"))
                        settle_usd = settle[vname] * gas_usd
                        pgu_tx = sum(w * per_tx[(s, "gnomon-kp")]["pgu"] for s, w in MIX.items())
                        pgu_fixed = sum(w * per_tx[(s, "gnomon-kp")]["pgu_fixed"] for s, w in MIX.items())
                        prove_usd = (pgu_tx * n + pgu_fixed) * upg
                        total = settle_usd + da_usd + prove_usd
                        per = total / n
                        rows.append({
                            "tps": tps, "txs_per_batch": n, "l1_gas": gname, "blob_fee": bname, "verifier": vname,
                            "prover": pname, "settle_usd_per_tx": settle_usd / n, "da_usd_per_tx": da_usd / n,
                            "da_mode": da_mode, "prove_usd_per_tx": prove_usd / n, "breakeven_usd_per_tx": per,
                            "fee_with_security_share_usd": per / (1 - SECURITY_SHARE),
                        })
    os.makedirs(R, exist_ok=True)
    with open(os.path.join(R, "fee_model.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader(); w.writerows(rows)

    summary = {
        "per_tx_kp_elf": {s: per_tx[(s, "gnomon-kp")] for s in schemes},
        "per_tx_soft_elf": {s: per_tx[(s, "gnomon-soft")] for s in schemes},
        "signature_only_kp": sig_only,
        "usd_per_pgu": usd_per_pgu, "cpu_throughput": cpu,
        "settle_gas": settle,
        "mix": MIX,
    }
    json.dump(summary, open(os.path.join(R, "summary.json"), "w"), indent=1)

    print("per-tx marginal (keccak-precompile ELF):")
    for s in schemes:
        p = per_tx[(s, "gnomon-kp")]
        print(f"  {s:<11} cycles {p['cycles']:>11,.0f}  PGU {p['pgu']:>11,.0f}  sig-only PGU {sig_only[s]['pgu']:>11,.0f}  witness {p['witness_bytes']:>7,.0f} B")
    print("usd per PGU:", {k: f"{v:.3e}" for k, v in usd_per_pgu.items()})
    print("cpu:", cpu)
    print("settle gas:", settle)
    pick = [r for r in rows if r["l1_gas"] == "today 0.08" and r["blob_fee"] == "1 gwei" and r["prover"] == "gpu_cited_high"]
    for r in pick:
        print(f"  tps {r['tps']:<5} n {r['txs_per_batch']:<6} {r['verifier']:<18} settle {r['settle_usd_per_tx']:.6f} da {r['da_usd_per_tx']:.6f} ({r['da_mode']}) prove {r['prove_usd_per_tx']:.6f} => {r['breakeven_usd_per_tx']:.6f}")


if __name__ == "__main__":
    main()
