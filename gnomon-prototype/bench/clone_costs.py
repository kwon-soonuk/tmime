"""Per-user cost of a TimeVault: one full deployment (v0.3) versus one clone (v0.3.1).

    python3 -I bench/clone_costs.py            (run from gnomon-prototype/)

Needs Foundry (forge, cast) and anvil >= 1.10 for the amsterdam rules (ANVIL=/path/to/anvil to
pick one), git history with the v0.2 and v0.3 commits, and the libraries in lib/ (README).

For each rule set it starts a throwaway local chain (anvil --hardfork prague|amsterdam), sends
real transactions with anvil's public dev accounts, and records each receipt's gasUsed: the gas
a user would pay, including the base fee, calldata, new code and new storage.

  prague     Ethereum mainnet rules today.
  amsterdam  Glamsterdam rules, which Sepolia runs since 2026-10-06. EIP-8037 prices new state:
             1,530 gas per byte of code (was 200), 97,920 per new storage slot (was 20,000),
             183,600 per new account (was 25,000).

Check against reality: the v0.2 TimeVault is deployed again with the exact constructor
arguments of the Sepolia deployment (deployments/sepolia.md). Under amsterdam rules the
receipt should match Sepolia's 12,641,062 gas.

Writes bench/results/clone_costs.json and bench/results/clone_costs.md.
"""
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
REPO = PROJECT.parent
RESULTS = PROJECT / "bench" / "results"
ANVIL = os.environ.get("ANVIL", "anvil")
PORT = "8549"
RPC = f"http://127.0.0.1:{PORT}"
V02_REF = os.environ.get("V02_REF", "5624961")  # "Update Gnomon prototype and litepaper to v0.2"
V03_REF = os.environ.get("V03_REF", "5944124")  # "Update Gnomon prototype and litepaper to v0.3"
SEPOLIA_V02_TIMEVAULT_GAS = 12_641_062  # deployments/sepolia.md, tx 0xe58988bb...

# anvil's well-known dev keys (public; valid only on a local throwaway chain)
KEYS = [
    "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80",
    "0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d",
    "0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a",
    "0x7c852118294e51e653712a81e05800f419141751be58f605c371e15141b007a6",
    "0x47e179ec197488593b187f80a00eb0da91f1b9d0b13f8733639f19c30a34926a",
    "0x8b3a350cf5c34c9194ca85829a2df0ec3153be0318b5e2d3348e872092edffba",
]
ETH = "0x0000000000000000000000000000000000000000"
DELAY = 259_200
PANIC_HASH = "0x" + "11" * 32
ECDSA_DEPRECATE, ECDSA_DISALLOW, NEVER = 1_924_992_000, 2_082_758_400, 2**64 - 1


def sh(*args, cwd=PROJECT) -> str:
    return subprocess.run(list(args), check=True, capture_output=True, text=True, cwd=cwd).stdout.strip()


def addr(key: str) -> str:
    return sh("cast", "wallet", "address", "--private-key", key)


def artifact(out_dir: Path, name: str) -> str:
    data = json.loads((out_dir / f"{name}.sol" / f"{name}.json").read_text())
    return data["bytecode"]["object"]


def build_ref(ref: str, tmp: Path) -> Path:
    """Build the contracts of an older commit in a temporary worktree; return its out/ dir."""
    tree = tmp / ref
    sh("git", "worktree", "add", "--detach", str(tree), ref, cwd=REPO)
    proj = tree / "gnomon-prototype"
    (proj / "lib").symlink_to(PROJECT / "lib")
    sh("forge", "build", "--skip", "test", "--skip", "script", cwd=proj)
    return proj / "out"


