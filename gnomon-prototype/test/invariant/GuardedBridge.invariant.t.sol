// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {GuardedBridge} from "../../src/GuardedBridge.sol";
import {BridgeFixture} from "../utils/BridgeFixture.sol";
import {LamportSigner} from "../utils/LamportSigner.sol";

/// @dev Drives the bridge with random users, a verifier that may be buggy (it can settle any
///      balance to the attacker), a council, a quantum attacker who holds members' ordinary keys
///      but not their hash-based keys, and the governor. It keeps its own books ("ghost
///      variables"), including its own record of pause intervals, so the invariants check the
///      bridge against an independent account of what happened rather than against itself.
contract BridgeHandler is BridgeFixture {
    using LamportSigner for bytes32;

    uint256 internal constant ACTORS = 5; // four users and the attacker
    uint256 internal constant DENOM = 10_000 * 1 days;

    address[ACTORS] public actors;
    address[4] public candidates; // candidates[0] is the initial verifier
    uint256 public currentTime;

    // I8: outflow measured as ether actually received by withdrawers.
    uint256 public ghostOut;
    uint256[] internal _cpTime;
    uint256[] internal _cpOut;
    uint256 public capViolations;
    uint256 public breakerMisses;
    uint256 public exitFailures;
    uint256 public ceilingBreaches;

    // I9: pause intervals as observed from the outside.
    uint256[] public pauseStart;
    uint256[] public pauseEnd;
    uint256 public chainedPauses;

    // I10
    uint256 public earlyOps;
    uint256 public earlyFinalizes;
    mapping(uint256 id => uint256) internal _settledAt;
    mapping(uint32 epoch => uint256) internal _epochEndWall;

    // I11
    mapping(address => bool) public allowedVerifier;
    uint256 public councilMovedFunds;

    // I12
    uint256 public forgeriesAccepted;
    uint256 public keyReuse;
    mapping(bytes32 => bool) internal _retired;

    // Governance bookkeeping.
    uint256[] internal _opIds;
    mapping(uint256 opId => uint256) internal _queuedAt;
    mapping(uint256 opId => uint256) internal _opNewcomer;
    uint256 internal _newcomers;

    // Coverage counters, to see that runs reach the interesting states.
    uint256 public pausesStarted;
    uint256 public breakerTrips;
    uint256 public rollbacks;
    uint256 public opsExecuted;
    uint256 public refunds;

    constructor() {
        vm.warp(1_700_000_000);
        currentTime = block.timestamp;
        _deployBridge();
        for (uint256 i = 0; i < 4; ++i) {
            actors[i] = makeAddr(string.concat("user", vm.toString(i)));
        }
        actors[4] = makeAddr("attacker");
        candidates[0] = verifierAddr;
        candidates[1] = makeAddr("candidate1");
        candidates[2] = makeAddr("candidate2");
        candidates[3] = makeAddr("candidate3");
        allowedVerifier[verifierAddr] = true;
        // Checkpoint zero: nothing has left the bridge at deployment.
        _cpTime.push(currentTime);
        _cpOut.push(0);
    }

    function getBridge() external view returns (GuardedBridge) {
        return bridge;
    }

    modifier useClock() {
        vm.warp(currentTime);
        _;
    }

    // ------------------------------------------------------------------
    // Actions
    // ------------------------------------------------------------------

    function warp(uint256 dt) external useClock {
        currentTime += bound(dt, 0, 5 days);
        vm.warp(currentTime);
    }

    function deposit(uint256 who, uint256 amount) external useClock {
        address user = actors[who % 4];
        // Mostly sized to fit under the ceiling; sometimes deliberately over it.
        uint256 room = CEILING - bridge.totalLiabilities();
        amount = bound(amount, 0.01 ether, room > 0.02 ether && amount % 8 != 0 ? room : CEILING);
        vm.deal(user, user.balance + amount);
        vm.prank(user);
        try bridge.deposit{value: amount}() {
            if (bridge.totalLiabilities() > CEILING) ++ceilingBreaches;
        } catch {}
    }

    function withdraw(uint256 who, uint256 amount, bool sized) external useClock {
        address user = actors[who % ACTORS];
        uint256 balance = bridge.balanceOf(user);
        if (balance == 0) return;
        GuardedBridge.Mode before = bridge.mode();
        uint256 available = bridge.availableOutflow();
        amount = sized ? (balance < available ? balance : available) : bound(amount, 1, balance);
        if (amount == 0) return;
        bool overCap = amount > available;

        uint256 ethBefore = user.balance;
        vm.prank(user);
        try bridge.withdraw(amount) returns (bool paid) {
            uint256 received = user.balance - ethBefore;
            if (paid) {
                if (overCap || received != amount) ++breakerMisses;
                _checkpoint(received);
            } else {
                ++breakerTrips;
                bool shouldTrip = before == GuardedBridge.Mode.Normal && overCap;
                if (!shouldTrip || received != 0 || bridge.mode() == GuardedBridge.Mode.Normal) {
                    ++breakerMisses;
                }
                _observeMode(before);
            }
        } catch {
            if (before != GuardedBridge.Mode.Paused && !overCap) ++exitFailures;
            if (before == GuardedBridge.Mode.Normal && overCap) ++breakerMisses;
        }
    }

    /// The verifier may be buggy: with `steal` it moves a victim's balance to the attacker.
    function settle(uint256 fromSeed, uint256 toSeed, uint256 amount, bool steal) external useClock {
        address from = actors[fromSeed % 4];
        address to = steal ? actors[4] : actors[toSeed % ACTORS];
        uint256 balance = bridge.balanceOf(from);
        if (from == to || balance == 0) return;
        amount = bound(amount, 1, balance);
        vm.prank(bridge.verifier());
        try bridge.settle(from, to, amount) returns (uint256 id) {
            _settledAt[id] = currentTime;
        } catch {}
    }

    function finalize(uint256 idSeed) external useClock {
        uint256 n = bridge.nextTransferId();
        if (n == 0) return;
        uint256 id = idSeed % n;
        GuardedBridge.Transfer memory t = bridge.getTransfer(id);
        try bridge.finalize(id) {
            uint256 end = t.epoch == bridge.epoch() ? currentTime : _epochEndWall[t.epoch];
            if (_unpaused(_settledAt[id], end) < bridge.MATURATION()) ++earlyFinalizes;
        } catch {}
    }

    function refund(uint256 idSeed) external useClock {
        uint256 n = bridge.nextTransferId();
        if (n == 0) return;
        try bridge.refund(idSeed % n) {
            ++refunds;
        } catch {}
    }

    function council(uint256 actionSeed, uint256 countSeed, uint256 firstSeed, uint256 targetSeed)
        external
        useClock
    {
        GuardedBridge.CouncilAction action = GuardedBridge.CouncilAction(actionSeed % 4);
        address target =
            action == GuardedBridge.CouncilAction.Switch ? candidates[targetSeed % 4] : address(0);
        uint256 count = bound(countSeed, 1, N);
        bytes32 before = _fundsSnapshot();
        for (uint256 k = 0; k < count; ++k) {
            _tryApprove((firstSeed % N + k) % N, action, target);
        }
        // I11: no council action may change who owns what, or move ether.
        if (_fundsSnapshot() != before) ++councilMovedFunds;
    }

    /// A quantum attacker who can forge members' ECDSA keys, so it can send from their
    /// addresses, but does not have their hash-based secrets.
    function forge(uint256 memberSeed, uint256 how) external useClock {
        uint256 m = memberSeed % N;
        address sender = memberAddr[m];
        bytes32 next = keccak256(abi.encode("forged next key", currentTime, how));
        bytes32 actionId = bridge.actionIdOf(GuardedBridge.CouncilAction.Rollback, address(0));
        bytes32 digest = bridge.approvalDigest(memberAddr[m], actionId, next);
        bytes32 seed;
        uint256 mode_ = how % 3;
        if (mode_ == 0) {
            seed = keccak256(abi.encode("attacker guess", how)); // no Lamport secret at all
        } else if (mode_ == 1) {
            if (keyIndex[m] == 0) return;
            seed = LamportSigner.keySeed(memberSecret[m], keyIndex[m] - 1); // a retired key
        } else {
            seed = _currentSeed(m); // a valid signature, sent from another member's address
            sender = memberAddr[(m + 1) % N];
        }
        (bytes32[256] memory sig, bytes32[256] memory others) = LamportSigner.sign(seed, digest);
        vm.prank(sender);
        try bridge.approve(GuardedBridge.CouncilAction.Rollback, address(0), next, sig, others) {
            ++forgeriesAccepted;
        } catch {}
    }

    function govern(uint256 kindSeed, uint256 targetSeed, bool executeOne, uint256 opSeed) external useClock {
        if (executeOne && _opIds.length > 0) {
            _executeOp(_opIds[opSeed % _opIds.length]);
            return;
        }
        GuardedBridge.OpKind kind = GuardedBridge.OpKind(kindSeed % 5);
        address target;
        uint8 seat;
        bytes32 pk;
        uint256 newcomer;
        if (kind == GuardedBridge.OpKind.ReplaceMember) {
            newcomer = ++_newcomers;
            target = _newcomerAddr(newcomer);
            seat = uint8(targetSeed % N);
            pk = LamportSigner.keySeed(_newcomerSecret(newcomer), 0).pkHash();
        } else if (kind != GuardedBridge.OpKind.Resume) {
            target = candidates[targetSeed % 4];
        }
        vm.prank(governor);
        try bridge.queue(kind, target, seat, pk) returns (uint256 opId) {
            _opIds.push(opId);
            _queuedAt[opId] = currentTime;
            _opNewcomer[opId] = newcomer;
        } catch {}
    }

    // ------------------------------------------------------------------
    // Internals
    // ------------------------------------------------------------------

    function _executeOp(uint256 opId) internal {
        GuardedBridge.Op memory op = bridge.getOp(opId);
        GuardedBridge.Mode before = bridge.mode();
        vm.prank(governor);
        try bridge.execute(opId) {
            ++opsExecuted;
            if (_unpaused(_queuedAt[opId], currentTime) < TIMELOCK) ++earlyOps;
            if (
                op.kind == GuardedBridge.OpKind.RegisterVerifier
                    || op.kind == GuardedBridge.OpKind.ActivateVerifier
            ) {
                allowedVerifier[op.target] = true;
            } else if (op.kind == GuardedBridge.OpKind.ReplaceMember) {
                uint256 n = _opNewcomer[opId];
                memberAddr[op.memberIndex] = _newcomerAddr(n);
                memberSecret[op.memberIndex] = _newcomerSecret(n);
                keyIndex[op.memberIndex] = 0;
            }
            _observeMode(before);
        } catch {}
    }

    function _tryApprove(uint256 m, GuardedBridge.CouncilAction action, address target) internal {
        (bytes32 next, bytes32[256] memory sig, bytes32[256] memory others) = _signApproval(m, action, target);
        bytes32 oldPk = bridge.memberPkHash(m);
        GuardedBridge.Mode before = bridge.mode();
        uint32 epochBefore = bridge.epoch();
        vm.prank(memberAddr[m]);
        try bridge.approve(action, target, next, sig, others) {
            ++keyIndex[m];
            if (_retired[next] || bridge.memberPkHash(m) != next) ++keyReuse;
            _retired[oldPk] = true;
            if (bridge.epoch() != epochBefore) {
                _epochEndWall[epochBefore] = currentTime;
                ++rollbacks;
            }
            _observeMode(before);
        } catch {}
    }

    /// Records pause intervals from the outside: a pause starts when the mode turns Paused and
    /// ends at its scheduled end, or earlier if a resume brings the bridge back to Normal.
    function _observeMode(GuardedBridge.Mode before) internal {
        GuardedBridge.Mode afterMode = bridge.mode();
        if (before != GuardedBridge.Mode.Paused && afterMode == GuardedBridge.Mode.Paused) {
            if (before != GuardedBridge.Mode.Normal) ++chainedPauses;
            pauseStart.push(currentTime);
            pauseEnd.push(bridge.pauseEndsAt());
            ++pausesStarted;
        } else if (before == GuardedBridge.Mode.Paused && afterMode == GuardedBridge.Mode.Normal) {
            pauseEnd[pauseEnd.length - 1] = currentTime;
        }
    }

    /// Wall time in [a, b] minus the paused time inside it.
    function _unpaused(uint256 a, uint256 b) internal view returns (uint256) {
        if (b <= a) return 0;
        uint256 paused;
        for (uint256 i = 0; i < pauseStart.length; ++i) {
            uint256 s = pauseStart[i] > a ? pauseStart[i] : a;
            uint256 e = pauseEnd[i] < b ? pauseEnd[i] : b;
            if (e > s) paused += e - s;
        }
        return (b - a) - paused;
    }

    /// I8, checked against every earlier checkpoint: outflow since then is at most one burst plus
    /// the fixed cap rate over the elapsed time.
    function _checkpoint(uint256 received) internal {
        ghostOut += received;
        for (uint256 i = 0; i < _cpTime.length; ++i) {
            uint256 elapsed = currentTime - _cpTime[i] + 1 hours;
            uint256 allowed = (CEILING * CAP_BPS * elapsed + DENOM - 1) / DENOM;
            if (ghostOut - _cpOut[i] > allowed) ++capViolations;
        }
        _cpTime.push(currentTime);
        _cpOut.push(ghostOut);
    }

    function _fundsSnapshot() internal view returns (bytes32) {
        uint256[ACTORS] memory balances;
        for (uint256 i = 0; i < ACTORS; ++i) {
            balances[i] = bridge.balanceOf(actors[i]);
        }
        return keccak256(
            abi.encode(
                balances,
                bridge.inFlight(),
                bridge.totalLiabilities(),
                bridge.totalOutflow(),
                address(bridge).balance
            )
        );
    }

    function _newcomerAddr(uint256 n) internal returns (address) {
        return makeAddr(string.concat("newcomer", vm.toString(n)));
    }

    function _newcomerSecret(uint256 n) internal pure returns (bytes32) {
        return keccak256(abi.encode("newcomer secret", n));
    }

    function pauseCount() external view returns (uint256) {
        return pauseStart.length;
    }

    function actorBalanceSum() external view returns (uint256 sum) {
        for (uint256 i = 0; i < ACTORS; ++i) {
            sum += bridge.balanceOf(actors[i]);
        }
    }
}

