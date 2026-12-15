// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {ClockFixture} from "./ClockFixture.sol";
import {TimeVault} from "../../src/TimeVault.sol";
import {VaultFactory} from "../../src/VaultFactory.sol";

/// @dev Since v0.3.1 a vault is a clone made by VaultFactory (ADR-22). Tests create vaults the
///      way users do, so every TimeVault test runs against a clone, not a full deployment.
abstract contract VaultFixture is ClockFixture {
    VaultFactory internal factory;
    uint256 private _saltNonce;

    /// Deploys a clock and a factory that uses it.
    function _deployClockAndFactory() internal {
        _deployClock();
        factory = new VaultFactory(clock);
    }

    /// Creates a vault through the factory. Each call uses a fresh salt, so a test can create
    /// vaults with the same settings without hitting the CREATE2 address of an earlier one.
    function _newVault(
        address owner_,
        address guardian_,
        address recovery_,
        uint64 delay_,
        bytes32 panicHash_,
        bytes32 scheme_
    ) internal returns (TimeVault) {
        return factory.createVault(
            owner_, guardian_, recovery_, delay_, panicHash_, scheme_, bytes32(_saltNonce++)
        );
    }
}
