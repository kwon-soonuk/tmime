// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Script, console2} from "forge-std/Script.sol";
import {TimeVault} from "../src/TimeVault.sol";
import {ChronoScheduler} from "../src/ChronoScheduler.sol";

/// @notice Deploys one TimeVault and one ChronoScheduler.
///
/// Required environment variables:
///   VAULT_OWNER, VAULT_GUARDIAN, VAULT_RECOVERY   three different addresses
/// Optional:
///   VAULT_DELAY        seconds, default 259200 (3 days), allowed 172800 to 2592000
///   VAULT_PANIC_HASH   keccak256 of a 32-byte secret, default 0x0 (secret path disabled)
///   FEE_RECIPIENT      default the zero address
///   FEE_PER_JOB        wei, default 0
contract Deploy is Script {
    function run() external returns (TimeVault vault, ChronoScheduler scheduler) {
        address owner = vm.envAddress("VAULT_OWNER");
        address guardian = vm.envAddress("VAULT_GUARDIAN");
        address recovery = vm.envAddress("VAULT_RECOVERY");
        uint256 delay = vm.envOr("VAULT_DELAY", uint256(3 days));
        bytes32 panicHash = vm.envOr("VAULT_PANIC_HASH", bytes32(0));
        address feeRecipient = vm.envOr("FEE_RECIPIENT", address(0));
        uint256 feePerJob = vm.envOr("FEE_PER_JOB", uint256(0));
        require(delay <= type(uint64).max, "VAULT_DELAY too large");

        vm.startBroadcast();
        // casting to 'uint64' is safe because of the require above
        // forge-lint: disable-next-line(unsafe-typecast)
        vault = new TimeVault(owner, guardian, recovery, uint64(delay), panicHash);
        scheduler = new ChronoScheduler(feeRecipient, feePerJob);
        vm.stopBroadcast();

        console2.log("TimeVault       ", address(vault));
        console2.log("ChronoScheduler ", address(scheduler));
        console2.log("delay (seconds) ", delay);
        console2.log("panic secret on ", panicHash != bytes32(0));
    }
}
