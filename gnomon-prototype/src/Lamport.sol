// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/// @title Lamport
/// @notice Verifier for Lamport one-time signatures over a 256-bit digest, using keccak256.
///
/// Why this exists: council keys are the most valuable keys in the system, so the stress test
/// asked for them to become post-quantum before user keys do (invariant I12). A Lamport signature
/// relies only on a hash function, the same family of assumption as SLH-DSA (FIPS 205) and the
/// XMSS-style signatures Ethereum is preparing for its consensus layer. Grover's algorithm only
/// halves the security of a 256-bit hash preimage, so this stays at roughly 128-bit security
/// against a quantum attacker.
///
/// Scheme:
///   secret key  sk[i][b] for i in 0..255 and b in {0, 1}: 512 random 32-byte values.
///   public key  pk[i][b] = keccak256(sk[i][b]); only its hash is stored on chain:
///               pkHash = keccak256(abi.encodePacked(pk[0][0], pk[0][1], ..., pk[255][1])).
///   signature   for each bit i of the digest (most significant first), reveal sk[i][bit].
///   `others`    for each i, the public half that was not revealed: pk[i][1 - bit]. With it
///               the verifier can rebuild the whole public key and compare its hash.
///
/// One-time: every signature reveals half of the secret key. Signing two different digests with
/// one key lets anyone forge more signatures, so callers must retire a key after one use. The
/// bridge enforces that by rotating to a fresh key in the same transaction.
///
/// @dev Prototype for learning and research. Not audited. Do not use with real funds.
library Lamport {
    uint256 internal constant BITS = 256;

    /// @return True if `sig` and `others` form a valid signature of `digest` under `pkHash`.
    function verify(bytes32 digest, bytes32[256] calldata sig, bytes32[256] calldata others, bytes32 pkHash)
        internal
        pure
        returns (bool)
    {
        bytes32[512] memory pk;
        uint256 d = uint256(digest);
        for (uint256 i = 0; i < BITS; ++i) {
            bytes32 revealed = keccak256(abi.encodePacked(sig[i]));
            if ((d >> (BITS - 1 - i)) & 1 == 0) {
                pk[2 * i] = revealed;
                pk[2 * i + 1] = others[i];
            } else {
                pk[2 * i] = others[i];
                pk[2 * i + 1] = revealed;
            }
        }
        return keccak256(abi.encodePacked(pk)) == pkHash;
    }
}
