"""Generate JSON test vectors for the Solidity verifiers.

  python3 -I gen_vectors.py ../native/slh_tool

* SLH-DSA-SHA2-128s/128f: signed by liboqs 0.17.0 (an independent FIPS 205
  implementation), then re-checked with the Python reference.
* SLH-DSA-KECCAK-128s/128f (non-standard): signed by the Python reference,
  whose standard instantiations match liboqs (see slhdsa/check_vs_liboqs.py).
* Lamport (Gnomon council scheme): keccak-based one-time key, Python.

Seeds are fixed so the Keccak and Lamport vectors are reproducible byte for
byte; liboqs signs with fresh randomness, so its vectors differ per run (the
verifier gas does not depend on the key, only on the message digest path).
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "slhdsa"))
from slhdsa import SLHDSA, keccak256  # noqa: E402

TOOL = sys.argv[1] if len(sys.argv) > 1 else str(HERE.parent / "native" / "slh_tool")
OUT = HERE / "test" / "vectors"

CASES = [  # (message, ctx)
    (bytes.fromhex("5ad1c0ffee" * 6 + "0102"), b""),                       # 32-byte "tx hash", empty ctx
    (b"Gnomon withdrawal #42: 1.5 ETH to 0xabc..., not before t+72h" * 2, b"gnomon/v0"),
    (b"\x00", bytes(range(255))),                                           # 1-byte msg, max ctx
]


def write(name: str, obj: dict) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{name}.json").write_text(json.dumps(obj, indent=1))
    print("wrote", name)


def liboqs_sign(alg: str, msg: bytes, ctx: bytes):
    out = subprocess.run([TOOL, "sign", alg, msg.hex(), ctx.hex()], check=True, capture_output=True, text=True).stdout
    pk, sig = out.split()
    return bytes.fromhex(pk), bytes.fromhex(sig)


def main() -> None:
    for pname in ("128s", "128f"):
        ref = SLHDSA(pname, "sha2")
        for i, (msg, ctx) in enumerate(CASES):
            pk, sig = liboqs_sign(f"SLH_DSA_PURE_SHA2_{pname.upper()}", msg, ctx)
            assert ref.verify(msg, sig, pk, ctx), "python reference disagrees with liboqs"
            ref.hs.calls = 0
            ref.verify(msg, sig, pk, ctx)
            write(f"sha2_{pname}_{i}", dict(pk="0x" + pk.hex(), msg="0x" + msg.hex(), ctx="0x" + ctx.hex(),
                                            sig="0x" + sig.hex(), source="liboqs-0.17.0", tweak_hashes=ref.hs.calls))

        kc = SLHDSA(pname, "keccak")
        pk, sk = kc.keygen_from_seeds(b"\x11" * 16, b"\x22" * 16, b"\x33" * 16)
        for i, (msg, ctx) in enumerate(CASES):
            sig = kc.sign(msg, sk, ctx, addrnd=bytes([i]) * 16)
            kc.hs.calls = 0
            assert kc.verify(msg, sig, pk, ctx)
            write(f"keccak_{pname}_{i}", dict(pk="0x" + pk.hex(), msg="0x" + msg.hex(), ctx="0x" + ctx.hex(),
                                              sig="0x" + sig.hex(), source="python-ref (non-standard keccak)",
                                              tweak_hashes=kc.hs.calls))

    # Lamport one-time signature, exactly as gnomon-prototype/src/Lamport.sol defines it
    sk = [[keccak256(b"lamport-sk" + bytes([i // 256, i % 256, b])) for b in (0, 1)] for i in range(256)]
    pk = [[keccak256(x) for x in pair] for pair in sk]
    pk_hash = keccak256(b"".join(pk[i][0] + pk[i][1] for i in range(256)))
    digest = keccak256(b"Gnomon council action #1")
    d = int.from_bytes(digest, "big")
    bits = [(d >> (255 - i)) & 1 for i in range(256)]
    sig = [sk[i][bits[i]] for i in range(256)]
    others = [pk[i][1 - bits[i]] for i in range(256)]
    write("lamport_0", dict(digest="0x" + digest.hex(), pkHash="0x" + pk_hash.hex(),
                            sig=["0x" + x.hex() for x in sig], others=["0x" + x.hex() for x in others]))


if __name__ == "__main__":
    main()
