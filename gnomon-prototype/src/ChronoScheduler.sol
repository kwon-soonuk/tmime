// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title ChronoScheduler
/// @notice Payments that execute in a future time window. A payer registers a job now; once the
///         window opens, anyone (a "keeper") may execute it and earn the tip the payer attached.
///
/// Design choices:
///   - Typed jobs only. A job is "pay `amount` of `token` to `to`", never arbitrary calldata.
///     ERC-20 jobs pull from the payer's allowance at execution time, and the `from` side is
///     always the address that created the job, so nobody can schedule a pull from someone else.
///   - Every job has an expiry. A job that is not executed inside its window can only be
///     cancelled and refunded; it can never fire late.
///   - No owner, no admin, no upgrade path. The fee settings are fixed at deployment.
///   - A recurring payment is a series of independent one-shot jobs, each with its own escrow.
///
/// Accounting: the ether this contract holds is never less than the escrow of pending jobs plus
/// accrued fees, and is exactly equal unless someone force-sends ether to it (which only strands
/// the sender's own money).
///
/// @dev Prototype for learning and research. Not audited. Do not use with real funds.
contract ChronoScheduler is ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ------------------------------------------------------------------
    // Types
    // ------------------------------------------------------------------

    enum JobStatus {
        None,
        Pending,
        Executed,
        Cancelled
    }

    struct Job {
        address payer;
        JobStatus status;
        uint64 notBefore;
        uint64 notAfter;
        address token;
        address to;
        uint256 amount;
        uint256 tip;
    }

    // ------------------------------------------------------------------
    // Constants and immutables
    // ------------------------------------------------------------------

    /// @notice Sentinel address that stands for ether.
    address public constant ETH = address(0);
    /// @notice Shortest execution window, so keepers have a realistic chance to act.
    uint64 public constant MIN_WINDOW = 10 minutes;
    /// @notice Longest execution window.
    uint64 public constant MAX_WINDOW = 30 days;
    /// @notice How far ahead a job may be scheduled.
    uint64 public constant MAX_HORIZON = 1825 days;
    /// @notice Most jobs one `scheduleSeries` call may create.
    uint256 public constant MAX_SERIES = 60;

    /// @notice Receives protocol fees. Unused when `feePerJob` is zero.
    address public immutable feeRecipient;
    /// @notice Flat fee in wei, charged only when a job is executed. Cancelled jobs pay nothing.
    uint256 public immutable feePerJob;

    // ------------------------------------------------------------------
    // Storage
    // ------------------------------------------------------------------

    uint256 public nextJobId;
    /// @notice Fees collected from executed jobs and not yet withdrawn.
    uint256 public accruedFees;
    mapping(uint256 jobId => Job) private _jobs;

    // ------------------------------------------------------------------
    // Events and errors
    // ------------------------------------------------------------------

    event JobScheduled(
        uint256 indexed jobId,
        address indexed payer,
        address indexed to,
        address token,
        uint256 amount,
        uint256 tip,
        uint64 notBefore,
        uint64 notAfter
    );
    event JobExecuted(uint256 indexed jobId, address indexed keeper);
    event JobCancelled(uint256 indexed jobId);
    event FeesWithdrawn(uint256 amount);

    error ZeroAddress();
    error ZeroAmount();
    error InvalidRecipient();
    error InvalidWindow();
    error InvalidStart();
    error InvalidSeries();
    error WrongValue(uint256 sent, uint256 required);
    error JobNotPending(uint256 jobId);
    error TooEarly(uint256 jobId, uint64 notBefore);
    error TooLate(uint256 jobId, uint64 notAfter);
    error NotPayer();
    error EthTransferFailed();

    // ------------------------------------------------------------------
    // Construction
    // ------------------------------------------------------------------

    constructor(address feeRecipient_, uint256 feePerJob_) {
        if (feePerJob_ != 0 && feeRecipient_ == address(0)) revert ZeroAddress();
        feeRecipient = feeRecipient_;
        feePerJob = feePerJob_;
    }

    // ------------------------------------------------------------------
    // Scheduling
    // ------------------------------------------------------------------

    /// @notice Schedule one payment.
    /// @param token     `ETH` for ether, otherwise an ERC-20 the payer has approved to this contract.
    /// @param to        Recipient.
    /// @param amount    Amount to pay. Ether is escrowed now; ERC-20 is pulled at execution.
    /// @param notBefore Earliest execution time. Must be in the future.
    /// @param window    Length of the execution window that starts at `notBefore`.
    /// @param tip       Ether paid to whoever executes the job.
    /// @dev `msg.value` must equal `requiredValue(token, amount, tip, 1)` exactly.
    function schedule(address token, address to, uint256 amount, uint64 notBefore, uint64 window, uint256 tip)
        external
        payable
        returns (uint256 jobId)
    {
        _validate(to, amount, notBefore, window);
        uint256 required = _perJobValue(token, amount, tip);
        if (msg.value != required) revert WrongValue(msg.value, required);
        jobId = _create(token, to, amount, notBefore, window, tip);
    }

    /// @notice Schedule `count` equal payments, `interval` apart, as independent jobs with
    ///         consecutive ids starting at `firstJobId`.
    /// @dev `msg.value` must equal `requiredValue(token, amount, tip, count)` exactly.
    function scheduleSeries(
        address token,
        address to,
        uint256 amount,
        uint64 firstAt,
        uint64 interval,
        uint256 count,
        uint64 window,
        uint256 tip
    ) external payable returns (uint256 firstJobId) {
        if (count == 0 || count > MAX_SERIES || interval == 0) revert InvalidSeries();
        uint256 lastAt = uint256(firstAt) + uint256(interval) * (count - 1);
        if (lastAt > block.timestamp + MAX_HORIZON) revert InvalidStart();
        _validate(to, amount, firstAt, window);

        uint256 required = _perJobValue(token, amount, tip) * count;
        if (msg.value != required) revert WrongValue(msg.value, required);

        firstJobId = nextJobId;
        uint64 at = firstAt;
        for (uint256 i = 0; i < count; ++i) {
            _create(token, to, amount, at, window, tip);
            // Cannot overflow before the last job: `lastAt` was checked against the horizon above.
            if (i + 1 < count) at += interval;
        }
    }

    // ------------------------------------------------------------------
    // Execution and cancellation
    // ------------------------------------------------------------------

    /// @notice Execute a job inside its window. The caller receives the tip.
    /// @dev Reverts, leaving the job pending, if the payment itself fails (for example the payer
    ///      has revoked the ERC-20 allowance). Keepers should simulate before sending.
    function execute(uint256 jobId) external nonReentrant {
        Job storage job = _jobs[jobId];
        if (job.status != JobStatus.Pending) revert JobNotPending(jobId);
        if (block.timestamp < job.notBefore) revert TooEarly(jobId, job.notBefore);
        if (block.timestamp > job.notAfter) revert TooLate(jobId, job.notAfter);

        job.status = JobStatus.Executed;
        accruedFees += feePerJob;
        emit JobExecuted(jobId, msg.sender);

        if (job.token == ETH) {
            _sendEth(job.to, job.amount);
        } else {
            IERC20(job.token).safeTransferFrom(job.payer, job.to, job.amount);
        }
        if (job.tip != 0) _sendEth(msg.sender, job.tip);
    }

    /// @notice Cancel a pending job and refund its whole escrow. Only the payer may cancel, at
    ///         any time before execution, including after the window has closed.
    function cancel(uint256 jobId) external nonReentrant {
        _cancel(jobId);
    }

    /// @notice Cancel several of the caller's pending jobs in one transaction.
    function cancelMany(uint256[] calldata jobIds) external nonReentrant {
        for (uint256 i = 0; i < jobIds.length; ++i) {
            _cancel(jobIds[i]);
        }
    }

    /// @notice Send accrued fees to `feeRecipient`. Anyone may trigger the transfer.
    function withdrawFees() external nonReentrant {
        uint256 amount = accruedFees;
        if (amount == 0) revert ZeroAmount();
        accruedFees = 0;
        emit FeesWithdrawn(amount);
        _sendEth(feeRecipient, amount);
    }

    // ------------------------------------------------------------------
    // Views
    // ------------------------------------------------------------------

    function getJob(uint256 jobId) external view returns (Job memory) {
        return _jobs[jobId];
    }

    /// @notice True if `execute(jobId)` would pass its status and timing checks right now.
    function isExecutable(uint256 jobId) external view returns (bool) {
        Job storage job = _jobs[jobId];
        return job.status == JobStatus.Pending && block.timestamp >= job.notBefore
            && block.timestamp <= job.notAfter;
    }

    /// @notice Ether held in escrow for a job: zero unless the job is pending.
    function escrowOf(uint256 jobId) public view returns (uint256) {
        Job storage job = _jobs[jobId];
        if (job.status != JobStatus.Pending) return 0;
        return _perJobValue(job.token, job.amount, job.tip);
    }

    /// @notice Exact `msg.value` to send when scheduling `count` jobs with these parameters.
    function requiredValue(address token, uint256 amount, uint256 tip, uint256 count)
        external
        view
        returns (uint256)
    {
        return _perJobValue(token, amount, tip) * count;
    }

    // ------------------------------------------------------------------
    // Internals
    // ------------------------------------------------------------------

    function _validate(address to, uint256 amount, uint64 notBefore, uint64 window) private view {
        if (to == address(0)) revert ZeroAddress();
        // Paying this contract would strand ether outside any job's escrow.
        if (to == address(this)) revert InvalidRecipient();
        if (amount == 0) revert ZeroAmount();
        if (window < MIN_WINDOW || window > MAX_WINDOW) revert InvalidWindow();
        if (notBefore <= block.timestamp || notBefore > block.timestamp + MAX_HORIZON) revert InvalidStart();
    }

    function _create(address token, address to, uint256 amount, uint64 notBefore, uint64 window, uint256 tip)
        private
        returns (uint256 jobId)
    {
        jobId = nextJobId++;
        uint64 notAfter = notBefore + window;
        _jobs[jobId] = Job({
            payer: msg.sender,
            status: JobStatus.Pending,
            notBefore: notBefore,
            notAfter: notAfter,
            token: token,
            to: to,
            amount: amount,
            tip: tip
        });
        emit JobScheduled(jobId, msg.sender, to, token, amount, tip, notBefore, notAfter);
    }

    function _cancel(uint256 jobId) private {
        Job storage job = _jobs[jobId];
        if (job.status != JobStatus.Pending) revert JobNotPending(jobId);
        if (msg.sender != job.payer) revert NotPayer();

        uint256 refund = _perJobValue(job.token, job.amount, job.tip);
        job.status = JobStatus.Cancelled;
        emit JobCancelled(jobId);
        if (refund != 0) _sendEth(msg.sender, refund);
    }

    function _perJobValue(address token, uint256 amount, uint256 tip) private view returns (uint256) {
        return (token == ETH ? amount : 0) + tip + feePerJob;
    }

    function _sendEth(address to, uint256 amount) private {
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert EthTransferFailed();
    }
}
