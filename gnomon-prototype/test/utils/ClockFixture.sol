// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {CryptoClock} from "../../src/CryptoClock.sol";

/// @dev Shared CryptoClock setup. Genesis dates follow NIST IR 8547 (final, 2026): quantum-
///      vulnerable signatures are deprecated after 2030 and disallowed after 2035. The
///      post-quantum schemes start with no end date.
abstract contract ClockFixture is Test {
    uint64 internal constant CLOCK_TIMELOCK = 14 days;
    uint64 internal constant CLOCK_NOTICE = 45 days;
    /// 2031-01-01 00:00:00 UTC and 2036-01-01 00:00:00 UTC.
    uint64 internal constant ECDSA_DEPRECATE = 1_924_992_000;
    uint64 internal constant ECDSA_DISALLOW = 2_082_758_400;

    bytes32 internal constant ECDSA = keccak256("ECDSA-secp256k1");
    bytes32 internal constant ML_DSA = keccak256("ML-DSA-44");
    bytes32 internal constant SLH_DSA = keccak256("SLH-DSA-SHA2-128s");
    bytes32 internal constant LAMPORT = keccak256("Lamport-Keccak256");
    bytes32 internal constant LEAN_SPHINCS = keccak256("leanSPHINCS");

    CryptoClock internal clock;
    address internal clockGovernor = makeAddr("clockGovernor");
    address internal clockCouncil = makeAddr("clockCouncil");

    function _presets() internal pure returns (CryptoClock.Preset[] memory p) {
        uint64 never = type(uint64).max;
        p = new CryptoClock.Preset[](4);
        p[0] = CryptoClock.Preset(ECDSA, ECDSA_DEPRECATE, ECDSA_DISALLOW);
        p[1] = CryptoClock.Preset(ML_DSA, never, never);
        p[2] = CryptoClock.Preset(SLH_DSA, never, never);
        p[3] = CryptoClock.Preset(LAMPORT, never, never);
    }

    function _deployClock() internal returns (CryptoClock) {
        clock = new CryptoClock(clockGovernor, clockCouncil, CLOCK_TIMELOCK, CLOCK_NOTICE, _presets());
        return clock;
    }

    /// Council deprecates a scheme now and starts its disallow countdown at the shortest notice.
    function _deprecateNow(bytes32 scheme) internal {
        vm.prank(clockCouncil);
        clock.tighten(scheme, uint64(block.timestamp), uint64(block.timestamp) + CLOCK_NOTICE);
    }
}
