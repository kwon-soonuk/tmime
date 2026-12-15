// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {CryptoClock} from "../../src/CryptoClock.sol";
import {ClockFixture} from "../utils/ClockFixture.sol";

/// @dev Random sequences of council tightenings, governor operations and time jumps. The handler
///      keeps ghost counters of anything the invariants forbid, and snapshots every scheme the
///      moment it is seen Disallowed.
contract ClockHandler is Test {
    CryptoClock public immutable clock;
    address public immutable governor;
    address public immutable council;
    uint64 public immutable notice;
    uint64 public immutable timelock;

    bytes32[5] internal _candidates;

    uint256 public currentTime;
    uint256 public fastLoosenings;
    uint256 public noticeViolations;
    uint256 public earlyExecutions;
    uint256 public tightenings;
    uint256 public executions;

    uint256[] internal _opIds;
    mapping(uint256 opId => uint256) internal _queuedAt;

    bytes32[] internal _frozen;
    mapping(bytes32 scheme => bool) public isFrozen;
    mapping(bytes32 scheme => CryptoClock.Schedule) internal _frozenSchedule;

    constructor(CryptoClock clock_, address governor_, address council_, bytes32[5] memory candidates_) {
        clock = clock_;
        governor = governor_;
        council = council_;
        notice = clock_.disallowNotice();
        timelock = clock_.timelock();
        _candidates = candidates_;
        currentTime = block.timestamp;
    }

    /// Warp to the handler's time, then freeze every scheme that is now Disallowed.
    modifier useClock() {
        vm.warp(currentTime);
        for (uint256 i = 0; i < _candidates.length; ++i) {
            bytes32 s = _candidates[i];
            if (
                !isFrozen[s] && clock.scheduleOf(s).registered
                    && clock.statusOf(s) == CryptoClock.Status.Disallowed
            ) {
                isFrozen[s] = true;
                _frozenSchedule[s] = clock.scheduleOf(s);
                _frozen.push(s);
            }
        }
        _;
    }

    function warp(uint256 dt) external useClock {
        currentTime += bound(dt, 0, 10 days);
    }

    function warpFar(uint256 seed) external useClock {
        if (seed % 6 != 0) return;
        currentTime += bound(seed, 20 days, 60 days);
    }

    /// Council moves dates earlier. Offsets aim near the notice floor, on both sides of it.
    function tighten(uint256 schemeSeed, uint256 depSeed, uint256 disSeed, bool keepDisallow)
        external
        useClock
    {
        bytes32 scheme = _candidates[schemeSeed % _candidates.length];
        CryptoClock.Schedule memory before = clock.scheduleOf(scheme);
        uint64 dis = keepDisallow
            ? before.disallowAt
            : uint64(bound(disSeed, currentTime + notice - 2 days, currentTime + notice + 400 days));
        uint64 dep =
            uint64(bound(depSeed, currentTime > 1 days ? currentTime - 1 days : 0, currentTime + 400 days));
        if (dep > dis) dep = dis;
        vm.prank(council);
        try clock.tighten(scheme, dep, dis) {
            ++tightenings;
            CryptoClock.Schedule memory after_ = clock.scheduleOf(scheme);
            if (after_.deprecateAt > before.deprecateAt || after_.disallowAt > before.disallowAt) {
                ++fastLoosenings;
            }
            if (after_.disallowAt < before.disallowAt && after_.disallowAt < currentTime + notice) {
                ++noticeViolations;
            }
        } catch {}
    }

    /// Governor queues any dates for any candidate, including the unregistered one.
    function queue(uint256 schemeSeed, uint256 depSeed, uint256 disSeed, bool never) external useClock {
        bytes32 scheme = _candidates[schemeSeed % _candidates.length];
        uint64 dep = uint64(bound(depSeed, currentTime, currentTime + 3 * 365 days));
        uint64 dis = never ? type(uint64).max : uint64(bound(disSeed, dep, dep + 3 * 365 days));
        vm.prank(governor);
        try clock.queue(scheme, dep, dis) returns (uint256 opId) {
            _opIds.push(opId);
            _queuedAt[opId] = currentTime;
        } catch {}
    }

    function execute(uint256 seed) external useClock {
        if (_opIds.length == 0) return;
        uint256 opId = _opIds[seed % _opIds.length];
        bytes32 scheme = clock.getOp(opId).scheme;
        CryptoClock.Schedule memory before = clock.scheduleOf(scheme);
        vm.prank(governor);
        try clock.execute(opId) {
            ++executions;
            CryptoClock.Schedule memory after_ = clock.scheduleOf(scheme);
            if (currentTime < _queuedAt[opId] + timelock) ++earlyExecutions;
            bool newOrEarlier = !before.registered || after_.disallowAt < before.disallowAt;
            if (newOrEarlier && after_.disallowAt < currentTime + notice) ++noticeViolations;
        } catch {}
    }

    function cancel(uint256 seed) external useClock {
        if (_opIds.length == 0) return;
        vm.prank(governor);
        try clock.cancel(_opIds[seed % _opIds.length]) {} catch {}
    }

    function frozenCount() external view returns (uint256) {
        return _frozen.length;
    }

    function frozenAt(uint256 i)
        external
        view
        returns (bytes32 scheme, CryptoClock.Schedule memory schedule)
    {
        scheme = _frozen[i];
        schedule = _frozenSchedule[scheme];
    }
}

