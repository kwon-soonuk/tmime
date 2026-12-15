"""Cross-check the Python FIPS 205 reference against liboqs 0.17.0, both ways.

  python3 -I check_vs_liboqs.py ../native/slh_tool

For each standard parameter set covered here (SHA2/SHAKE x 128s/128f):
  1. liboqs signs (random message, random context) -> Python must accept,
     and must reject a flipped message, flipped signature byte and other ctx.
  2. Python signs -> liboqs must accept, and reject a flipped signature.
Exit code 0 only if every check passes.
"""
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from slhdsa import SLHDSA  # noqa: E402

TOOL = sys.argv[1] if len(sys.argv) > 1 else str(Path(__file__).resolve().parent.parent / "native" / "slh_tool")
ALGS = {
    ("sha2", "128s"): "SLH_DSA_PURE_SHA2_128S",
    ("sha2", "128f"): "SLH_DSA_PURE_SHA2_128F",
    ("shake", "128s"): "SLH_DSA_PURE_SHAKE_128S",
    ("shake", "128f"): "SLH_DSA_PURE_SHAKE_128F",
}


def run(*args) -> str:
    return subprocess.run([TOOL, *args], check=True, capture_output=True, text=True).stdout.strip()


def flip(b: bytes, i: int) -> bytes:
    return b[:i] + bytes([b[i] ^ 1]) + b[i + 1:]


def main() -> int:
    fails = 0
    for (fam, pname), alg in ALGS.items():
        s = SLHDSA(pname, fam)
        for trial in range(2):
            msg = os.urandom(32 + trial * 50)
            ctx = os.urandom(trial * 7)
            pk_hex, sig_hex = run("sign", alg, msg.hex(), ctx.hex()).split()
            pk, sig = bytes.fromhex(pk_hex), bytes.fromhex(sig_hex)
            checks = {
                "liboqs->py accept": s.verify(msg, sig, pk, ctx) is True,
                "py rejects other msg": s.verify(flip(msg, 0), sig, pk, ctx) is False,
                "py rejects flipped sig": s.verify(msg, flip(sig, len(sig) // 2), pk, ctx) is False,
                "py rejects other ctx": s.verify(msg, sig, pk, ctx + b"x") is False,
            }
            # Python signs with a fresh key; liboqs verifies
            pk2, sk2 = s.keygen_from_seeds(os.urandom(16), os.urandom(16), os.urandom(16))
            sig2 = s.sign(msg, sk2, ctx, addrnd=os.urandom(16))
            checks["py->liboqs accept"] = run("verify", alg, pk2.hex(), msg.hex(), ctx.hex(), sig2.hex()) == "1"
            checks["liboqs rejects flipped"] = run("verify", alg, pk2.hex(), msg.hex(), ctx.hex(), flip(sig2, 100).hex()) == "0"
            for name, ok in checks.items():
                fails += not ok
                print(f"{alg:26s} trial {trial} {name:24s} {'PASS' if ok else 'FAIL'}")
    print("ALL PASS" if fails == 0 else f"{fails} FAILURES")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
