// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {GuardedBridge} from "../../src/GuardedBridge.sol";
import {LamportSigner} from "./LamportSigner.sol";

/// @dev Deploys a GuardedBridge with nine council members and keeps track of every member's
///      Lamport key, so tests can produce valid council approvals.
abstract contract BridgeFixture is Test {
    uint256 internal constant N = 9;
    uint256 internal constant CAP_BPS = 1500; // 15% of the deposit ceiling per 24 hours
    uint256 internal constant CEILING = 100 ether;
    uint64 internal constant TIMELOCK = 14 days;

    GuardedBridge internal bridge;
    address internal governor;
    address internal verifierAddr;
    address[N] internal memberAddr;
    bytes32[N] internal memberSecret;
    uint256[N] internal keyIndex;

    function _budget() internal pure returns (GuardedBridge.ClockBudget memory) {
        return GuardedBridge.ClockBudget({
            detection: 48 hours, maxVaultDelay: 72 hours, forcedInclusion: 12 hours, proofPeriod: 2 hours
        });
    }

    function _deployBridge() internal {
        governor = makeAddr("governor");
        verifierAddr = makeAddr("verifier");
        address[N] memory members_;
        bytes32[N] memory pks;
        for (uint256 i = 0; i < N; ++i) {
            memberAddr[i] = makeAddr(string.concat("member", vm.toString(i)));
            memberSecret[i] = keccak256(abi.encode("member secret", i));
            members_[i] = memberAddr[i];
            pks[i] = LamportSigner.pkHash(LamportSigner.keySeed(memberSecret[i], 0));
        }
        bridge =
            new GuardedBridge(governor, verifierAddr, members_, pks, CAP_BPS, CEILING, TIMELOCK, _budget());
    }

    function _currentSeed(uint256 m) internal view returns (bytes32) {
        return LamportSigner.keySeed(memberSecret[m], keyIndex[m]);
    }

    function _nextPkHash(uint256 m) internal view returns (bytes32) {
        return LamportSigner.pkHash(LamportSigner.keySeed(memberSecret[m], keyIndex[m] + 1));
    }

    /// @dev Builds the calldata pieces a member would send for `action`.
    function _signApproval(uint256 m, GuardedBridge.CouncilAction action, address target)
        internal
        view
        returns (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others)
    {
        next = _nextPkHash(m);
        bytes32 digest = bridge.approvalDigest(memberAddr[m], bridge.actionIdOf(action, target), next);
        (sig, others) = LamportSigner.sign(_currentSeed(m), digest);
    }

    /// @dev One member approves with a valid hybrid signature. Returns whether the action ran.
    function _approve(uint256 m, GuardedBridge.CouncilAction action, address target) internal returns (bool) {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) = _signApproval(m, action, target);
        vm.prank(memberAddr[m]);
        bool executed = bridge.approve(action, target, next, sig, others);
        ++keyIndex[m];
        return executed;
    }

    /// @dev Members first..first+count-1 approve in turn. Returns whether the action ran.
    function _council(GuardedBridge.CouncilAction action, address target, uint256 first, uint256 count)
        internal
        returns (bool executed)
    {
        for (uint256 k = 0; k < count; ++k) {
            executed = _approve((first + k) % N, action, target);
        }
    }

    function _pause() internal returns (bool) {
        return _council(GuardedBridge.CouncilAction.Pause, address(0), 0, 3);
    }

    function _resume() internal returns (bool) {
        return _council(GuardedBridge.CouncilAction.Resume, address(0), 0, 7);
    }

    function _rollback() internal returns (bool) {
        return _council(GuardedBridge.CouncilAction.Rollback, address(0), 0, 7);
    }

    /// @dev Queue and execute a governance op, warping the active clock past the timelock.
    function _govern(GuardedBridge.OpKind kind, address target, uint8 index, bytes32 pk) internal {
        vm.prank(governor);
        uint256 id = bridge.queue(kind, target, index, pk);
        vm.warp(block.timestamp + TIMELOCK);
        vm.prank(governor);
        bridge.execute(id);
    }

    function _deposit(address who, uint256 amount) internal {
        vm.deal(who, who.balance + amount);
        vm.prank(who);
        bridge.deposit{value: amount}();
    }
}
