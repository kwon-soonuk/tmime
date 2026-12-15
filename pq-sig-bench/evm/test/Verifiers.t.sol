// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {SlhDsaSha2_128s} from "../src/SlhDsaSha2_128s.sol";
import {SlhDsaSha2_128f} from "../src/SlhDsaSha2_128f.sol";
import {SlhDsaKeccak_128s} from "../src/SlhDsaKeccak_128s.sol";
import {SlhDsaKeccak_128f} from "../src/SlhDsaKeccak_128f.sol";
import {Lamport} from "../src/Lamport.sol";

interface ISlh {
    function verify(bytes calldata pk, bytes calldata message, bytes calldata ctx, bytes calldata sig)
        external
        view
        returns (bool);
    function SIG_BYTES() external view returns (uint256);
}

/// Thin external wrapper so the Lamport library can be called (and metered) like the others.
contract LamportVerifier {
    function verify(bytes32 digest, bytes32[256] calldata sig, bytes32[256] calldata others, bytes32 pkHash)
        external
        pure
        returns (bool)
    {
        return Lamport.verify(digest, sig, others, pkHash);
    }
}

/// ECRECOVER baseline measured through the same external-call path.
contract EcrecoverVerifier {
    function verify(bytes32 digest, uint8 v, bytes32 r, bytes32 s, address signer) external pure returns (bool) {
        return ecrecover(digest, v, r, s) == signer;
    }
}

