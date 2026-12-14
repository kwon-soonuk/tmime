// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {ChronoScheduler} from "../src/ChronoScheduler.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {RejectEther, ReentrantCaller} from "./mocks/Receivers.sol";

contract ChronoSchedulerTest is Test {
    ChronoScheduler internal scheduler;
    MockERC20 internal token;

    address internal payer = makeAddr("payer");
    address internal payee = makeAddr("payee");
    address internal keeper = makeAddr("keeper");
    address internal treasury = makeAddr("treasury");
    address internal attacker = makeAddr("attacker");
    address internal victim = makeAddr("victim");

    address internal constant ETH = address(0);
    uint256 internal constant FEE = 0.001 ether;
    uint256 internal constant TIP = 0.01 ether;
    uint64 internal constant WINDOW = 1 hours;
    uint64 internal start;

    function setUp() public {
        vm.warp(1_800_000_000);
        start = uint64(block.timestamp) + 7 days;
        token = new MockERC20();
        scheduler = new ChronoScheduler(treasury, FEE);
        vm.deal(payer, 100 ether);
        token.mint(payer, 1_000e18);
    }

    // ------------------------------------------------------------------
    // Construction
    // ------------------------------------------------------------------

    function test_Constructor_FeeNeedsRecipient() public {
        vm.expectRevert(ChronoScheduler.ZeroAddress.selector);
        new ChronoScheduler(address(0), 1);

        ChronoScheduler free = new ChronoScheduler(address(0), 0);
        assertEq(free.feePerJob(), 0);
        assertEq(free.requiredValue(ETH, 1 ether, TIP, 1), 1 ether + TIP);
    }

    // ------------------------------------------------------------------
    // Scheduling
    // ------------------------------------------------------------------

    function test_Schedule_Eth_EscrowsValue() public {
        uint256 required = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        assertEq(required, 1 ether + TIP + FEE);

        vm.expectEmit(true, true, true, true, address(scheduler));
        emit ChronoScheduler.JobScheduled(0, payer, payee, ETH, 1 ether, TIP, start, start + WINDOW);
        vm.prank(payer);
        uint256 id = scheduler.schedule{value: required}(ETH, payee, 1 ether, start, WINDOW, TIP);

        ChronoScheduler.Job memory job = scheduler.getJob(id);
        assertEq(job.payer, payer);
        assertEq(uint8(job.status), uint8(ChronoScheduler.JobStatus.Pending));
        assertEq(job.notBefore, start);
        assertEq(job.notAfter, start + WINDOW);
        assertEq(address(scheduler).balance, required);
        assertEq(scheduler.escrowOf(id), required);
        assertFalse(scheduler.isExecutable(id));
    }

    function test_Schedule_RevertsOnWrongValue() public {
        uint256 required = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        vm.startPrank(payer);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.WrongValue.selector, required - 1, required));
        scheduler.schedule{value: required - 1}(ETH, payee, 1 ether, start, WINDOW, TIP);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.WrongValue.selector, required + 1, required));
        scheduler.schedule{value: required + 1}(ETH, payee, 1 ether, start, WINDOW, TIP);
        vm.stopPrank();
    }

    function test_Schedule_ValidatesInput() public {
        uint256 value = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        uint64 nowTs = uint64(block.timestamp);
        vm.startPrank(payer);

        vm.expectRevert(ChronoScheduler.ZeroAddress.selector);
        scheduler.schedule{value: value}(ETH, address(0), 1 ether, start, WINDOW, TIP);
        vm.expectRevert(ChronoScheduler.InvalidRecipient.selector);
        scheduler.schedule{value: value}(ETH, address(scheduler), 1 ether, start, WINDOW, TIP);
        vm.expectRevert(ChronoScheduler.ZeroAmount.selector);
        scheduler.schedule{value: TIP + FEE}(ETH, payee, 0, start, WINDOW, TIP);

        vm.expectRevert(ChronoScheduler.InvalidWindow.selector);
        scheduler.schedule{value: value}(ETH, payee, 1 ether, start, 10 minutes - 1, TIP);
        vm.expectRevert(ChronoScheduler.InvalidWindow.selector);
        scheduler.schedule{value: value}(ETH, payee, 1 ether, start, 30 days + 1, TIP);

        vm.expectRevert(ChronoScheduler.InvalidStart.selector);
        scheduler.schedule{value: value}(ETH, payee, 1 ether, nowTs, WINDOW, TIP);
        vm.expectRevert(ChronoScheduler.InvalidStart.selector);
        scheduler.schedule{value: value}(ETH, payee, 1 ether, nowTs - 1, WINDOW, TIP);
        vm.expectRevert(ChronoScheduler.InvalidStart.selector);
        scheduler.schedule{value: value}(ETH, payee, 1 ether, nowTs + 1825 days + 1, WINDOW, TIP);

        vm.stopPrank();
    }

    // ------------------------------------------------------------------
    // Execution
    // ------------------------------------------------------------------

    function test_Execute_Eth_PaysPayeeKeeperAndFee() public {
        uint256 id = _scheduleEth(1 ether);

        vm.warp(start);
        assertTrue(scheduler.isExecutable(id));
        vm.expectEmit(true, true, false, false, address(scheduler));
        emit ChronoScheduler.JobExecuted(id, keeper);
        vm.prank(keeper);
        scheduler.execute(id);

        assertEq(payee.balance, 1 ether);
        assertEq(keeper.balance, TIP);
        assertEq(scheduler.accruedFees(), FEE);
        assertEq(address(scheduler).balance, FEE);
        assertEq(scheduler.escrowOf(id), 0);
        assertEq(uint8(scheduler.getJob(id).status), uint8(ChronoScheduler.JobStatus.Executed));
    }

    function test_Execute_RevertsOutsideWindow() public {
        uint256 id = _scheduleEth(1 ether);

        vm.warp(start - 1);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.TooEarly.selector, id, start));
        vm.prank(keeper);
        scheduler.execute(id);

        vm.warp(start + WINDOW + 1);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.TooLate.selector, id, start + WINDOW));
        vm.prank(keeper);
        scheduler.execute(id);
        assertEq(payee.balance, 0);
    }

    function test_Execute_RevertsOnSecondAttemptAndUnknownJob() public {
        uint256 id = _scheduleEth(1 ether);
        vm.warp(start);
        vm.startPrank(keeper);
        scheduler.execute(id);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.JobNotPending.selector, id));
        scheduler.execute(id);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.JobNotPending.selector, 999));
        scheduler.execute(999);
        vm.stopPrank();
        assertEq(payee.balance, 1 ether);
    }

    function test_Execute_ZeroTip_PayerCanSelfExecute() public {
        uint256 value = scheduler.requiredValue(ETH, 1 ether, 0, 1);
        vm.startPrank(payer);
        uint256 id = scheduler.schedule{value: value}(ETH, payee, 1 ether, start, WINDOW, 0);
        vm.warp(start);
        scheduler.execute(id);
        vm.stopPrank();
        assertEq(payee.balance, 1 ether);
    }

    /// A job runs exactly inside [notBefore, notBefore + window], for any schedule.
    function testFuzz_Execute_OnlyInsideWindow(uint64 lead, uint64 window, uint64 waited) public {
        lead = uint64(bound(lead, 1, scheduler.MAX_HORIZON()));
        window = uint64(bound(window, scheduler.MIN_WINDOW(), scheduler.MAX_WINDOW()));
        waited = uint64(bound(waited, 0, uint256(lead) + window + 30 days));

        uint64 notBefore = uint64(block.timestamp) + lead;
        uint256 value = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        vm.prank(payer);
        uint256 id = scheduler.schedule{value: value}(ETH, payee, 1 ether, notBefore, window, TIP);

        vm.warp(block.timestamp + waited);
        bool inWindow = waited >= lead && waited <= uint256(lead) + window;
        assertEq(scheduler.isExecutable(id), inWindow);

        vm.prank(keeper);
        if (inWindow) {
            scheduler.execute(id);
            assertEq(payee.balance, 1 ether);
        } else {
            vm.expectRevert();
            scheduler.execute(id);
            assertEq(payee.balance, 0);
        }
    }

    // ------------------------------------------------------------------
    // ERC-20 jobs
    // ------------------------------------------------------------------

    function test_Erc20Job_PullsFromPayerAtExecution() public {
        uint256 id = _scheduleToken(50e18);
        assertEq(address(scheduler).balance, TIP + FEE, "only tip and fee are escrowed");
        assertEq(token.balanceOf(payer), 1_000e18, "tokens stay with the payer until execution");

        vm.prank(payer);
        token.approve(address(scheduler), 50e18);
        vm.warp(start);
        vm.prank(keeper);
        scheduler.execute(id);

        assertEq(token.balanceOf(payee), 50e18);
        assertEq(token.balanceOf(payer), 950e18);
        assertEq(keeper.balance, TIP);
    }

    function test_Erc20Job_WithoutAllowance_StaysPendingAndRefundable() public {
        uint256 id = _scheduleToken(50e18);
        vm.warp(start);

        vm.expectRevert();
        vm.prank(keeper);
        scheduler.execute(id);
        assertEq(uint8(scheduler.getJob(id).status), uint8(ChronoScheduler.JobStatus.Pending));
        assertEq(keeper.balance, 0);

        uint256 before = payer.balance;
        vm.prank(payer);
        scheduler.cancel(id);
        assertEq(payer.balance, before + TIP + FEE);
    }

    /// The classic shared-spender bug: a victim has approved the scheduler, and an attacker
    /// tries to schedule a transfer of the victim's tokens. The pull always comes from the
    /// job's creator, so the attacker can only spend its own (empty) balance.
    function test_Erc20Job_CannotSpendSomeoneElsesAllowance() public {
        token.mint(victim, 500e18);
        vm.prank(victim);
        token.approve(address(scheduler), type(uint256).max);

        vm.deal(attacker, 1 ether);
        uint256 value = scheduler.requiredValue(address(token), 500e18, TIP, 1);
        vm.prank(attacker);
        uint256 id = scheduler.schedule{value: value}(address(token), attacker, 500e18, start, WINDOW, TIP);

        vm.warp(start);
        vm.expectRevert();
        vm.prank(attacker);
        scheduler.execute(id);

        assertEq(token.balanceOf(victim), 500e18);
        assertEq(token.balanceOf(attacker), 0);
    }

    // ------------------------------------------------------------------
    // Cancelling
    // ------------------------------------------------------------------

    function test_Cancel_RefundsWholeEscrow() public {
        uint256 id = _scheduleEth(1 ether);
        uint256 before = payer.balance;

        vm.expectEmit(true, false, false, false, address(scheduler));
        emit ChronoScheduler.JobCancelled(id);
        vm.prank(payer);
        scheduler.cancel(id);

        assertEq(payer.balance, before + 1 ether + TIP + FEE);
        assertEq(address(scheduler).balance, 0);
        assertEq(scheduler.accruedFees(), 0, "a cancelled job pays no fee");

        vm.warp(start);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.JobNotPending.selector, id));
        vm.prank(keeper);
        scheduler.execute(id);
    }

    function test_Cancel_AfterExpiry_StillRefunds() public {
        uint256 id = _scheduleEth(1 ether);
        vm.warp(start + WINDOW + 30 days);
        uint256 before = payer.balance;
        vm.prank(payer);
        scheduler.cancel(id);
        assertEq(payer.balance, before + 1 ether + TIP + FEE);
    }

    function test_Cancel_OnlyPayer_AndOnlyPending() public {
        uint256 id = _scheduleEth(1 ether);
        vm.expectRevert(ChronoScheduler.NotPayer.selector);
        vm.prank(attacker);
        scheduler.cancel(id);

        vm.warp(start);
        vm.prank(keeper);
        scheduler.execute(id);
        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.JobNotPending.selector, id));
        vm.prank(payer);
        scheduler.cancel(id);
    }

    // ------------------------------------------------------------------
    // Series
    // ------------------------------------------------------------------

    function test_Series_CreatesIndependentJobs() public {
        uint64 interval = 30 days;
        uint256 value = scheduler.requiredValue(ETH, 1 ether, TIP, 12);
        vm.prank(payer);
        uint256 first =
            scheduler.scheduleSeries{value: value}(ETH, payee, 1 ether, start, interval, 12, WINDOW, TIP);

        assertEq(first, 0);
        assertEq(scheduler.nextJobId(), 12);
        assertEq(address(scheduler).balance, value);
        for (uint256 i = 0; i < 12; ++i) {
            ChronoScheduler.Job memory job = scheduler.getJob(first + i);
            assertEq(job.notBefore, start + interval * i);
            assertEq(job.notAfter, start + interval * i + WINDOW);
            assertEq(job.payer, payer);
        }

        // The third payment cannot run while only the first is due.
        vm.warp(start);
        vm.startPrank(keeper);
        scheduler.execute(first);
        vm.expectRevert();
        scheduler.execute(first + 2);
        vm.stopPrank();

        // A missed payment never fires late; later ones are unaffected.
        vm.warp(start + interval * 2);
        vm.startPrank(keeper);
        vm.expectRevert();
        scheduler.execute(first + 1);
        scheduler.execute(first + 2);
        vm.stopPrank();
        assertEq(payee.balance, 2 ether);
    }

    function test_Series_CancelMany_RefundsTheRest() public {
        uint256 value = scheduler.requiredValue(ETH, 1 ether, TIP, 3);
        vm.prank(payer);
        uint256 first =
            scheduler.scheduleSeries{value: value}(ETH, payee, 1 ether, start, 1 days, 3, WINDOW, TIP);

        vm.warp(start);
        vm.prank(keeper);
        scheduler.execute(first);

        uint256[] memory rest = new uint256[](2);
        rest[0] = first + 1;
        rest[1] = first + 2;
        uint256 before = payer.balance;
        vm.prank(payer);
        scheduler.cancelMany(rest);

        assertEq(payer.balance, before + 2 * (1 ether + TIP + FEE));
        assertEq(address(scheduler).balance, scheduler.accruedFees());
    }

    function test_Series_ValidatesInput() public {
        uint256 one = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        vm.startPrank(payer);

        vm.expectRevert(ChronoScheduler.InvalidSeries.selector);
        scheduler.scheduleSeries{value: 0}(ETH, payee, 1 ether, start, 1 days, 0, WINDOW, TIP);
        vm.expectRevert(ChronoScheduler.InvalidSeries.selector);
        scheduler.scheduleSeries{value: one * 61}(ETH, payee, 1 ether, start, 1 days, 61, WINDOW, TIP);
        vm.expectRevert(ChronoScheduler.InvalidSeries.selector);
        scheduler.scheduleSeries{value: one * 2}(ETH, payee, 1 ether, start, 0, 2, WINDOW, TIP);

        // The last job would land beyond the horizon.
        vm.expectRevert(ChronoScheduler.InvalidStart.selector);
        scheduler.scheduleSeries{value: one * 60}(ETH, payee, 1 ether, start, 31 days, 60, WINDOW, TIP);
        // An interval large enough to overflow uint64 is rejected, not wrapped.
        vm.expectRevert(ChronoScheduler.InvalidStart.selector);
        scheduler.scheduleSeries{value: one * 2}(ETH, payee, 1 ether, start, type(uint64).max, 2, WINDOW, TIP);

        vm.expectRevert(abi.encodeWithSelector(ChronoScheduler.WrongValue.selector, one, one * 2));
        scheduler.scheduleSeries{value: one}(ETH, payee, 1 ether, start, 1 days, 2, WINDOW, TIP);
        vm.stopPrank();
    }

    // ------------------------------------------------------------------
    // Fees
    // ------------------------------------------------------------------

    function test_WithdrawFees_SendsToRecipient() public {
        uint256 a = _scheduleEth(1 ether);
        uint256 b = _scheduleEth(2 ether);
        vm.warp(start);
        vm.startPrank(keeper);
        scheduler.execute(a);
        scheduler.execute(b);
        vm.stopPrank();

        vm.expectEmit(false, false, false, true, address(scheduler));
        emit ChronoScheduler.FeesWithdrawn(2 * FEE);
        vm.prank(attacker); // anyone may trigger it; the money still goes to the treasury
        scheduler.withdrawFees();

        assertEq(treasury.balance, 2 * FEE);
        assertEq(attacker.balance, 0);
        assertEq(scheduler.accruedFees(), 0);

        vm.expectRevert(ChronoScheduler.ZeroAmount.selector);
        scheduler.withdrawFees();
    }

    // ------------------------------------------------------------------
    // Hostile counterparties
    // ------------------------------------------------------------------

    function test_PayeeThatRejectsEther_JobStaysRefundable() public {
        RejectEther sink = new RejectEther();
        uint256 value = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        vm.prank(payer);
        uint256 id = scheduler.schedule{value: value}(ETH, address(sink), 1 ether, start, WINDOW, TIP);

        vm.warp(start);
        vm.expectRevert(ChronoScheduler.EthTransferFailed.selector);
        vm.prank(keeper);
        scheduler.execute(id);

        uint256 before = payer.balance;
        vm.prank(payer);
        scheduler.cancel(id);
        assertEq(payer.balance, before + value);
    }

    /// A payee that re-enters while being paid is rejected outright, so nothing can run or be
    /// observed in the middle of a payment. The failed payment leaves both jobs pending.
    function test_Reentrancy_NestedExecuteIsRejected() public {
        ReentrantCaller evil = new ReentrantCaller();
        uint256 value = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        vm.startPrank(payer);
        uint256 a = scheduler.schedule{value: value}(ETH, address(evil), 1 ether, start, WINDOW, TIP);
        uint256 b = scheduler.schedule{value: value}(ETH, address(evil), 1 ether, start, WINDOW, TIP);
        vm.stopPrank();

        evil.arm(address(scheduler), abi.encodeCall(ChronoScheduler.execute, (b)));
        vm.warp(start);
        vm.expectRevert(ChronoScheduler.EthTransferFailed.selector);
        vm.prank(keeper);
        scheduler.execute(a);

        assertEq(address(evil).balance, 0);
        assertEq(uint8(scheduler.getJob(a).status), uint8(ChronoScheduler.JobStatus.Pending));
        assertEq(uint8(scheduler.getJob(b).status), uint8(ChronoScheduler.JobStatus.Pending));
        assertEq(address(scheduler).balance, 2 * value);
    }

    /// A payer contract that re-enters `cancel` for the same job during its refund cannot be
    /// refunded twice: the escrow of the other pending job stays untouched.
    function test_Reentrancy_PayerCannotDoubleRefund() public {
        ReentrantCaller evil = new ReentrantCaller();
        uint256 value = scheduler.requiredValue(ETH, 1 ether, TIP, 1);
        vm.deal(address(evil), value);

        vm.prank(address(evil));
        uint256 mine = scheduler.schedule{value: value}(ETH, payee, 1 ether, start, WINDOW, TIP);
        uint256 someoneElses = _scheduleEth(1 ether);
        assertEq(address(scheduler).balance, 2 * value);

        evil.arm(address(scheduler), abi.encodeCall(ChronoScheduler.cancel, (mine)));
        (bool ok,) = evil.call(address(scheduler), abi.encodeCall(ChronoScheduler.cancel, (mine)));
        assertFalse(ok, "the nested cancel must make the outer refund fail");
        assertEq(address(evil).balance, 0);
        assertEq(address(scheduler).balance, 2 * value);

        // Disarmed, the payer gets exactly one refund and the other job's escrow remains.
        evil.arm(address(0), "");
        (ok,) = evil.call(address(scheduler), abi.encodeCall(ChronoScheduler.cancel, (mine)));
        assertTrue(ok);
        assertEq(address(evil).balance, value);
        assertEq(address(scheduler).balance, value);
        assertEq(scheduler.escrowOf(someoneElses), value);
    }

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------

    function _scheduleEth(uint256 amount) internal returns (uint256 id) {
        uint256 value = scheduler.requiredValue(ETH, amount, TIP, 1);
        vm.prank(payer);
        id = scheduler.schedule{value: value}(ETH, payee, amount, start, WINDOW, TIP);
    }

    function _scheduleToken(uint256 amount) internal returns (uint256 id) {
        uint256 value = scheduler.requiredValue(address(token), amount, TIP, 1);
        vm.prank(payer);
        id = scheduler.schedule{value: value}(address(token), payee, amount, start, WINDOW, TIP);
    }
}