contract CryptoClockInvariantTest is ClockFixture {
    ClockHandler internal handler;

    function setUp() public {
        vm.warp(1_800_000_000);
        _deployClock();
        bytes32[5] memory candidates = [ECDSA, ML_DSA, SLH_DSA, LAMPORT, LEAN_SPHINCS];
        handler = new ClockHandler(clock, clockGovernor, clockCouncil, candidates);
        targetContract(address(handler));
    }

    /// I13: every registered scheme has its dates in order, and unknown schemes are Disallowed.
    function invariant_I13_DatesOrderedAndFailClosed() public view {
        bytes32[] memory list = clock.schemes();
        for (uint256 i = 0; i < list.length; ++i) {
            CryptoClock.Schedule memory s = clock.scheduleOf(list[i]);
            assertTrue(s.registered);
            assertLe(s.deprecateAt, s.disallowAt);
        }
        assertEq(uint8(clock.statusOf(keccak256("never registered"))), uint8(CryptoClock.Status.Disallowed));
    }

    /// I14: the fast lane never moved a date later, and no governor operation ran early.
    function invariant_I14_AsymmetricLanes() public view {
        assertEq(handler.fastLoosenings(), 0, "fast lane loosened");
        assertEq(handler.earlyExecutions(), 0, "slow lane skipped its timelock");
    }

    /// I15: no disallow date was ever set closer than the notice, and the notice leaves
    /// governance its timelock plus the reversal margin.
    function invariant_I15_WarningFloor() public view {
        assertEq(handler.noticeViolations(), 0, "disallow date set too close");
        assertGe(clock.disallowNotice(), clock.timelock() + clock.REVERSAL_MARGIN());
    }

    /// I16: once Disallowed, a scheme stays Disallowed and its dates never change again.
    function invariant_I16_DisallowIsFinal() public view {
        uint256 n = handler.frozenCount();
        for (uint256 i = 0; i < n; ++i) {
            (bytes32 scheme, CryptoClock.Schedule memory snap) = handler.frozenAt(i);
            CryptoClock.Schedule memory now_ = clock.scheduleOf(scheme);
            assertEq(uint8(clock.statusOf(scheme)), uint8(CryptoClock.Status.Disallowed));
            assertEq(now_.deprecateAt, snap.deprecateAt);
            assertEq(now_.disallowAt, snap.disallowAt);
        }
    }
}
