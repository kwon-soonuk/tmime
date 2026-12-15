// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {ISP1Verifier} from "./sp1/ISP1Verifier.sol";

/// @title GnomonRollup (bench model)
/// @notice Minimal L1 settlement for a Gnomon ZK rollup batch: verify one SP1
///         proof (Groth16/PLONK-wrapped STARK), check it continues from the
///         current state root and time, then move the root. Not production code.
/// @dev Public values = bincode(BatchOutput) = old_root(32) | new_root(32) |
///      da_commitment(32) | now(u64 LE) | n_txs(u32 LE)  -> 108 bytes.
contract GnomonRollup {
    ISP1Verifier public immutable verifier;
    bytes32 public immutable programVKey;
    /// @notice true = also keep every root in a mapping (one NEW storage slot per batch).
    bool public immutable appendHistory;

    bytes32 public stateRoot;
    uint64 public lastBatchTime;
    uint64 public batchCount;
    mapping(uint256 => bytes32) public rootHistory;

    event BatchSettled(uint256 indexed batch, bytes32 newRoot, bytes32 daCommitment, uint32 nTxs);

    error BadPublicValues();
    error StaleRoot();
    error BadTime();

    constructor(ISP1Verifier verifier_, bytes32 programVKey_, bytes32 genesisRoot, bool appendHistory_) {
        verifier = verifier_;
        programVKey = programVKey_;
        stateRoot = genesisRoot;
        appendHistory = appendHistory_;
    }

    function submitBatch(bytes calldata publicValues, bytes calldata proof) external {
        verifier.verifyProof(programVKey, publicValues, proof);
        _apply(publicValues);
    }

    function _apply(bytes calldata pv) internal {
        if (pv.length != 108) revert BadPublicValues();
        bytes32 oldRoot = bytes32(pv[0:32]);
        bytes32 newRoot = bytes32(pv[32:64]);
        bytes32 da = bytes32(pv[64:96]);
        uint64 t = uint64(_le(pv[96:104]));
        uint32 n = uint32(_le(pv[104:108]));
        if (oldRoot != stateRoot) revert StaleRoot();
        if (t > block.timestamp || t < lastBatchTime) revert BadTime();
        stateRoot = newRoot;
        lastBatchTime = t;
        uint64 b = ++batchCount;
        if (appendHistory) rootHistory[b] = newRoot;
        emit BatchSettled(b, newRoot, da, n);
    }

    function _le(bytes calldata b) internal pure returns (uint256 v) {
        for (uint256 i = b.length; i > 0; --i) {
            v = (v << 8) | uint8(b[i - 1]);
        }
    }
}

/// @notice Same bookkeeping, but verifies a *separate* real SP1 fixture proof.
/// Used only when no Groth16 proof of the Gnomon program itself is available:
/// the verifier work is real and identical in kind; the extra fixture public
/// values (96 bytes) add a little calldata, reported in the results.
contract GnomonRollupFixtureHarness is GnomonRollup {
    bytes32 public immutable fixtureVKey;

    constructor(ISP1Verifier v, bytes32 fixtureVKey_, bytes32 genesisRoot, bool appendHistory_)
        GnomonRollup(v, bytes32(0), genesisRoot, appendHistory_)
    {
        fixtureVKey = fixtureVKey_;
    }

    function submitBatchWithFixture(bytes calldata gnomonPublicValues, bytes calldata fixturePublicValues, bytes calldata proof)
        external
    {
        verifier.verifyProof(fixtureVKey, fixturePublicValues, proof);
        _apply(gnomonPublicValues);
    }
}

/// @notice Calls verifyProof as a state-changing tx so a receipt shows its full cost.
contract VerifyOnly {
    event Ok();

    function verify(ISP1Verifier v, bytes32 vkey, bytes calldata pv, bytes calldata proof) external {
        v.verifyProof(vkey, pv, proof);
        emit Ok();
    }
}
