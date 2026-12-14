// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {TimeVault} from "../../src/TimeVault.sol";

/// @dev Drives the vault with random sequences of owner and guardian actions and keeps its own
///      books ("ghost variables") so the invariants can compare them with the vault's balances.
contract VaultHandler is Test {
    address internal constant ETH = address(0);

    TimeVault public immutable vault;
    address public immutable owner;
    address public immutable guardian;
    address public immutable sink;
    uint256 public immutable limit;
    uint256 public immutable limitActiveSince;

    /// The handler owns the clock so that time moves the same way for every call in a run.
    uint256 public currentTime;
    uint256 public instantOut;
    uint256 public queuedOut;
    uint256 public earlyExecutions;
    uint256 public executionsAfterCancel;

    uint256[] internal _opIds;
    mapping(uint256 opId => uint256) internal _queuedAt;
    mapping(uint256 opId => bool) internal _cancelled;

    constructor(TimeVault vault_, address sink_, uint256 limit_) {
        vault = vault_;
        owner = vault_.owner();
        guardian = vault_.guardian();
        sink = sink_;
        limit = limit_;
        limitActiveSince = block.timestamp;
        currentTime = block.timestamp;
    }

    modifier useClock() {
        vm.warp(currentTime);
        _;
    }

    function warp(uint256 dt) external useClock {
        currentTime += bound(dt, 0, 2 days);
        vm.warp(currentTime);
    }

    function withdrawInstant(uint256 amount) external useClock {
        amount = bound(amount, 1, limit * 2);
        vm.prank(owner);
        try vault.withdrawInstant(ETH, sink, amount) {
            instantOut += amount;
        } catch {}
    }

    function queueWithdrawal(uint256 amount) external useClock {
        amount = bound(amount, 1, 2 ether);
        vm.prank(owner);
        try vault.queueWithdrawal(ETH, sink, amount) returns (uint256 opId) {
            _opIds.push(opId);
            _queuedAt[opId] = currentTime;
        } catch {}
    }

    function execute(uint256 seed) external useClock {
        if (_opIds.length == 0) return;
        uint256 opId = _opIds[seed % _opIds.length];
        uint256 amount = vault.getOperation(opId).amount;
        vm.prank(owner);
        try vault.execute(opId) {
            queuedOut += amount;
            if (currentTime < _queuedAt[opId] + vault.delay()) ++earlyExecutions;
            if (_cancelled[opId]) ++executionsAfterCancel;
        } catch {}
    }

    function cancel(uint256 seed, bool byGuardian) external useClock {
        if (_opIds.length == 0) return;
        uint256 opId = _opIds[seed % _opIds.length];
        vm.prank(byGuardian ? guardian : owner);
        try vault.cancel(opId) {
            _cancelled[opId] = true;
        } catch {}
    }

    /// Rare on purpose, so most runs explore the live vault and a few explore the retired one.
    function panicAndSweep(uint256 seed) external useClock {
        if (seed % 40 != 0) return;
        vm.prank(guardian);
        try vault.panic() {} catch {}
        address[] memory assets = new address[](1);
        assets[0] = ETH;
        try vault.sweep(assets) {} catch {}
    }
}

contract TimeVaultInvariantTest is Test {
    address internal constant ETH = address(0);
    uint256 internal constant FUNDS = 1_000 ether;
    uint256 internal constant LIMIT = 1 ether;
    uint64 internal constant DELAY = 1 days;

    TimeVault internal vault;
    VaultHandler internal handler;
    address internal owner = makeAddr("owner");
    address internal guardian = makeAddr("guardian");
    address internal recovery = makeAddr("recovery");
    address internal sink = makeAddr("sink");

    function setUp() public {
        vm.warp(1_800_000_000);
        vault = new TimeVault(owner, guardian, recovery, DELAY, bytes32(0));
        vm.deal(address(vault), FUNDS);

        // Activate a 1 ether instant limit. The bucket starts empty at this moment.
        vm.prank(owner);
        uint256 opId = vault.queueRaiseLimit(ETH, LIMIT);
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vault.execute(opId);

        handler = new VaultHandler(vault, sink, LIMIT);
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
}
