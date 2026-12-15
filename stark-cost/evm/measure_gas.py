#!/usr/bin/env python3
"""Measure L1 settlement gas for a Gnomon ZK-rollup batch on anvil.

Real transactions, receipts' gasUsed, for two hardforks:
  prague    = Ethereum mainnet rules today (Pectra/Fusaka execution pricing)
  amsterdam = Glamsterdam (EIP-7976 calldata floor, EIP-2780, EIP-8037 state pricing)

Usage: python3 -I measure_gas.py --anvil /path/anvil --cast /path/cast --out results/onchain_gas.json
Needs `forge build` output in ./out (run from this folder's parent path via --root).
"""
import argparse, json, os, secrets, subprocess, sys, time

PK = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"  # anvil dev key #0 (public test key)


def sh(args, **kw):
    r = subprocess.run(args, capture_output=True, text=True, **kw)
    if r.returncode != 0:
        raise RuntimeError(f"{' '.join(args[:3])}... failed:\n{r.stderr[-2000:]}")
    return r.stdout.strip()


class Chain:
    def __init__(self, anvil, cast, hardfork, port):
        self.cast, self.hardfork = cast, hardfork
        self.rpc = f"http://127.0.0.1:{port}"
        self.proc = subprocess.Popen(
            [anvil, "--hardfork", hardfork, "--port", str(port), "--gas-limit", "100000000",
             "--disable-code-size-limit", "--silent"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            try:
                sh([cast, "block-number", "--rpc-url", self.rpc]); break
            except Exception:
                time.sleep(0.1)

    def close(self):
        self.proc.terminate(); self.proc.wait()

    def receipt(self, txhash):
        return json.loads(sh([self.cast, "receipt", txhash, "--json", "--rpc-url", self.rpc]))

    def deploy(self, bytecode_hex, ctor_args_hex=""):
        data = bytecode_hex + ctor_args_hex.removeprefix("0x")
        out = json.loads(sh([self.cast, "send", "--private-key", PK, "--rpc-url", self.rpc, "--json",
                             "--create", data]))
        rc = self.receipt(out["transactionHash"])
        assert rc["status"] in ("0x1", 1, "1"), rc
        addr = rc["contractAddress"]
        code = sh([self.cast, "code", addr, "--rpc-url", self.rpc])
        return addr, int(rc["gasUsed"], 16), (len(code) - 2) // 2, len(data.removeprefix("0x")) // 2

    def send(self, to, sig, *args):
        calldata = sh([self.cast, "calldata", sig, *args])
        out = json.loads(sh([self.cast, "send", "--private-key", PK, "--rpc-url", self.rpc, "--json",
                             to, calldata]))
        rc = self.receipt(out["transactionHash"])
        ok = rc["status"] in ("0x1", 1, "1")
        b = bytes.fromhex(calldata[2:])
        return {"gasUsed": int(rc["gasUsed"], 16), "ok": ok, "calldata_bytes": len(b),
                "calldata_zero": b.count(0), "calldata_nonzero": len(b) - b.count(0)}


def artifact(root, path_sol, name):
    j = json.load(open(os.path.join(root, "out", path_sol, name + ".json")))
    return j["bytecode"]["object"]


def enc(cast, types, *vals):
    return sh([cast, "abi-encode", f"f({types})", *vals])


def le(n, width):
    return n.to_bytes(width, "little").hex()


def gnomon_pv(old_root, new_root, da, now, n):
    return "0x" + old_root[2:] + new_root[2:] + da[2:] + le(now, 8) + le(n, 4)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--anvil", required=True)
    ap.add_argument("--cast", required=True)
    ap.add_argument("--root", default=os.path.dirname(os.path.abspath(__file__)))
    ap.add_argument("--out", default="results/onchain_gas.json")
    ap.add_argument("--gnomon-fixture", default=None,
                    help="optional fixture.json of a real Gnomon groth16/plonk proof (vkey, publicValues, proof)")
    a = ap.parse_args()
    root = a.root
    fx = json.load(open(os.path.join(root, "fixtures-v6.0.0.json")))
    res = {"tool": sh([a.anvil, "--version"]).splitlines()[0], "runs": {}}
    port = 18545
    for hf in ("prague", "amsterdam"):
        port += 1
        c = Chain(a.anvil, a.cast, hf, port)
        r = {}
        try:
            # --- verifier deployments (one-time costs)
            for ver in ("v6.0.0", "v6.1.0"):
                for kind, f in (("groth16", "SP1VerifierGroth16.sol"), ("plonk", "SP1VerifierPlonk.sol")):
                    bc = artifact(root, f"{ver}/{f}" if ver == "v6.1.0" else f, "SP1Verifier")
                    addr, g, code, initcode = c.deploy(bc)
                    r[f"deploy_{kind}_{ver}"] = {"gasUsed": g, "runtime_code_bytes": code, "initcode_bytes": initcode}
                    if ver == "v6.0.0":
                        r[f"_addr_{kind}"] = addr
            # --- verify-only txs with real SP1 v6 fixtures
            vo, g, _, _ = c.deploy(artifact(root, "GnomonRollup.sol", "VerifyOnly"))
            for kind in ("groth16", "plonk"):
                f = fx[kind]
                r[f"verify_only_{kind}"] = c.send(vo, "verify(address,bytes32,bytes,bytes)", r[f"_addr_{kind}"],
                                                  f["vkey"], f["publicValues"], f["proof"])
                assert r[f"verify_only_{kind}"]["ok"], kind
            # tamper check: one flipped byte in the proof must revert
            bad = fx["groth16"]["proof"][:-2] + ("00" if fx["groth16"]["proof"][-2:] != "00" else "01")
            try:
                t = c.send(vo, "verify(address,bytes32,bytes,bytes)", r["_addr_groth16"], fx["groth16"]["vkey"],
                           fx["groth16"]["publicValues"], bad)
                r["tampered_proof_rejected"] = not t["ok"]
            except RuntimeError:
                r["tampered_proof_rejected"] = True
            # --- bookkeeping only (mock verifier, empty proof)
            mock, _, _, _ = c.deploy(artifact(root, "SP1MockVerifier.sol", "SP1MockVerifier"))
            # --- full settlement: real verifier + Gnomon bookkeeping, overwrite vs append
            for mode, append in (("overwrite", "false"), ("append", "true")):
                for kind in ("groth16", "plonk", "mock"):
                    genesis = "0x" + secrets.token_hex(32)
                    if kind == "mock":
                        ctor = enc(a.cast, "address,bytes32,bytes32,bool", mock, "0x" + "00" * 32, genesis, append)
                        h, g, code, _ = c.deploy(artifact(root, "GnomonRollup.sol", "GnomonRollup"), ctor)
                    else:
                        ctor = enc(a.cast, "address,bytes32,bytes32,bool", r[f"_addr_{kind}"], fx[kind]["vkey"],
                                   genesis, append)
                        h, g, code, _ = c.deploy(artifact(root, "GnomonRollup.sol", "GnomonRollupFixtureHarness"), ctor)
                    r[f"deploy_rollup_{kind}_{mode}"] = {"gasUsed": g, "runtime_code_bytes": code}
                    rows = []
                    old = genesis
                    now = int(sh([a.cast, "block", "latest", "-f", "timestamp", "--rpc-url", c.rpc])) - 3600
                    for b in range(1, 4):
                        new = "0x" + secrets.token_hex(32)
                        da = "0x" + secrets.token_hex(32)
                        pv = gnomon_pv(old, new, da, now + b, 512)
                        if kind == "mock":
                            rows.append(c.send(h, "submitBatch(bytes,bytes)", pv, "0x"))
                        else:
                            rows.append(c.send(h, "submitBatchWithFixture(bytes,bytes,bytes)", pv,
                                               fx[kind]["publicValues"], fx[kind]["proof"]))
                        assert rows[-1]["ok"], (hf, mode, kind, b)
                        old = new
                    r[f"settle_{kind}_{mode}"] = {"batch1": rows[0], "batch2": rows[1], "batch3": rows[2]}
        finally:
            c.close()
        res["runs"][hf] = {k: v for k, v in r.items() if not k.startswith("_")}
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    json.dump(res, open(a.out, "w"), indent=1)
    # summary
    for hf, r in res["runs"].items():
        print(f"== {hf}")
        for k, v in r.items():
            if isinstance(v, dict) and "gasUsed" in v:
                print(f"  {k:<34} {v['gasUsed']:>12,}  {v.get('runtime_code_bytes', v.get('calldata_bytes',''))}")
            elif isinstance(v, dict) and "batch3" in v:
                print(f"  {k:<34} b1 {v['batch1']['gasUsed']:>9,}  b2 {v['batch2']['gasUsed']:>9,}  b3 {v['batch3']['gasUsed']:>9,}  calldata {v['batch3']['calldata_bytes']}")
            else:
                print(f"  {k:<34} {v}")


if __name__ == "__main__":
    main()