class Chain:
    def __init__(self, fork: str):
        self.fork = fork
        self.node = subprocess.Popen([ANVIL, "--port", PORT, "--hardfork", fork, "--silent",
                                      "--gas-limit", "100000000", "--timestamp", "1800000000"])
        for _ in range(50):
            try:
                sh("cast", "chain-id", "--rpc-url", RPC)
                break
            except subprocess.CalledProcessError:
                time.sleep(0.2)

    def stop(self):
        self.node.send_signal(signal.SIGTERM)
        self.node.wait()

    def deploy(self, key: str, bytecode: str, sig: str = "", *args) -> tuple[str, int]:
        cmd = ["cast", "send", "--json", "--rpc-url", RPC, "--private-key", key, "--create", bytecode]
        if sig:
            cmd += [sig, *map(str, args)]
        rc = json.loads(sh(*cmd))
        assert int(rc["status"], 16) == 1, rc
        return rc["contractAddress"], int(rc["gasUsed"], 16)

    def send(self, key: str, to: str, sig: str = "", *args, value: str | None = None) -> int:
        cmd = ["cast", "send", "--json", "--rpc-url", RPC, "--private-key", key, to]
        if sig:
            cmd += [sig, *map(str, args)]
        if value:
            cmd += ["--value", value]
        rc = json.loads(sh(*cmd))
        assert int(rc["status"], 16) == 1, rc
        return int(rc["gasUsed"], 16)

    def call(self, to: str, sig: str, *args) -> str:
        return sh("cast", "call", "--rpc-url", RPC, to, sig, *map(str, args)).split()[0]

    def forward(self, seconds: int):
        sh("cast", "rpc", "--rpc-url", RPC, "evm_increaseTime", str(seconds))
        sh("cast", "rpc", "--rpc-url", RPC, "evm_mine")


def presets() -> str:
    ids = [sh("cast", "keccak", s) for s in ("ECDSA-secp256k1", "ML-DSA-44", "SLH-DSA-SHA2-128s", "Lamport-Keccak256")]
    rows = [f"({ids[0]},{ECDSA_DEPRECATE},{ECDSA_DISALLOW})"] + [f"({i},{NEVER},{NEVER})" for i in ids[1:]]
    return "[" + ",".join(rows) + "]"


def life_cycle(c: Chain, vault: str, owner_key: str, guardian_key: str, friend: str) -> dict:
    """The same everyday actions on any vault; returns gas per action."""
    g = {}
    g["deposit 1 ETH (plain call)"] = c.send(owner_key, vault, value="1ether")
    g["queueWithdrawal"] = c.send(owner_key, vault, "queueWithdrawal(address,address,uint256)", ETH, friend, "100000000000000000")
    c.forward(DELAY + 1)
    g["execute (withdrawal)"] = c.send(owner_key, vault, "execute(uint256)", 0)
    g["queueRaiseLimit"] = c.send(owner_key, vault, "queueRaiseLimit(address,uint256)", ETH, "500000000000000000")
    c.forward(DELAY + 1)
    g["execute (raise limit)"] = c.send(owner_key, vault, "execute(uint256)", 1)
    c.forward(86_400)
    g["withdrawInstant"] = c.send(owner_key, vault, "withdrawInstant(address,address,uint256)", ETH, friend, "10000000000000000")
    c.send(owner_key, vault, "queueWithdrawal(address,address,uint256)", ETH, friend, "1")
    g["cancel (guardian)"] = c.send(guardian_key, vault, "cancel(uint256)", 2)
    g["panic (guardian)"] = c.send(guardian_key, vault, "panic()")
    g["sweep [ETH]"] = c.send(guardian_key, vault, "sweep(address[])", f"[{ETH}]")
    return g


