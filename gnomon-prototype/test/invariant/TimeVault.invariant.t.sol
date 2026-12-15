// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {TimeVault} from "../../src/TimeVault.sol";
import {CryptoClock} from "../../src/CryptoClock.sol";
import {VaultFixture} from "../utils/VaultFixture.sol";

/// @dev Drives the vault with random sequences of owner and guardian actions and keeps its own
///      books ("ghost variables") so the invariants can compare them with the vault's balances.
///      Since v0.3 it also lets the council deprecate the owner's scheme and lets the owner
///      migrate to a post-quantum key, to check I17.
contract VaultHandler is Test {
    address internal constant ETH = address(0);

    TimeVault public immutable vault;
    CryptoClock public immutable clock;
    address public immutable council;
    address public immutable guardian;
    address public immutable sink;
    address public immutable pqOwner;
    bytes32 public immutable pqScheme;
    uint256 public immutable limit;
    uint256 public immutable limitActiveSince;

    /// The handler owns the clock so that time moves the same way for every call in a run.
    uint256 public currentTime;
    uint256 public instantOut;
    uint256 public queuedOut;
    uint256 public earlyExecutions;
    uint256 public executionsAfterCancel;
    // I17 ghosts: each must stay zero.
    uint256 public instantWhileNotActive;
    uint256 public ownerActsWhileDisallowed;
    uint256 public migrationsToInactive;
    uint256 public migrations;
    uint256 public tightenings;

    uint256[] internal _opIds;
    mapping(uint256 opId => uint256) internal _queuedAt;
    mapping(uint256 opId => bool) internal _cancelled;

    constructor(
        TimeVault vault_,
        CryptoClock clock_,
        address council_,
        address sink_,
        uint256 limit_,
        bytes32 pq_
    ) {
        vault = vault_;
        clock = clock_;
        council = council_;
        guardian = vault_.guardian();
        sink = sink_;
        pqOwner = makeAddr("pqOwner");
        pqScheme = pq_;
        limit = limit_;
        limitActiveSince = block.timestamp;
        currentTime = block.timestamp;
    }

    modifier useClock() {
        vm.warp(currentTime);
        _;
    }

    function warp(uint256 dt) external useClock {
        currentTime += bound(dt, 0, 4 days);
        vm.warp(currentTime);
    }

    /// Rare long jumps, so some runs reach a disallow date 45 days after a tightening.
    function warpFar(uint256 seed) external useClock {
        if (seed % 8 != 0) return;
        currentTime += bound(seed, 10 days, 50 days);
        vm.warp(currentTime);
    }

    function withdrawInstant(uint256 amount) external useClock {
        amount = bound(amount, 1, limit * 2);
        bool active = vault.ownerSchemeStatus() == CryptoClock.Status.Active;
        vm.prank(vault.owner());
        try vault.withdrawInstant(ETH, sink, amount) {
            instantOut += amount;
            if (!active) ++instantWhileNotActive;
        } catch {}
    }

    function queueWithdrawal(uint256 amount) external useClock {
        amount = bound(amount, 1, 2 ether);
        bool disallowed = vault.ownerSchemeStatus() == CryptoClock.Status.Disallowed;
        vm.prank(vault.owner());
        try vault.queueWithdrawal(ETH, sink, amount) returns (uint256 opId) {
            _track(opId);
            if (disallowed) ++ownerActsWhileDisallowed;
        } catch {}
    }

    /// The owner moves to a post-quantum key. Only one migration per run is interesting.
    function queueMigration() external useClock {
        if (vault.owner() == pqOwner) return;
        bool disallowed = vault.ownerSchemeStatus() == CryptoClock.Status.Disallowed;
        vm.prank(vault.owner());
        try vault.queueSetOwner(pqOwner, pqScheme) returns (uint256 opId) {
            _track(opId);
            if (disallowed) ++ownerActsWhileDisallowed;
        } catch {}
    }

    function execute(uint256 seed) external useClock {
        if (_opIds.length == 0) return;
        uint256 opId = _opIds[seed % _opIds.length];
        TimeVault.Operation memory op = vault.getOperation(opId);
        bool disallowed = vault.ownerSchemeStatus() == CryptoClock.Status.Disallowed;
        vm.prank(vault.owner());
        try vault.execute(opId) {
            if (op.kind == TimeVault.OpKind.Withdraw) queuedOut += op.amount;
            if (op.kind == TimeVault.OpKind.SetOwner) {
                ++migrations;
                if (clock.statusOf(op.scheme) != CryptoClock.Status.Active) ++migrationsToInactive;
            }
            if (currentTime < _queuedAt[opId] + vault.delay()) ++earlyExecutions;
            if (_cancelled[opId]) ++executionsAfterCancel;
            if (disallowed) ++ownerActsWhileDisallowed;
        } catch {}
    }

    function cancel(uint256 seed, bool byGuardian) external useClock {
        if (_opIds.length == 0) return;
        uint256 opId = _opIds[seed % _opIds.length];
        vm.prank(byGuardian ? guardian : vault.owner());
        try vault.cancel(opId) {
            _cancelled[opId] = true;
        } catch {}
    }

    /// The council deprecates a scheme at once and starts the shortest disallow countdown.
    function tighten(bool ownerScheme) external useClock {
        bytes32 scheme = ownerScheme ? vault.ownerScheme() : pqScheme;
        uint64 disallowAt = uint64(currentTime) + clock.disallowNotice();
        vm.prank(council);
        try clock.tighten(scheme, uint64(currentTime), disallowAt) {
            ++tightenings;
        } catch {}
    }

    /// Rare on purpose, so most runs explore the live vault and a few explore the retired one.
    /// Rare, because it ends the interesting part of a run. The residue is not 0 on purpose: the
    /// fuzzer favours edge values such as 0, which made 122 of 130 runs panic early (v0.3.1 check).
    function panicAndSweep(uint256 seed) external useClock {
        if (seed % 40 != 21) return;
        vm.prank(guardian);
        try vault.panic() {} catch {}
        address[] memory assets = new address[](1);
        assets[0] = ETH;
        try vault.sweep(assets) {} catch {}
    }

    function _track(uint256 opId) private {
        _opIds.push(opId);
        _queuedAt[opId] = currentTime;
    }
}