contract GuardedBridgeInvariantTest is Test {
    BridgeHandler internal handler;
    GuardedBridge internal bridge;

    function setUp() public {
        handler = new BridgeHandler();
        bridge = handler.getBridge();
        bytes4[] memory selectors = new bytes4[](10);
        selectors[0] = BridgeHandler.warp.selector;
        selectors[1] = BridgeHandler.deposit.selector;
        selectors[2] = BridgeHandler.withdraw.selector;
        selectors[3] = BridgeHandler.settle.selector;
        selectors[4] = BridgeHandler.finalize.selector;
        selectors[5] = BridgeHandler.refund.selector;
        selectors[6] = BridgeHandler.council.selector;
        selectors[7] = BridgeHandler.forge.selector;
        selectors[8] = BridgeHandler.govern.selector;
        selectors[9] = BridgeHandler.warp.selector; // time matters here: weight it twice
        targetSelector(FuzzSelector({addr: address(handler), selectors: selectors}));
        targetContract(address(handler));
    }

    /// I8: over every interval, outflow <= one hour of cap + cap rate x elapsed time.
    function invariant_I8_OutflowNeverBeatsTheCap() public view {
        assertEq(handler.capViolations(), 0);
    }

    /// I8: demand above the cap in Normal mode trips the breaker and is never paid.
    function invariant_I8_BreakerTripsOnOverCapDemand() public view {
        assertEq(handler.breakerMisses(), 0);
    }

    /// I9: a pause never lasts longer than PAUSE_MAX, never starts from a non-Normal mode, and
    ///     paused time over any window stays within the credit plus its refill.
    function invariant_I9_PausesAreShortUnchainedAndBudgeted() public view {
        assertEq(handler.chainedPauses(), 0);
        uint256 n = handler.pauseCount();
        uint256 cap = bridge.PAUSE_CREDIT_MAX();
        uint256 period = bridge.PAUSE_CREDIT_PERIOD();
        for (uint256 i = 0; i < n; ++i) {
            assertLe(handler.pauseEnd(i) - handler.pauseStart(i), bridge.PAUSE_MAX());
            uint256 paused;
            for (uint256 j = i; j < n; ++j) {
                paused += handler.pauseEnd(j) - handler.pauseStart(j);
                uint256 window = handler.pauseEnd(j) - handler.pauseStart(i);
                assertLe(paused, cap + window * cap / period + 1);
            }
        }
    }

    /// I9: outside a pause, an exit within the user's balance and the cap always works.
    function invariant_I9_ExitsWorkWheneverNotPaused() public view {
        assertEq(handler.exitFailures(), 0);
    }

    /// I10: the timelock and maturation only count unpaused time, and the escrow never owes more
    ///      than the cap can pay out within the drain time the timelock reserves.
    function invariant_I10_ProtectiveClocksSkipPausedTime() public view {
        assertEq(handler.earlyOps(), 0);
        assertEq(handler.earlyFinalizes(), 0);
        assertGe(bridge.timelock(), bridge.requiredTimelock(bridge.capBps(), _budget()));
        assertEq(handler.ceilingBreaches(), 0);
        assertLe(bridge.totalLiabilities(), bridge.depositCeiling());
    }

    /// I11: the active verifier always came through the timelock, and council actions never
    ///      changed balances or moved ether.
    function invariant_I11_CouncilCannotInstallCodeOrMoveFunds() public view {
        assertTrue(handler.allowedVerifier(bridge.verifier()));
        assertEq(handler.councilMovedFunds(), 0);
    }

    /// I12: no council approval without the hash-based key, and no key is ever used twice.
    function invariant_I12_CouncilKeysAreHybridAndOneTime() public view {
        assertEq(handler.forgeriesAccepted(), 0);
        assertEq(handler.keyReuse(), 0);
    }

    /// Solvency: the escrow holds exactly what it owes, and what it owes is the users' balances
    /// plus transfers in flight.
    function invariant_Solvency() public view {
        assertEq(address(bridge).balance, bridge.totalLiabilities());
        assertEq(handler.actorBalanceSum() + bridge.inFlight(), bridge.totalLiabilities());
    }

    function _budget() internal pure returns (GuardedBridge.ClockBudget memory) {
        return GuardedBridge.ClockBudget({
            detection: 48 hours, maxVaultDelay: 72 hours, forcedInclusion: 12 hours, proofPeriod: 2 hours
        });
    }
}
