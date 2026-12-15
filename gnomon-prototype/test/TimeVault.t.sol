// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {TimeVault} from "../src/TimeVault.sol";
import {CryptoClock} from "../src/CryptoClock.sol";
import {VaultFactory} from "../src/VaultFactory.sol";
import {VaultFixture} from "./utils/VaultFixture.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {ReentrantCaller} from "./mocks/Receivers.sol";

contract TimeVaultTest is VaultFixture {
    TimeVault internal vault;
    MockERC20 internal token;

    address internal owner = makeAddr("owner");
    address internal guardian = makeAddr("guardian");
    address internal recovery = makeAddr("recovery");
    address internal friend = makeAddr("friend");
    address internal attacker = makeAddr("attacker");
    address internal stranger = makeAddr("stranger");

    bytes32 internal constant SECRET = keccak256("thirty-two random bytes on paper");
    uint64 internal constant DELAY = 3 days;
    uint256 internal constant ETH_FUNDS = 100 ether;
    uint256 internal constant TOKEN_FUNDS = 1_000e18;
    address internal constant ETH = address(0);

    function setUp() public {
        vm.warp(1_800_000_000);
        _deployClockAndFactory();
        token = new MockERC20();
        vault = _newVault(owner, guardian, recovery, DELAY, keccak256(abi.encodePacked(SECRET)), ECDSA);
        vm.deal(address(vault), ETH_FUNDS);
        token.mint(address(vault), TOKEN_FUNDS);
    }

    // ------------------------------------------------------------------
    // Construction (since v0.3.1: VaultFactory.createVault, which runs TimeVault.initialize)
    // ------------------------------------------------------------------

    function test_Constructor_SetsState() public view {
        assertEq(vault.owner(), owner);
        assertEq(vault.guardian(), guardian);
        assertEq(vault.recoveryAddress(), recovery);
        assertEq(vault.delay(), DELAY);
        assertEq(vault.panicHash(), keccak256(abi.encodePacked(SECRET)));
        assertFalse(vault.panicked());
        assertEq(vault.limitOf(ETH), 0, "instant limit is zero by default");
        assertEq(address(vault.cryptoClock()), address(clock));
        assertEq(vault.ownerScheme(), ECDSA);
        assertEq(uint8(vault.ownerSchemeStatus()), uint8(CryptoClock.Status.Active));
    }

    function test_Constructor_RevertsOnZeroAddress() public {
        vm.expectRevert(TimeVault.ZeroAddress.selector);
        _newVault(address(0), guardian, recovery, DELAY, 0, ECDSA);
        vm.expectRevert(TimeVault.ZeroAddress.selector);
        _newVault(owner, address(0), recovery, DELAY, 0, ECDSA);
        vm.expectRevert(TimeVault.ZeroAddress.selector);
        _newVault(owner, guardian, address(0), DELAY, 0, ECDSA);
        // The clock is shared by the factory, so it is checked when the factory is deployed.
        vm.expectRevert(TimeVault.ZeroAddress.selector);
        new VaultFactory(CryptoClock(address(0)));
    }

    function test_Constructor_RevertsWhenRolesOverlap() public {
        vm.expectRevert(TimeVault.InvalidRole.selector);
        _newVault(owner, owner, recovery, DELAY, 0, ECDSA);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        _newVault(owner, guardian, owner, DELAY, 0, ECDSA);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        _newVault(owner, guardian, guardian, DELAY, 0, ECDSA);
    }

    function test_Constructor_RevertsOnDelayOutOfBounds() public {
        vm.expectRevert(abi.encodeWithSelector(TimeVault.DelayOutOfBounds.selector, uint64(59 minutes)));
        _newVault(owner, guardian, recovery, 59 minutes, 0, ECDSA);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.DelayOutOfBounds.selector, uint64(31 days)));
        _newVault(owner, guardian, recovery, 31 days, 0, ECDSA);
    }

    function test_Receive_AcceptsEther() public {
        vm.deal(stranger, 1 ether);
        vm.expectEmit(true, false, false, true, address(vault));
        emit TimeVault.Deposited(stranger, 1 ether);
        vm.prank(stranger);
        (bool ok,) = address(vault).call{value: 1 ether}("");
        assertTrue(ok);
        assertEq(address(vault).balance, ETH_FUNDS + 1 ether);
    }

    // ------------------------------------------------------------------
    // Path 1: queued withdrawals
    // ------------------------------------------------------------------

    function test_QueuedWithdrawal_Eth_ExecutesAfterDelay() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 10 ether);

        TimeVault.Operation memory op = vault.getOperation(id);
        assertEq(uint8(op.status), uint8(TimeVault.OpStatus.Pending));
        assertEq(op.readyAt, block.timestamp + DELAY);
        assertFalse(vault.isExecutable(id));

        vm.warp(block.timestamp + DELAY);
        assertTrue(vault.isExecutable(id));
        vm.prank(owner);
        vault.execute(id);

        assertEq(friend.balance, 10 ether);
        assertEq(address(vault).balance, ETH_FUNDS - 10 ether);
        assertEq(uint8(vault.getOperation(id).status), uint8(TimeVault.OpStatus.Executed));
    }

    function test_QueuedWithdrawal_Erc20_ExecutesAfterDelay() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(address(token), friend, 250e18);
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vault.execute(id);
        assertEq(token.balanceOf(friend), 250e18);
        assertEq(token.balanceOf(address(vault)), TOKEN_FUNDS - 250e18);
    }

    function test_Execute_RevertsBeforeDelay() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        uint64 readyAt = uint64(block.timestamp) + DELAY;

        vm.warp(readyAt - 1);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.OpNotReady.selector, id, readyAt));
        vm.prank(owner);
        vault.execute(id);
    }

    function test_Execute_RevertsAfterGracePeriod() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);

        vm.warp(block.timestamp + DELAY + vault.GRACE_PERIOD() + 1);
        assertFalse(vault.isExecutable(id));
        vm.expectRevert(abi.encodeWithSelector(TimeVault.OpExpired.selector, id));
        vm.prank(owner);
        vault.execute(id);
    }

    function test_Execute_RevertsOnSecondAttempt() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.warp(block.timestamp + DELAY);
        vm.startPrank(owner);
        vault.execute(id);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.OpNotPending.selector, id));
        vault.execute(id);
        vm.stopPrank();
        assertEq(friend.balance, 1 ether);
    }

    function test_Execute_RevertsForUnknownOperation() public {
        vm.expectRevert(abi.encodeWithSelector(TimeVault.OpNotPending.selector, 999));
        vm.prank(owner);
        vault.execute(999);
    }

    function test_OwnerOnlyFunctions_RejectOthers() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.warp(block.timestamp + DELAY);

        address[2] memory callers = [guardian, stranger];
        for (uint256 i = 0; i < callers.length; ++i) {
            vm.startPrank(callers[i]);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.queueWithdrawal(ETH, callers[i], 1 ether);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.execute(id);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.withdrawInstant(ETH, callers[i], 1);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.queueRaiseLimit(ETH, 1 ether);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.queueLowerDelay(2 days);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.queueSetOwner(callers[i], ECDSA);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.queueSetGuardian(callers[i]);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.raiseDelay(10 days);
            vm.expectRevert(TimeVault.Unauthorized.selector);
            vault.lowerLimit(ETH, 0);
            vm.stopPrank();
        }
    }

    function test_QueueWithdrawal_ValidatesInput() public {
        vm.startPrank(owner);
        vm.expectRevert(TimeVault.ZeroAddress.selector);
        vault.queueWithdrawal(ETH, address(0), 1 ether);
        vm.expectRevert(TimeVault.ZeroAmount.selector);
        vault.queueWithdrawal(ETH, friend, 0);
        vm.stopPrank();
    }

    /// Executing succeeds exactly inside [readyAt, readyAt + GRACE_PERIOD].
    function testFuzz_Execute_OnlyInsideItsWindow(uint64 delay_, uint64 waited) public {
        delay_ = uint64(bound(delay_, vault.MIN_DELAY(), vault.MAX_DELAY()));
        waited = uint64(bound(waited, 0, 60 days));
        TimeVault v = _newVault(owner, guardian, recovery, delay_, 0, ECDSA);
        vm.deal(address(v), 1 ether);

        vm.prank(owner);
        uint256 id = v.queueWithdrawal(ETH, friend, 1 ether);
        vm.warp(block.timestamp + waited);

        bool inWindow = waited >= delay_ && waited <= uint256(delay_) + v.GRACE_PERIOD();
        assertEq(v.isExecutable(id), inWindow);
        vm.prank(owner);
        if (inWindow) {
            v.execute(id);
            assertEq(friend.balance, 1 ether);
        } else {
            vm.expectRevert();
            v.execute(id);
            assertEq(friend.balance, 0);
        }
    }

    // ------------------------------------------------------------------
    // Cancelling
    // ------------------------------------------------------------------

    function test_Cancel_ByGuardian_BlocksExecution() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);

        vm.expectEmit(true, true, false, false, address(vault));
        emit TimeVault.OperationCancelled(id, guardian);
        vm.prank(guardian);
        vault.cancel(id);

        vm.warp(block.timestamp + DELAY);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.OpNotPending.selector, id));
        vm.prank(owner);
        vault.execute(id);
        assertEq(friend.balance, 0);
    }

    function test_Cancel_ByOwner() public {
        vm.startPrank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        vault.cancel(id);
        vm.stopPrank();
        assertEq(uint8(vault.getOperation(id).status), uint8(TimeVault.OpStatus.Cancelled));
    }

    function test_Cancel_RejectsStrangerAndNonPending() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);

        vm.expectRevert(TimeVault.Unauthorized.selector);
        vm.prank(stranger);
        vault.cancel(id);

        vm.startPrank(guardian);
        vault.cancel(id);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.OpNotPending.selector, id));
        vault.cancel(id);
        vm.stopPrank();
    }

    // ------------------------------------------------------------------
    // Path 2: instant withdrawals and the rate limit
    // ------------------------------------------------------------------

    function test_InstantWithdrawal_BlockedByDefault() public {
        vm.expectRevert(abi.encodeWithSelector(TimeVault.LimitExceeded.selector, 1, 0));
        vm.prank(owner);
        vault.withdrawInstant(ETH, friend, 1);
    }

    function test_RaiseLimit_MustWaitForDelay_ThenRefillsGradually() public {
        _raiseLimit(ETH, 2 ether);
        assertEq(vault.limitOf(ETH), 2 ether);
        assertEq(vault.availableInstant(ETH), 0, "a fresh limit starts empty");

        vm.warp(block.timestamp + 12 hours);
        assertEq(vault.availableInstant(ETH), 1 ether, "half the period refills half the limit");

        vm.prank(owner);
        vault.withdrawInstant(ETH, friend, 1 ether);
        assertEq(friend.balance, 1 ether);
        assertEq(vault.availableInstant(ETH), 0);

        vm.expectRevert(abi.encodeWithSelector(TimeVault.LimitExceeded.selector, 1, 0));
        vm.prank(owner);
        vault.withdrawInstant(ETH, friend, 1);

        vm.warp(block.timestamp + 10 days);
        assertEq(vault.availableInstant(ETH), 2 ether, "refill is capped at the limit");
    }

    function test_RaiseLimit_RejectsNonLoosening() public {
        _raiseLimit(ETH, 2 ether);
        vm.startPrank(owner);
        vm.expectRevert(TimeVault.NotALoosening.selector);
        vault.queueRaiseLimit(ETH, 2 ether);
        vm.expectRevert(TimeVault.NotALoosening.selector);
        vault.queueRaiseLimit(ETH, 1 ether);
        vm.stopPrank();
    }

    function test_LowerLimit_AppliesAtOnce_AndClipsAvailable() public {
        _raiseLimit(ETH, 2 ether);
        vm.warp(block.timestamp + 1 days);
        assertEq(vault.availableInstant(ETH), 2 ether);

        vm.startPrank(owner);
        vault.lowerLimit(ETH, 0.5 ether);
        assertEq(vault.limitOf(ETH), 0.5 ether);
        assertEq(vault.availableInstant(ETH), 0.5 ether);

        vm.expectRevert(TimeVault.NotATightening.selector);
        vault.lowerLimit(ETH, 0.5 ether);
        vm.expectRevert(TimeVault.NotATightening.selector);
        vault.lowerLimit(ETH, 1 ether);
        vm.stopPrank();
    }

    function test_Limits_ArePerToken() public {
        _raiseLimit(address(token), 100e18);
        vm.warp(block.timestamp + 1 days);
        assertEq(vault.availableInstant(address(token)), 100e18);
        assertEq(vault.availableInstant(ETH), 0);

        vm.prank(owner);
        vault.withdrawInstant(address(token), friend, 100e18);
        assertEq(token.balanceOf(friend), 100e18);
    }

    function test_InstantWithdrawal_ValidatesInput() public {
        _raiseLimit(ETH, 1 ether);
        vm.warp(block.timestamp + 1 days);
        vm.startPrank(owner);
        vm.expectRevert(TimeVault.ZeroAddress.selector);
        vault.withdrawInstant(ETH, address(0), 1);
        vm.expectRevert(TimeVault.ZeroAmount.selector);
        vault.withdrawInstant(ETH, friend, 0);
        vm.stopPrank();
    }

    /// However the owner times its calls, instant outflow since the limit became active never
    /// exceeds limit * elapsed / LIMIT_PERIOD (the bucket starts empty).
    function testFuzz_InstantWithdrawals_NeverBeatTheRateLimit(
        uint256 limit,
        uint256[8] memory waits,
        uint256[8] memory asks
    ) public {
        limit = bound(limit, 1, 50 ether);
        // Enough ether that the rate limit, not the balance, is what stops a withdrawal.
        vm.deal(address(vault), limit * 40);
        _raiseLimit(ETH, limit);
        uint256 start = block.timestamp;
        uint256 taken;

        for (uint256 i = 0; i < waits.length; ++i) {
            vm.warp(block.timestamp + bound(waits[i], 0, 3 days));
            uint256 available = vault.availableInstant(ETH);
            uint256 ask = bound(asks[i], 0, limit * 2);

            vm.prank(owner);
            if (ask == 0 || ask > available) {
                vm.expectRevert();
                vault.withdrawInstant(ETH, friend, ask);
            } else {
                vault.withdrawInstant(ETH, friend, ask);
                taken += ask;
            }
            assertLe(taken, limit * (block.timestamp - start) / vault.LIMIT_PERIOD(), "rate limit beaten");
            assertLe(vault.availableInstant(ETH), limit, "available above limit");
        }
        assertEq(friend.balance, taken);
    }

    /// A limit near the top of uint256 must not overflow the refill arithmetic.
    function test_HugeLimit_DoesNotOverflow() public {
        _raiseLimit(address(token), type(uint256).max);
        vm.warp(block.timestamp + 12 hours);
        assertEq(vault.availableInstant(address(token)), type(uint256).max / 2);
        vm.prank(owner);
        vault.withdrawInstant(address(token), friend, TOKEN_FUNDS);
        vm.warp(block.timestamp + 23 hours);
        assertEq(vault.availableInstant(address(token)), type(uint256).max);
    }

    // ------------------------------------------------------------------
    // Asymmetric timelock on configuration
    // ------------------------------------------------------------------

    function test_RaiseDelay_AppliesAtOnce() public {
        vm.startPrank(owner);
        vault.raiseDelay(10 days);
        assertEq(vault.delay(), 10 days);

        vm.expectRevert(TimeVault.NotATightening.selector);
        vault.raiseDelay(10 days);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.DelayOutOfBounds.selector, uint64(31 days)));
        vault.raiseDelay(31 days);
        vm.stopPrank();
    }

    function test_RaiseDelay_DoesNotMovePendingOperations() public {
        vm.startPrank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        uint64 readyAt = vault.getOperation(id).readyAt;
        vault.raiseDelay(10 days);
        vm.stopPrank();
        assertEq(vault.getOperation(id).readyAt, readyAt);
    }

    function test_LowerDelay_MustWaitForTheCurrentDelay() public {
        vm.startPrank(owner);
        vm.expectRevert(TimeVault.NotALoosening.selector);
        vault.queueLowerDelay(DELAY);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.DelayOutOfBounds.selector, uint64(48 hours - 1)));
        vault.queueLowerDelay(48 hours - 1);

        uint256 id = vault.queueLowerDelay(2 days);
        assertEq(vault.delay(), DELAY, "delay unchanged until executed");

        // A withdrawal queued in the meantime still gets the old, longer delay.
        uint256 wid = vault.queueWithdrawal(ETH, friend, 1 ether);
        assertEq(vault.getOperation(wid).readyAt, block.timestamp + DELAY);

        vm.warp(block.timestamp + DELAY);
        vault.execute(id);
        assertEq(vault.delay(), 2 days);
        vm.stopPrank();
    }

    function test_SetOwner_AfterDelay() public {
        address newOwner = makeAddr("newOwner");
        vm.prank(owner);
        uint256 id = vault.queueSetOwner(newOwner, ECDSA);
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vault.execute(id);

        assertEq(vault.owner(), newOwner);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vm.prank(owner);
        vault.queueWithdrawal(ETH, owner, 1 ether);
    }

    /// v0.2 (F7): a guardian change waits at least seven days and the guardian cannot veto it,
    /// so a stolen guardian key cannot hold the vault hostage.
    function test_SetGuardian_WaitsSevenDays_AndGuardianCannotVeto() public {
        address newGuardian = makeAddr("newGuardian");
        vm.prank(owner);
        uint256 id = vault.queueSetGuardian(newGuardian);
        assertEq(vault.getOperation(id).readyAt, block.timestamp + 7 days, "longer than the 3-day delay");

        vm.prank(guardian);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vault.cancel(id);

        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                TimeVault.OpNotReady.selector, id, uint64(block.timestamp - DELAY + 7 days)
            )
        );
        vault.execute(id);

        vm.warp(block.timestamp + 7 days - DELAY);
        vm.prank(owner);
        vault.execute(id);
        assertEq(vault.guardian(), newGuardian);

        vm.expectRevert(TimeVault.Unauthorized.selector);
        vm.prank(guardian);
        vault.panic();
    }

    function test_RoleChanges_RejectInvalidCandidates() public {
        vm.startPrank(owner);
        vm.expectRevert(TimeVault.ZeroAddress.selector);
        vault.queueSetOwner(address(0), ECDSA);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        vault.queueSetOwner(guardian, ECDSA);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        vault.queueSetOwner(recovery, ECDSA);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        vault.queueSetOwner(address(vault), ECDSA);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        vault.queueSetGuardian(owner);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        vault.queueSetGuardian(recovery);
        vm.stopPrank();
    }

    /// Two queued role changes that are each valid alone must not leave owner == guardian.
    function test_RoleChanges_AreRecheckedAtExecution() public {
        address shared = makeAddr("shared");
        vm.startPrank(owner);
        uint256 setGuardian = vault.queueSetGuardian(shared);
        uint256 setOwner = vault.queueSetOwner(shared, ECDSA);
        vm.warp(block.timestamp + 7 days);
        vault.execute(setGuardian);
        vm.expectRevert(TimeVault.InvalidRole.selector);
        vault.execute(setOwner);
        vm.stopPrank();
        assertEq(vault.owner(), owner);
        assertEq(vault.guardian(), shared);
    }

    // ------------------------------------------------------------------
    // Path 3: panic and sweep
    // ------------------------------------------------------------------

    function test_Panic_ByGuardian_FreezesOwner_AndSweepGoesToRecovery() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);

        vm.expectEmit(true, false, false, false, address(vault));
        emit TimeVault.Panicked(guardian);
        vm.prank(guardian);
        vault.panic();
        assertTrue(vault.panicked());

        vm.warp(block.timestamp + DELAY);
        assertFalse(vault.isExecutable(id));
        vm.startPrank(owner);
        vm.expectRevert(TimeVault.VaultPanicked.selector);
        vault.execute(id);
        vm.expectRevert(TimeVault.VaultPanicked.selector);
        vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.expectRevert(TimeVault.VaultPanicked.selector);
        vault.withdrawInstant(ETH, friend, 1);
        vm.expectRevert(TimeVault.VaultPanicked.selector);
        vault.queueSetOwner(stranger, ECDSA);
        vm.stopPrank();

        _sweepAll(stranger);
        assertEq(recovery.balance, ETH_FUNDS);
        assertEq(token.balanceOf(recovery), TOKEN_FUNDS);
        assertEq(address(vault).balance, 0);
        assertEq(token.balanceOf(address(vault)), 0);
    }

    function test_Panic_ByOwner() public {
        vm.prank(owner);
        vault.panic();
        assertTrue(vault.panicked());
    }

    function test_Panic_RejectsStranger_AndSecondPanic() public {
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vm.prank(stranger);
        vault.panic();

        vm.startPrank(guardian);
        vault.panic();
        vm.expectRevert(TimeVault.AlreadyPanicked.selector);
        vault.panic();
        vm.stopPrank();
    }

    function test_PanicWithSecret_AnyoneCanRelay() public {
        vm.expectRevert(TimeVault.BadSecret.selector);
        vm.prank(stranger);
        vault.panicWithSecret(keccak256("wrong"));
        assertFalse(vault.panicked());

        vm.prank(stranger);
        vault.panicWithSecret(SECRET);
        assertTrue(vault.panicked());
    }

    function test_PanicWithSecret_DisabledWhenHashIsZero() public {
        TimeVault v = _newVault(owner, guardian, recovery, DELAY, bytes32(0), ECDSA);
        vm.expectRevert(TimeVault.BadSecret.selector);
        v.panicWithSecret(bytes32(0));
        vm.expectRevert(TimeVault.BadSecret.selector);
        v.panicWithSecret(SECRET);
    }

    function test_Sweep_RevertsBeforePanic() public {
        address[] memory assets = new address[](1);
        assets[0] = ETH;
        vm.expectRevert(TimeVault.NotPanicked.selector);
        vault.sweep(assets);
    }

    function test_Sweep_ForwardsLateDeposits() public {
        vm.prank(guardian);
        vault.panic();
        _sweepAll(stranger);

        vm.deal(address(vault), 3 ether);
        token.mint(address(vault), 5e18);
        _sweepAll(stranger);
        assertEq(recovery.balance, ETH_FUNDS + 3 ether);
        assertEq(token.balanceOf(recovery), TOKEN_FUNDS + 5e18);
    }

    /// Sweeping an empty balance is a no-op, not an error, so a keeper can sweep a fixed list.
    function test_Sweep_SkipsEmptyBalances() public {
        vm.prank(guardian);
        vault.panic();
        _sweepAll(stranger);
        vm.recordLogs();
        _sweepAll(stranger);
        assertEq(vm.getRecordedLogs().length, 0, "nothing to sweep, no Swept event");
        assertEq(recovery.balance, ETH_FUNDS);
        assertEq(token.balanceOf(recovery), TOKEN_FUNDS);
    }

    // ------------------------------------------------------------------
    // Reentrancy
    // ------------------------------------------------------------------

    /// The owner is a contract that tries to withdraw again while it is being paid.
    function test_Reentrancy_InstantWithdrawalCannotBeNested() public {
        ReentrantCaller evil = new ReentrantCaller();
        TimeVault v = _newVault(address(evil), guardian, recovery, DELAY, 0, ECDSA);
        vm.deal(address(v), 10 ether);

        (bool queued, bytes memory ret) =
            evil.call(address(v), abi.encodeCall(TimeVault.queueRaiseLimit, (ETH, 2 ether)));
        assertTrue(queued);
        uint256 id = abi.decode(ret, (uint256));
        vm.warp(block.timestamp + DELAY);
        (bool executed,) = evil.call(address(v), abi.encodeCall(TimeVault.execute, (id)));
        assertTrue(executed);
        vm.warp(block.timestamp + 1 days);

        // Without reentry the payment works.
        (bool plain,) =
            evil.call(address(v), abi.encodeCall(TimeVault.withdrawInstant, (ETH, address(evil), 0.5 ether)));
        assertTrue(plain);

        // With reentry armed, the nested call hits the guard and the whole withdrawal reverts.
        evil.arm(address(v), abi.encodeCall(TimeVault.withdrawInstant, (ETH, address(evil), 0.5 ether)));
        (bool nested, bytes memory err) =
            evil.call(address(v), abi.encodeCall(TimeVault.withdrawInstant, (ETH, address(evil), 0.5 ether)));
        assertFalse(nested);
        assertEq(bytes4(err), TimeVault.EthTransferFailed.selector);
        assertFalse(evil.reentrySucceeded());
        assertEq(address(evil).balance, 0.5 ether);
    }

    // ------------------------------------------------------------------
    // Attack scenarios
    // ------------------------------------------------------------------

    /// The owner key is stolen. With the default zero instant limit the thief gets nothing.
    function test_Scenario_StolenOwnerKey_ThiefGetsNothing() public {
        // The thief queues a full drain and tries to switch the delay off.
        vm.startPrank(owner);
        uint256 drainEth = vault.queueWithdrawal(ETH, attacker, ETH_FUNDS);
        uint256 drainToken = vault.queueWithdrawal(address(token), attacker, TOKEN_FUNDS);
        vault.queueLowerDelay(2 days);
        vault.queueSetGuardian(attacker);
        vm.expectRevert();
        vault.execute(drainEth);
        vm.expectRevert();
        vault.withdrawInstant(ETH, attacker, 1);
        vm.stopPrank();

        // The guardian sees the queued operations one day later, well inside the delay.
        vm.warp(block.timestamp + 1 days);
        vm.prank(guardian);
        vault.panic();
        _sweepAll(guardian);

        // Even after the delay has passed, nothing the thief queued can run.
        vm.warp(block.timestamp + DELAY);
        vm.startPrank(owner);
        vm.expectRevert(TimeVault.VaultPanicked.selector);
        vault.execute(drainEth);
        vm.expectRevert(TimeVault.VaultPanicked.selector);
        vault.execute(drainToken);
        vm.stopPrank();

        assertEq(attacker.balance, 0);
        assertEq(token.balanceOf(attacker), 0);
        assertEq(recovery.balance, ETH_FUNDS);
        assertEq(token.balanceOf(recovery), TOKEN_FUNDS);
    }

    /// With a non-zero instant limit the loss is bounded by the rate limit and the reaction time.
    function test_Scenario_StolenOwnerKey_LossBoundedByInstantLimit() public {
        _raiseLimit(ETH, 1 ether);
        vm.warp(block.timestamp + 1 days);

        // Theft begins. The thief drains the bucket as fast as it refills for 6 hours.
        vm.startPrank(owner);
        vault.withdrawInstant(ETH, attacker, 1 ether);
        vm.expectRevert();
        vault.withdrawInstant(ETH, attacker, 1);
        vm.warp(block.timestamp + 6 hours);
        vault.withdrawInstant(ETH, attacker, vault.availableInstant(ETH));
        vm.stopPrank();

        vm.prank(guardian);
        vault.panic();
        _sweepAll(guardian);

        // limit (full bucket) + limit * 6h / 24h
        assertEq(attacker.balance, 1.25 ether);
        assertEq(recovery.balance, ETH_FUNDS - 1.25 ether);
    }

    /// The guardian key is stolen. It cannot take funds; the worst case is a forced panic.
    function test_Scenario_StolenGuardianKey_CanOnlyDelayOrPanic() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);

        vm.startPrank(guardian);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vault.queueWithdrawal(ETH, attacker, 1 ether);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vault.withdrawInstant(ETH, attacker, 1);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vault.execute(id);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vault.queueSetOwner(attacker, ECDSA);
        vault.cancel(id); // griefing only
        vault.panic(); // sends the owner's funds to the owner's own recovery address
        vm.stopPrank();

        _sweepAll(guardian);
        assertEq(attacker.balance, 0);
        assertEq(recovery.balance, ETH_FUNDS);
    }

    /// A griefing guardian cancels every withdrawal. The owner is not held hostage: it can panic
    /// itself and collect the funds at the recovery address.
    function test_Scenario_GriefingGuardian_OwnerEscapesByPanic() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.prank(guardian);
        vault.cancel(id);

        vm.prank(owner);
        vault.panic();
        _sweepAll(owner);
        assertEq(recovery.balance, ETH_FUNDS);
    }

    /// v0.2 (F7): the owner can also get rid of a griefing guardian without retiring the vault.
    function test_Scenario_GriefingGuardian_OwnerReplacesIt() public {
        address freshGuardian = makeAddr("freshGuardian");
        vm.prank(owner);
        uint256 withdrawal = vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.prank(guardian);
        vault.cancel(withdrawal);

        vm.prank(owner);
        uint256 change = vault.queueSetGuardian(freshGuardian);
        vm.prank(guardian);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vault.cancel(change);

        vm.warp(block.timestamp + 7 days);
        vm.prank(owner);
        vault.execute(change);
        assertEq(vault.guardian(), freshGuardian);

        vm.prank(owner);
        withdrawal = vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.prank(guardian); // the old guardian has no power left
        vm.expectRevert(TimeVault.Unauthorized.selector);
        vault.cancel(withdrawal);
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vault.execute(withdrawal);
        assertEq(friend.balance, 1 ether);
    }

    /// Model of a future in which elliptic-curve keys can be forged: the attacker controls BOTH
    /// the owner and the guardian key. The hash-locked panic secret does not rely on signatures,
    /// so the real user can still pull the funds to the recovery address before the delay ends.
    function test_Scenario_BothKeysForged_HashSecretStillSaves() public {
        vm.prank(owner);
        uint256 drain = vault.queueWithdrawal(ETH, attacker, ETH_FUNDS);

        // The forged guardian will not cancel. The user reveals the secret through any relayer.
        vm.warp(block.timestamp + DELAY - 1);
        vm.prank(stranger);
        vault.panicWithSecret(SECRET);
        _sweepAll(stranger);

        vm.warp(block.timestamp + 1);
        vm.expectRevert(TimeVault.VaultPanicked.selector);
        vm.prank(owner);
        vault.execute(drain);

        assertEq(attacker.balance, 0);
        assertEq(recovery.balance, ETH_FUNDS);
    }

    // ------------------------------------------------------------------
    // v0.3: the vault follows its owner's signature scheme (I17)
    // ------------------------------------------------------------------

    /// A clock whose notice is too short for a migration at the longest delay is refused.
    function test_Clock_NoticeMustCoverTheLongestMigration() public {
        uint64 required = vault.MAX_DELAY() + vault.MIGRATION_SLACK();
        CryptoClock shortClock =
            new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, required - 1, _presets());
        vm.expectRevert(
            abi.encodeWithSelector(TimeVault.ClockNoticeTooShort.selector, required - 1, required)
        );
        new VaultFactory(shortClock);

        CryptoClock enough =
            new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, required, _presets());
        VaultFactory ok = new VaultFactory(enough);
        TimeVault v = ok.createVault(owner, guardian, recovery, DELAY, 0, ECDSA, 0);
        assertEq(address(v.cryptoClock()), address(enough));
    }

    function test_Clock_OwnerSchemeMustBeActiveAtDeployment() public {
        vm.expectRevert(abi.encodeWithSelector(TimeVault.SchemeNotActive.selector, LEAN_SPHINCS));
        _newVault(owner, guardian, recovery, DELAY, 0, LEAN_SPHINCS);
        _deprecateNow(ECDSA);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.SchemeNotActive.selector, ECDSA));
        _newVault(owner, guardian, recovery, DELAY, 0, ECDSA);
        TimeVault v = _newVault(owner, guardian, recovery, DELAY, 0, ML_DSA);
        assertEq(v.ownerScheme(), ML_DSA);
    }

    /// Deprecated: the instant path closes at once, the delayed path keeps working.
    function test_Deprecated_StopsInstantWithdrawalsOnly() public {
        _raiseLimit(ETH, 1 ether);
        _deprecateNow(ECDSA);
        assertEq(uint8(vault.ownerSchemeStatus()), uint8(CryptoClock.Status.Deprecated));

        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.SchemeDeprecated.selector, ECDSA));
        vault.withdrawInstant(ETH, friend, 1);

        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vault.execute(id);
        assertEq(friend.balance, 1 ether);
    }

    /// The way out: move the owner to a key on an Active scheme, through the delay.
    function test_Deprecated_OwnerMigratesToAPostQuantumKey() public {
        address pqOwner = makeAddr("pqOwner");
        _raiseLimit(ETH, 1 ether);
        _deprecateNow(ECDSA);

        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.SchemeNotActive.selector, ECDSA));
        vault.queueSetOwner(pqOwner, ECDSA);
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.SchemeNotActive.selector, LEAN_SPHINCS));
        vault.queueSetOwner(pqOwner, LEAN_SPHINCS);

        vm.prank(owner);
        uint256 id = vault.queueSetOwner(pqOwner, ML_DSA);
        assertEq(vault.getOperation(id).scheme, ML_DSA);
        vm.warp(block.timestamp + DELAY);
        vm.expectEmit(true, false, false, false, address(vault));
        emit TimeVault.OwnerSchemeChanged(ML_DSA);
        vm.prank(owner);
        vault.execute(id);

        assertEq(vault.owner(), pqOwner);
        assertEq(vault.ownerScheme(), ML_DSA);
        assertEq(uint8(vault.ownerSchemeStatus()), uint8(CryptoClock.Status.Active));
        vm.prank(pqOwner);
        vault.withdrawInstant(ETH, friend, 1 ether);
        assertEq(friend.balance, 1 ether);
    }

    /// The target scheme is checked again when the migration lands.
    function test_Migration_RecheckedAtExecution() public {
        address pqOwner = makeAddr("pqOwner");
        vm.prank(owner);
        uint256 id = vault.queueSetOwner(pqOwner, ML_DSA);
        _deprecateNow(ML_DSA); // say, a lattice attack becomes practical meanwhile
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(TimeVault.SchemeNotActive.selector, ML_DSA));
        vault.execute(id);
    }

    /// Disallowed: every owner power stops, including operations queued earlier.
    function test_Disallowed_StopsEveryOwnerPower() public {
        _raiseLimit(ETH, 1 ether);
        vm.prank(owner);
        uint256 pending = vault.queueWithdrawal(ETH, friend, 1 ether);
        _deprecateNow(ECDSA);
        vm.warp(block.timestamp + CLOCK_NOTICE);
        assertEq(uint8(vault.ownerSchemeStatus()), uint8(CryptoClock.Status.Disallowed));

        bytes[] memory calls = new bytes[](9);
        calls[0] = abi.encodeCall(TimeVault.withdrawInstant, (ETH, friend, 1));
        calls[1] = abi.encodeCall(TimeVault.lowerLimit, (ETH, 0));
        calls[2] = abi.encodeCall(TimeVault.raiseDelay, (DELAY + 1));
        calls[3] = abi.encodeCall(TimeVault.queueWithdrawal, (ETH, friend, 1));
        calls[4] = abi.encodeCall(TimeVault.queueRaiseLimit, (ETH, 2 ether));
        calls[5] = abi.encodeCall(TimeVault.queueLowerDelay, (vault.MIN_DELAY()));
        calls[6] = abi.encodeCall(TimeVault.queueSetOwner, (makeAddr("pqOwner"), ML_DSA));
        calls[7] = abi.encodeCall(TimeVault.queueSetGuardian, (makeAddr("newGuardian")));
        calls[8] = abi.encodeCall(TimeVault.execute, (pending));
        for (uint256 i = 0; i < calls.length; ++i) {
            vm.prank(owner);
            (bool ok, bytes memory ret) = address(vault).call(calls[i]);
            assertFalse(ok);
            assertEq(ret, abi.encodeWithSelector(TimeVault.SchemeDisallowed.selector, ECDSA));
        }
        assertEq(friend.balance, 0);
    }

    /// Safety-only powers skip the scheme check: funds can still reach the recovery address.
    function test_Disallowed_SafetyPowersStillWork() public {
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, attacker, 1 ether);
        _deprecateNow(ECDSA);
        vm.warp(block.timestamp + CLOCK_NOTICE);

        vm.prank(owner);
        vault.cancel(id);
        vm.prank(stranger);
        vault.panicWithSecret(SECRET);
        _sweepAll(stranger);
        assertEq(recovery.balance, ETH_FUNDS);
        assertEq(attacker.balance, 0);
    }

    /// I17 clock budget: warned at the shortest notice, a vault at the longest delay that reacts
    /// within MIGRATION_SLACK still finishes its migration before the disallow date.
    function test_Migration_FitsInsideTheNoticeAtMaxDelay() public {
        address pqOwner = makeAddr("pqOwner");
        uint64 maxDelay = vault.MAX_DELAY();
        uint64 slack = vault.MIGRATION_SLACK();
        vm.prank(owner);
        vault.raiseDelay(maxDelay);
        uint64 warnedAt = uint64(block.timestamp);
        _deprecateNow(ECDSA);

        vm.warp(warnedAt + slack);
        vm.prank(owner);
        uint256 id = vault.queueSetOwner(pqOwner, ML_DSA);
        vm.warp(block.timestamp + maxDelay);
        assertLt(block.timestamp, warnedAt + CLOCK_NOTICE, "still before the disallow date");
        vm.prank(owner);
        vault.execute(id);
        assertEq(vault.owner(), pqOwner);

        vm.warp(warnedAt + CLOCK_NOTICE);
        assertEq(uint8(clock.statusOf(ECDSA)), uint8(CryptoClock.Status.Disallowed));
        assertEq(uint8(vault.ownerSchemeStatus()), uint8(CryptoClock.Status.Active));
    }

    /// ECDSA is broken outright: the thief can sign as the owner. Deprecation closes the instant
    /// path, the delay gives the guardian time to cancel, and the hash-based secret ends it.
    function test_Scenario_EcdsaBroken_DelayIsTheShield() public {
        _raiseLimit(ETH, 5 ether);
        _deprecateNow(ECDSA);

        vm.startPrank(owner); // the thief, with a forged owner signature
        vm.expectRevert(abi.encodeWithSelector(TimeVault.SchemeDeprecated.selector, ECDSA));
        vault.withdrawInstant(ETH, attacker, 5 ether);
        uint256 drain = vault.queueWithdrawal(ETH, attacker, ETH_FUNDS);
        uint256 takeover = vault.queueSetOwner(attacker, ML_DSA);
        vm.stopPrank();

        vm.startPrank(guardian);
        vault.cancel(drain);
        vault.cancel(takeover);
        vm.stopPrank();
        vm.prank(stranger);
        vault.panicWithSecret(SECRET);
        _sweepAll(stranger);
        assertEq(attacker.balance, 0);
        assertEq(recovery.balance, ETH_FUNDS);
    }

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------

    function _raiseLimit(address asset, uint256 newLimit) internal {
        vm.prank(owner);
        uint256 id = vault.queueRaiseLimit(asset, newLimit);
        vm.warp(block.timestamp + vault.delay());
        vm.prank(owner);
        vault.execute(id);
    }

    function _sweepAll(address caller) internal {
        address[] memory assets = new address[](2);
        assets[0] = ETH;
        assets[1] = address(token);
        vm.prank(caller);
        vault.sweep(assets);
    }
}
