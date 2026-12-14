// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {ChronoScheduler} from "../../src/ChronoScheduler.sol";
import {MockERC20} from "../mocks/MockERC20.sol";

/// @dev Random sequences of scheduling, executing, cancelling and fee withdrawals, with its own
///      books of every wei that entered or left the scheduler.
contract SchedulerHandler is Test {
    address internal constant ETH = address(0);

    ChronoScheduler public immutable scheduler;
    MockERC20 public immutable token;
    address public immutable payer;
    address public immutable payee;
    address public immutable keeper;

    uint256 public currentTime;
    uint256 public paidIn;
    uint256 public paidToPayee;
    uint256 public tipsPaid;
    uint256 public refunded;
    uint256 public executedOutsideWindow;

    constructor(
        ChronoScheduler scheduler_,
        MockERC20 token_,
        address payer_,
        address payee_,
        address keeper_
    ) {
        scheduler = scheduler_;
        token = token_;
        payer = payer_;
        payee = payee_;
        keeper = keeper_;
        currentTime = block.timestamp;
    }

    modifier useClock() {
        vm.warp(currentTime);
        _;
    }

    function warp(uint256 dt) external useClock {
        currentTime += bound(dt, 0, 3 days);
        vm.warp(currentTime);
    }

    function schedule(bool useToken, uint256 amount, uint256 lead, uint256 window, uint256 tip)
        external
        useClock
    {
        amount = bound(amount, 1, 5 ether);
        tip = bound(tip, 0, 0.05 ether);
        uint64 notBefore = uint64(currentTime + bound(lead, 1, 10 days));
        uint64 win = uint64(bound(window, scheduler.MIN_WINDOW(), 5 days));
        address asset = useToken ? address(token) : ETH;

        uint256 value = scheduler.requiredValue(asset, amount, tip, 1);
        vm.deal(payer, payer.balance + value);
        vm.prank(payer);
        scheduler.schedule{value: value}(asset, payee, amount, notBefore, win, tip);
        paidIn += value;
    }

    function scheduleSeries(uint256 amount, uint256 count, uint256 interval, uint256 tip) external useClock {
        amount = bound(amount, 1, 1 ether);
        count = bound(count, 1, 6);
        tip = bound(tip, 0, 0.05 ether);
        uint64 gap = uint64(bound(interval, 1 hours, 4 days));

        uint256 value = scheduler.requiredValue(ETH, amount, tip, count);
        vm.deal(payer, payer.balance + value);
        vm.prank(payer);
        scheduler.scheduleSeries{value: value}(
            ETH, payee, amount, uint64(currentTime + 1 hours), gap, count, 2 hours, tip
        );
        paidIn += value;
    }

    function execute(uint256 seed) external useClock {
        uint256 total = scheduler.nextJobId();
        if (total == 0) return;
        uint256 jobId = seed % total;
        ChronoScheduler.Job memory job = scheduler.getJob(jobId);

        vm.prank(keeper);
        try scheduler.execute(jobId) {
            if (job.token == ETH) paidToPayee += job.amount;
            tipsPaid += job.tip;
            if (currentTime < job.notBefore || currentTime > job.notAfter) ++executedOutsideWindow;
        } catch {}
    }

    function cancel(uint256 seed) external useClock {
        uint256 total = scheduler.nextJobId();
        if (total == 0) return;
        uint256 jobId = seed % total;
        uint256 escrow = scheduler.escrowOf(jobId);

        vm.prank(payer);
        try scheduler.cancel(jobId) {
            refunded += escrow;
        } catch {}
    }

    function withdrawFees() external useClock {
        try scheduler.withdrawFees() {} catch {}
    }
}

contract ChronoSchedulerInvariantTest is Test {
    uint256 internal constant FEE = 0.001 ether;

    ChronoScheduler internal scheduler;
    MockERC20 internal token;
    SchedulerHandler internal handler;
    address internal payer = makeAddr("payer");
    address internal payee = makeAddr("payee");
    address internal keeper = makeAddr("keeper");
    address internal treasury = makeAddr("treasury");

    function setUp() public {
        vm.warp(1_800_000_000);
        token = new MockERC20();
        scheduler = new ChronoScheduler(treasury, FEE);
        token.mint(payer, 1_000_000 ether);
        vm.prank(payer);
        token.approve(address(scheduler), type(uint256).max);

        handler = new SchedulerHandler(scheduler, token, payer, payee, keeper);
        targetContract(address(handler));
    }

    /// The scheduler holds exactly the escrow of its pending jobs plus fees not yet withdrawn.
    function invariant_BalanceEqualsEscrowPlusFees() public view {
        uint256 escrow;
        uint256 total = scheduler.nextJobId();
        for (uint256 jobId = 0; jobId < total; ++jobId) {
            escrow += scheduler.escrowOf(jobId);
        }
        assertEq(address(scheduler).balance, escrow + scheduler.accruedFees());
    }

    /// Every wei paid in is in the contract or went to exactly one of: payee, keeper tips,
    /// payer refunds, the fee recipient.
    function invariant_EtherIsConserved() public view {
        assertEq(
            handler.paidIn(),
            address(scheduler).balance + handler.paidToPayee() + handler.tipsPaid() + handler.refunded()
                + treasury.balance
        );
        assertEq(payee.balance, handler.paidToPayee());
        assertEq(keeper.balance, handler.tipsPaid());
    }

    /// No job ever runs outside its window.
    function invariant_NoExecutionOutsideWindow() public view {
        assertEq(handler.executedOutsideWindow(), 0);
    }
}
