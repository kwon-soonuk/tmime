// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Script, console2} from "forge-std/Script.sol";
import {CryptoClock} from "../src/CryptoClock.sol";
import {TimeVault} from "../src/TimeVault.sol";
import {ChronoScheduler} from "../src/ChronoScheduler.sol";

/// @notice Deploys one CryptoClock (or reuses one), one TimeVault and one ChronoScheduler.
///
/// Refuses to run on any chain that is not a local or public test network: the code is unaudited.
///
/// Required environment variables:
///   VAULT_OWNER, VAULT_GUARDIAN, VAULT_RECOVERY   three different addresses
///   CLOCK_GOVERNOR, CLOCK_COUNCIL                 two different addresses (not needed when
///                                                 CRYPTO_CLOCK is set)
/// Optional:
///   CRYPTO_CLOCK       address of an existing CryptoClock to share, default: deploy a new one
///   CLOCK_TIMELOCK     seconds, default 1209600 (14 days), allowed 14 to 90 days
///   CLOCK_NOTICE       seconds, default 3888000 (45 days); at least CLOCK_TIMELOCK + 7 days,
///                      and at least 33 days so a vault at the longest delay can migrate
///   VAULT_OWNER_SCHEME scheme id of the owner key, default keccak256("ECDSA-secp256k1")
///   VAULT_DELAY        seconds, default 259200 (3 days), allowed 172800 to 2592000
///   VAULT_PANIC_HASH   keccak256 of a 32-byte secret, default 0x0 (secret path disabled)
///   FEE_RECIPIENT      default the zero address
///   FEE_PER_JOB        wei, default 0
///
/// Genesis dates of a new clock follow NIST IR 8547 (final, 2026): ECDSA is deprecated from
/// 2031-01-01 and disallowed from 2036-01-01 (UTC). ML-DSA-44, SLH-DSA-SHA2-128s and
/// Lamport-Keccak256 start with no end date. The council can move any of them earlier at once;
/// moving them later takes the governor's timelock.
contract Deploy is Script {
    uint64 internal constant ECDSA_DEPRECATE = 1_924_992_000; // 2031-01-01 00:00:00 UTC
    uint64 internal constant ECDSA_DISALLOW = 2_082_758_400; // 2036-01-01 00:00:00 UTC

    function run() external returns (CryptoClock clock, TimeVault vault, ChronoScheduler scheduler) {
        require(isTestChain(block.chainid), "testnet only: this prototype is unaudited");

        address existingClock = vm.envOr("CRYPTO_CLOCK", address(0));
        address feeRecipient = vm.envOr("FEE_RECIPIENT", address(0));
        uint256 feePerJob = vm.envOr("FEE_PER_JOB", uint256(0));

        vm.startBroadcast();
        clock = existingClock != address(0) ? CryptoClock(existingClock) : _deployClock();
        vault = _deployVault(clock);
        scheduler = new ChronoScheduler(feeRecipient, feePerJob);
        vm.stopBroadcast();

        console2.log("CryptoClock     ", address(clock));
        console2.log("TimeVault       ", address(vault));
        console2.log("ChronoScheduler ", address(scheduler));
        console2.log("delay (seconds) ", vault.delay());
        console2.log("panic secret on ", vault.panicHash() != bytes32(0));
        console2.log("chain id        ", block.chainid);
    }

    /// @notice Chains this prototype may be deployed to. Every mainnet is refused on purpose.
    function isTestChain(uint256 chainId) public pure returns (bool) {
        return chainId == 31337 // anvil (local)
            || chainId == 11155111 // Ethereum Sepolia
            || chainId == 560048 // Ethereum Hoodi
            || chainId == 84532 // Base Sepolia
            || chainId == 421614 // Arbitrum Sepolia
            || chainId == 11155420; // OP Sepolia
    }

    function _deployVault(CryptoClock clock) internal returns (TimeVault) {
        address owner = vm.envAddress("VAULT_OWNER");
        address guardian = vm.envAddress("VAULT_GUARDIAN");
        address recovery = vm.envAddress("VAULT_RECOVERY");
        uint256 delay = vm.envOr("VAULT_DELAY", uint256(3 days));
        bytes32 panicHash = vm.envOr("VAULT_PANIC_HASH", bytes32(0));
        bytes32 ownerScheme = vm.envOr("VAULT_OWNER_SCHEME", keccak256("ECDSA-secp256k1"));
        require(delay <= type(uint64).max, "VAULT_DELAY too large");
        // casting to 'uint64' is safe because of the require above
        // forge-lint: disable-next-line(unsafe-typecast)
        return new TimeVault(owner, guardian, recovery, uint64(delay), panicHash, clock, ownerScheme);
    }

    function _deployClock() internal returns (CryptoClock) {
        address governor = vm.envAddress("CLOCK_GOVERNOR");
        address council = vm.envAddress("CLOCK_COUNCIL");
        uint256 timelock = vm.envOr("CLOCK_TIMELOCK", uint256(14 days));
        uint256 notice = vm.envOr("CLOCK_NOTICE", uint256(45 days));
        require(timelock <= type(uint64).max && notice <= type(uint64).max, "clock setting too large");

        uint64 never = type(uint64).max;
        CryptoClock.Preset[] memory presets = new CryptoClock.Preset[](4);
        presets[0] = CryptoClock.Preset(keccak256("ECDSA-secp256k1"), ECDSA_DEPRECATE, ECDSA_DISALLOW);
        presets[1] = CryptoClock.Preset(keccak256("ML-DSA-44"), never, never);
        presets[2] = CryptoClock.Preset(keccak256("SLH-DSA-SHA2-128s"), never, never);
        presets[3] = CryptoClock.Preset(keccak256("Lamport-Keccak256"), never, never);
        // casting to 'uint64' is safe because of the require above
        // forge-lint: disable-next-line(unsafe-typecast)
        return new CryptoClock(governor, council, uint64(timelock), uint64(notice), presets);
    }
}
