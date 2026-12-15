// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {CryptoClock} from "./CryptoClock.sol";

/// @title TimeVault
/// @notice A single-owner vault in which time is the safety mechanism: "every power has a clock".
///
/// Funds can leave the vault in exactly three ways:
///   1. A queued withdrawal that waited at least `delay` and was not cancelled.
///   2. An instant withdrawal, bounded by a per-token rate limit (zero by default).
///   3. A sweep to the immutable `recoveryAddress` after a panic.
///
/// Roles:
///   - owner:    the everyday key. Queues and executes operations.
///   - guardian: a second key that can only cancel pending operations or panic. It can never move
///               funds anywhere except to `recoveryAddress`.
///   - anyone holding the panic secret: can panic. The check is a hash preimage, so it does not
///               depend on elliptic-curve signatures.
///
/// Asymmetric timelock: changes that make the vault safer (longer delay, lower limit) apply at
/// once; changes that make it less safe (shorter delay, higher limit, new owner or guardian) must
/// wait for the current delay, so a thief holding the owner key cannot simply switch the delay off.
///
/// Litepaper v0.2 rules (from stress-test finding F7):
///   - The delay can never go below MIN_DELAY = 48 hours: twice the 24-hour forced-inclusion
///     delay assumed for the host L2, so a censored cancel still lands inside the delay.
///   - Replacing the guardian waits at least GUARDIAN_CHANGE_DELAY (7 days) and only the owner can
///     cancel it. A stolen guardian key can delay withdrawals but cannot block its own
///     replacement, so the vault cannot be held hostage.
///
/// Litepaper v0.3 rules (I17, the vault follows its owner's signature scheme):
///   - The vault records which scheme the owner key uses (`ownerScheme`) and reads its status
///     from a shared CryptoClock.
///   - Deprecated: instant withdrawals stop. Everything else still works, but only through the
///     delay, where the guardian can cancel. Under a real break, the delay is the shield.
///   - Disallowed: the owner key authorises nothing. Only guardian cancel, panic and the hash-based
///     panic secret remain, so funds can only go to `recoveryAddress`.
///   - The owner can migrate only to a scheme that is Active when queued and when executed.
///   - The constructor refuses a clock whose disallow notice is shorter than MAX_DELAY plus
///     MIGRATION_SLACK, so a migration queued after a warning always finishes before the disallow
///     date, even at the longest delay.
///   - Cancel and panic skip the scheme check on purpose: they can only make the vault safer.
///   - The vault trusts the declared scheme. It cannot see which scheme signed a transaction;
///     with native account abstraction (EIP-8141) it could ask the owner account instead.
///
/// @dev Prototype for learning and research. Not audited. Do not use with real funds.
contract TimeVault is ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ------------------------------------------------------------------
    // Types
    // ------------------------------------------------------------------

    enum OpKind {
        Withdraw,
        RaiseLimit,
        LowerDelay,
        SetOwner,
        SetGuardian
    }

    enum OpStatus {
        None,
        Pending,
        Executed,
        Cancelled
    }

    /// @param token  Withdraw and RaiseLimit: the asset (`ETH` for ether).
    /// @param target Withdraw: recipient. SetOwner and SetGuardian: the new address.
    /// @param amount Withdraw: amount. RaiseLimit: the new limit. LowerDelay: the new delay.
    /// @param scheme SetOwner: the new owner's signature scheme. Otherwise zero.
    struct Operation {
        OpKind kind;
        OpStatus status;
        uint64 readyAt;
        address token;
        address target;
        uint256 amount;
        bytes32 scheme;
    }

    /// @dev Token bucket: `available` refills linearly up to `limit` over `LIMIT_PERIOD`.
    struct Bucket {
        uint256 limit;
        uint256 available;
        uint64 updatedAt;
    }

    // ------------------------------------------------------------------
    // Constants and immutables
    // ------------------------------------------------------------------

    /// @notice Sentinel address that stands for ether.
    address public constant ETH = address(0);
    uint64 public constant MIN_DELAY = 48 hours;
    /// @notice Minimum wait for a guardian change, whatever the current delay.
    uint64 public constant GUARDIAN_CHANGE_DELAY = 7 days;
    uint64 public constant MAX_DELAY = 30 days;
    /// @notice A ready operation that is not executed within this window expires.
    uint64 public constant GRACE_PERIOD = 7 days;
    /// @notice Time for an empty instant-withdrawal bucket to refill completely.
    uint64 public constant LIMIT_PERIOD = 1 days;
    /// @notice Room, on top of MAX_DELAY, that a clock's disallow notice must leave for a
    ///         migration: 48 hours to notice the warning and 24 hours of forced inclusion.
    uint64 public constant MIGRATION_SLACK = 72 hours;

    /// @notice The only place funds can go after a panic. Fixed forever at deployment.
    address public immutable recoveryAddress;
    /// @notice keccak256 of the panic secret, or zero if the secret path is disabled.
    bytes32 public immutable panicHash;
    /// @notice Where the expiry dates of signature schemes live.
    CryptoClock public immutable cryptoClock;

    // ------------------------------------------------------------------
    // Storage
    // ------------------------------------------------------------------

    address public owner;
    /// @notice The signature scheme the owner key uses, as a CryptoClock identifier.
    bytes32 public ownerScheme;
    address public guardian;
    uint64 public delay;
    bool public panicked;
    uint256 public nextOpId;

    mapping(uint256 opId => Operation) private _operations;
    mapping(address token => Bucket) private _buckets;

    // ------------------------------------------------------------------
    // Events and errors
    // ------------------------------------------------------------------

    event Deposited(address indexed from, uint256 amount);
    event OperationQueued(
        uint256 indexed opId,
        OpKind indexed kind,
        address token,
        address target,
        uint256 amount,
        uint64 readyAt
    );
    event OperationExecuted(uint256 indexed opId);
    event OperationCancelled(uint256 indexed opId, address indexed by);
    event InstantWithdrawal(address indexed token, address indexed to, uint256 amount);
    event LimitChanged(address indexed token, uint256 newLimit);
    event DelayChanged(uint64 newDelay);
    event OwnerChanged(address indexed newOwner);
    event OwnerSchemeChanged(bytes32 indexed scheme);
    event GuardianChanged(address indexed newGuardian);
    event Panicked(address indexed by);
    event Swept(address indexed token, uint256 amount);

    error Unauthorized();
    error VaultPanicked();
    error NotPanicked();
    error AlreadyPanicked();
    error ZeroAddress();
    error ZeroAmount();
    error InvalidRole();
    error DelayOutOfBounds(uint64 given);
    error NotALoosening();
    error NotATightening();
    error OpNotPending(uint256 opId);
    error OpNotReady(uint256 opId, uint64 readyAt);
    error OpExpired(uint256 opId);
    error LimitExceeded(uint256 requested, uint256 available);
    error BadSecret();
    error EthTransferFailed();
    error SchemeDeprecated(bytes32 scheme);
    error SchemeDisallowed(bytes32 scheme);
    error SchemeNotActive(bytes32 scheme);
    error ClockNoticeTooShort(uint64 notice, uint64 required);

    // ------------------------------------------------------------------
    // Modifiers
    // ------------------------------------------------------------------

    /// @dev Owner powers also need the owner's scheme not to be Disallowed (I17).
    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        bytes32 scheme = ownerScheme;
        if (cryptoClock.statusOf(scheme) == CryptoClock.Status.Disallowed) revert SchemeDisallowed(scheme);
        _;
    }

    modifier notPanicked() {
        if (panicked) revert VaultPanicked();
        _;
    }

    // ------------------------------------------------------------------
    // Construction and deposits
    // ------------------------------------------------------------------

    /// @param owner_           Everyday key.
    /// @param guardian_        Cancel-and-panic key. Must differ from the owner.
    /// @param recoveryAddress_ Where funds go after a panic. Must differ from owner and guardian.
    /// @param delay_           Initial delay, within [MIN_DELAY, MAX_DELAY].
    /// @param panicHash_       keccak256(abi.encodePacked(secret)), or zero to disable. Use 32
    ///                         random bytes, and a different secret for every vault.
    /// @param cryptoClock_     Shared registry of scheme expiry dates.
    /// @param ownerScheme_     The owner key's scheme. Must be Active.
    constructor(
        address owner_,
        address guardian_,
        address recoveryAddress_,
        uint64 delay_,
        bytes32 panicHash_,
        CryptoClock cryptoClock_,
        bytes32 ownerScheme_
    ) {
        if (
            owner_ == address(0) || guardian_ == address(0) || recoveryAddress_ == address(0)
                || address(cryptoClock_) == address(0)
        ) revert ZeroAddress();
        if (
            guardian_ == owner_ || recoveryAddress_ == owner_ || recoveryAddress_ == guardian_
                || recoveryAddress_ == address(this)
        ) revert InvalidRole();
        if (delay_ < MIN_DELAY || delay_ > MAX_DELAY) revert DelayOutOfBounds(delay_);
        uint64 notice = cryptoClock_.disallowNotice();
        if (notice < MAX_DELAY + MIGRATION_SLACK) {
            revert ClockNoticeTooShort(notice, MAX_DELAY + MIGRATION_SLACK);
        }
        cryptoClock = cryptoClock_;
        _requireActive(ownerScheme_);

        owner = owner_;
        ownerScheme = ownerScheme_;
        guardian = guardian_;
        recoveryAddress = recoveryAddress_;
        delay = delay_;
        panicHash = panicHash_;

        emit OwnerChanged(owner_);
        emit OwnerSchemeChanged(ownerScheme_);
        emit GuardianChanged(guardian_);
        emit DelayChanged(delay_);
    }

    /// @notice Ether deposits. ERC-20 tokens are deposited with a plain transfer to the vault.
    receive() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    // ------------------------------------------------------------------
    // Path 2: instant withdrawals inside the rate limit
    // ------------------------------------------------------------------

    /// @notice Withdraw now, within the token's instant limit. The limit is zero until raised.
    function withdrawInstant(address token, address to, uint256 amount)
        external
        onlyOwner
        notPanicked
        nonReentrant
    {
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        bytes32 scheme = ownerScheme;
        if (cryptoClock.statusOf(scheme) != CryptoClock.Status.Active) revert SchemeDeprecated(scheme);

        Bucket storage bucket = _buckets[token];
        uint256 available = _refilled(bucket);
        if (amount > available) revert LimitExceeded(amount, available);
        bucket.available = available - amount;
        bucket.updatedAt = uint64(block.timestamp);

        emit InstantWithdrawal(token, to, amount);
        _send(token, to, amount);
    }

    /// @notice Lower a token's instant limit. Tightening, so it applies at once.
    function lowerLimit(address token, uint256 newLimit) external onlyOwner notPanicked {
        Bucket storage bucket = _buckets[token];
        if (newLimit >= bucket.limit) revert NotATightening();
        _setLimit(token, newLimit);
    }

    /// @notice Raise the delay. Tightening, so it applies at once. Pending operations keep the
    ///         ready time they were given when they were queued.
    function raiseDelay(uint64 newDelay) external onlyOwner notPanicked {
        if (newDelay <= delay) revert NotATightening();
        if (newDelay > MAX_DELAY) revert DelayOutOfBounds(newDelay);
        delay = newDelay;
        emit DelayChanged(newDelay);
    }

    // ------------------------------------------------------------------
    // Path 1: queued operations
    // ------------------------------------------------------------------

    function queueWithdrawal(address token, address to, uint256 amount)
        external
        onlyOwner
        notPanicked
        returns (uint256 opId)
    {
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        opId = _queue(OpKind.Withdraw, token, to, amount, bytes32(0));
    }

    function queueRaiseLimit(address token, uint256 newLimit)
        external
        onlyOwner
        notPanicked
        returns (uint256 opId)
    {
        if (newLimit <= _buckets[token].limit) revert NotALoosening();
        opId = _queue(OpKind.RaiseLimit, token, address(0), newLimit, bytes32(0));
    }

    function queueLowerDelay(uint64 newDelay) external onlyOwner notPanicked returns (uint256 opId) {
        if (newDelay >= delay) revert NotALoosening();
        if (newDelay < MIN_DELAY) revert DelayOutOfBounds(newDelay);
        opId = _queue(OpKind.LowerDelay, address(0), address(0), newDelay, bytes32(0));
    }

    /// @notice Replace the owner key, possibly with one that uses another scheme. This is how a
    ///         vault migrates away from a deprecated scheme. `newScheme` must be Active.
    function queueSetOwner(address newOwner, bytes32 newScheme)
        external
        onlyOwner
        notPanicked
        returns (uint256 opId)
    {
        _checkNewRole(newOwner, guardian);
        _requireActive(newScheme);
        opId = _queue(OpKind.SetOwner, address(0), newOwner, 0, newScheme);
    }

    function queueSetGuardian(address newGuardian) external onlyOwner notPanicked returns (uint256 opId) {
        _checkNewRole(newGuardian, owner);
        opId = _queue(OpKind.SetGuardian, address(0), newGuardian, 0, bytes32(0));
    }

    /// @notice Execute a pending operation once its delay has passed and before it expires.
    function execute(uint256 opId) external onlyOwner notPanicked nonReentrant {
        Operation storage op = _operations[opId];
        if (op.status != OpStatus.Pending) revert OpNotPending(opId);
        if (block.timestamp < op.readyAt) revert OpNotReady(opId, op.readyAt);
        if (block.timestamp > uint256(op.readyAt) + GRACE_PERIOD) revert OpExpired(opId);

        op.status = OpStatus.Executed;
        emit OperationExecuted(opId);

        OpKind kind = op.kind;
        if (kind == OpKind.Withdraw) {
            _send(op.token, op.target, op.amount);
        } else if (kind == OpKind.RaiseLimit) {
            _setLimit(op.token, op.amount);
        } else if (kind == OpKind.LowerDelay) {
            delay = uint64(op.amount);
            emit DelayChanged(uint64(op.amount));
        } else if (kind == OpKind.SetOwner) {
            _checkNewRole(op.target, guardian);
            bytes32 scheme = op.scheme;
            _requireActive(scheme);
            owner = op.target;
            ownerScheme = scheme;
            emit OwnerChanged(op.target);
            emit OwnerSchemeChanged(scheme);
        } else {
            _checkNewRole(op.target, owner);
            guardian = op.target;
            emit GuardianChanged(op.target);
        }
    }

    /// @notice Cancel a pending operation. Either key can cancel, except that only the owner can
    ///         cancel a guardian change. Cancelling never moves funds.
    function cancel(uint256 opId) external {
        if (msg.sender != owner && msg.sender != guardian) revert Unauthorized();
        Operation storage op = _operations[opId];
        if (op.status != OpStatus.Pending) revert OpNotPending(opId);
        if (op.kind == OpKind.SetGuardian && msg.sender != owner) revert Unauthorized();
        op.status = OpStatus.Cancelled;
        emit OperationCancelled(opId, msg.sender);
    }

    // ------------------------------------------------------------------
    // Path 3: panic and sweep
    // ------------------------------------------------------------------

    /// @notice Retire the vault for good. Afterwards funds can only go to `recoveryAddress`.
    ///         Either key may call this: the worst a stolen key can do here is send the owner's
    ///         funds to the owner's own recovery address.
    function panic() external {
        if (msg.sender != owner && msg.sender != guardian) revert Unauthorized();
        _panic();
    }

    /// @notice Panic by revealing the secret committed in `panicHash`. Anyone may relay it.
    ///         Front-running is harmless: whoever submits the secret, the effect is the same.
    function panicWithSecret(bytes32 secret) external {
        if (panicHash == bytes32(0) || keccak256(abi.encodePacked(secret)) != panicHash) revert BadSecret();
        _panic();
    }

    /// @notice After a panic, forward balances to `recoveryAddress`. Anyone may call.
    /// @param tokens Assets to sweep. Include `ETH` (the zero address) to sweep ether.
    function sweep(address[] calldata tokens) external nonReentrant {
        if (!panicked) revert NotPanicked();
        for (uint256 i = 0; i < tokens.length; ++i) {
            address token = tokens[i];
            uint256 balance = token == ETH ? address(this).balance : IERC20(token).balanceOf(address(this));
            if (balance == 0) continue;
            emit Swept(token, balance);
            _send(token, recoveryAddress, balance);
        }
    }

    // ------------------------------------------------------------------
    // Views
    // ------------------------------------------------------------------

    function getOperation(uint256 opId) external view returns (Operation memory) {
        return _operations[opId];
    }

    /// @notice True if `execute(opId)` would pass its timing checks right now.
    function isExecutable(uint256 opId) external view returns (bool) {
        Operation storage op = _operations[opId];
        return !panicked && op.status == OpStatus.Pending && block.timestamp >= op.readyAt
            && block.timestamp <= uint256(op.readyAt) + GRACE_PERIOD;
    }

    /// @notice Status of the owner's scheme right now.
    function ownerSchemeStatus() external view returns (CryptoClock.Status) {
        return cryptoClock.statusOf(ownerScheme);
    }

    function limitOf(address token) external view returns (uint256) {
        return _buckets[token].limit;
    }

    /// @notice Amount that `withdrawInstant` would allow for `token` right now.
    function availableInstant(address token) external view returns (uint256) {
        return _refilled(_buckets[token]);
    }

    // ------------------------------------------------------------------
    // Internals
    // ------------------------------------------------------------------

    function _queue(OpKind kind, address token, address target, uint256 amount, bytes32 scheme)
        private
        returns (uint256 opId)
    {
        opId = nextOpId++;
        uint64 wait = delay;
        if (kind == OpKind.SetGuardian && wait < GUARDIAN_CHANGE_DELAY) wait = GUARDIAN_CHANGE_DELAY;
        uint64 readyAt = uint64(block.timestamp) + wait;
        _operations[opId] = Operation({
            kind: kind,
            status: OpStatus.Pending,
            readyAt: readyAt,
            token: token,
            target: target,
            amount: amount,
            scheme: scheme
        });
        emit OperationQueued(opId, kind, token, target, amount, readyAt);
    }

    function _setLimit(address token, uint256 newLimit) private {
        Bucket storage bucket = _buckets[token];
        // Settle the refill earned under the old limit first. A raised limit then fills up
        // gradually; a lowered limit clips what is available immediately.
        uint256 available = _refilled(bucket);
        bucket.limit = newLimit;
        bucket.available = available > newLimit ? newLimit : available;
        bucket.updatedAt = uint64(block.timestamp);
        emit LimitChanged(token, newLimit);
    }

    function _refilled(Bucket storage bucket) private view returns (uint256) {
        uint256 limit = bucket.limit;
        if (limit == 0) return 0;
        uint256 elapsed = block.timestamp - bucket.updatedAt;
        if (elapsed >= LIMIT_PERIOD) return limit;
        uint256 refill = Math.mulDiv(limit, elapsed, LIMIT_PERIOD);
        uint256 available = bucket.available;
        // `available <= limit` always holds, so this comparison cannot underflow, and it avoids
        // the overflow that `available + refill` could hit for very large limits.
        return refill >= limit - available ? limit : available + refill;
    }

    function _requireActive(bytes32 scheme) private view {
        if (cryptoClock.statusOf(scheme) != CryptoClock.Status.Active) revert SchemeNotActive(scheme);
    }

    function _checkNewRole(address candidate, address otherRole) private view {
        if (candidate == address(0)) revert ZeroAddress();
        if (candidate == otherRole || candidate == recoveryAddress || candidate == address(this)) {
            revert InvalidRole();
        }
    }

    function _panic() private {
        if (panicked) revert AlreadyPanicked();
        panicked = true;
        emit Panicked(msg.sender);
    }

    function _send(address token, address to, uint256 amount) private {
        if (token == ETH) {
            (bool ok,) = to.call{value: amount}("");
            if (!ok) revert EthTransferFailed();
        } else {
            IERC20(token).safeTransfer(to, amount);
        }
    }
}
