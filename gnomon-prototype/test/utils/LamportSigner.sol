// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/// @dev Test-only Lamport key generation and signing. Secret keys are derived from a seed so a
///      test can rebuild any member's k-th key. Never derive real keys like this: a real secret
///      key is 512 independent random values kept off chain.
library LamportSigner {
    function secret(bytes32 seed, uint256 i, uint256 bit) internal pure returns (bytes32) {
        return keccak256(abi.encode(seed, i, bit));
    }

    function pkHash(bytes32 seed) internal pure returns (bytes32) {
        bytes32[512] memory pk;
        for (uint256 i = 0; i < 256; ++i) {
            pk[2 * i] = keccak256(abi.encodePacked(secret(seed, i, 0)));
            pk[2 * i + 1] = keccak256(abi.encodePacked(secret(seed, i, 1)));
        }
        return keccak256(abi.encodePacked(pk));
    }

    function sign(bytes32 seed, bytes32 digest)
        internal
        pure
        returns (bytes32[256] memory sig, bytes32[256] memory others)
    {
        uint256 d = uint256(digest);
        for (uint256 i = 0; i < 256; ++i) {
            uint256 bit = (d >> (255 - i)) & 1;
            sig[i] = secret(seed, i, bit);
            others[i] = keccak256(abi.encodePacked(secret(seed, i, 1 - bit)));
        }
    }

    /// @dev The k-th key of a member: one seed per key so every key is used once.
    function keySeed(bytes32 memberSecret, uint256 k) internal pure returns (bytes32) {
        return keccak256(abi.encode(memberSecret, k));
    }
}
