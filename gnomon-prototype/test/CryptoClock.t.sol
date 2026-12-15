// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {CryptoClock} from "../src/CryptoClock.sol";
import {ClockFixture} from "./utils/ClockFixture.sol";

contract CryptoClockTest is ClockFixture {
    uint64 internal constant NEVER = type(uint64).max;
    address internal stranger = makeAddr("stranger");

    function setUp() public {
        vm.warp(1_800_000_000); // 2027-01-15
        _deployClock();
    }

    function _now() internal view returns (uint64) {
        return uint64(block.timestamp);
    }

    function _queue(bytes32 scheme, uint64 dep, uint64 dis) internal returns (uint256 id) {
        vm.prank(clockGovernor);
        id = clock.queue(scheme, dep, dis);
    }

    function _execute(uint256 id) internal {
        vm.prank(clockGovernor);
        clock.execute(id);
    }

    function _tighten(bytes32 scheme, uint64 dep, uint64 dis) internal {
        vm.prank(clockCouncil);
        clock.tighten(scheme, dep, dis);
    }

    function _assertSchedule(bytes32 scheme, uint64 dep, uint64 dis) internal view {
        CryptoClock.Schedule memory s = clock.scheduleOf(scheme);
        assertTrue(s.registered, "registered");
        assertEq(s.deprecateAt, dep, "deprecateAt");
        assertEq(s.disallowAt, dis, "disallowAt");
    }

    // ------------------------------------------------------------------
    // Construction
    // ------------------------------------------------------------------

    function test_Constructor_SetsState() public view {
        assertEq(clock.governor(), clockGovernor);
        assertEq(clock.council(), clockCouncil);
        assertEq(clock.timelock(), CLOCK_TIMELOCK);
        assertEq(clock.disallowNotice(), CLOCK_NOTICE);
        bytes32[] memory list = clock.schemes();
        assertEq(list.length, 4);
        assertEq(list[0], ECDSA);
        assertEq(list[3], LAMPORT);
        _assertSchedule(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);
        _assertSchedule(ML_DSA, NEVER, NEVER);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Active));
        assertEq(uint8(clock.statusOf(SLH_DSA)), uint8(CryptoClock.Status.Active));
    }

    function test_Constructor_SchemeIdsMatchTheLabels() public view {
        assertEq(clock.ECDSA_SECP256K1(), ECDSA);
        assertEq(clock.ML_DSA_44(), ML_DSA);
        assertEq(clock.SLH_DSA_SHA2_128S(), SLH_DSA);
        assertEq(clock.LAMPORT_KECCAK256(), LAMPORT);
    }

    function test_Constructor_RevertsOnZeroAddress() public {
        CryptoClock.Preset[] memory p = _presets();
        vm.expectRevert(CryptoClock.ZeroAddress.selector);
        new CryptoClock(address(0), clockCouncil, CLOCK_TIMELOCK, CLOCK_NOTICE, p);
        vm.expectRevert(CryptoClock.ZeroAddress.selector);
        new CryptoClock(clockGovernor, address(0), CLOCK_TIMELOCK, CLOCK_NOTICE, p);
    }

    function test_Constructor_RevertsWhenRolesOverlap() public {
        vm.expectRevert(CryptoClock.InvalidRole.selector);
        new CryptoClock(clockGovernor, clockGovernor, CLOCK_TIMELOCK, CLOCK_NOTICE, _presets());
    }

    function test_Constructor_TimelockBounds() public {
        CryptoClock.Preset[] memory none = new CryptoClock.Preset[](0);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.TimelockOutOfBounds.selector, uint64(14 days - 1)));
        new CryptoClock(clockGovernor, clockCouncil, 14 days - 1, 60 days, none);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.TimelockOutOfBounds.selector, uint64(90 days + 1)));
        new CryptoClock(clockGovernor, clockCouncil, 90 days + 1, 120 days, none);
        // Both ends are allowed.
        new CryptoClock(clockGovernor, clockCouncil, 14 days, 60 days, none);
        new CryptoClock(clockGovernor, clockCouncil, 90 days, 120 days, none);
    }

    /// I15: the notice must leave governance its timelock plus a week to reverse a fast-lane change.
    function test_Constructor_NoticeBounds() public {
        CryptoClock.Preset[] memory none = new CryptoClock.Preset[](0);
        uint64 min = 14 days + 7 days;
        vm.expectRevert(
            abi.encodeWithSelector(CryptoClock.NoticeOutOfBounds.selector, min - 1, min, 365 days)
        );
        new CryptoClock(clockGovernor, clockCouncil, 14 days, min - 1, none);
        vm.expectRevert(
            abi.encodeWithSelector(
                CryptoClock.NoticeOutOfBounds.selector, uint64(365 days + 1), min, 365 days
            )
        );
        new CryptoClock(clockGovernor, clockCouncil, 14 days, 365 days + 1, none);
        new CryptoClock(clockGovernor, clockCouncil, 14 days, min, none);
        new CryptoClock(clockGovernor, clockCouncil, 14 days, 365 days, none);
    }

    function test_Constructor_RevertsOnDuplicateOrZeroScheme() public {
        CryptoClock.Preset[] memory p = new CryptoClock.Preset[](2);
        p[0] = CryptoClock.Preset(ML_DSA, NEVER, NEVER);
        p[1] = CryptoClock.Preset(ML_DSA, NEVER, NEVER);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.DuplicateScheme.selector, ML_DSA));
        new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, CLOCK_NOTICE, p);

        p[1] = CryptoClock.Preset(bytes32(0), NEVER, NEVER);
        vm.expectRevert(CryptoClock.ZeroScheme.selector);
        new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, CLOCK_NOTICE, p);
    }

    /// Genesis dates obey the same rules as every later change.
    function test_Constructor_PresetsObeyTheRules() public {
        CryptoClock.Preset[] memory p = new CryptoClock.Preset[](1);
        p[0] = CryptoClock.Preset(ECDSA, _now() + 10, _now() + CLOCK_NOTICE - 1);
        vm.expectRevert(
            abi.encodeWithSelector(
                CryptoClock.NoticeTooShort.selector, _now() + CLOCK_NOTICE - 1, uint256(_now()) + CLOCK_NOTICE
            )
        );
        new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, CLOCK_NOTICE, p);

        p[0] = CryptoClock.Preset(ECDSA, _now() + CLOCK_NOTICE + 1, _now() + CLOCK_NOTICE);
        vm.expectRevert(
            abi.encodeWithSelector(
                CryptoClock.DatesOutOfOrder.selector, _now() + CLOCK_NOTICE + 1, _now() + CLOCK_NOTICE
            )
        );
        new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, CLOCK_NOTICE, p);

        p[0] = CryptoClock.Preset(ECDSA, _now(), _now() + CLOCK_NOTICE);
        CryptoClock c = new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, CLOCK_NOTICE, p);
        assertEq(uint8(c.statusOf(ECDSA)), uint8(CryptoClock.Status.Deprecated));
    }

    // ------------------------------------------------------------------
    // Status (I13)
    // ------------------------------------------------------------------

    function test_Status_FollowsTheDates() public {
        vm.warp(ECDSA_DEPRECATE - 1);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Active));
        vm.warp(ECDSA_DEPRECATE);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Deprecated));
        vm.warp(ECDSA_DISALLOW - 1);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Deprecated));
        vm.warp(ECDSA_DISALLOW);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Disallowed));
        // A scheme with no end date never expires.
        vm.warp(NEVER - 1);
        assertEq(uint8(clock.statusOf(ML_DSA)), uint8(CryptoClock.Status.Active));
    }

    /// I13: fail-closed. A scheme nobody registered authorises nothing.
    function test_Status_UnknownSchemeIsDisallowed() public view {
        assertEq(uint8(clock.statusOf(LEAN_SPHINCS)), uint8(CryptoClock.Status.Disallowed));
        assertEq(uint8(clock.statusOf(bytes32(0))), uint8(CryptoClock.Status.Disallowed));
        assertFalse(clock.scheduleOf(LEAN_SPHINCS).registered);
    }

    function test_StatusAt_ProjectsTheFuture() public view {
        assertEq(uint8(clock.statusAt(ECDSA, block.timestamp)), uint8(CryptoClock.Status.Active));
        assertEq(uint8(clock.statusAt(ECDSA, ECDSA_DEPRECATE)), uint8(CryptoClock.Status.Deprecated));
        assertEq(uint8(clock.statusAt(ECDSA, ECDSA_DISALLOW)), uint8(CryptoClock.Status.Disallowed));
    }

    // ------------------------------------------------------------------
    // Fast lane (I14, I15, I16)
    // ------------------------------------------------------------------

    function test_Tighten_OnlyCouncil() public {
        vm.prank(clockGovernor);
        vm.expectRevert(CryptoClock.Unauthorized.selector);
        clock.tighten(ECDSA, _now(), ECDSA_DISALLOW);
        vm.prank(stranger);
        vm.expectRevert(CryptoClock.Unauthorized.selector);
        clock.tighten(ECDSA, _now(), ECDSA_DISALLOW);
    }

    /// The news case: a scheme looks weaker than thought, so the council deprecates it today.
    function test_Tighten_DeprecatesAtOnce() public {
        vm.expectEmit(true, false, false, true, address(clock));
        emit CryptoClock.ScheduleSet(ECDSA, _now(), ECDSA_DISALLOW, CryptoClock.Lane.Fast);
        _tighten(ECDSA, _now(), ECDSA_DISALLOW);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Deprecated));
        _assertSchedule(ECDSA, _now(), ECDSA_DISALLOW);
    }

    /// I14: the fast lane can never move a date later, not even one of the two.
    function test_Tighten_CannotLoosen() public {
        vm.startPrank(clockCouncil);
        vm.expectRevert(CryptoClock.NotATightening.selector);
        clock.tighten(ECDSA, ECDSA_DEPRECATE + 1, ECDSA_DISALLOW);
        vm.expectRevert(CryptoClock.NotATightening.selector);
        clock.tighten(ECDSA, _now(), ECDSA_DISALLOW + 1);
        vm.expectRevert(CryptoClock.NotATightening.selector);
        clock.tighten(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);
        vm.stopPrank();
    }

    function test_Tighten_RevertsOnUnknownScheme() public {
        vm.prank(clockCouncil);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.UnknownScheme.selector, LEAN_SPHINCS));
        clock.tighten(LEAN_SPHINCS, _now(), _now() + CLOCK_NOTICE);
    }

    /// I15: the council can deprecate at once but can only start the disallow countdown.
    function test_Tighten_DisallowNeedsTheFullNotice() public {
        uint64 tooSoon = _now() + CLOCK_NOTICE - 1;
        vm.prank(clockCouncil);
        vm.expectRevert(
            abi.encodeWithSelector(
                CryptoClock.NoticeTooShort.selector, tooSoon, uint256(_now()) + CLOCK_NOTICE
            )
        );
        clock.tighten(ECDSA, _now(), tooSoon);

        _tighten(ECDSA, _now(), _now() + CLOCK_NOTICE);
        _assertSchedule(ECDSA, _now(), _now() + CLOCK_NOTICE);
    }

    /// I15: once a countdown runs, nobody can shorten it.
    function test_Tighten_CannotShortenARunningCountdown() public {
        uint64 start = _now();
        _tighten(ECDSA, start + 30 days, start + CLOCK_NOTICE);
        vm.warp(start + 10 days);
        vm.prank(clockCouncil);
        vm.expectRevert(
            abi.encodeWithSelector(
                CryptoClock.NoticeTooShort.selector, start + CLOCK_NOTICE - 1, uint256(_now()) + CLOCK_NOTICE
            )
        );
        clock.tighten(ECDSA, start + 30 days, start + CLOCK_NOTICE - 1);

        // Deprecating earlier, with the countdown left as it is, is still allowed.
        _tighten(ECDSA, _now(), start + CLOCK_NOTICE);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Deprecated));
    }

    /// A disallow date never drags the deprecate date along: dates must stay in order.
    function test_Tighten_KeepsDatesInOrder() public {
        uint64 dis = _now() + CLOCK_NOTICE;
        vm.prank(clockCouncil);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.DatesOutOfOrder.selector, NEVER, dis));
        clock.tighten(ML_DSA, NEVER, dis);
        _tighten(ML_DSA, dis, dis);
        _assertSchedule(ML_DSA, dis, dis);
    }

    /// I16: a disallowed scheme is final, for the council too.
    function test_Tighten_RevertsOnceDisallowed() public {
        vm.warp(ECDSA_DISALLOW);
        vm.prank(clockCouncil);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.SchemeIsFinal.selector, ECDSA));
        clock.tighten(ECDSA, ECDSA_DEPRECATE - 1, ECDSA_DISALLOW);
    }

    function testFuzz_Tighten_NeverMovesADateLater(uint64 dep, uint64 dis, uint32 dt) public {
        vm.warp(block.timestamp + dt);
        CryptoClock.Schedule memory before = clock.scheduleOf(ECDSA);
        vm.prank(clockCouncil);
        try clock.tighten(ECDSA, dep, dis) {
            CryptoClock.Schedule memory after_ = clock.scheduleOf(ECDSA);
            assertLe(after_.deprecateAt, before.deprecateAt);
            assertLe(after_.disallowAt, before.disallowAt);
            assertLe(after_.deprecateAt, after_.disallowAt);
            if (after_.disallowAt < before.disallowAt) {
                assertGe(after_.disallowAt, block.timestamp + CLOCK_NOTICE);
            }
        } catch {}
    }

    // ------------------------------------------------------------------
    // Slow lane (I14, I15, I16)
    // ------------------------------------------------------------------

    function test_SlowLane_OnlyGovernor() public {
        vm.startPrank(clockCouncil);
        vm.expectRevert(CryptoClock.Unauthorized.selector);
        clock.queue(ECDSA, ECDSA_DEPRECATE + 1, ECDSA_DISALLOW + 1);
        vm.expectRevert(CryptoClock.Unauthorized.selector);
        clock.execute(0);
        vm.expectRevert(CryptoClock.Unauthorized.selector);
        clock.cancel(0);
        vm.stopPrank();
    }

    /// I14: moving a date later waits for the full timelock, to the second.
    function test_SlowLane_LoosensOnlyAfterTheTimelock() public {
        uint64 dep = ECDSA_DEPRECATE + 365 days;
        uint64 dis = ECDSA_DISALLOW + 365 days;
        uint64 readyAt = _now() + CLOCK_TIMELOCK;
        vm.expectEmit(true, true, false, true, address(clock));
        emit CryptoClock.OpQueued(0, ECDSA, dep, dis, readyAt);
        uint256 id = _queue(ECDSA, dep, dis);
        assertEq(clock.getOp(id).readyAt, readyAt);

        vm.warp(readyAt - 1);
        vm.prank(clockGovernor);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.OpNotReady.selector, id, readyAt));
        clock.execute(id);

        vm.warp(readyAt);
        vm.expectEmit(true, false, false, true, address(clock));
        emit CryptoClock.ScheduleSet(ECDSA, dep, dis, CryptoClock.Lane.Slow);
        _execute(id);
        _assertSchedule(ECDSA, dep, dis);
        assertEq(uint8(clock.getOp(id).status), uint8(CryptoClock.OpStatus.Executed));
    }

    function test_SlowLane_ExpiresAfterGrace() public {
        uint256 id = _queue(ECDSA, ECDSA_DEPRECATE + 1, ECDSA_DISALLOW + 1);
        vm.warp(block.timestamp + CLOCK_TIMELOCK + 7 days);
        _execute(id); // the last second of the window still works

        uint256 id2 = _queue(ECDSA, ECDSA_DEPRECATE + 2, ECDSA_DISALLOW + 2);
        vm.warp(block.timestamp + CLOCK_TIMELOCK + 7 days + 1);
        vm.prank(clockGovernor);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.OpExpired.selector, id2));
        clock.execute(id2);
    }

    function test_SlowLane_ExecutesOnceAndCancelledStaysDead() public {
        uint256 id = _queue(ECDSA, ECDSA_DEPRECATE + 1, ECDSA_DISALLOW + 1);
        uint256 id2 = _queue(ECDSA, ECDSA_DEPRECATE + 2, ECDSA_DISALLOW + 2);
        vm.expectEmit(true, false, false, false, address(clock));
        emit CryptoClock.OpCancelled(id2);
        vm.prank(clockGovernor);
        clock.cancel(id2);
        vm.warp(block.timestamp + CLOCK_TIMELOCK);
        _execute(id);

        vm.startPrank(clockGovernor);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.OpNotPending.selector, id));
        clock.execute(id);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.OpNotPending.selector, id2));
        clock.execute(id2);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.OpNotPending.selector, id2));
        clock.cancel(id2);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.OpNotPending.selector, uint256(99)));
        clock.cancel(99);
        vm.stopPrank();
    }

    /// Registering a new scheme widens what is accepted, so it takes the slow lane. Until the
    /// operation lands, the scheme stays fail-closed.
    function test_SlowLane_RegistersANewScheme() public {
        uint256 id = _queue(LEAN_SPHINCS, NEVER, NEVER);
        assertEq(uint8(clock.statusOf(LEAN_SPHINCS)), uint8(CryptoClock.Status.Disallowed));
        vm.warp(block.timestamp + CLOCK_TIMELOCK);
        _execute(id);
        assertEq(uint8(clock.statusOf(LEAN_SPHINCS)), uint8(CryptoClock.Status.Active));
        bytes32[] memory list = clock.schemes();
        assertEq(list.length, 5);
        assertEq(list[4], LEAN_SPHINCS);
    }

    function test_SlowLane_RevertsOnZeroScheme() public {
        vm.prank(clockGovernor);
        vm.expectRevert(CryptoClock.ZeroScheme.selector);
        clock.queue(bytes32(0), NEVER, NEVER);
    }

    /// The governor may tighten too, but its dates are checked as of the moment they land.
    function test_SlowLane_TighteningIsCheckedAsOfReadyAt() public {
        uint64 readyAt = _now() + CLOCK_TIMELOCK;
        uint64 dis = _now() + CLOCK_NOTICE; // enough now, too little once the timelock has run
        vm.prank(clockGovernor);
        vm.expectRevert(
            abi.encodeWithSelector(CryptoClock.NoticeTooShort.selector, dis, uint256(readyAt) + CLOCK_NOTICE)
        );
        clock.queue(ECDSA, _now(), dis);

        // Exactly enough at readyAt: fine on time, too short one second late.
        uint64 tight = readyAt + CLOCK_NOTICE;
        uint256 onTime = _queue(ECDSA, readyAt, tight);
        uint256 late = _queue(ML_DSA, readyAt, tight);
        vm.warp(readyAt);
        _execute(onTime);
        _assertSchedule(ECDSA, readyAt, tight);
        vm.warp(readyAt + 1);
        vm.prank(clockGovernor);
        vm.expectRevert(
            abi.encodeWithSelector(CryptoClock.NoticeTooShort.selector, tight, uint256(_now()) + CLOCK_NOTICE)
        );
        clock.execute(late);
    }

    /// I16: a loosening that would land after the disallow date is refused when queued, and one
    /// that is executed too late is refused when executed.
    function test_SlowLane_CannotReviveADisallowedScheme() public {
        uint64 start = _now();
        _tighten(ECDSA, start, start + CLOCK_NOTICE);

        // 30 days in it still fits, but only if executed before the countdown ends.
        vm.warp(start + 30 days);
        uint256 id = _queue(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);

        // 31 days in, the countdown ends before the timelock would: refused at once.
        vm.warp(start + 31 days);
        vm.prank(clockGovernor);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.SchemeIsFinal.selector, ECDSA));
        clock.queue(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);

        vm.warp(start + CLOCK_NOTICE);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Disallowed));
        vm.prank(clockGovernor);
        vm.expectRevert(abi.encodeWithSelector(CryptoClock.SchemeIsFinal.selector, ECDSA));
        clock.execute(id);
    }

    // ------------------------------------------------------------------
    // Scenarios
    // ------------------------------------------------------------------

    /// NIST publishes an earlier timeline. No code changes: the council moves the dates the same
    /// day, and vaults start the migration that the countdown asks for.
    function test_Scenario_NistMovesTheDatesEarlier() public {
        uint64 newDeprecate = _now() + 90 days;
        uint64 newDisallow = _now() + 3 * 365 days;
        _tighten(ECDSA, newDeprecate, newDisallow);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Active));
        assertEq(uint8(clock.statusAt(ECDSA, newDeprecate)), uint8(CryptoClock.Status.Deprecated));
        assertEq(uint8(clock.statusAt(ECDSA, newDisallow)), uint8(CryptoClock.Status.Disallowed));
    }

    /// A captured council starts the shortest countdown against ECDSA. Governance notices within
    /// REVERSAL_MARGIN, and its 14-day timelock still lands before the countdown ends.
    function test_Scenario_GovernanceUndoesABadFastLaneChange() public {
        uint64 start = _now();
        _tighten(ECDSA, start, start + CLOCK_NOTICE);

        uint64 noticedAt = start + CLOCK_NOTICE - CLOCK_TIMELOCK - 1;
        assertGe(noticedAt - start, clock.REVERSAL_MARGIN(), "the margin is real time to react");
        vm.warp(noticedAt);
        uint256 id = _queue(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);
        vm.warp(noticedAt + CLOCK_TIMELOCK);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Deprecated));
        _execute(id);
        _assertSchedule(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Active));
    }

    /// With the smallest notice the constructor allows, the reversal still fits, to the second.
    function test_Scenario_ReversalFitsAtTheMinimumNotice() public {
        CryptoClock.Preset[] memory p = new CryptoClock.Preset[](1);
        p[0] = CryptoClock.Preset(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);
        uint64 notice = CLOCK_TIMELOCK + 7 days;
        CryptoClock c = new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, notice, p);
        uint64 start = _now();
        vm.prank(clockCouncil);
        c.tighten(ECDSA, start, start + notice);

        vm.warp(start + 7 days - 1);
        vm.prank(clockGovernor);
        uint256 id = c.queue(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);
        vm.warp(start + 7 days - 1 + CLOCK_TIMELOCK);
        vm.prank(clockGovernor);
        c.execute(id);
        assertEq(uint8(c.statusOf(ECDSA)), uint8(CryptoClock.Status.Active));
    }
}
