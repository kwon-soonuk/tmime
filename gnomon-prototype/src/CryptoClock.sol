// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/// @title CryptoClock
/// @notice Expiry dates for signature schemes, kept as parameters instead of code.
///
/// Why. NIST IR 8547 (final, October 2026) deprecates quantum-vulnerable signatures after 2030
/// and disallows them after 2035, and on 2026-12-03 NIST said a "more aggressive" timeline is
/// coming. Dates that keep moving belong in storage that governance can change, not in code that
/// needs an upgrade (and Gnomon's new code waits 14 days).
///
/// Every registered scheme has two dates:
///   deprecateAt  From then on the scheme is Deprecated: still accepted, but only on paths that
///                wait. A TimeVault whose owner uses it turns off instant withdrawals.
///   disallowAt   From then on the scheme is Disallowed: it authorises nothing. A scheme that was
///                never registered also reads as Disallowed (fail-closed).
///
/// Two lanes change the dates, the same asymmetry as TimeVault's timelock:
///   Fast lane  The council, at once. It can only move dates earlier.
///   Slow lane  The governor, after `timelock`. It can move dates either way and register new
///              schemes (a new scheme widens what is accepted, so it counts as loosening).
///
/// Invariants added by litepaper v0.3:
///   I13 Ordered, fail-closed dates: deprecateAt <= disallowAt, and unknown schemes are
///       Disallowed.
///   I14 Asymmetric lanes: the fast lane never moves a date later; only an executed governor
///       operation does, and only after `timelock`.
///   I15 Warning floor: whenever a disallow date is set or moved earlier, it lands at least
///       `disallowNotice` after that moment. The constructor requires
///       `disallowNotice >= timelock + REVERSAL_MARGIN`, so governance can always undo a bad
///       fast-lane change before it bites.
///   I16 Disallow is final: once a scheme reaches its disallow date its dates never change again.
///       Time does not run backwards.
///   I17 (kept by TimeVault) A vault follows the status of its owner's scheme.
///
/// The council is one address here. In the design it is the 7-of-9 council with hybrid
/// (ordinary key + Lamport) signatures, whose mechanics GuardedBridge shows. A fast-lane change
/// does not expire on its own, unlike a pause, so it needs the high threshold.
///
/// @dev Prototype for learning and research. Not audited. Do not use with real funds.
contract CryptoClock {
    // ------------------------------------------------------------------
    // Types
    // ------------------------------------------------------------------

    enum Status {
        Active,
        Deprecated,
        Disallowed
    }

    enum Lane {
        Genesis,
        Fast,
        Slow
    }

    enum OpStatus {
        None,
        Pending,
        Executed,
        Cancelled
    }

    struct Schedule {
        uint64 deprecateAt;
        uint64 disallowAt;
        bool registered;
    }

    struct Preset {
        bytes32 scheme;
        uint64 deprecateAt;
        uint64 disallowAt;
    }

    struct Op {
        OpStatus status;
        uint64 readyAt;
        uint64 deprecateAt;
        uint64 disallowAt;
        bytes32 scheme;
    }

    // ------------------------------------------------------------------
    // Constants and immutables
    // ------------------------------------------------------------------

    /// @notice A date that never comes.
    uint64 public constant NEVER = type(uint64).max;
    uint64 public constant MIN_TIMELOCK = 14 days;
    uint64 public constant MAX_TIMELOCK = 90 days;
    /// @notice Time governance gets, on top of its own timelock, to notice a bad fast-lane change
    ///         and queue the reversal.
    uint64 public constant REVERSAL_MARGIN = 7 days;
    uint64 public constant MAX_NOTICE = 365 days;
    /// @notice A ready governor operation expires after this much further time.
    uint64 public constant OP_GRACE = 7 days;

    /// @notice Scheme identifiers used by the prototype. Anyone can register more through the
    ///         slow lane; an identifier is just a label agreed off-chain.
    bytes32 public constant ECDSA_SECP256K1 = keccak256("ECDSA-secp256k1");
    bytes32 public constant ML_DSA_44 = keccak256("ML-DSA-44");
    bytes32 public constant SLH_DSA_SHA2_128S = keccak256("SLH-DSA-SHA2-128s");
    bytes32 public constant LAMPORT_KECCAK256 = keccak256("Lamport-Keccak256");

    address public immutable governor;
    address public immutable council;
    uint64 public immutable timelock;
    uint64 public immutable disallowNotice;

    // ------------------------------------------------------------------
    // Storage
    // ------------------------------------------------------------------

    uint256 public nextOpId;
    mapping(bytes32 scheme => Schedule) private _schedules;
    mapping(uint256 opId => Op) private _ops;
    bytes32[] private _schemeList;

    // ------------------------------------------------------------------
    // Events and errors
    // ------------------------------------------------------------------

    event ScheduleSet(bytes32 indexed scheme, uint64 deprecateAt, uint64 disallowAt, Lane lane);
    event OpQueued(
        uint256 indexed opId, bytes32 indexed scheme, uint64 deprecateAt, uint64 disallowAt, uint64 readyAt
    );
    event OpExecuted(uint256 indexed opId);
    event OpCancelled(uint256 indexed opId);

    error Unauthorized();
    error ZeroAddress();
    error InvalidRole();
    error ZeroScheme();
    error DuplicateScheme(bytes32 scheme);
    error UnknownScheme(bytes32 scheme);
    error TimelockOutOfBounds(uint64 given);
    error NoticeOutOfBounds(uint64 given, uint64 min, uint64 max);
    error DatesOutOfOrder(uint64 deprecateAt, uint64 disallowAt);
    error NoticeTooShort(uint64 disallowAt, uint256 earliest);
    error SchemeIsFinal(bytes32 scheme);
    error NotATightening();
    error OpNotPending(uint256 opId);
    error OpNotReady(uint256 opId, uint64 readyAt);
    error OpExpired(uint256 opId);

    modifier onlyGovernor() {
        if (msg.sender != governor) revert Unauthorized();
        _;
    }

    // ------------------------------------------------------------------
    // Construction
    // ------------------------------------------------------------------

    /// @param governor_       Slow lane: a timelocked governance contract in the design.
    /// @param council_        Fast lane: the 7-of-9 hybrid-signed council in the design.
    /// @param timelock_       Slow-lane wait, within [MIN_TIMELOCK, MAX_TIMELOCK].
    /// @param disallowNotice_ Shortest warning before a disallow date. At least
    ///                        timelock_ + REVERSAL_MARGIN and at most MAX_NOTICE.
    /// @param presets         Genesis schedules. They obey the same rules as later changes.
    constructor(
        address governor_,
        address council_,
        uint64 timelock_,
        uint64 disallowNotice_,
        Preset[] memory presets
    ) {
        if (governor_ == address(0) || council_ == address(0)) revert ZeroAddress();
        if (governor_ == council_) revert InvalidRole();
        if (timelock_ < MIN_TIMELOCK || timelock_ > MAX_TIMELOCK) revert TimelockOutOfBounds(timelock_);
        uint64 minNotice = timelock_ + REVERSAL_MARGIN;
        if (disallowNotice_ < minNotice || disallowNotice_ > MAX_NOTICE) {
            revert NoticeOutOfBounds(disallowNotice_, minNotice, MAX_NOTICE);
        }

        governor = governor_;
        council = council_;
        timelock = timelock_;
        disallowNotice = disallowNotice_;

        for (uint256 i = 0; i < presets.length; ++i) {
            Preset memory p = presets[i];
            if (_schedules[p.scheme].registered) revert DuplicateScheme(p.scheme);
            _check(p.scheme, p.deprecateAt, p.disallowAt, block.timestamp);
            _set(p.scheme, p.deprecateAt, p.disallowAt, Lane.Genesis);
        }
    }

    // ------------------------------------------------------------------
    // Fast lane: earlier only, at once
    // ------------------------------------------------------------------

    /// @notice Move a scheme's dates earlier (either or both). Applies immediately.
    /// @dev    A new disallow date must still be at least `disallowNotice` away, so the fast lane
    ///         can deprecate at once but can only start the disallow countdown.
    function tighten(bytes32 scheme, uint64 deprecateAt, uint64 disallowAt) external {
        if (msg.sender != council) revert Unauthorized();
        Schedule storage s = _schedules[scheme];
        if (!s.registered) revert UnknownScheme(scheme);
        if (deprecateAt > s.deprecateAt || disallowAt > s.disallowAt) revert NotATightening();
        if (deprecateAt == s.deprecateAt && disallowAt == s.disallowAt) revert NotATightening();
        _check(scheme, deprecateAt, disallowAt, block.timestamp);
        _set(scheme, deprecateAt, disallowAt, Lane.Fast);
    }

    // ------------------------------------------------------------------
    // Slow lane: any direction, after the timelock
    // ------------------------------------------------------------------

    /// @notice Queue new dates for a scheme, or register a new one.
    /// @dev    Checked now as if it landed at `readyAt`, and checked again when executed. Pick a
    ///         disallow date that also leaves `disallowNotice` after a late execution.
    function queue(bytes32 scheme, uint64 deprecateAt, uint64 disallowAt)
        external
        onlyGovernor
        returns (uint256 opId)
    {
        uint64 readyAt = uint64(block.timestamp) + timelock;
        _check(scheme, deprecateAt, disallowAt, readyAt);
        opId = nextOpId++;
        _ops[opId] = Op({
            status: OpStatus.Pending,
            readyAt: readyAt,
            deprecateAt: deprecateAt,
            disallowAt: disallowAt,
            scheme: scheme
        });
        emit OpQueued(opId, scheme, deprecateAt, disallowAt, readyAt);
    }

    function execute(uint256 opId) external onlyGovernor {
        Op storage op = _ops[opId];
        if (op.status != OpStatus.Pending) revert OpNotPending(opId);
        if (block.timestamp < op.readyAt) revert OpNotReady(opId, op.readyAt);
        if (block.timestamp > uint256(op.readyAt) + OP_GRACE) revert OpExpired(opId);
        _check(op.scheme, op.deprecateAt, op.disallowAt, block.timestamp);
        op.status = OpStatus.Executed;
        emit OpExecuted(opId);
        _set(op.scheme, op.deprecateAt, op.disallowAt, Lane.Slow);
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

    function statusOf(bytes32 scheme) external view returns (Status) {
        return statusAt(scheme, block.timestamp);
    }

    /// @notice The status a scheme will have at `time` if its dates do not change.
    function statusAt(bytes32 scheme, uint256 time) public view returns (Status) {
        Schedule storage s = _schedules[scheme];
        if (!s.registered || time >= s.disallowAt) return Status.Disallowed;
        if (time >= s.deprecateAt) return Status.Deprecated;
        return Status.Active;
    }

    function scheduleOf(bytes32 scheme) external view returns (Schedule memory) {
        return _schedules[scheme];
    }

    /// @notice Every scheme ever registered, in registration order.
    function schemes() external view returns (bytes32[] memory) {
        return _schemeList;
    }

    function getOp(uint256 opId) external view returns (Op memory) {
        return _ops[opId];
    }

    // ------------------------------------------------------------------
    // Internals
    // ------------------------------------------------------------------

    /// @dev The rules every change obeys, evaluated as of `at`.
    function _check(bytes32 scheme, uint64 deprecateAt, uint64 disallowAt, uint256 at) private view {
        if (scheme == bytes32(0)) revert ZeroScheme();
        if (deprecateAt > disallowAt) revert DatesOutOfOrder(deprecateAt, disallowAt);
        Schedule storage s = _schedules[scheme];
        bool registered = s.registered;
        // I16: a disallowed scheme is final.
        if (registered && at >= s.disallowAt) revert SchemeIsFinal(scheme);
        // I15: a disallow date that is new or earlier needs the full warning.
        if (!registered || disallowAt < s.disallowAt) {
            uint256 earliest = at + disallowNotice;
            if (disallowAt < earliest) revert NoticeTooShort(disallowAt, earliest);
        }
    }

    function _set(bytes32 scheme, uint64 deprecateAt, uint64 disallowAt, Lane lane) private {
        Schedule storage s = _schedules[scheme];
        if (!s.registered) {
            s.registered = true;
            _schemeList.push(scheme);
        }
        s.deprecateAt = deprecateAt;
        s.disallowAt = disallowAt;
        emit ScheduleSet(scheme, deprecateAt, disallowAt, lane);
    }
}
