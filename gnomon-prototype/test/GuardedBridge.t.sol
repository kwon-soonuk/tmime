// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {GuardedBridge} from "../src/GuardedBridge.sol";
import {Lamport} from "../src/Lamport.sol";
import {BridgeFixture} from "./utils/BridgeFixture.sol";
import {LamportSigner} from "./utils/LamportSigner.sol";
import {RejectEther, ReentrantCaller} from "./mocks/Receivers.sol";

/// @dev Exposes the internal library so the signature scheme can be tested on its own.
contract LamportHarness {
    function verify(bytes32 digest, bytes32[256] calldata sig, bytes32[256] calldata others, bytes32 pkHash)
        external
        pure
        returns (bool)
    {
        return Lamport.verify(digest, sig, others, pkHash);
    }
}

contract GuardedBridgeTest is BridgeFixture {
    using LamportSigner for bytes32;

    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal attacker = makeAddr("attacker");

    GuardedBridge.CouncilAction internal constant PAUSE = GuardedBridge.CouncilAction.Pause;
    GuardedBridge.CouncilAction internal constant RESUME = GuardedBridge.CouncilAction.Resume;
    GuardedBridge.CouncilAction internal constant SWITCH = GuardedBridge.CouncilAction.Switch;
    GuardedBridge.CouncilAction internal constant ROLLBACK = GuardedBridge.CouncilAction.Rollback;

    function setUp() public {
        vm.warp(1_700_000_000);
        _deployBridge();
    }

    function _burst(uint256 liabilities) internal pure returns (uint256) {
        return liabilities * CAP_BPS * 1 hours / (10_000 * 1 days);
    }

    // ------------------------------------------------------------------
    // Construction and the clock budget (I10)
    // ------------------------------------------------------------------

    function test_Constructor_SetsState() public view {
        assertEq(bridge.governor(), governor);
        assertEq(bridge.verifier(), verifierAddr);
        assertTrue(bridge.isRegisteredVerifier(verifierAddr));
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Normal));
        assertEq(bridge.pauseCredit(), 72 hours);
        assertEq(bridge.activeClock(), 0);
        // 48 + 72 + 12 + 2 + 24 (maturation) + 160 (drain at 15%/day) = 318 hours.
        assertEq(bridge.requiredTimelock(CAP_BPS, _budget()), 318 hours);
        assertEq(bridge.clockBudgetSlack(), 18 hours);
        for (uint256 i = 0; i < N; ++i) {
            assertEq(bridge.members()[i], memberAddr[i]);
        }
    }

    function test_Constructor_RejectsTimelockBelowClockBudget() public {
        (address[N] memory m, bytes32[N] memory pks) = _freshCouncil(100);
        vm.expectRevert(
            abi.encodeWithSelector(GuardedBridge.ClockBudgetViolated.selector, 318 hours, 13 days)
        );
        new GuardedBridge(governor, verifierAddr, m, pks, CAP_BPS, CEILING, 13 days, _budget());
    }

    /// The clock budget puts a floor under the cap: a cap that is too tight takes longer to let
    /// everyone out than the timelock allows. I8 pushes the cap down, I10 pushes it up.
    function test_ClockBudget_PutsAFloorUnderTheCap() public {
        (address[N] memory m, bytes32[N] memory pks) = _freshCouncil(200);
        new GuardedBridge(governor, verifierAddr, m, pks, 1400, CEILING, TIMELOCK, _budget()); // 329.4 h fits
        (m, pks) = _freshCouncil(300);
        vm.expectRevert(); // 13%: drain 184.6 h, total 342.6 h > 336 h
        new GuardedBridge(governor, verifierAddr, m, pks, 1300, CEILING, TIMELOCK, _budget());
    }

    function test_Constructor_RejectsBadInputs() public {
        (address[N] memory m, bytes32[N] memory pks) = _freshCouncil(400);
        GuardedBridge.ClockBudget memory b = _budget();

        vm.expectRevert(GuardedBridge.ZeroAddress.selector);
        new GuardedBridge(address(0), verifierAddr, m, pks, CAP_BPS, CEILING, TIMELOCK, b);
        vm.expectRevert(GuardedBridge.ZeroAddress.selector);
        new GuardedBridge(governor, address(0), m, pks, CAP_BPS, CEILING, TIMELOCK, b);
        vm.expectRevert(GuardedBridge.InvalidCap.selector);
        new GuardedBridge(governor, verifierAddr, m, pks, 0, CEILING, TIMELOCK, b);
        vm.expectRevert(GuardedBridge.InvalidCap.selector);
        new GuardedBridge(governor, verifierAddr, m, pks, 10_001, CEILING, TIMELOCK, b);
        vm.expectRevert(GuardedBridge.InvalidCap.selector);
        new GuardedBridge(governor, verifierAddr, m, pks, CAP_BPS, 0, TIMELOCK, b);
        vm.expectRevert(GuardedBridge.InvalidTimelock.selector);
        new GuardedBridge(governor, verifierAddr, m, pks, CAP_BPS, CEILING, 91 days, b);

        // Memory arrays are references, so every variant starts from a fresh copy.
        (address[N] memory dup,) = _freshCouncil(400);
        dup[8] = dup[0];
        vm.expectRevert(GuardedBridge.DuplicateMember.selector);
        new GuardedBridge(governor, verifierAddr, dup, pks, CAP_BPS, CEILING, TIMELOCK, b);
        (address[N] memory zero,) = _freshCouncil(400);
        zero[3] = address(0);
        vm.expectRevert(GuardedBridge.ZeroAddress.selector);
        new GuardedBridge(governor, verifierAddr, zero, pks, CAP_BPS, CEILING, TIMELOCK, b);

        (, bytes32[N] memory dupPk) = _freshCouncil(400);
        dupPk[5] = dupPk[1];
        vm.expectRevert(GuardedBridge.InvalidKey.selector);
        new GuardedBridge(governor, verifierAddr, m, dupPk, CAP_BPS, CEILING, TIMELOCK, b);
        (, bytes32[N] memory zeroPk) = _freshCouncil(400);
        zeroPk[2] = bytes32(0);
        vm.expectRevert(GuardedBridge.InvalidKey.selector);
        new GuardedBridge(governor, verifierAddr, m, zeroPk, CAP_BPS, CEILING, TIMELOCK, b);
    }

    function _freshCouncil(uint256 salt) internal pure returns (address[N] memory m, bytes32[N] memory pks) {
        for (uint256 i = 0; i < N; ++i) {
            m[i] = address(uint160(0x1000 + salt + i));
            pks[i] = keccak256(abi.encode(salt, i));
        }
    }

    // ------------------------------------------------------------------
    // Deposits, withdrawals and the outflow cap (I8)
    // ------------------------------------------------------------------

    function test_Deposit_CreditsBalance() public {
        _deposit(alice, 3 ether);
        assertEq(bridge.balanceOf(alice), 3 ether);
        assertEq(bridge.totalLiabilities(), 3 ether);
        assertEq(address(bridge).balance, 3 ether);

        vm.prank(alice);
        vm.expectRevert(GuardedBridge.ZeroAmount.selector);
        bridge.deposit{value: 0}();
    }

    function test_PlainEtherTransferIsRejected() public {
        vm.deal(alice, 1 ether);
        vm.prank(alice);
        (bool ok,) = address(bridge).call{value: 1 ether}("");
        assertFalse(ok, "only deposit() books ether");
    }

    function test_Outflow_StartsEmptyAndRefillsUpToOneHourOfCap() public {
        _deposit(alice, 100 ether);
        assertEq(bridge.availableOutflow(), 0, "bucket starts empty");
        vm.warp(block.timestamp + 30 minutes);
        assertEq(bridge.availableOutflow(), _burst(100 ether) / 2);
        vm.warp(block.timestamp + 5 hours);
        assertEq(bridge.availableOutflow(), _burst(100 ether), "capped at one hour of the daily cap");
        assertEq(_burst(100 ether), 0.625 ether);
    }

    function test_Withdraw_WithinCapPays() public {
        _deposit(alice, 100 ether);
        vm.warp(block.timestamp + 1 hours);
        vm.prank(alice);
        assertTrue(bridge.withdraw(0.5 ether));
        assertEq(alice.balance, 0.5 ether);
        assertEq(bridge.balanceOf(alice), 99.5 ether);
        assertEq(bridge.totalLiabilities(), 99.5 ether);
        assertEq(bridge.totalOutflow(), 0.5 ether);
        assertEq(bridge.availableOutflow(), 0.125 ether);
    }

    function test_Withdraw_AboveCapInNormalTripsTheBreaker() public {
        _deposit(alice, 100 ether);
        vm.warp(block.timestamp + 1 hours);
        vm.expectEmit(address(bridge));
        emit GuardedBridge.BreakerTripped(alice, 1 ether, 0.625 ether);
        vm.prank(alice);
        assertFalse(bridge.withdraw(1 ether));

        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Paused));
        assertEq(bridge.balanceOf(alice), 100 ether, "nothing paid");
        assertEq(alice.balance, 0);
        assertEq(bridge.pauseEndsAt(), block.timestamp + 72 hours);
    }

    function test_Withdraw_DuringPauseReverts() public {
        _deposit(alice, 10 ether);
        vm.warp(block.timestamp + 1 hours);
        _pause();
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.WrongMode.selector, GuardedBridge.Mode.Paused));
        bridge.withdraw(0.01 ether);
    }

    function test_Withdraw_AboveCapInWithdrawOnlyReverts() public {
        _deposit(alice, 100 ether);
        _pause();
        vm.warp(block.timestamp + 72 hours);
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.WithdrawOnly));
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.RateLimited.selector, 1 ether, 0.625 ether));
        bridge.withdraw(1 ether);
        vm.prank(alice);
        assertTrue(bridge.withdraw(0.625 ether), "exits within the cap keep working");
    }

    function test_Withdraw_RejectsZeroAndOverdraft() public {
        _deposit(alice, 1 ether);
        vm.startPrank(alice);
        vm.expectRevert(GuardedBridge.ZeroAmount.selector);
        bridge.withdraw(0);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.InsufficientBalance.selector, 2 ether, 1 ether));
        bridge.withdraw(2 ether);
        vm.stopPrank();
    }

    function test_Withdraw_FailedEtherTransferReverts() public {
        address rejecter = address(new RejectEther());
        _deposit(rejecter, 1 ether);
        vm.warp(block.timestamp + 1 days);
        vm.prank(rejecter);
        vm.expectRevert(GuardedBridge.EthTransferFailed.selector);
        bridge.withdraw(0.001 ether);
        assertEq(bridge.balanceOf(rejecter), 1 ether, "the failed withdrawal left no trace");
    }

    function test_Withdraw_ReentryIsBlocked() public {
        ReentrantCaller caller = new ReentrantCaller();
        _deposit(address(caller), 10 ether);
        vm.warp(block.timestamp + 1 days);
        caller.arm(address(bridge), abi.encodeCall(GuardedBridge.withdraw, (0.01 ether)));
        (bool ok,) = caller.call(address(bridge), abi.encodeCall(GuardedBridge.withdraw, (0.01 ether)));
        assertFalse(ok, "the nested withdraw fails, so the outer one fails too");
        assertEq(bridge.balanceOf(address(caller)), 10 ether);
        assertEq(address(bridge).balance, 10 ether);
    }

    /// I8 as a fuzz property: whatever the timing, total outflow over an interval never beats
    /// one burst plus the daily rate times the interval.
    function testFuzz_Outflow_NeverBeatsBurstPlusRate(uint256[8] memory waits) public {
        _deposit(alice, CEILING);
        uint256 start = block.timestamp;
        uint256 paid;
        for (uint256 i = 0; i < waits.length; ++i) {
            vm.warp(block.timestamp + bound(waits[i], 0, 6 hours));
            uint256 available = bridge.availableOutflow();
            if (available == 0) continue;
            vm.prank(alice);
            bridge.withdraw(available);
            paid += available;
        }
        uint256 elapsed = block.timestamp - start;
        uint256 bound_ = _burst(CEILING) + CEILING * CAP_BPS * elapsed / (10_000 * 1 days);
        assertLe(paid, bound_);
    }

    function test_Deposit_StopsAtTheCeiling() public {
        _deposit(alice, 60 ether);
        vm.deal(bob, 41 ether);
        vm.prank(bob);
        vm.expectRevert(
            abi.encodeWithSelector(GuardedBridge.DepositCeilingReached.selector, 101 ether, CEILING)
        );
        bridge.deposit{value: 41 ether}();
        _deposit(bob, 40 ether);
        assertEq(bridge.totalLiabilities(), CEILING, "exactly at the ceiling is allowed");
    }

    /// The cap is a fixed rate. If it were a share of liabilities, an attacker could buy a faster
    /// drain by depositing capital first ("capital for speed").
    function test_Outflow_DepositsDoNotRaiseTheCap() public {
        _deposit(alice, 10 ether);
        vm.warp(block.timestamp + 1 hours);
        uint256 before = bridge.availableOutflow();
        _deposit(attacker, 90 ether);
        assertEq(bridge.availableOutflow(), before);
        assertEq(before, _burst(CEILING));
    }

    /// I10's drain term holds: with the escrow full and every depositor rushing out, the cap
    /// pays out everything within CAP_PERIOD x BPS / capBps (160 hours at 15%). A cap that was a
    /// share of current liabilities would have paid out only 1 - e^-1, about 63%, by then.
    function test_BankRun_EveryoneIsOutWithinTheDrainTime() public {
        address[4] memory users = [alice, bob, makeAddr("carol"), makeAddr("dave")];
        for (uint256 i = 0; i < 4; ++i) {
            _deposit(users[i], 25 ether);
        }
        uint256 start = block.timestamp;
        uint256 drain = 1 days * 10_000 / CAP_BPS;
        uint256 turn;
        while (bridge.totalLiabilities() > 0) {
            vm.warp(block.timestamp + 1 hours);
            assertLe(block.timestamp - start, drain, "the run outlasted the drain time");
            uint256 available = bridge.availableOutflow();
            // Whoever is first in line takes what the bucket holds, round robin.
            for (uint256 k = 0; k < 4 && available > 0; ++k) {
                address user = users[(turn + k) % 4];
                uint256 balance = bridge.balanceOf(user);
                uint256 amount = balance < available ? balance : available;
                if (amount == 0) continue;
                vm.prank(user);
                assertTrue(bridge.withdraw(amount));
                available -= amount;
            }
            ++turn;
        }
        assertEq(block.timestamp - start, 160 hours);
        assertEq(address(bridge).balance, 0);
    }

    // ------------------------------------------------------------------
    // Council thresholds, pause budget and fail-safe expiry (I9)
    // ------------------------------------------------------------------

    function test_Pause_NeedsThreeApprovals() public {
        assertFalse(_council(PAUSE, address(0), 0, 2));
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Normal));
        assertTrue(_approve(2, PAUSE, address(0)));
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Paused));
        assertEq(bridge.pauseEndsAt(), block.timestamp + 72 hours);
    }

    function test_Resume_NeedsSevenApprovals() public {
        _pause();
        assertFalse(_council(RESUME, address(0), 2, 6));
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Paused));
        assertTrue(_approve(8, RESUME, address(0)));
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Normal));
    }

    function test_PauseExpiry_FallsToWithdrawOnlyNotNormal() public {
        _deposit(alice, 10 ether);
        _pause();
        vm.warp(block.timestamp + 72 hours - 1);
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Paused));
        vm.warp(block.timestamp + 1);
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.WithdrawOnly));

        vm.deal(bob, 1 ether);
        vm.prank(bob);
        vm.expectRevert(
            abi.encodeWithSelector(GuardedBridge.WrongMode.selector, GuardedBridge.Mode.WithdrawOnly)
        );
        bridge.deposit{value: 1 ether}();
        vm.prank(verifierAddr);
        vm.expectRevert(
            abi.encodeWithSelector(GuardedBridge.WrongMode.selector, GuardedBridge.Mode.WithdrawOnly)
        );
        bridge.settle(alice, bob, 1 ether);
    }

    function test_Pause_CannotBeExtendedOrChained() public {
        _pause();
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(5, PAUSE, address(0));
        vm.prank(memberAddr[5]);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.ActionNotAllowed.selector, PAUSE));
        bridge.approve(PAUSE, address(0), next, sig, others);

        vm.warp(block.timestamp + 72 hours); // now WithdrawOnly
        (next, sig, others) = _signApproval(5, PAUSE, address(0));
        vm.prank(memberAddr[5]);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.ActionNotAllowed.selector, PAUSE));
        bridge.approve(PAUSE, address(0), next, sig, others);
    }

    function test_PauseCredit_IsSpentAndRefillsSlowly() public {
        _pause();
        vm.warp(block.timestamp + 72 hours);
        assertEq(bridge.pauseCredit(), 0, "a full pause spends the whole credit");
        vm.warp(block.timestamp + 10 hours); // earns 10 h * 72 h / 30 d = 1 h
        assertEq(bridge.pauseCredit(), 1 hours);
        _resume();
        _pause();
        assertEq(
            bridge.pauseEndsAt() - block.timestamp, 1 hours, "the next pause is only as long as the credit"
        );
    }

    function test_PauseCredit_DrainsWhilePaused() public {
        _pause();
        vm.warp(block.timestamp + 10 hours);
        assertEq(bridge.pauseCredit(), 62 hours);
        _resume();
        assertEq(bridge.pauseCredit(), 62 hours, "resuming stops the drain");
    }

    function test_Pause_WithoutCreditStillStopsTheChainButNotTheClocks() public {
        _pause();
        vm.warp(block.timestamp + 72 hours);
        _resume(); // same block: no credit earned yet
        uint64 clockBefore = bridge.activeClock();
        assertTrue(_pause());
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.WithdrawOnly));
        vm.warp(block.timestamp + 5 hours);
        assertEq(bridge.activeClock(), clockBefore + 5 hours, "WithdrawOnly does not stop protective clocks");
    }

    function test_Governor_CanResumeWhenTheCouncilCannot() public {
        _pause();
        vm.warp(block.timestamp + 72 hours);
        // Say three members collude and refuse to resume: 6 < 7. Governance gets out after the timelock.
        _govern(GuardedBridge.OpKind.Resume, address(0), 0, bytes32(0));
        assertEq(uint8(bridge.mode()), uint8(GuardedBridge.Mode.Normal));
    }

    function test_Approvals_ExpireAfterTtl() public {
        _council(PAUSE, address(0), 0, 2);
        vm.warp(block.timestamp + 24 hours + 1);
        assertFalse(_approve(2, PAUSE, address(0)), "stale approvals do not count");
        assertEq(bridge.approvalCount(bridge.actionIdOf(PAUSE, address(0))), 1);
    }

    // ------------------------------------------------------------------
    // Protective clocks stop during a pause (I10)
    // ------------------------------------------------------------------

    function test_Timelock_StopsDuringPause() public {
        vm.prank(governor);
        uint256 id = bridge.queue(GuardedBridge.OpKind.RegisterVerifier, makeAddr("v2"), 0, bytes32(0));
        vm.warp(block.timestamp + 1 days);
        _pause(); // 72 h of the 14 days are frozen
        vm.warp(block.timestamp + 13 days);
        vm.prank(governor);
        vm.expectRevert(); // 14 days of wall time but only 11 days of active time
        bridge.execute(id);
        vm.warp(block.timestamp + 3 days);
        vm.prank(governor);
        bridge.execute(id);
        assertTrue(bridge.isRegisteredVerifier(makeAddr("v2")));
    }

    function test_Maturation_StopsDuringPause() public {
        _deposit(alice, 10 ether);
        vm.prank(verifierAddr);
        uint256 id = bridge.settle(alice, bob, 4 ether);
        vm.warp(block.timestamp + 1 hours);
        _pause();
        vm.warp(block.timestamp + 72 hours + 22 hours);
        assertFalse(bridge.isMatured(id), "23 active hours so far");
        vm.warp(block.timestamp + 1 hours);
        assertTrue(bridge.isMatured(id));
        bridge.finalize(id);
        assertEq(bridge.balanceOf(bob), 4 ether);
    }

    function test_ActiveClock_ExcludesPausedTime() public {
        vm.warp(block.timestamp + 5 hours);
        _pause();
        vm.warp(block.timestamp + 10 hours);
        assertEq(bridge.activeClock(), 5 hours);
        _resume();
        vm.warp(block.timestamp + 1 hours);
        assertEq(bridge.activeClock(), 6 hours);
    }

    // ------------------------------------------------------------------
    // Settlement, maturation and rollback
    // ------------------------------------------------------------------

    function test_Settle_OnlyVerifierInNormalMode() public {
        _deposit(alice, 5 ether);
        vm.expectRevert(GuardedBridge.Unauthorized.selector);
        bridge.settle(alice, bob, 1 ether);

        vm.startPrank(verifierAddr);
        vm.expectRevert(GuardedBridge.InvalidRecipient.selector);
        bridge.settle(alice, alice, 1 ether);
        vm.expectRevert(GuardedBridge.InvalidRecipient.selector);
        bridge.settle(alice, address(0), 1 ether);
        vm.expectRevert(GuardedBridge.ZeroAmount.selector);
        bridge.settle(alice, bob, 0);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.InsufficientBalance.selector, 6 ether, 5 ether));
        bridge.settle(alice, bob, 6 ether);
        vm.stopPrank();
    }

    function test_Finalize_OnlyAfterMaturation() public {
        _deposit(alice, 5 ether);
        vm.prank(verifierAddr);
        uint256 id = bridge.settle(alice, bob, 2 ether);
        assertEq(bridge.balanceOf(alice), 3 ether);
        assertEq(bridge.inFlight(), 2 ether);
        assertEq(bridge.totalLiabilities(), 5 ether, "in-flight ether is still owed");

        vm.warp(block.timestamp + 24 hours - 1);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.NotMatured.selector, id));
        bridge.finalize(id);
        vm.warp(block.timestamp + 1);
        bridge.finalize(id);
        assertEq(bridge.balanceOf(bob), 2 ether);
        assertEq(bridge.inFlight(), 0);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.TransferNotPending.selector, id));
        bridge.finalize(id);
    }

    function test_Rollback_VoidsUnmaturedTransfersAndRefundsTheSender() public {
        _deposit(alice, 5 ether);
        vm.prank(verifierAddr);
        uint256 id = bridge.settle(alice, attacker, 5 ether);
        vm.warp(block.timestamp + 3 hours);
        assertTrue(_rollback());

        vm.warp(block.timestamp + 2 days);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.NotMatured.selector, id));
        bridge.finalize(id);
        bridge.refund(id);
        assertEq(bridge.balanceOf(alice), 5 ether);
        assertEq(bridge.balanceOf(attacker), 0);
        assertEq(bridge.inFlight(), 0);
    }

    function test_Rollback_LeavesMaturedTransfersAlone() public {
        _deposit(alice, 5 ether);
        vm.prank(verifierAddr);
        uint256 id = bridge.settle(alice, bob, 1 ether);
        vm.warp(block.timestamp + 25 hours);
        _rollback();
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.NotVoided.selector, id));
        bridge.refund(id);
        bridge.finalize(id);
        assertEq(bridge.balanceOf(bob), 1 ether);
    }

    function test_Refund_OnlyForVoidedTransfers() public {
        _deposit(alice, 5 ether);
        vm.prank(verifierAddr);
        uint256 id = bridge.settle(alice, bob, 1 ether);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.NotVoided.selector, id));
        bridge.refund(id);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.TransferNotPending.selector, 99));
        bridge.refund(99);
    }

    // ------------------------------------------------------------------
    // Narrow emergency lane (I11)
    // ------------------------------------------------------------------

    function test_Switch_OnlyToARegisteredVerifier() public {
        address v2 = makeAddr("v2");
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) = _signApproval(0, SWITCH, v2);
        vm.prank(memberAddr[0]);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.ActionNotAllowed.selector, SWITCH));
        bridge.approve(SWITCH, v2, next, sig, others);

        _govern(GuardedBridge.OpKind.RegisterVerifier, v2, 0, bytes32(0));
        assertFalse(_council(SWITCH, v2, 0, 6), "six is not enough");
        assertTrue(_approve(6, SWITCH, v2));
        assertEq(bridge.verifier(), v2);
    }

    function test_Switch_ToTheActiveVerifierIsRejected() public {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(0, SWITCH, verifierAddr);
        vm.prank(memberAddr[0]);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.ActionNotAllowed.selector, SWITCH));
        bridge.approve(SWITCH, verifierAddr, next, sig, others);
    }

    function test_NonSwitchActionsMustNotCarryATarget() public {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(0, ROLLBACK, alice);
        vm.prank(memberAddr[0]);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.ActionNotAllowed.selector, ROLLBACK));
        bridge.approve(ROLLBACK, alice, next, sig, others);
    }

    /// v0: seven keys could swap in any code and drain everything at once. v0.2: with an honest
    /// verifier, seven stolen council keys can stop and restart the bridge but cannot take a wei.
    function test_SevenStolenCouncilKeys_CannotMoveFunds() public {
        _deposit(alice, 50 ether);
        vm.prank(verifierAddr);
        uint256 id = bridge.settle(alice, bob, 10 ether);
        uint256 escrow = address(bridge).balance;

        _pause();
        _resume();
        _rollback();
        vm.warp(block.timestamp + 2 hours);
        _council(PAUSE, address(0), 2, 3);
        vm.warp(block.timestamp + 80 hours);
        _resume();

        assertEq(address(bridge).balance, escrow);
        assertEq(bridge.balanceOf(attacker), 0);
        bridge.refund(id); // the rollback only sent the in-flight amount back to its sender
        assertEq(bridge.balanceOf(alice), 50 ether);
        assertEq(bridge.totalLiabilities(), 50 ether);
    }

    function test_Governor_DeregisterRemovesASwitchTarget() public {
        address v2 = makeAddr("v2");
        _govern(GuardedBridge.OpKind.RegisterVerifier, v2, 0, bytes32(0));
        _govern(GuardedBridge.OpKind.DeregisterVerifier, v2, 0, bytes32(0));
        assertFalse(bridge.isRegisteredVerifier(v2));
    }

    function test_Governor_ActivateVerifierAfterTimelock() public {
        address v2 = makeAddr("v2");
        _govern(GuardedBridge.OpKind.ActivateVerifier, v2, 0, bytes32(0));
        assertEq(bridge.verifier(), v2);
        assertFalse(bridge.isRegisteredVerifier(v2), "activation does not add a switch target");
    }

    function test_Governor_OpGuards() public {
        address v2 = makeAddr("v2");
        vm.expectRevert(GuardedBridge.Unauthorized.selector);
        bridge.queue(GuardedBridge.OpKind.RegisterVerifier, v2, 0, bytes32(0));

        vm.startPrank(governor);
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.RegisterVerifier, address(0), 0, bytes32(0));
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.RegisterVerifier, verifierAddr, 0, bytes32(0)); // already
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.DeregisterVerifier, v2, 0, bytes32(0)); // not registered
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.ActivateVerifier, verifierAddr, 0, bytes32(0)); // already active
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.ActivateVerifier, address(bridge), 0, bytes32(0));
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.Resume, v2, 0, bytes32(0));
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.RegisterVerifier, v2, 1, bytes32(0)); // stray field
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.ReplaceMember, memberAddr[1], 0, keccak256("k")); // already a member
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.ReplaceMember, v2, 9, keccak256("k")); // no such seat
        bytes32 liveKey = bridge.memberPkHash(3);
        vm.expectRevert(GuardedBridge.InvalidOp.selector);
        bridge.queue(GuardedBridge.OpKind.ReplaceMember, v2, 0, liveKey); // key in use

        uint256 id = bridge.queue(GuardedBridge.OpKind.RegisterVerifier, v2, 0, bytes32(0));
        uint64 readyAt = bridge.getOp(id).readyAt;
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.OpNotReady.selector, id, readyAt, uint64(0)));
        bridge.execute(id);
        vm.warp(block.timestamp + TIMELOCK + 7 days + 1);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.OpExpired.selector, id));
        bridge.execute(id);
        bridge.cancel(id);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.OpNotPending.selector, id));
        bridge.cancel(id);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.OpNotPending.selector, id));
        bridge.execute(id);

        uint256 resumeId = bridge.queue(GuardedBridge.OpKind.Resume, address(0), 0, bytes32(0));
        vm.warp(block.timestamp + TIMELOCK);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.WrongMode.selector, GuardedBridge.Mode.Normal));
        bridge.execute(resumeId);
        vm.stopPrank();

        vm.expectRevert(GuardedBridge.Unauthorized.selector);
        bridge.cancel(resumeId);
        vm.expectRevert(GuardedBridge.Unauthorized.selector);
        bridge.execute(resumeId);
    }

    function test_ReplaceMember_OldMemberLosesTheSeat() public {
        address newcomer = makeAddr("newcomer");
        bytes32 newcomerSecret = keccak256("newcomer secret");
        bytes32 newcomerPk = LamportSigner.keySeed(newcomerSecret, 0).pkHash();

        vm.prank(governor);
        uint256 id = bridge.queue(GuardedBridge.OpKind.ReplaceMember, newcomer, 0, newcomerPk);
        vm.warp(block.timestamp + TIMELOCK);
        _approve(0, PAUSE, address(0)); // member 0 approves just before losing the seat
        vm.prank(governor);
        bridge.execute(id);
        assertEq(bridge.members()[0], newcomer);
        assertEq(bridge.memberPkHash(0), newcomerPk);

        assertFalse(_council(PAUSE, address(0), 1, 2), "the old member's approval no longer counts");
        assertEq(bridge.approvalCount(bridge.actionIdOf(PAUSE, address(0))), 2);

        // The old member is no longer on the council at all.
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(0, PAUSE, address(0));
        vm.prank(memberAddr[0]);
        vm.expectRevert(GuardedBridge.NotMember.selector);
        bridge.approve(PAUSE, address(0), next, sig, others);

        // The newcomer signs with their own key and completes the pause.
        memberAddr[0] = newcomer;
        memberSecret[0] = newcomerSecret;
        keyIndex[0] = 0;
        assertTrue(_approve(0, PAUSE, address(0)));
    }

    // ------------------------------------------------------------------
    // Hybrid council signatures (I12)
    // ------------------------------------------------------------------

    function test_Approve_RotatesTheLamportKey() public {
        bytes32 before = bridge.memberPkHash(4);
        _approve(4, PAUSE, address(0));
        assertTrue(bridge.memberPkHash(4) != before);
        assertEq(bridge.memberPkHash(4), LamportSigner.keySeed(memberSecret[4], 1).pkHash());
        assertTrue(bridge.pkHashUsed(before));
    }

    /// A quantum attacker who recovered a member's ECDSA key can send from the member's address,
    /// but without the hash-based secret the approval fails.
    function test_Approve_ClassicalKeyAloneIsNotEnough() public {
        bytes32 next = _nextPkHash(1);
        bytes32 digest = bridge.approvalDigest(memberAddr[1], bridge.actionIdOf(PAUSE, address(0)), next);
        (bytes32[256] memory sig, bytes32[256] memory others) = LamportSigner.sign(keccak256("guess"), digest);
        vm.prank(memberAddr[1]);
        vm.expectRevert(GuardedBridge.BadPqSignature.selector);
        bridge.approve(PAUSE, address(0), next, sig, others);
    }

    function test_Approve_PqSignatureAloneIsNotEnough() public {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(1, PAUSE, address(0));
        vm.prank(attacker);
        vm.expectRevert(GuardedBridge.NotMember.selector);
        bridge.approve(PAUSE, address(0), next, sig, others);
        // Another member cannot borrow it either: the digest names the signer.
        vm.prank(memberAddr[2]);
        vm.expectRevert(GuardedBridge.BadPqSignature.selector);
        bridge.approve(PAUSE, address(0), next, sig, others);
    }

    function test_Approve_ReplayedSignatureFails() public {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(3, PAUSE, address(0));
        vm.prank(memberAddr[3]);
        bridge.approve(PAUSE, address(0), next, sig, others);
        vm.prank(memberAddr[3]);
        vm.expectRevert(GuardedBridge.BadPqSignature.selector);
        bridge.approve(PAUSE, address(0), next, sig, others);
    }

    function test_Approve_SignatureIsBoundToTheAction() public {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(3, PAUSE, address(0));
        vm.prank(memberAddr[3]);
        vm.expectRevert(GuardedBridge.BadPqSignature.selector);
        bridge.approve(ROLLBACK, address(0), next, sig, others);
    }

    function test_Approve_TamperedSignatureFails() public {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) =
            _signApproval(3, PAUSE, address(0));
        sig[200] = bytes32(uint256(sig[200]) ^ 1);
        vm.prank(memberAddr[3]);
        vm.expectRevert(GuardedBridge.BadPqSignature.selector);
        bridge.approve(PAUSE, address(0), next, sig, others);
    }

    function test_Approve_KeysCannotBeReused() public {
        bytes32 reused = bridge.memberPkHash(6); // another member's live key
        bytes32 digest = bridge.approvalDigest(memberAddr[3], bridge.actionIdOf(PAUSE, address(0)), reused);
        (bytes32[256] memory sig, bytes32[256] memory others) = LamportSigner.sign(_currentSeed(3), digest);
        vm.prank(memberAddr[3]);
        vm.expectRevert(GuardedBridge.InvalidKey.selector);
        bridge.approve(PAUSE, address(0), reused, sig, others);

        digest = bridge.approvalDigest(memberAddr[3], bridge.actionIdOf(PAUSE, address(0)), bytes32(0));
        (sig, others) = LamportSigner.sign(_currentSeed(3), digest);
        vm.prank(memberAddr[3]);
        vm.expectRevert(GuardedBridge.InvalidKey.selector);
        bridge.approve(PAUSE, address(0), bytes32(0), sig, others);
    }

    function testFuzz_Lamport_AcceptsOnlyTheSignedDigest(bytes32 seed, bytes32 digest, uint8 flip) public {
        LamportHarness h = new LamportHarness();
        bytes32 pk = seed.pkHash();
        (bytes32[256] memory sig, bytes32[256] memory others) = LamportSigner.sign(seed, digest);
        assertTrue(h.verify(digest, sig, others, pk));
        bytes32 other = bytes32(uint256(digest) ^ (uint256(1) << flip));
        assertFalse(h.verify(other, sig, others, pk));
    }

    // ------------------------------------------------------------------
    // Scenarios from the stress test
    // ------------------------------------------------------------------

    /// Scenario 4 (proof bug), caught inside the maturation window: nothing is lost.
    function test_Scenario_ProofBugCaughtBeforeMaturation() public {
        _deposit(alice, 60 ether);
        _deposit(bob, 40 ether);
        vm.warp(block.timestamp + 6 hours);

        // A forged proof moves everything to the attacker.
        vm.startPrank(verifierAddr);
        uint256 t1 = bridge.settle(alice, attacker, 60 ether);
        uint256 t2 = bridge.settle(bob, attacker, 40 ether);
        vm.stopPrank();

        vm.warp(block.timestamp + 14 minutes); // median time to three signatures in the stress test
        _pause();
        _rollback();
        bridge.refund(t1);
        bridge.refund(t2);

        assertEq(bridge.balanceOf(attacker), 0);
        assertEq(bridge.balanceOf(alice), 60 ether);
        assertEq(bridge.balanceOf(bob), 40 ether);
        assertEq(address(bridge).balance, 100 ether);
    }

    /// Scenario 4, detected late: the forged transfer matured, the attacker drains as fast as the
    /// cap allows, and the loss is bounded by burst + rate x time to pause.
    function test_Scenario_ProofBugDetectedLate_LossIsBoundedByTheCap() public {
        _deposit(alice, 100 ether);
        vm.prank(verifierAddr);
        uint256 id = bridge.settle(alice, attacker, 100 ether);
        vm.warp(block.timestamp + 24 hours);
        bridge.finalize(id);

        uint256 drainStart = block.timestamp;
        for (uint256 i = 0; i < 30; ++i) {
            // 30 x 10 minutes = 5 hours, close to the slow-case (p90) time to seven signatures.
            uint256 available = bridge.availableOutflow();
            if (available > 0) {
                vm.prank(attacker);
                bridge.withdraw(available);
            }
            vm.warp(block.timestamp + 10 minutes);
        }
        _pause();

        uint256 loss = attacker.balance;
        uint256 bound_ =
            _burst(100 ether) + 100 ether * CAP_BPS * (block.timestamp - drainStart) / (10_000 * 1 days);
        assertLe(loss, bound_);
        assertLt(loss, 4 ether, "under 4% of deposits, against 100% in v0");

        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(GuardedBridge.WrongMode.selector, GuardedBridge.Mode.Paused));
        bridge.withdraw(0.01 ether);
    }
}
