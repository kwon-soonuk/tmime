// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {Lamport} from "./Lamport.sol";

/// @title GuardedBridge
/// @notice A miniature of Gnomon's L1 bridge escrow that carries the safety rules of litepaper
///         v0.2, which came out of the stress test of v0.
///
/// What it models. A rollup keeps users' ether in an L1 escrow and moves balances between users
/// when a validity proof is verified. Here the `verifier` address stands in for the proof system:
/// `settle` means "a proof said `from` paid `to`". A soundness bug is modelled as a verifier that
/// settles whatever it likes. Settled amounts mature before they can be withdrawn, so a forged
/// transfer that is caught in time can be rolled back.
///
/// The five invariants added by the stress test, and how this contract keeps them:
///   I8  Outflow cap. Ether leaves at most at `capBps` of the deposit ceiling per 24 hours, plus
///       a burst of one hour's worth. The rate is a fixed amount, not a share of current
///       liabilities: a share would shrink during a bank run (exits slow down exponentially) and
///       would grow when an attacker deposits capital. In Normal mode a withdrawal that asks for
///       more than is available trips the breaker (an automatic pause) instead of being paid.
///   I9  Pause budget. A pause lasts at most PAUSE_MAX, cannot be extended or chained, and
///       spends a pause credit that refills slowly. A pause that ends without a resume falls to
///       WithdrawOnly (fail-safe), never back to Normal (fail-open).
///   I10 Clock budget. Protective clocks (the governance timelock and transfer maturation) count
///       only unpaused time, and the constructor refuses a timelock shorter than the delays a
///       user can meet on the way out. Deposits stop at the ceiling, so the cap can always pay
///       out everything the escrow owes within the drain time the budget reserves.
///   I11 Narrow emergency lane. The council can pause, resume, roll back unmatured transfers and
///       switch to a verifier that governance registered through the timelock. It cannot install
///       new code or move funds anywhere except back to a voided transfer's sender.
///   I12 Admin keys post-quantum first. A council approval needs the member's ordinary key
///       (msg.sender) and a hash-based Lamport one-time signature, and the Lamport key rotates
///       on every use.
///
/// Modes:
///   Normal        everything works.
///   Paused        full stop: no deposits, settlements or withdrawals; protective clocks stop.
///   WithdrawOnly  exits only, within the cap; protective clocks run because users can act.
///
/// @dev Prototype for learning and research. Not audited. Do not use with real funds.
contract GuardedBridge is ReentrancyGuard {
    // ------------------------------------------------------------------
    // Types
    // ------------------------------------------------------------------

    enum Mode {
        Normal,
        Paused,
        WithdrawOnly
    }

    enum CouncilAction {
        Pause,
        Resume,
        Switch,
        Rollback
    }

    enum OpKind {
        RegisterVerifier,
        DeregisterVerifier,
        ActivateVerifier,
        Resume,
        ReplaceMember
    }

    enum OpStatus {
        None,
        Pending,
        Executed,
        Cancelled
    }

    enum TransferStatus {
        None,
        Pending,
        Finalized,
        Refunded
    }

    /// @notice Delays a user can meet between a bad upgrade being queued and their ether being
    ///         out. The timelock must cover all of them plus maturation and the time the cap
    ///         needs to let every depositor out.
    struct ClockBudget {
        uint64 detection;
        uint64 maxVaultDelay;
        uint64 forcedInclusion;
        uint64 proofPeriod;
    }

    /// @dev `readyAt` is measured on the active clock (unpaused seconds since deployment).
    struct Op {
        OpKind kind;
        OpStatus status;
        uint8 memberIndex;
        uint64 readyAt;
        address target;
        bytes32 pkHash;
    }

    /// @dev `maturesAt` is measured on the active clock.
    struct Transfer {
        address from;
        uint64 maturesAt;
        uint32 epoch;
        TransferStatus status;
        address to;
        uint256 amount;
    }

    // ------------------------------------------------------------------
    // Constants and immutables
    // ------------------------------------------------------------------

    uint256 public constant COUNCIL_SIZE = 9;
    uint256 public constant PAUSE_THRESHOLD = 3;
    uint256 public constant RESUME_THRESHOLD = 7;
    uint256 public constant SWITCH_THRESHOLD = 7;
    uint256 public constant ROLLBACK_THRESHOLD = 7;
    /// @notice Council approvals older than this no longer count: signatures have a clock too.
    uint64 public constant APPROVAL_TTL = 24 hours;
    /// @notice Longest single pause, in wall-clock time (a power clock).
    uint64 public constant PAUSE_MAX = 72 hours;
    /// @notice Pause credit: at most this much paused time can be banked ...
    uint64 public constant PAUSE_CREDIT_MAX = 72 hours;
    /// @notice ... and it refills by PAUSE_CREDIT_MAX over this period while not paused.
    uint64 public constant PAUSE_CREDIT_PERIOD = 30 days;
    /// @notice Settled amounts become withdrawable after this much active time.
    uint64 public constant MATURATION = 24 hours;
    uint64 public constant CAP_PERIOD = 1 days;
    /// @notice The outflow bucket holds at most this much time's worth of the cap.
    uint64 public constant BURST_WINDOW = 1 hours;
    /// @notice A ready governance operation expires after this much further active time.
    uint64 public constant OP_GRACE = 7 days;
    uint64 public constant MAX_TIMELOCK = 90 days;
    uint256 public constant BPS = 10_000;
    bytes32 public constant APPROVAL_TYPEHASH = keccak256(
        "GnomonCouncilApproval(uint256 chainId,address bridge,address member,bytes32 actionId,bytes32 nextPkHash)"
    );

    /// @notice The regular upgrade lane: in Gnomon, the token-vote timelock contract.
    address public immutable governor;
    /// @notice Outflow cap in basis points of `depositCeiling` per CAP_PERIOD.
    uint256 public immutable capBps;
    /// @notice The most ether the escrow may owe. Raising it is a governance decision in Gnomon;
    ///         here it is fixed at deployment.
    uint256 public immutable depositCeiling;
    /// @notice Regular-lane delay, counted on the active clock (a protective clock).
    uint64 public immutable timelock;
    /// @notice How much the timelock exceeds the clock budget, in seconds.
    uint256 public immutable clockBudgetSlack;
    uint64 private immutable _deployedAt;

    // ------------------------------------------------------------------
    // Storage
    // ------------------------------------------------------------------

    Mode private _mode;
    address public verifier;
    mapping(address candidate => bool) public isRegisteredVerifier;

    address[COUNCIL_SIZE] private _members;
    bytes32[COUNCIL_SIZE] private _memberPkHash;
    /// @notice Every Lamport public key hash ever assigned. A key can be assigned only once.
    mapping(bytes32 pkHash => bool) public pkHashUsed;
    mapping(CouncilAction action => uint256) public actionNonce;
    mapping(bytes32 actionId => mapping(address member => uint64)) private _approvedAt;

    uint64 public pauseStartedAt;
    uint64 public pauseEndsAt;
    uint64 private _pauseCredit;
    uint64 private _creditUpdatedAt;
    uint64 private _pausedTotal;

    mapping(address account => uint256) public balanceOf;
    /// @notice Settled but not yet finalized or refunded.
    uint256 public inFlight;
    /// @notice Everything the escrow owes: the sum of all balances plus `inFlight`.
    uint256 public totalLiabilities;
    /// @notice Cumulative ether paid out by `withdraw`.
    uint256 public totalOutflow;
    uint256 private _outflowAvailable;
    uint64 private _outflowUpdatedAt;

    uint32 public epoch;
    /// @notice Active-clock time at which an epoch was rolled back.
    mapping(uint32 epoch => uint64) public epochEndedAt;
    uint256 public nextTransferId;
    mapping(uint256 id => Transfer) private _transfers;

    uint256 public nextOpId;
    mapping(uint256 opId => Op) private _ops;

    // ------------------------------------------------------------------
    // Events and errors
    // ------------------------------------------------------------------

    event ModeChanged(Mode mode);
    event PauseStarted(uint64 endsAt);
    event PauseExpired(uint64 at);
    event BreakerTripped(address indexed by, uint256 requested, uint256 available);
    event Deposited(address indexed account, uint256 amount);
    event Withdrawn(address indexed account, uint256 amount);
    event Settled(
        uint256 indexed id, address indexed from, address indexed to, uint256 amount, uint64 maturesAt
    );
    event TransferFinalized(uint256 indexed id);
    event TransferRefunded(uint256 indexed id);
    event RolledBack(uint32 indexed epoch, uint64 endedAt);
    event VerifierChanged(address indexed previous, address indexed current);
    event VerifierRegistration(address indexed candidate, bool registered);
    event Approved(
        address indexed member, CouncilAction indexed action, address target, bytes32 actionId, uint256 count
    );
    event KeyRotated(address indexed member, bytes32 pkHash);
    event MemberReplaced(uint256 indexed index, address indexed previous, address indexed current);
    event OpQueued(uint256 indexed opId, OpKind indexed kind, address target, uint64 readyAt);
    event OpExecuted(uint256 indexed opId);
    event OpCancelled(uint256 indexed opId);

    error Unauthorized();
    error NotMember();
    error ZeroAddress();
    error ZeroAmount();
    error InvalidCap();
    error DepositCeilingReached(uint256 liabilities, uint256 ceiling);
    error InvalidTimelock();
    error ClockBudgetViolated(uint256 required, uint64 given);
    error DuplicateMember();
    error InvalidKey();
    error WrongMode(Mode mode);
    error InsufficientBalance(uint256 requested, uint256 balance);
    error RateLimited(uint256 requested, uint256 available);
    error InvalidRecipient();
    error TransferNotPending(uint256 id);
    error NotMatured(uint256 id);
    error NotVoided(uint256 id);
    error ActionNotAllowed(CouncilAction action);
    error BadPqSignature();
    error InvalidOp();
    error OpNotPending(uint256 opId);
    error OpNotReady(uint256 opId, uint64 readyAt, uint64 activeNow);
    error OpExpired(uint256 opId);
    error EthTransferFailed();

    // ------------------------------------------------------------------
    // Construction
    // ------------------------------------------------------------------

    /// @param governor_  Regular upgrade lane (a timelocked governance contract in Gnomon).
    /// @param verifier_  Initial proof verifier. Registered as a switch target.
    /// @param members_   The nine council members' ordinary addresses.
    /// @param pkHashes_  Each member's first Lamport public key hash.
    /// @param capBps_    Outflow cap per 24 hours, in basis points of the deposit ceiling.
    /// @param depositCeiling_ The most ether the escrow may owe.
    /// @param timelock_  Regular-lane delay in active seconds. Must satisfy the clock budget.
    /// @param budget_    The exit-path delays the timelock has to cover.
    constructor(
        address governor_,
        address verifier_,
        address[COUNCIL_SIZE] memory members_,
        bytes32[COUNCIL_SIZE] memory pkHashes_,
        uint256 capBps_,
        uint256 depositCeiling_,
        uint64 timelock_,
        ClockBudget memory budget_
    ) {
        if (governor_ == address(0) || verifier_ == address(0)) revert ZeroAddress();
        if (capBps_ == 0 || capBps_ > BPS || depositCeiling_ == 0) revert InvalidCap();
        if (timelock_ > MAX_TIMELOCK) revert InvalidTimelock();
        uint256 required = requiredTimelock(capBps_, budget_);
        if (timelock_ < required) revert ClockBudgetViolated(required, timelock_);

        for (uint256 i = 0; i < COUNCIL_SIZE; ++i) {
            address member = members_[i];
            if (member == address(0)) revert ZeroAddress();
            for (uint256 j = 0; j < i; ++j) {
                if (members_[j] == member) revert DuplicateMember();
            }
            bytes32 pkHash = pkHashes_[i];
            if (pkHash == bytes32(0) || pkHashUsed[pkHash]) revert InvalidKey();
            pkHashUsed[pkHash] = true;
            _members[i] = member;
            _memberPkHash[i] = pkHash;
        }

        governor = governor_;
        verifier = verifier_;
        isRegisteredVerifier[verifier_] = true;
        capBps = capBps_;
        depositCeiling = depositCeiling_;
        timelock = timelock_;
        clockBudgetSlack = timelock_ - required;
        _deployedAt = uint64(block.timestamp);
        _pauseCredit = PAUSE_CREDIT_MAX;
        _creditUpdatedAt = uint64(block.timestamp);
        _outflowUpdatedAt = uint64(block.timestamp);
    }

    /// @notice The shortest timelock that keeps the clock budget (invariant I10):
    ///         detection + vault delay + forced inclusion + proof period + maturation
    ///         + the time the cap needs to pay out a full deposit ceiling.
    function requiredTimelock(uint256 capBps_, ClockBudget memory b) public pure returns (uint256) {
        uint256 drain = Math.ceilDiv(uint256(CAP_PERIOD) * BPS, capBps_);
        return uint256(b.detection) + b.maxVaultDelay + b.forcedInclusion + b.proofPeriod + MATURATION + drain;
    }

    // ------------------------------------------------------------------
    // Users: deposits and withdrawals
    // ------------------------------------------------------------------

    function deposit() external payable {
        _sync();
        if (_mode != Mode.Normal) revert WrongMode(_mode);
        if (msg.value == 0) revert ZeroAmount();
        uint256 liabilities = totalLiabilities + msg.value;
        if (liabilities > depositCeiling) revert DepositCeilingReached(liabilities, depositCeiling);
        balanceOf[msg.sender] += msg.value;
        totalLiabilities = liabilities;
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Withdraw from your matured balance. Size requests with `availableOutflow()`.
    /// @return paid False if the request exceeded the cap in Normal mode and tripped the breaker.
    function withdraw(uint256 amount) external nonReentrant returns (bool paid) {
        _sync();
        Mode m = _mode;
        if (m == Mode.Paused) revert WrongMode(m);
        if (amount == 0) revert ZeroAmount();
        uint256 balance = balanceOf[msg.sender];
        if (amount > balance) revert InsufficientBalance(amount, balance);

        uint256 available = _refillOutflow();
        if (amount > available) {
            if (m != Mode.Normal) revert RateLimited(amount, available);
            // I8: demand above the cap is treated as an anomaly. Nothing is paid and the bridge
            // pauses (or falls to WithdrawOnly when the pause credit is spent).
            emit BreakerTripped(msg.sender, amount, available);
            _enterPause();
            return false;
        }

        _outflowAvailable = available - amount;
        balanceOf[msg.sender] = balance - amount;
        totalLiabilities -= amount;
        totalOutflow += amount;
        emit Withdrawn(msg.sender, amount);
        (bool ok,) = msg.sender.call{value: amount}("");
        if (!ok) revert EthTransferFailed();
        return true;
    }

    // ------------------------------------------------------------------
    // Verifier: settlements that mature before they count
    // ------------------------------------------------------------------

    /// @notice A proven L2 transfer. The amount leaves `from` at once and reaches `to` only after
    ///         MATURATION of active time, so a forged transfer can be rolled back in between.
    function settle(address from, address to, uint256 amount) external returns (uint256 id) {
        if (msg.sender != verifier) revert Unauthorized();
        _sync();
        if (_mode != Mode.Normal) revert WrongMode(_mode);
        if (to == address(0) || to == from) revert InvalidRecipient();
        if (amount == 0) revert ZeroAmount();
        uint256 balance = balanceOf[from];
        if (amount > balance) revert InsufficientBalance(amount, balance);

        balanceOf[from] = balance - amount;
        inFlight += amount;
        uint64 maturesAt = activeClock() + MATURATION;
        id = nextTransferId++;
        _transfers[id] = Transfer({
            from: from,
            maturesAt: maturesAt,
            epoch: epoch,
            status: TransferStatus.Pending,
            to: to,
            amount: amount
        });
        emit Settled(id, from, to, amount, maturesAt);
    }

    /// @notice Credit a matured transfer to its recipient. Anyone may call, in any mode.
    function finalize(uint256 id) external {
        Transfer storage t = _transfers[id];
        if (t.status != TransferStatus.Pending) revert TransferNotPending(id);
        if (!_matured(t)) revert NotMatured(id);
        t.status = TransferStatus.Finalized;
        inFlight -= t.amount;
        balanceOf[t.to] += t.amount;
        emit TransferFinalized(id);
    }

    /// @notice Return a transfer voided by a rollback to its sender. Anyone may call.
    function refund(uint256 id) external {
        Transfer storage t = _transfers[id];
        if (t.status != TransferStatus.Pending) revert TransferNotPending(id);
        if (t.epoch == epoch || t.maturesAt <= epochEndedAt[t.epoch]) revert NotVoided(id);
        t.status = TransferStatus.Refunded;
        inFlight -= t.amount;
        balanceOf[t.from] += t.amount;
        emit TransferRefunded(id);
    }

    // ------------------------------------------------------------------
    // Council: the emergency lane
    // ------------------------------------------------------------------

    /// @notice Approve a council action. Needs the member's address and a Lamport signature of
    ///         `approvalDigest(msg.sender, actionIdOf(action, target), nextPkHash)` under the
    ///         member's current key. The key is retired at once in favour of `nextPkHash`.
    ///         The action runs when enough fresh approvals exist.
    /// @param target Switch: the registered verifier to switch to. Otherwise the zero address.
    /// @return executed True if this approval reached the threshold and the action ran.
    function approve(
        CouncilAction action,
        address target,
        bytes32 nextPkHash,
        bytes32[256] calldata sig,
        bytes32[256] calldata others
    ) external returns (bool executed) {
        uint256 index = _memberIndex(msg.sender);
        _sync();
        _checkAction(action, target);

        bytes32 actionId = actionIdOf(action, target);
        bytes32 digest = approvalDigest(msg.sender, actionId, nextPkHash);
        if (!Lamport.verify(digest, sig, others, _memberPkHash[index])) revert BadPqSignature();
        _assignKey(index, nextPkHash);
        emit KeyRotated(msg.sender, nextPkHash);

        _approvedAt[actionId][msg.sender] = uint64(block.timestamp);
        uint256 count = approvalCount(actionId);
        emit Approved(msg.sender, action, target, actionId, count);
        if (count < _threshold(action)) return false;

        ++actionNonce[action];
        if (action == CouncilAction.Pause) {
            _enterPause();
        } else if (action == CouncilAction.Resume) {
            _resume();
        } else if (action == CouncilAction.Switch) {
            _setVerifier(target);
        } else {
            uint64 endedAt = activeClock();
            epochEndedAt[epoch] = endedAt;
            emit RolledBack(epoch, endedAt);
            ++epoch;
        }
        return true;
    }

    // ------------------------------------------------------------------
    // Governor: the regular lane, behind the timelock
    // ------------------------------------------------------------------

    modifier onlyGovernor() {
        if (msg.sender != governor) revert Unauthorized();
        _;
    }

    /// @param target       Verifier ops: the verifier. ReplaceMember: the new member.
    /// @param memberIndex  ReplaceMember: the seat to fill. Otherwise zero.
    /// @param pkHash       ReplaceMember: the new member's first Lamport key. Otherwise zero.
    function queue(OpKind kind, address target, uint8 memberIndex, bytes32 pkHash)
        external
        onlyGovernor
        returns (uint256 opId)
    {
        _validateOp(kind, target, memberIndex, pkHash);
        uint64 readyAt = activeClock() + timelock;
        opId = nextOpId++;
        _ops[opId] = Op({
            kind: kind,
            status: OpStatus.Pending,
            memberIndex: memberIndex,
            readyAt: readyAt,
            target: target,
            pkHash: pkHash
        });
        emit OpQueued(opId, kind, target, readyAt);
    }

    function execute(uint256 opId) external onlyGovernor {
        _sync();
        Op storage op = _ops[opId];
        if (op.status != OpStatus.Pending) revert OpNotPending(opId);
        uint64 activeNow = activeClock();
        if (activeNow < op.readyAt) revert OpNotReady(opId, op.readyAt, activeNow);
        if (activeNow > uint256(op.readyAt) + OP_GRACE) revert OpExpired(opId);
        _validateOp(op.kind, op.target, op.memberIndex, op.pkHash);
        op.status = OpStatus.Executed;
        emit OpExecuted(opId);

        OpKind kind = op.kind;
        if (kind == OpKind.RegisterVerifier || kind == OpKind.DeregisterVerifier) {
            bool registered = kind == OpKind.RegisterVerifier;
            isRegisteredVerifier[op.target] = registered;
            emit VerifierRegistration(op.target, registered);
        } else if (kind == OpKind.ActivateVerifier) {
            _setVerifier(op.target);
        } else if (kind == OpKind.Resume) {
            if (_mode == Mode.Normal) revert WrongMode(_mode);
            _resume();
        } else {
            uint256 index = op.memberIndex;
            address previous = _members[index];
            _members[index] = op.target;
            _assignKey(index, op.pkHash);
            emit MemberReplaced(index, previous, op.target);
        }
    }

    function cancel(uint256 opId) external onlyGovernor {
        Op storage op = _ops[opId];
        if (op.status != OpStatus.Pending) revert OpNotPending(opId);
        op.status = OpStatus.Cancelled;
        emit OpCancelled(opId);
    }

    // ------------------------------------------------------------------
    // Views
    // ------------------------------------------------------------------

    /// @notice The effective mode. A pause past its end reads as WithdrawOnly.
    function mode() public view returns (Mode) {
        if (_mode == Mode.Paused && block.timestamp >= pauseEndsAt) return Mode.WithdrawOnly;
        return _mode;
    }

    /// @notice Unpaused seconds since deployment. Protective clocks run on this.
    function activeClock() public view returns (uint64) {
        uint64 paused = _pausedTotal;
        if (_mode == Mode.Paused) {
            uint64 end = block.timestamp < pauseEndsAt ? uint64(block.timestamp) : pauseEndsAt;
            paused += end - pauseStartedAt;
        }
        return uint64(block.timestamp) - _deployedAt - paused;
    }

    /// @notice Seconds of pause the bridge could take right now.
    function pauseCredit() external view returns (uint64) {
        if (_mode == Mode.Paused) {
            if (block.timestamp < pauseEndsAt) {
                return _pauseCredit - (uint64(block.timestamp) - pauseStartedAt);
            }
            return _refillCredit(_pauseCredit - (pauseEndsAt - pauseStartedAt), pauseEndsAt);
        }
        return _refillCredit(_pauseCredit, _creditUpdatedAt);
    }

    /// @notice The most `withdraw` could pay right now (ignoring the caller's balance).
    function availableOutflow() external view returns (uint256) {
        return _outflowNow();
    }

    function members() external view returns (address[COUNCIL_SIZE] memory) {
        return _members;
    }

    function memberPkHash(uint256 index) external view returns (bytes32) {
        return _memberPkHash[index];
    }

    function actionIdOf(CouncilAction action, address target) public view returns (bytes32) {
        return keccak256(abi.encode(action, target, actionNonce[action]));
    }

    function approvalDigest(address member, bytes32 actionId, bytes32 nextPkHash)
        public
        view
        returns (bytes32)
    {
        return keccak256(
            abi.encode(APPROVAL_TYPEHASH, block.chainid, address(this), member, actionId, nextPkHash)
        );
    }

    /// @notice Current members whose approval of `actionId` is younger than APPROVAL_TTL.
    function approvalCount(bytes32 actionId) public view returns (uint256 count) {
        for (uint256 i = 0; i < COUNCIL_SIZE; ++i) {
            uint64 at = _approvedAt[actionId][_members[i]];
            if (at != 0 && block.timestamp - at <= APPROVAL_TTL) ++count;
        }
    }

    function getTransfer(uint256 id) external view returns (Transfer memory) {
        return _transfers[id];
    }

    function isMatured(uint256 id) external view returns (bool) {
        return _matured(_transfers[id]);
    }

    function getOp(uint256 opId) external view returns (Op memory) {
        return _ops[opId];
    }

    // ------------------------------------------------------------------
    // Internals
    // ------------------------------------------------------------------

    /// @dev Turns an expired pause into WithdrawOnly. Called first by every state change that
    ///      depends on the mode.
    function _sync() private {
        if (_mode == Mode.Paused && block.timestamp >= pauseEndsAt) {
            _closePause(pauseEndsAt);
            _mode = Mode.WithdrawOnly;
            emit PauseExpired(pauseEndsAt);
            emit ModeChanged(Mode.WithdrawOnly);
        }
    }

    /// @dev Caller has run `_sync()` and checked that the mode is Normal.
    function _enterPause() private {
        uint64 credit = _refillCredit(_pauseCredit, _creditUpdatedAt);
        _pauseCredit = credit;
        _creditUpdatedAt = uint64(block.timestamp);
        if (credit == 0) {
            // Budget spent: still stop the chain, but without stopping the clocks.
            _mode = Mode.WithdrawOnly;
            emit ModeChanged(Mode.WithdrawOnly);
            return;
        }
        uint64 duration = credit < PAUSE_MAX ? credit : PAUSE_MAX;
        pauseStartedAt = uint64(block.timestamp);
        pauseEndsAt = uint64(block.timestamp) + duration;
        _mode = Mode.Paused;
        emit PauseStarted(pauseEndsAt);
        emit ModeChanged(Mode.Paused);
    }

    /// @dev Caller has run `_sync()` and checked that the mode is not Normal.
    function _resume() private {
        if (_mode == Mode.Paused) _closePause(uint64(block.timestamp));
        _mode = Mode.Normal;
        emit ModeChanged(Mode.Normal);
    }

    function _closePause(uint64 end) private {
        uint64 used = end - pauseStartedAt;
        _pausedTotal += used;
        _pauseCredit -= used;
        _creditUpdatedAt = end;
    }

    function _refillCredit(uint64 base, uint64 since) private view returns (uint64) {
        uint256 earned = Math.mulDiv(block.timestamp - since, PAUSE_CREDIT_MAX, PAUSE_CREDIT_PERIOD);
        uint256 credit = uint256(base) + earned;
        if (credit >= PAUSE_CREDIT_MAX) return PAUSE_CREDIT_MAX;
        // casting to 'uint64' is safe because credit < PAUSE_CREDIT_MAX, a uint64 constant
        // forge-lint: disable-next-line(unsafe-typecast)
        return uint64(credit);
    }

    function _refillOutflow() private returns (uint256 available) {
        available = _outflowNow();
        _outflowAvailable = available;
        _outflowUpdatedAt = uint64(block.timestamp);
    }

    /// @dev Token bucket with a fixed rate: capBps of the deposit ceiling per CAP_PERIOD, holding
    ///      at most BURST_WINDOW of it.
    function _outflowNow() private view returns (uint256) {
        uint256 ceiling = depositCeiling;
        uint256 burst = Math.mulDiv(ceiling, capBps * BURST_WINDOW, BPS * CAP_PERIOD);
        uint256 available = _outflowAvailable;
        if (available >= burst) return burst;
        uint256 refill =
            Math.mulDiv(ceiling, capBps * (block.timestamp - _outflowUpdatedAt), BPS * CAP_PERIOD);
        return refill >= burst - available ? burst : available + refill;
    }

    function _matured(Transfer storage t) private view returns (bool) {
        if (t.epoch == epoch) return activeClock() >= t.maturesAt;
        return t.maturesAt <= epochEndedAt[t.epoch];
    }

    function _memberIndex(address account) private view returns (uint256) {
        for (uint256 i = 0; i < COUNCIL_SIZE; ++i) {
            if (_members[i] == account) return i;
        }
        revert NotMember();
    }

    function _isMember(address account) private view returns (bool) {
        for (uint256 i = 0; i < COUNCIL_SIZE; ++i) {
            if (_members[i] == account) return true;
        }
        return false;
    }

    function _assignKey(uint256 index, bytes32 pkHash) private {
        if (pkHash == bytes32(0) || pkHashUsed[pkHash]) revert InvalidKey();
        pkHashUsed[pkHash] = true;
        _memberPkHash[index] = pkHash;
    }

    function _threshold(CouncilAction action) private pure returns (uint256) {
        if (action == CouncilAction.Pause) return PAUSE_THRESHOLD;
        if (action == CouncilAction.Resume) return RESUME_THRESHOLD;
        if (action == CouncilAction.Switch) return SWITCH_THRESHOLD;
        return ROLLBACK_THRESHOLD;
    }

    function _checkAction(CouncilAction action, address target) private view {
        bool ok;
        if (action == CouncilAction.Switch) {
            ok = isRegisteredVerifier[target] && target != verifier;
        } else if (target == address(0)) {
            if (action == CouncilAction.Pause) ok = _mode == Mode.Normal;
            else if (action == CouncilAction.Resume) ok = _mode != Mode.Normal;
            else ok = true;
        }
        if (!ok) revert ActionNotAllowed(action);
    }

    function _validateOp(OpKind kind, address target, uint8 memberIndex, bytes32 pkHash) private view {
        bool ok;
        if (kind == OpKind.ReplaceMember) {
            ok = memberIndex < COUNCIL_SIZE && target != address(0) && !_isMember(target)
                && pkHash != bytes32(0) && !pkHashUsed[pkHash];
        } else if (memberIndex == 0 && pkHash == bytes32(0)) {
            if (kind == OpKind.Resume) {
                ok = target == address(0);
            } else if (target != address(0) && target != address(this)) {
                if (kind == OpKind.RegisterVerifier) ok = !isRegisteredVerifier[target];
                else if (kind == OpKind.DeregisterVerifier) ok = isRegisteredVerifier[target];
                else ok = target != verifier;
            }
        }
        if (!ok) revert InvalidOp();
    }

    function _setVerifier(address next) private {
        emit VerifierChanged(verifier, next);
        verifier = next;
    }
}