def run_fork(fork: str, code: dict, sepolia_args: list) -> dict:
    owner_k, guardian_k, gov_k, council_k, friend_k, deployer_k = KEYS
    owner, guardian, gov, council, friend = (addr(k) for k in KEYS[:5])
    recovery = "0x000000000000000000000000000000000000bEEF"
    ecdsa = sh("cast", "keccak", "ECDSA-secp256k1")
    r = {"fork": fork}
    c = Chain(fork)
    try:
        # Every account that receives ether below exists beforehand, so no action pays the
        # new-account fee (183,600 gas under EIP-8037) and the two vaults are compared fairly.
        c.send(deployer_k, recovery, value="1wei")
        # Reality check: v0.2 TimeVault with the Sepolia deployment's constructor arguments.
        _, r["v0.2 TimeVault deploy (Sepolia args)"] = c.deploy(
            deployer_k, code["v02_vault"], "constructor(address,address,address,uint64,bytes32)", *sepolia_args)

        clock_sig = "constructor(address,address,uint64,uint64,(bytes32,uint64,uint64)[])"
        clock, r["CryptoClock deploy (shared, once)"] = c.deploy(
            deployer_k, code["clock"], clock_sig, gov, council, 14 * 86400, 45 * 86400, presets())

        # Before: v0.3, one full TimeVault per user.
        v03_sig = "constructor(address,address,address,uint64,bytes32,address,bytes32)"
        v03, r["v0.3 TimeVault deploy (per user)"] = c.deploy(
            deployer_k, code["v03_vault"], v03_sig, owner, guardian, recovery, DELAY, PANIC_HASH, clock, ecdsa)
        r["v0.3 code bytes"] = (len(sh("cast", "code", "--rpc-url", RPC, v03)) - 2) // 2
        r["v0.3 life cycle"] = life_cycle(c, v03, owner_k, guardian_k, friend)

        # After: v0.3.1, one factory (holds the code), one clone per user.
        factory, r["v0.3.1 VaultFactory deploy (once, includes implementation)"] = c.deploy(
            deployer_k, code["factory"], "constructor(address)", clock)
        create = "createVault(address,address,address,uint64,bytes32,bytes32,bytes32)"
        args = [owner, guardian, recovery, DELAY, PANIC_HASH, ecdsa]
        predicted = c.call(factory, f"predictVault(address,address,address,uint64,bytes32,bytes32,bytes32)(address)", *args, "0x" + "00" * 32)
        r["v0.3.1 createVault (per user, 1st)"] = c.send(deployer_k, factory, create, *args, "0x" + "00" * 32)
        r["v0.3.1 createVault (per user, 2nd)"] = c.send(deployer_k, factory, create, *args, "0x" + "00" * 31 + "01")
        r["v0.3.1 clone code bytes"] = (len(sh("cast", "code", "--rpc-url", RPC, predicted)) - 2) // 2
        impl = c.call(factory, "implementation()(address)")
        r["v0.3.1 implementation code bytes"] = (len(sh("cast", "code", "--rpc-url", RPC, impl)) - 2) // 2
        assert c.call(factory, "isVault(address)(bool)", predicted) == "true"
        r["v0.3.1 life cycle"] = life_cycle(c, predicted, owner_k, guardian_k, friend)
    finally:
        c.stop()
    return r


