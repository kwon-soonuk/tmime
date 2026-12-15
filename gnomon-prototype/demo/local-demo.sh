#!/usr/bin/env bash
# Local walkthrough on anvil (Foundry's local test chain). Nothing here touches a real network.
#
#   Terminal 1:  anvil
#   Terminal 2:  bash demo/local-demo.sh
#
# The script uses anvil's pre-funded, unlocked dev accounts, so it needs no private keys.
set -euo pipefail

RPC=${RPC_URL:-http://127.0.0.1:8545}
ETH=0x0000000000000000000000000000000000000000

read -r -a ACC <<<"$(cast rpc eth_accounts --rpc-url "$RPC" | tr -d '[]"' | tr ',' ' ')"
OWNER=${ACC[0]} GUARDIAN=${ACC[1]} RECOVERY=${ACC[2]} FRIEND=${ACC[3]} KEEPER=${ACC[4]} PAYEE=${ACC[5]} RELAYER=${ACC[6]}
PQOWNER=${ACC[7]} GOVERNOR=${ACC[8]} COUNCIL=${ACC[9]}
ECDSA=$(cast keccak "ECDSA-secp256k1") MLDSA=$(cast keccak "ML-DSA-44")

send()    { cast send --rpc-url "$RPC" --unlocked "$@" >/dev/null; }
call()    { cast call --rpc-url "$RPC" "$@" | awk '{print $1}'; }
balance() { cast balance --rpc-url "$RPC" --ether "$1"; }
now()     { cast block latest --rpc-url "$RPC" --field timestamp; }
forward() { cast rpc --rpc-url "$RPC" evm_increaseTime "$1" >/dev/null; cast rpc --rpc-url "$RPC" evm_mine >/dev/null; }
blocked() {
  if cast send --rpc-url "$RPC" --unlocked "$@" >/dev/null 2>&1; then
    echo "   !! unexpectedly succeeded"; exit 1
  fi
  echo "   blocked, as designed"
}

echo "== 1. Deploy (crypto clock, vault delay 3 days, panic secret enabled) =="
SECRET=$(cast keccak "demo secret, never reuse")
OUT=$(CLOCK_GOVERNOR=$GOVERNOR CLOCK_COUNCIL=$COUNCIL \
  VAULT_OWNER=$OWNER VAULT_GUARDIAN=$GUARDIAN VAULT_RECOVERY=$RECOVERY VAULT_DELAY=259200 \
  VAULT_PANIC_HASH=$(cast keccak "$SECRET") FEE_RECIPIENT=$GUARDIAN FEE_PER_JOB=1000000000000000 \
  forge script script/Deploy.s.sol:Deploy --rpc-url "$RPC" --broadcast --unlocked --sender "$OWNER" 2>&1)
# Read the named return values of Deploy.run(). Foundry's own deployment summary would name the
# shared vault code "TimeVault", which is not a vault (v0.3.1 clones, ADR-22).
CLOCK=$(echo "$OUT" | awk '$1=="clock:" {print $4; exit}')
FACTORY=$(echo "$OUT" | awk '$1=="factory:" {print $4; exit}')
VAULT=$(echo "$OUT" | awk '$1=="vault:" {print $4; exit}')
SCHED=$(echo "$OUT" | awk '$1=="scheduler:" {print $4; exit}')
if [[ -z "$CLOCK" || -z "$FACTORY" || -z "$VAULT" || -z "$SCHED" ]]; then echo "$OUT"; echo "deployment failed"; exit 1; fi
echo "   CryptoClock      $CLOCK"
echo "   VaultFactory     $FACTORY (holds the vault code once)"
echo "   TimeVault        $VAULT ($(cast codesize --rpc-url "$RPC" "$VAULT") bytes: a clone of the shared code)"
echo "   ChronoScheduler  $SCHED"
send --from "$OWNER" --value 10ether "$VAULT"
echo "   vault funded with $(balance "$VAULT") ETH"

echo "== 2. TimeVault: a withdrawal has to wait for the delay =="
FRIEND_BEFORE=$(balance "$FRIEND")
send --from "$OWNER" "$VAULT" "queueWithdrawal(address,address,uint256)" $ETH "$FRIEND" 1ether
echo "   owner queued 1 ETH to a friend (operation 0), then tries to execute at once:"
blocked --from "$OWNER" "$VAULT" "execute(uint256)" 0
forward 259200
echo "   ...three days later:"
send --from "$OWNER" "$VAULT" "execute(uint256)" 0
echo "   friend balance: $FRIEND_BEFORE -> $(balance "$FRIEND") ETH"

echo "== 3. ChronoScheduler: a payment that runs in a future window =="
START=$(( $(now) + 3600 ))
VALUE=$(call "$SCHED" "requiredValue(address,uint256,uint256,uint256)(uint256)" $ETH 0.5ether 0.01ether 1)
PAYEE_BEFORE=$(balance "$PAYEE")
send --from "$OWNER" --value "$VALUE" "$SCHED" \
  "schedule(address,address,uint256,uint64,uint64,uint256)" $ETH "$PAYEE" 0.5ether "$START" 3600 0.01ether
echo "   scheduled 0.5 ETH to the payee, one hour from now, tip 0.01 ETH (job 0). A keeper tries early:"
blocked --from "$KEEPER" "$SCHED" "execute(uint256)" 0
forward 3600
send --from "$KEEPER" "$SCHED" "execute(uint256)" 0
echo "   ...one hour later the keeper executes it."
echo "   payee balance: $PAYEE_BEFORE -> $(balance "$PAYEE") ETH"
echo "   protocol fee accrued: $(call "$SCHED" "accruedFees()(uint256)") wei"

echo "== 4. CryptoClock: news says ECDSA is weaker, so the council moves its dates earlier =="
STATUS=(Active Deprecated Disallowed)
echo "   owner scheme ECDSA status: ${STATUS[$(call "$VAULT" "ownerSchemeStatus()(uint8)")]}"
T=$(now)
send --from "$COUNCIL" "$CLOCK" "tighten(bytes32,uint64,uint64)" "$ECDSA" "$T" $(( T + 45 * 86400 + 600 ))
echo "   council: deprecate ECDSA now, disallow in 45 days (one transaction, no code change)"
echo "   owner scheme ECDSA status: ${STATUS[$(call "$VAULT" "ownerSchemeStatus()(uint8)")]}"
echo "   the council tries to push the disallow date later again:"
blocked --from "$COUNCIL" "$CLOCK" "tighten(bytes32,uint64,uint64)" "$ECDSA" "$T" $(( T + 400 * 86400 ))
send --from "$OWNER" "$VAULT" "queueSetOwner(address,bytes32)" "$PQOWNER" "$MLDSA"
echo "   owner queued a move to a new key on ML-DSA-44 (operation 1); it waits the vault delay:"
blocked --from "$OWNER" "$VAULT" "execute(uint256)" 1
forward 259200
send --from "$OWNER" "$VAULT" "execute(uint256)" 1
OWNER=$PQOWNER
echo "   ...three days later the vault belongs to $(call "$VAULT" "owner()(address)")"
echo "   owner scheme ML-DSA-44 status: ${STATUS[$(call "$VAULT" "ownerSchemeStatus()(uint8)")]}"

echo "== 5. Attack drill: the (new) owner key is stolen =="
send --from "$OWNER" "$VAULT" "queueWithdrawal(address,address,uint256)" $ETH "$KEEPER" 9ether
echo "   thief (holding the owner key) queued a 9 ETH drain (operation 2) and tries to run it:"
blocked --from "$OWNER" "$VAULT" "execute(uint256)" 2
echo "   the real user reveals the panic secret through an unrelated relayer account:"
send --from "$RELAYER" "$VAULT" "panicWithSecret(bytes32)" "$SECRET"
RECOVERY_BEFORE=$(balance "$RECOVERY")
send --from "$RELAYER" "$VAULT" "sweep(address[])" "[$ETH]"
forward 259200
echo "   after the delay the thief tries again:"
blocked --from "$OWNER" "$VAULT" "execute(uint256)" 2
echo "   vault balance:    $(balance "$VAULT") ETH"
echo "   recovery balance: $RECOVERY_BEFORE -> $(balance "$RECOVERY") ETH"
echo "== done =="