contract TimeVaultInvariantTest is VaultFixture {
    address internal constant ETH = address(0);
    uint256 internal constant FUNDS = 1_000 ether;
    uint256 internal constant LIMIT = 1 ether;
    uint64 internal constant DELAY = 3 days;

    TimeVault internal vault;
    VaultHandler internal handler;
    address internal owner = makeAddr("owner");
    address internal guardian = makeAddr("guardian");
    address internal recovery = makeAddr("recovery");
    address internal sink = makeAddr("sink");

    function setUp() public {
        vm.warp(1_800_000_000);
        _deployClockAndFactory();
        vault = _newVault(owner, guardian, recovery, DELAY, bytes32(0), ECDSA);
        vm.deal(address(vault), FUNDS);

        // Activate a 1 ether instant limit. The bucket starts empty at this moment.
        vm.prank(owner);
        uint256 opId = vault.queueRaiseLimit(ETH, LIMIT);
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vault.execute(opId);

        handler = new VaultHandler(vault, clock, clockCouncil, sink, LIMIT, ML_DSA);
        targetContract(address(handler));
    }

    /// Instant outflow can never exceed what the rate limit has released since it became active.
    function invariant_InstantOutflowWithinRateLimit() public view {
        uint256 elapsed = handler.currentTime() - handler.limitActiveSince();
        assertLe(handler.instantOut(), LIMIT * elapsed / vault.LIMIT_PERIOD());
    }

    /// No queued withdrawal ever runs before its delay, or after it was cancelled.
    function invariant_QueuedWithdrawalsRespectDelayAndCancel() public view {
        assertEq(handler.earlyExecutions(), 0);
        assertEq(handler.executionsAfterCancel(), 0);
    }

    /// Every wei is either still in the vault, at the recovery address, or was paid out through
    /// one of the two accounted paths.
    function invariant_FundsAreConserved() public view {
        assertEq(sink.balance, handler.instantOut() + handler.queuedOut());
        assertEq(address(vault).balance + recovery.balance + sink.balance, FUNDS);
    }

    /// The handler sweeps right after it panics, and a panicked vault has no way to pay anyone
    /// but the recovery address, so from then on it must stay empty.
    function invariant_PanickedVaultIsEmptyAfterSweep() public view {
        if (vault.panicked()) assertEq(address(vault).balance, 0);
    }

    /// I17: the vault follows its owner's scheme. No instant withdrawal unless the scheme is
    /// Active, no owner action once it is Disallowed, and no migration to a scheme that is not
    /// Active.
    function invariant_I17_VaultFollowsOwnerScheme() public view {
        assertEq(handler.instantWhileNotActive(), 0, "instant withdrawal on a deprecated scheme");
        assertEq(handler.ownerActsWhileDisallowed(), 0, "owner acted on a disallowed scheme");
        assertEq(handler.migrationsToInactive(), 0, "migrated to a scheme that is not active");
        assertTrue(vault.ownerScheme() == ECDSA || vault.ownerScheme() == ML_DSA);
    }
}