def table(results: list[dict]) -> str:
    p, a = results
    per_before = "v0.3 TimeVault deploy (per user)"
    per_after = "v0.3.1 createVault (per user, 1st)"
    once = "v0.3.1 VaultFactory deploy (once, includes implementation)"
    lines = ["# TimeVault per-user cost: full deployment (v0.3) vs clone (v0.3.1)", "",
             "Receipt `gasUsed` on a local anvil chain. Generated by `bench/clone_costs.py`.", "",
             "| Item | prague (mainnet today) | amsterdam (Sepolia since 2026-10) |", "| --- | ---: | ---: |"]
    keys = ["v0.2 TimeVault deploy (Sepolia args)", "CryptoClock deploy (shared, once)", per_before, once,
            per_after, "v0.3.1 createVault (per user, 2nd)"]
    for k in keys:
        lines.append(f"| {k} | {p[k]:,} | {a[k]:,} |")
    for name, fork in (("prague", p), ("amsterdam", a)):
        fork["per-user saving"] = fork[per_before] - fork[per_after]
        fork["per-user ratio"] = round(fork[per_before] / fork[per_after], 1)
        fork["factory pays for itself after N vaults"] = -(-fork[once] // fork["per-user saving"])
    lines += [f"| per-user saving | {p['per-user saving']:,} | {a['per-user saving']:,} |",
              f"| full deploy / clone | {p['per-user ratio']}x | {a['per-user ratio']}x |",
              f"| factory pays for itself after | {p['factory pays for itself after N vaults']} vaults | {a['factory pays for itself after N vaults']} vaults |",
              "", f"Sepolia receipt for the v0.2 deploy: {SEPOLIA_V02_TIMEVAULT_GAS:,} gas; "
              f"anvil amsterdam: {a['v0.2 TimeVault deploy (Sepolia args)']:,} "
              f"(difference {a['v0.2 TimeVault deploy (Sepolia args)'] - SEPOLIA_V02_TIMEVAULT_GAS:+,}).", "",
              f"Code size: v0.3 vault {p['v0.3 code bytes']:,} bytes per user; v0.3.1 implementation "
              f"{p['v0.3.1 implementation code bytes']:,} bytes once, clone {p['v0.3.1 clone code bytes']} bytes per user.", "",
              "## Everyday actions: full contract vs clone", "",
              "| Action | prague v0.3 | prague clone | diff | amsterdam v0.3 | amsterdam clone | diff |",
              "| --- | ---: | ---: | ---: | ---: | ---: | ---: |"]
    tot = [0, 0, 0, 0]
    for k in p["v0.3 life cycle"]:
        row = [p["v0.3 life cycle"][k], p["v0.3.1 life cycle"][k], a["v0.3 life cycle"][k], a["v0.3.1 life cycle"][k]]
        tot = [t + v for t, v in zip(tot, row)]
        lines.append(f"| {k} | {row[0]:,} | {row[1]:,} | {row[1] - row[0]:+,} | {row[2]:,} | {row[3]:,} | {row[3] - row[2]:+,} |")
    lines.append(f"| **all nine** | {tot[0]:,} | {tot[1]:,} | {tot[1] - tot[0]:+,} | {tot[2]:,} | {tot[3]:,} | {tot[3] - tot[2]:+,} |")
    for fork, i in ((p, 0), (a, 2)):
        diffs = [fork["v0.3.1 life cycle"][k] - fork["v0.3 life cycle"][k] for k in fork["v0.3 life cycle"]]
        fork["largest per-call overhead"] = max(diffs)
        fork["calls to use up the saving"] = fork["per-user saving"] // max(diffs)
    lines += ["", "A clone forwards every call with DELEGATECALL, so each call pays to load the shared code "
              f"(at most {p['largest per-call overhead']:,} gas under prague, {a['largest per-call overhead']:,} "
              "under amsterdam). Calls marked nonReentrant pay less, because the clone's reentrancy guard uses "
              "transient storage. Even at the largest overhead, the per-user saving covers about "
              f"{p['calls to use up the saving']:,} calls under prague and {a['calls to use up the saving']:,} "
              "under amsterdam.", ""]
    return "\n".join(lines)


def main() -> None:
    sh("forge", "build", "--skip", "test", "--skip", "script")
    tmp = Path(tempfile.mkdtemp(prefix="clone-bench-"))
    try:
        v02_out, v03_out = build_ref(V02_REF, tmp), build_ref(V03_REF, tmp)
        out = PROJECT / "out"
        code = {"v02_vault": artifact(v02_out, "TimeVault"), "v03_vault": artifact(v03_out, "TimeVault"),
                "clock": artifact(out, "CryptoClock"), "factory": artifact(out, "VaultFactory")}
    finally:
        for ref in (V02_REF, V03_REF):
            subprocess.run(["git", "worktree", "remove", "--force", str(tmp / ref)], cwd=REPO, capture_output=True)
        shutil.rmtree(tmp, ignore_errors=True)
    # Constructor arguments of the Sepolia v0.2 deployment (public addresses, deployments/sepolia.md).
    sepolia_args = ["0x28876c9DD343899c76328C41EE8322F8788FF529", "0x93777Ac4C3B8a4755DceB9041B246e4B91e21CE3",
                    "0xC8907e405E9E6b46142705379157AD45B94434fA", 172800,
                    "0xe4a1550d90cf04584de6899924f6ec08a0cb2dff217e01601b28cc98503d3121"]
    results = [run_fork(f, code, sepolia_args) for f in ("prague", "amsterdam")]
    md = table(results)
    RESULTS.mkdir(parents=True, exist_ok=True)
    (RESULTS / "clone_costs.json").write_text(json.dumps(results, indent=1) + "\n")
    (RESULTS / "clone_costs.md").write_text(md)
    print(md)


if __name__ == "__main__":
    sys.exit(main())