contract VerifiersTest is Test {
    struct V {
        bytes pk;
        bytes msg;
        bytes ctx;
        bytes sig;
    }

    ISlh sha2s;
    ISlh sha2f;
    ISlh keccaks;
    ISlh keccakf;
    LamportVerifier lamport;
    EcrecoverVerifier ecr;

    function setUp() public {
        sha2s = ISlh(address(new SlhDsaSha2_128s()));
        sha2f = ISlh(address(new SlhDsaSha2_128f()));
        keccaks = ISlh(address(new SlhDsaKeccak_128s()));
        keccakf = ISlh(address(new SlhDsaKeccak_128f()));
        lamport = new LamportVerifier();
        ecr = new EcrecoverVerifier();
    }

    function _load(string memory name) internal view returns (V memory v) {
        string memory j = vm.readFile(string.concat("test/vectors/", name, ".json"));
        v.pk = vm.parseJsonBytes(j, ".pk");
        v.msg = vm.parseJsonBytes(j, ".msg");
        v.ctx = vm.parseJsonBytes(j, ".ctx");
        v.sig = vm.parseJsonBytes(j, ".sig");
    }

    function _flip(bytes memory b, uint256 i) internal pure returns (bytes memory c) {
        c = bytes.concat(b);
        c[i] = bytes1(uint8(c[i]) ^ 0x01);
    }

    // ------------------------------------------------------------------
    // Correctness: every valid vector passes; every tampering fails.
    // ------------------------------------------------------------------
    function _checkSet(ISlh ver, string memory prefix, uint256 forsEnd) internal view {
        for (uint256 t = 0; t < 3; t++) {
            V memory v = _load(string.concat(prefix, vm.toString(t)));
            assertEq(v.sig.length, ver.SIG_BYTES());
            assertTrue(ver.verify(v.pk, v.msg, v.ctx, v.sig), "valid vector rejected");
            uint256 n = v.sig.length;
            uint256[7] memory pos = [uint256(0), 15, 16, forsEnd - 1, forsEnd, n / 2, n - 1];
            for (uint256 k = 0; k < pos.length; k++) {
                assertFalse(ver.verify(v.pk, v.msg, v.ctx, _flip(v.sig, pos[k])), "tampered sig accepted");
            }
            assertFalse(ver.verify(v.pk, bytes.concat(v.msg, hex"00"), v.ctx, v.sig), "other msg accepted");
            assertFalse(ver.verify(v.pk, v.msg, bytes.concat(v.ctx, hex"00"), v.sig), "other ctx accepted");
            assertFalse(ver.verify(_flip(v.pk, 0), v.msg, v.ctx, v.sig), "other PK.seed accepted");
            assertFalse(ver.verify(_flip(v.pk, 31), v.msg, v.ctx, v.sig), "other PK.root accepted");
            assertFalse(ver.verify(v.pk, v.msg, v.ctx, bytes.concat(v.sig, hex"00")), "long sig accepted");
            assertFalse(ver.verify(v.pk, v.msg, new bytes(256), v.sig), "ctx > 255 accepted");
        }
    }

    // forsEnd = n + k * (a + 1) * n
    function test_sha2_128s() public view { _checkSet(sha2s, "sha2_128s_", 16 + 14 * 13 * 16); }
    function test_sha2_128f() public view { _checkSet(sha2f, "sha2_128f_", 16 + 33 * 7 * 16); }
    function test_keccak_128s() public view { _checkSet(keccaks, "keccak_128s_", 16 + 14 * 13 * 16); }
    function test_keccak_128f() public view { _checkSet(keccakf, "keccak_128f_", 16 + 33 * 7 * 16); }

    /// Random single-bit corruption anywhere in the signature must be rejected.
    function testFuzz_sha2_128s_bitflip(uint256 i, uint8 bit) public view {
        V memory v = _load("sha2_128s_0");
        i = bound(i, 0, v.sig.length - 1);
        bytes memory s = bytes.concat(v.sig);
        s[i] = bytes1(uint8(s[i]) ^ uint8(1 << (bit % 8)));
        assertFalse(sha2s.verify(v.pk, v.msg, v.ctx, s));
    }

    function test_lamport() public view {
        string memory j = vm.readFile("test/vectors/lamport_0.json");
        bytes32[256] memory sig = _arr(vm.parseJsonBytes32Array(j, ".sig"));
        bytes32[256] memory others = _arr(vm.parseJsonBytes32Array(j, ".others"));
        bytes32 digest = vm.parseJsonBytes32(j, ".digest");
        bytes32 pkHash = vm.parseJsonBytes32(j, ".pkHash");
        assertTrue(lamport.verify(digest, sig, others, pkHash));
        assertFalse(lamport.verify(digest ^ bytes32(uint256(1)), sig, others, pkHash));
    }

    function _arr(bytes32[] memory a) internal pure returns (bytes32[256] memory b) {
        require(a.length == 256, "len");
        for (uint256 i = 0; i < 256; i++) b[i] = a[i];
    }

    // ------------------------------------------------------------------
    // Gas: execution gas of the verifier call frame (vm.lastCallGas), i.e.
    // what the verifier itself burns. Excludes 21000 base and calldata gas,
    // which analysis/costs.py adds per EIP-7623.
    // ------------------------------------------------------------------
    function _gas(ISlh ver, string memory name) internal {
        for (uint256 t = 0; t < 3; t++) {
            V memory v = _load(string.concat(name, "_", vm.toString(t)));
            bool ok = ver.verify(v.pk, v.msg, v.ctx, v.sig);
            uint256 g = vm.lastCallGas().gasTotalUsed;
            assertTrue(ok);
            console.log(string.concat("GAS,", name, "_", vm.toString(t), ",", vm.toString(g), ",",
                vm.toString(v.msg.length), ",", vm.toString(v.ctx.length)));
        }
    }

    function test_gas_all() public {
        _gas(sha2s, "sha2_128s");
        _gas(sha2f, "sha2_128f");
        _gas(keccaks, "keccak_128s");
        _gas(keccakf, "keccak_128f");

        string memory j = vm.readFile("test/vectors/lamport_0.json");
        bytes32[256] memory sig = _arr(vm.parseJsonBytes32Array(j, ".sig"));
        bytes32[256] memory others = _arr(vm.parseJsonBytes32Array(j, ".others"));
        bool ok = lamport.verify(vm.parseJsonBytes32(j, ".digest"), sig, others, vm.parseJsonBytes32(j, ".pkHash"));
        assertTrue(ok);
        console.log(string.concat("GAS,lamport_0,", vm.toString(vm.lastCallGas().gasTotalUsed), ",32,0"));

        (address signer, uint256 key) = makeAddrAndKey("ecdsa-baseline");
        bytes32 digest = keccak256("tx");
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, digest);
        ok = ecr.verify(digest, v, r, s, signer);
        assertTrue(ok);
        console.log(string.concat("GAS,ecrecover_0,", vm.toString(vm.lastCallGas().gasTotalUsed), ",32,0"));
    }
}
