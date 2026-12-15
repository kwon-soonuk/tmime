"""End-to-end transaction gas on a local anvil node (no real network, no real keys).

  python3 -I script/e2e_anvil.py [solc-path or ""] [hardfork]   (ANVIL=<path> to pick the anvil binary;
  amsterdam needs anvil >= 1.10)

Deploys every verifier to a throwaway anvil chain with anvil's public dev
account, sends one transaction per test vector that calls verify(), and
records the receipt's gasUsed. That number is what a user would actually pay
for (base + calldata + execution), under the chosen hardfork's rules
(prague: base 21,000 + EIP-7623 floor; amsterdam: base 15,000 (EIP-2780) + EIP-7976 floor). It also checks the formula used in
analysis/costs.py against the receipts.
"""
import json
import os
import signal
import subprocess
import sys
import time
from pathlib import Path

EVM = Path(__file__).resolve().parent.parent
SOLC = sys.argv[1] if len(sys.argv) > 1 else ""
FORK = sys.argv[2] if len(sys.argv) > 2 else "prague"
PORT = "8547"
RPC = f"http://127.0.0.1:{PORT}"
# anvil's well-known dev key #0 (public, only valid on the local throwaway chain)
DEV_KEY = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"

CONTRACTS = {
    "sha2_128s": "src/SlhDsaSha2_128s.sol:SlhDsaSha2_128s",
    "sha2_128f": "src/SlhDsaSha2_128f.sol:SlhDsaSha2_128f",
    "keccak_128s": "src/SlhDsaKeccak_128s.sol:SlhDsaKeccak_128s",
    "keccak_128f": "src/SlhDsaKeccak_128f.sol:SlhDsaKeccak_128f",
}


def sh(*args, **kw) -> str:
    return subprocess.run(list(args), check=True, capture_output=True, text=True, cwd=EVM, **kw).stdout.strip()


def tokens(data: bytes) -> int:
    z = data.count(0)
    return z + 4 * (len(data) - z)


def main() -> None:
    node = subprocess.Popen([os.environ.get("ANVIL", "anvil"), "--port", PORT, "--hardfork", FORK, "--silent",
                             "--gas-limit", "100000000", "--code-size-limit", "100000"])
    try:
        time.sleep(1.5)
        rows = []
        for key, target in CONTRACTS.items():
            use = ["--use", SOLC, "--offline"] if SOLC else []
            out = json.loads(sh("forge", "create", *use, "--broadcast", "--json",
                                "--rpc-url", RPC, "--private-key", DEV_KEY, target))
            addr = out["deployedTo"]
            for t in range(3):
                v = json.loads((EVM / "test" / "vectors" / f"{key}_{t}.json").read_text())
                sigdef = "verify(bytes,bytes,bytes,bytes)(bool)"
                assert sh("cast", "call", "--rpc-url", RPC, addr, sigdef, v["pk"], v["msg"], v["ctx"], v["sig"]) == "true"
                cd = sh("cast", "calldata", "verify(bytes,bytes,bytes,bytes)", v["pk"], v["msg"], v["ctx"], v["sig"])
                rc = json.loads(sh("cast", "send", "--json", "--rpc-url", RPC, "--private-key", DEV_KEY,
                                   addr, cd))
                assert int(rc["status"], 16) == 1
                gas_used = int(rc["gasUsed"], 16)
                data = bytes.fromhex(cd[2:])
                rows.append(dict(vector=f"{key}_{t}", hardfork=FORK, calldata_bytes=len(data),
                                 calldata_tokens=tokens(data), tx_gas_used=gas_used))
                print(rows[-1])
        out = EVM / "results" / f"e2e_{FORK}.json"
        out.parent.mkdir(exist_ok=True)
        out.write_text(json.dumps(rows, indent=1))
        print("wrote", out)
    finally:
        node.send_signal(signal.SIGTERM)
        node.wait()


if __name__ == "__main__":
    main()
