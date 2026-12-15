// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Script, console2} from "forge-std/Script.sol";
import {TimeVault} from "../src/TimeVault.sol";
import {ChronoScheduler} from "../src/ChronoScheduler.sol";

/// @notice The local demo (demo/local-demo.sh), replayed on a public testnet in real time.
///         Every step is a Foundry script function, so the same command works in PowerShell,
///         Command Prompt and bash.
///
///   day0()   fund the vault, queue a withdrawal, schedule a payment. Shows that the
///            withdrawal cannot run yet.
///   day2()   at least 48 hours later: run the queued withdrawal and the scheduled payment,
///            then pay out the protocol fee.
///   drill()  stolen-key drill: the "thief" queues a drain with the owner key, the panic
///            secret retires the vault, and everything goes to the recovery address.
///            This retires the vault for good, so run it last.
///
/// Contract addresses are read from the latest Deploy broadcast for the current chain
/// (broadcast/Deploy.s.sol/<chain id>/run-latest.json), or from GNOMON_VAULT and
/// GNOMON_SCHEDULER if set. Optional amounts: DEMO_FUND, DEMO_WITHDRAW, DEMO_PAY, DEMO_TIP (wei).
/// Works against the first Sepolia deployment (v0.2) as well as v0.3.1 clones.
///
/// Lines marked [simulated] are checked locally before broadcasting and never sent: a reverting
/// transaction would only waste test ether.
///
/// @dev Prototype for learning and research. Not audited. Do not use with real funds.
contract OnchainDemo is Script {
    address internal constant ETH = address(0);
    /// @dev Stand-in for the thief's own wallet in the drill.
    address internal constant THIEF = 0x000000000000000000000000000000000000dEaD;

    TimeVault internal vault;
    ChronoScheduler internal scheduler;

    function day0() external {
        _load();
        address owner = vault.owner();
        address friend = vault.guardian();
        uint256 fund = vm.envOr("DEMO_FUND", uint256(0.01 ether));
        uint256 withdrawAmount = vm.envOr("DEMO_WITHDRAW", uint256(0.002 ether));
        uint256 pay = vm.envOr("DEMO_PAY", uint256(0.001 ether));
        uint256 tip = vm.envOr("DEMO_TIP", uint256(0.0001 ether));
        uint64 notBefore = uint64(block.timestamp + 10 minutes);
        uint64 window = 7 days;
        uint256 value = scheduler.requiredValue(ETH, pay, tip, 1);

        console2.log("== day 0 ==");
        vm.startBroadcast(owner);
        (bool ok,) = address(vault).call{value: fund}("");
        require(ok, "funding failed");
        uint256 opId = vault.queueWithdrawal(ETH, friend, withdrawAmount);
        uint256 jobId = scheduler.schedule{value: value}(ETH, friend, pay, notBefore, window, tip);
        vm.stopBroadcast();

        (, uint64 readyAt) = _opStatusAndReadyAt(opId);
        console2.log("vault funded (wei)        ", fund);
        console2.log("queued withdrawal, op id  ", opId);
        console2.log("  amount (wei)            ", withdrawAmount);
        console2.log("  runnable from (unix)    ", uint256(readyAt));
        console2.log("scheduled payment, job id ", jobId);
        console2.log("  runnable from (unix)    ", uint256(notBefore));
        console2.log("  escrow sent (wei)       ", value);

        vm.prank(owner);
        try vault.execute(opId) {
            revert("withdrawal ran before its delay");
        } catch {
            console2.log("[simulated] owner tries to run the withdrawal now: blocked, as designed");
        }
        try scheduler.execute(jobId) {
            revert("payment ran before its window");
        } catch {
            console2.log("[simulated] a keeper tries to run the payment now: blocked, as designed");
        }
    }

    function day2() external {
        _load();
        address owner = vault.owner();
        address friend = vault.guardian();
        uint256 opId = vm.envOr("DEMO_OP_ID", uint256(0));
        uint256 jobId = vm.envOr("DEMO_JOB_ID", uint256(0));
        (TimeVault.OpStatus status, uint64 readyAt) = _opStatusAndReadyAt(opId);
        require(!vault.panicked(), "vault was retired by the drill");
        require(status == TimeVault.OpStatus.Pending, "withdrawal already ran or was cancelled");
        if (!vault.isExecutable(opId)) {
            console2.log("withdrawal is not runnable yet. Runnable from (unix):", uint256(readyAt));
            console2.log("current block time (unix):                       ", block.timestamp);
            revert("wait until the delay has passed");
        }
        uint256 friendBefore = friend.balance;

        console2.log("== day 2 ==");
        vm.startBroadcast(owner);
        vault.execute(opId);
        if (scheduler.isExecutable(jobId)) {
            scheduler.execute(jobId);
        }
        if (scheduler.accruedFees() != 0) {
            scheduler.withdrawFees();
        }
        vm.stopBroadcast();

        console2.log("withdrawal executed, op id", opId);
        console2.log("payment executed, job id  ", jobId);
        console2.log("friend balance before     ", friendBefore);
        console2.log("friend balance after      ", friend.balance);
        console2.log("vault balance now         ", address(vault).balance);
    }

    function drill() external {
        _load();
        address owner = vault.owner();
        address recovery = vault.recoveryAddress();
        bytes32 secret = vm.envBytes32("DEMO_PANIC_SECRET");
        require(keccak256(abi.encodePacked(secret)) == vault.panicHash(), "DEMO_PANIC_SECRET does not match");
        uint256 drain = address(vault).balance;
        require(drain != 0, "vault is empty: fund it first");
        uint256 recoveryBefore = recovery.balance;
        address[] memory tokens = new address[](1);
        tokens[0] = ETH;

        console2.log("== drill: the owner key is stolen ==");
        vm.startBroadcast(owner);
        uint256 drainOp = vault.queueWithdrawal(ETH, THIEF, drain);
        vm.stopBroadcast();
        console2.log("thief queued a drain of the whole vault, op id", drainOp);

        // A view, not a pranked execute: a pranked call here would use up one of the owner's nonces
        // in the simulation, so the two transactions below would be sent with a nonce gap and never
        // be mined.
        require(!vault.isExecutable(drainOp), "drain is runnable before its delay");
        console2.log("[simulated] can the thief run it now? No: blocked by the delay");

        // In real life the secret would be relayed from any unrelated account. Here the same test
        // wallet relays it: the contract does not care who sends the secret.
        vm.startBroadcast(owner);
        vault.panicWithSecret(secret);
        vault.sweep(tokens);
        vm.stopBroadcast();
        console2.log("panic secret revealed, vault retired, balance swept to recovery");

        vm.warp(block.timestamp + vault.delay());
        vm.prank(owner);
        try vault.execute(drainOp) {
            revert("drain ran after panic");
        } catch {
            console2.log("[simulated] thief tries again after the delay: blocked, vault is retired");
        }
        console2.log("vault balance now         ", address(vault).balance);
        console2.log("recovery balance before   ", recoveryBefore);
        console2.log("recovery balance after    ", recovery.balance);
    }

    /// @dev The first Sepolia vault (v0.2) returns a six-field Operation; v0.3 added `scheme` as a
    ///      seventh. Decoding into today's struct reverts on the old vault, so read only the leading
    ///      fields that every version shares, in the same order.
    function _opStatusAndReadyAt(uint256 opId)
        internal
        view
        returns (TimeVault.OpStatus status, uint64 readyAt)
    {
        (bool ok, bytes memory ret) =
            address(vault).staticcall(abi.encodeCall(TimeVault.getOperation, (opId)));
        require(ok && ret.length >= 6 * 32, "getOperation failed");
        uint8 rawStatus;
        (, rawStatus, readyAt) = abi.decode(ret, (uint8, uint8, uint64));
        status = TimeVault.OpStatus(rawStatus);
    }

    function _load() internal {
        address v = vm.envOr("GNOMON_VAULT", address(0));
        address s = vm.envOr("GNOMON_SCHEDULER", address(0));
        if (v == address(0) || s == address(0)) {
            string memory path = string.concat(
                vm.projectRoot(), "/broadcast/Deploy.s.sol/", vm.toString(block.chainid), "/run-latest.json"
            );
            // Read-only, and foundry.toml limits file access to ./broadcast.
            // forge-lint: disable-next-line(unsafe-cheatcode)
            string memory json = vm.readFile(path);
            // Named return values of Deploy.run(), so the order of deployments does not matter.
            if (v == address(0)) v = vm.parseJsonAddress(json, ".returns.vault.value");
            if (s == address(0)) s = vm.parseJsonAddress(json, ".returns.scheduler.value");
        }
        vault = TimeVault(payable(v));
        scheduler = ChronoScheduler(s);
        require(address(vault).code.length != 0 && address(scheduler).code.length != 0, "contracts not found");
        console2.log("TimeVault       ", address(vault));
        console2.log("ChronoScheduler ", address(scheduler));
    }
}
