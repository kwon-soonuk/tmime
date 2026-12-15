"""One-time state costs (deploy a verifier, register a public key) on a local anvil node.

  ANVIL=<anvil >= 1.10> python3 -I script/state_costs.py [hardfork ...]   (forge/cast from PATH)

Why: Glamsterdam's EIP-8037 prices new state (code bytes, storage slots, accounts)
much higher than Prague. Signature *verification* barely creates state, but
deploying a verifier and registering a large post-quantum public key do. This
script measures both under each hardfork given (default: prague amsterdam) and
writes evm/results/state_costs.json.

What it sends (all on a throwaway local chain with anvil's public dev key #0):
  - deploy each SLH-DSA verifier (bytecode from forge build in out/)
  - register a key as an SSTORE2 blob (a data-only contract holding 0x00 || pk)
    for the public-key sizes of Falcon-512, ML-DSA-44, ML-DSA-65 and the 20,512-byte
    expanded ML-DSA-44 key that EIP-8051 asks for
  - register a 32-byte key (or key hash) in a fresh storage slot, the same inside a
    calldata-heavy tx, and overwrite an existing slot
Key bytes are pseudo-random from a fixed seed; only their length and zero count matter.
"""
import hashlib
import json
import os
import signal
import subprocess
import sys
import time
from pathlib import Path

EVM = Path(__file__).resolve().parent.parent
FORKS = sys.argv[1:] or ["prague", "amsterdam"]
PORT = "8548"
RPC = f"http://127.0.0.1:{PORT}"
# anvil's well-known dev key #0 (public, only valid on the local throwaway chain)
DEV_KEY = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"

VERIFIERS = ["SlhDsaSha2_128s", "SlhDsaSha2_128f", "SlhDsaKeccak_128s", "SlhDsaKeccak_128f"]
BLOBS = {  # name -> public-key bytes
    "falcon512_pk": 897,
    "mldsa44_pk": 1312,
    "mldsa65_pk": 1952,
    "mldsa44_pk_expanded_eip8051": 20512,
}
# runtime: sstore(calldata[0:32], calldata[32:64]); stop
REGISTRY_RUNTIME = "6020356000355500"
REGISTRY_INIT = "67" + REGISTRY_RUNTIME + "600052" + "6008" + "6018" + "f3"


def sh(*args) -> str:
    return subprocess.run(list(args), check=True, capture_output=True, text=True, cwd=EVM).stdout.strip()


def prng(n: int, seed: bytes) -> bytes:
    out = b""
    i = 0
    while len(out) < n:
        out += hashlib.sha256(seed + i.to_bytes(4, "big")).digest()
        i += 1
    return out[:n]


def blob_initcode(data: bytes) -> str:
    body = b"\x00" + data  # leading STOP so the blob can never run as code
    n = len(body)
    # PUSH2 n, DUP1, PUSH1 0x0c, PUSH1 0, CODECOPY, PUSH1 0, RETURN  (12-byte header)
    head = bytes([0x61, n >> 8, n & 0xFF, 0x80, 0x60, 0x0C, 0x60, 0x00, 0x39, 0x60, 0x00, 0xF3])
    return (head + body).hex()


def send(*args) -> dict:
    rc = json.loads(sh("cast", "send", "--json", "--rpc-url", RPC, "--private-key", DEV_KEY, *args))
    assert int(rc["status"], 16) == 1, rc
    return rc


def tokens(data: bytes) -> int:
    z = data.count(0)
    return z + 4 * (len(data) - z)


def run(fork: str) -> list:
    node = subprocess.Popen([os.environ.get("ANVIL", "anvil"), "--port", PORT, "--hardfork", fork, "--silent",
                             "--gas-limit", "200000000", "--code-size-limit", "100000"])
    rows = []
    try:
        time.sleep(1.5)
        for c in VERIFIERS:
            art = json.loads((EVM / "out" / f"{c}.sol" / f"{c}.json").read_text())
            init = art["bytecode"]["object"]
            runtime_len = (len(art["deployedBytecode"]["object"]) - 2) // 2
            rc = send("--create", init)
            rows.append(dict(fork=fork, action="deploy_verifier", what=c, bytes=runtime_len,
                             calldata_tokens=tokens(bytes.fromhex(init[2:])), tx_gas_used=int(rc["gasUsed"], 16)))
        for name, n in BLOBS.items():
            init = blob_initcode(prng(n, name.encode()))
            rc = send("--create", "0x" + init)
            rows.append(dict(fork=fork, action="register_key_sstore2", what=name, bytes=n,
                             calldata_tokens=tokens(bytes.fromhex(init)), tx_gas_used=int(rc["gasUsed"], 16)))
        reg = send("--create", "0x" + REGISTRY_INIT)["contractAddress"]
        for i in range(2):  # fresh slot, twice (first one is not special: every new slot is cold)
            data = prng(32, b"slot%d" % i) + prng(32, b"key%d" % i)
            rc = send(reg, "0x" + data.hex())
            rows.append(dict(fork=fork, action="register_key_new_slot", what=f"32-byte key #{i}", bytes=32,
                             calldata_tokens=tokens(data), tx_gas_used=int(rc["gasUsed"], 16)))
        # a new slot inside a calldata-heavy tx (like a Lamport approval: big signature,
        # one new slot). Shows whether the calldata floor absorbs the new-state cost.
        data = prng(32, b"slot9") + prng(32, b"key9") + prng(4000, b"padding")
        rc = send(reg, "0x" + data.hex())
        rows.append(dict(fork=fork, action="register_key_new_slot_floor_bound", what="32-byte key + 4,000 B extra calldata",
                         bytes=len(data), calldata_tokens=tokens(data), tx_gas_used=int(rc["gasUsed"], 16)))
        data = prng(32, b"slot0") + prng(32, b"key-rotated")
        rc = send(reg, "0x" + data.hex())
        rows.append(dict(fork=fork, action="rotate_key_existing_slot", what="32-byte key, nonzero->nonzero",
                         bytes=32, calldata_tokens=tokens(data), tx_gas_used=int(rc["gasUsed"], 16)))
        for r in rows:
            print(r)
    finally:
        node.send_signal(signal.SIGTERM)
        node.wait()
    return rows


def main() -> None:
    rows = []
    for fork in FORKS:
        rows += run(fork)
    out = EVM / "results" / "state_costs.json"
    out.write_text(json.dumps(rows, indent=1))
    print("wrote", out)


if __name__ == "__main__":
    main()
