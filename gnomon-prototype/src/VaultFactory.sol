// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Clones} from "@openzeppelin/contracts/proxy/Clones.sol";
import {CryptoClock} from "./CryptoClock.sol";
import {TimeVault, CLONE_PROXY_LENGTH, CLONE_ARGS_LENGTH} from "./TimeVault.sol";

/// @title VaultFactory
/// @notice Deploys the TimeVault code once and gives every user a small clone of it (ADR-22).
///
/// Why: EIP-8037 (Glamsterdam, live on Sepolia since 2026-10-06) charges 1,530 gas for every byte
/// of new code, up from 200. A full TimeVault is about 8 KB, so one vault per user cost about
/// 12.6M gas on Sepolia. A clone is the 45-byte EIP-1167 minimal proxy plus 52 bytes of
/// immutable arguments, and every call to it runs the shared code through DELEGATECALL.
///
/// Safety properties, each checked by test/VaultFactory.t.sol:
///   - Not upgradeable. The implementation address is written into each clone's code, and there
///     is no admin, no owner and no setter in this factory or in the vault.
///   - One factory, one clock, one implementation, all fixed when the factory is deployed.
///   - Atomic set-up: a clone is created and initialised in one call, so nobody can initialise
///     it first. Only this factory can initialise a clone, and only once. The implementation is
///     locked at birth.
///   - The address commits to the whole configuration. `recoveryAddress` and `panicHash` are in
///     the clone's code, and `owner`, `guardian`, `delay` and `ownerScheme` are hashed into the
///     CREATE2 salt. Anyone may submit `createVault` for anyone, a relayer or a front-runner, and
///     the result at that address is the same vault. Ether sent to a predicted address before
///     creation therefore ends up in exactly the vault its sender expected.
///   - No storage per vault in the factory. Vaults are found through `VaultCreated` events and
///     checked with `isVault`, which reads only code.
///
/// @dev Prototype for learning and research. Not audited. Do not use with real funds.
contract VaultFactory {
    /// @notice The shared vault code. Locked: it can never be initialised or hold a role.
    TimeVault public immutable implementation;
    /// @notice The clock every vault of this factory reads.
    CryptoClock public immutable cryptoClock;

    event VaultCreated(
        address indexed vault, address indexed owner, address indexed guardian, address recoveryAddress
    );

    error VaultAlreadyExists(address vault);

    /// @param cryptoClock_ Checked by the implementation's constructor: non-zero, and a disallow
    ///                     notice of at least `MAX_DELAY + MIGRATION_SLACK`.
    constructor(CryptoClock cryptoClock_) {
        implementation = new TimeVault(cryptoClock_);
        cryptoClock = cryptoClock_;
    }

    /// @notice Create and initialise a vault. Validation is the vault's own (`initialize`), so
    ///         the errors are TimeVault errors.
    /// @dev    If this exact vault already exists the call reverts with `VaultAlreadyExists`
    ///         before trying CREATE2: a CREATE2 collision would burn all the gas it was given.
    /// @param salt Any value, to create more than one vault with the same configuration.
    function createVault(
        address owner,
        address guardian,
        address recoveryAddress,
        uint64 delay,
        bytes32 panicHash,
        bytes32 ownerScheme,
        bytes32 salt
    ) external returns (TimeVault vault) {
        bytes memory args = _args(recoveryAddress, panicHash);
        bytes32 fullSalt = _salt(owner, guardian, delay, ownerScheme, salt);
        address predicted =
            Clones.predictDeterministicAddressWithImmutableArgs(address(implementation), args, fullSalt);
        if (predicted.code.length != 0) revert VaultAlreadyExists(predicted);
        // Event before any external call (checks-effects-interactions). CREATE2 puts the clone at
        // exactly `predicted`, and a revert below undoes the event together with the clone.
        emit VaultCreated(predicted, owner, guardian, recoveryAddress);
        vault = TimeVault(
            payable(Clones.cloneDeterministicWithImmutableArgs(address(implementation), args, fullSalt))
        );
        vault.initialize(owner, guardian, delay, ownerScheme);
    }

    /// @notice The address `createVault` would use for these arguments. Ether can be sent there in
    ///         advance; the vault holds it once created.
    function predictVault(
        address owner,
        address guardian,
        address recoveryAddress,
        uint64 delay,
        bytes32 panicHash,
        bytes32 ownerScheme,
        bytes32 salt
    ) external view returns (address) {
        return Clones.predictDeterministicAddressWithImmutableArgs(
            address(implementation),
            _args(recoveryAddress, panicHash),
            _salt(owner, guardian, delay, ownerScheme, salt)
        );
    }

    /// @notice True only for an initialised vault made by this factory. Reads code, not storage:
    ///         the account must be a clone of this implementation with the expected code length,
    ///         and initialised, which only this factory can do.
    function isVault(address account) external view returns (bool) {
        if (account.code.length != CLONE_PROXY_LENGTH + CLONE_ARGS_LENGTH) return false;
        bytes memory expected = abi.encodePacked(
            hex"363d3d373d3d3d363d73",
            address(implementation),
            hex"5af43d82803e903d91602b57fd5bf3",
            Clones.fetchCloneArgs(account)
        );
        if (account.codehash != keccak256(expected)) return false;
        return TimeVault(payable(account)).owner() != address(0);
    }

    function _args(address recoveryAddress, bytes32 panicHash) private pure returns (bytes memory) {
        return abi.encodePacked(recoveryAddress, panicHash);
    }

    function _salt(address owner, address guardian, uint64 delay, bytes32 ownerScheme, bytes32 salt)
        private
        pure
        returns (bytes32)
    {
        return keccak256(abi.encode(owner, guardian, delay, ownerScheme, salt));
    }
}
