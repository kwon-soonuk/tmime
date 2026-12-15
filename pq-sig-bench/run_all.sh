#!/usr/bin/env bash
# Reproduce every measured number in results/ and evm/results/.
#
# Needs: cc, cmake, ninja, git, python3 (+ pycryptodome), Foundry 1.5.1 (forge, cast, anvil).
# Optional: SOLC=/path/to/solc-0.8.30 to compile offline (otherwise forge downloads it).
# Optional: LIBOQS_DIR / SECP_DIR to reuse existing source checkouts.
# Optional: ANVIL_AMSTERDAM=/path/to/anvil (Foundry >= 1.10) for the Glamsterdam-rule measurements.
# Takes about 10 minutes on 4 cores, most of it building liboqs.
set -euo pipefail
cd "$(dirname "$0")"
USE=(); [ -n "${SOLC:-}" ] && USE=(--use "$SOLC" --offline)

echo "== 1. native tools (liboqs 0.17.0, libsecp256k1 0.7.0)"
bash native/build.sh

echo "== 2. Python FIPS 205 reference vs liboqs (both directions)"
python3 -I slhdsa/check_vs_liboqs.py native/slh_tool

echo "== 3. native benchmark (single core)"
mkdir -p results
CORE=(); command -v taskset >/dev/null && CORE=(taskset -c 1)
"${CORE[@]}" native/bench_sig 500 30 > results/native.jsonl
(grep -m1 "model name" /proc/cpuinfo || true) > results/native_machine.txt

echo "== 4. Solidity verifiers + vectors + forge tests"
cd evm
[ -d lib/forge-std ] || git clone --depth 1 --branch v1.12.0 https://github.com/foundry-rs/forge-std.git lib/forge-std
python3 gen_verifiers.py
python3 -I gen_vectors.py ../native/slh_tool
mkdir -p results
forge test "${USE[@]}" -vv | tee results/forge_test.txt
grep "GAS," results/forge_test.txt | sed 's/^ *GAS,//' | awk 'BEGIN{print "vector,exec_gas,msg_bytes,ctx_bytes"}{print}' > results/gas_exec.csv

echo "== 5. end-to-end tx gas on a local anvil chain (prague rules)"
python3 -I script/e2e_anvil.py "${SOLC:-}" prague

echo "== 5b. same txs under amsterdam (Glamsterdam) rules + one-time state costs (needs anvil >= 1.10)"
if [ -n "${ANVIL_AMSTERDAM:-}" ]; then
  ANVIL="$ANVIL_AMSTERDAM" python3 -I script/e2e_anvil.py "${SOLC:-}" amsterdam
  ANVIL="$ANVIL_AMSTERDAM" python3 -I script/state_costs.py prague amsterdam
else
  echo "   skipped: set ANVIL_AMSTERDAM=/path/to/anvil-1.10.x to run it (results/ keeps the shipped numbers)"
fi
cd ..

echo "== 6. combine measured + cited numbers"
python3 -I analysis/costs.py
