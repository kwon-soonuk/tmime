"""Minimal FIPS 205 (SLH-DSA) reference in pure Python, written for this benchmark.

Scope: key generation, signing and verification for the "pure" (non-prehash)
interface, with three hash instantiations:

  * "sha2"   : FIPS 205 section 11.2.1 (security category 1, n = 16) -- standard
  * "shake"  : FIPS 205 section 11.1 -- standard
  * "keccak" : NON-STANDARD research variant. Same algorithm and parameters,
               but every tweakable hash is Keccak-256 (the EVM opcode) with a
               full 32-byte ADRS and PK.seed padded to one 32-byte word. It
               exists only to measure how much of the EVM verification cost
               comes from the hash function. It is not interoperable with
               anything and must not be used to protect value.

The standard instantiations are checked against liboqs 0.17.0 in
check_vs_liboqs.py. This file is slow on purpose (clarity over speed).
"""
from __future__ import annotations

import hashlib
import hmac
from dataclasses import dataclass

try:  # Keccak-256 (pre-SHA3 padding), only needed for the research variant
    from Crypto.Hash import keccak as _keccak
except ImportError:  # pragma: no cover
    _keccak = None


@dataclass(frozen=True)
class Params:
    name: str
    n: int
    h: int
    d: int
    hp: int  # h' = h / d
    a: int
    k: int
    lg_w: int
    m: int

    @property
    def w(self) -> int:
        return 1 << self.lg_w

    @property
    def len1(self) -> int:
        return (8 * self.n + self.lg_w - 1) // self.lg_w

    @property
    def len2(self) -> int:
        x = self.len1 * (self.w - 1)
        return (x.bit_length() - 1) // self.lg_w + 1

    @property
    def wlen(self) -> int:
        return self.len1 + self.len2

    @property
    def sig_bytes(self) -> int:
        return (1 + self.k * (1 + self.a) + self.h + self.d * self.wlen) * self.n

    @property
    def pk_bytes(self) -> int:
        return 2 * self.n


PARAMS = {
    "128s": Params("128s", n=16, h=63, d=7, hp=9, a=12, k=14, lg_w=4, m=30),
    "128f": Params("128f", n=16, h=66, d=22, hp=3, a=6, k=33, lg_w=4, m=34),
}

WOTS_HASH, WOTS_PK, TREE, FORS_TREE, FORS_ROOTS, WOTS_PRF, FORS_PRF = range(7)


class ADRS:
    __slots__ = ("b",)

    def __init__(self, b: bytes | None = None):
        self.b = bytearray(32) if b is None else bytearray(b)

    def copy(self) -> "ADRS":
        return ADRS(self.b)

    def _set(self, off: int, ln: int, v: int) -> None:
        self.b[off:off + ln] = v.to_bytes(ln, "big")

    def set_layer(self, v): self._set(0, 4, v)
    def set_tree(self, v): self._set(4, 12, v)
    def set_type_and_clear(self, v):
        self._set(16, 4, v)
        self.b[20:32] = bytes(12)
    def set_keypair(self, v): self._set(20, 4, v)
    def get_keypair(self): return int.from_bytes(self.b[20:24], "big")
    def set_chain(self, v): self._set(24, 4, v)
    def set_tree_height(self, v): self._set(24, 4, v)
    def set_hash(self, v): self._set(28, 4, v)
    def set_tree_index(self, v): self._set(28, 4, v)
    def get_tree_index(self): return int.from_bytes(self.b[28:32], "big")

    def compressed(self) -> bytes:
        # FIPS 205 section 11.2: ADRSc = ADRS[3] || ADRS[8:16] || ADRS[19] || ADRS[20:32]
        b = self.b
        return bytes([b[3]]) + bytes(b[8:16]) + bytes([b[19]]) + bytes(b[20:32])


def keccak256(data: bytes) -> bytes:
    if _keccak is None:
        raise RuntimeError("pip install pycryptodome for the keccak variant")
    h = _keccak.new(digest_bits=256)
    h.update(data)
    return h.digest()


def mgf1(hashfn, seed: bytes, length: int) -> bytes:
    out = b""
    c = 0
    while len(out) < length:
        out += hashfn(seed + c.to_bytes(4, "big"))
        c += 1
    return out[:length]


class Hashes:
    """Tweakable hash functions for one instantiation."""

    def __init__(self, p: Params, family: str):
        self.p, self.family = p, family
        self.calls = 0  # counts F/H/T/PRF calls (for the cost model)

    # -- message hashing -------------------------------------------------
    def h_msg(self, R, pk_seed, pk_root, M) -> bytes:
        n, m = self.p.n, self.p.m
        if self.family == "sha2":
            inner = hashlib.sha256(R + pk_seed + pk_root + M).digest()
            return mgf1(lambda x: hashlib.sha256(x).digest(), R + pk_seed + inner, m)
        if self.family == "shake":
            return hashlib.shake_256(R + pk_seed + pk_root + M).digest(m)
        if self.family == "keccak":
            inner = keccak256(R + pk_seed + pk_root + M)
            return mgf1(keccak256, R + pk_seed + inner, m)
        raise ValueError(self.family)

    def prf_msg(self, sk_prf, opt_rand, M) -> bytes:
        n = self.p.n
        if self.family == "sha2":
            return hmac.new(sk_prf, opt_rand + M, hashlib.sha256).digest()[:n]
        if self.family == "shake":
            return hashlib.shake_256(sk_prf + opt_rand + M).digest(n)
        if self.family == "keccak":
            return keccak256(sk_prf + opt_rand + M)[:n]
        raise ValueError(self.family)

    # -- tweakable hashes (F, H, T_l and PRF share one shape) -------------
    def _th(self, pk_seed: bytes, adrs: ADRS, data: bytes) -> bytes:
        self.calls += 1
        n = self.p.n
        if self.family == "sha2":
            return hashlib.sha256(pk_seed + bytes(64 - n) + adrs.compressed() + data).digest()[:n]
        if self.family == "shake":
            return hashlib.shake_256(pk_seed + bytes(adrs.b) + data).digest(n)
        if self.family == "keccak":
            return keccak256(pk_seed + bytes(32 - n) + bytes(adrs.b) + data)[:n]
        raise ValueError(self.family)

    def F(self, pk_seed, adrs, m1): return self._th(pk_seed, adrs, m1)
    def H(self, pk_seed, adrs, m2): return self._th(pk_seed, adrs, m2)
    def T(self, pk_seed, adrs, ml): return self._th(pk_seed, adrs, ml)
    def PRF(self, pk_seed, sk_seed, adrs): return self._th(pk_seed, adrs, sk_seed)


def base_2b(X: bytes, b: int, out_len: int) -> list[int]:
    i = bits = total = 0
    out = []
    for _ in range(out_len):
        while bits < b:
            total = (total << 8) + X[i]
            i += 1
            bits += 8
        bits -= b
        out.append((total >> bits) & ((1 << b) - 1))
    return out


class SLHDSA:
    def __init__(self, param: str = "128s", family: str = "sha2"):
        self.p = PARAMS[param]
        self.family = family
        self.hs = Hashes(self.p, family)

    # ---------------- WOTS+ ----------------
    def _chain(self, X, i, s, pk_seed, adrs):
        tmp = X
        for j in range(i, i + s):
            adrs.set_hash(j)
            tmp = self.hs.F(pk_seed, adrs, tmp)
        return tmp

    def _wots_msg(self, M):
        p = self.p
        msg = base_2b(M, p.lg_w, p.len1)
        csum = sum(p.w - 1 - x for x in msg)
        csum <<= (8 - ((p.len2 * p.lg_w) % 8)) % 8
        msg += base_2b(csum.to_bytes((p.len2 * p.lg_w + 7) // 8, "big"), p.lg_w, p.len2)
        return msg

    def _wots_pkgen(self, sk_seed, pk_seed, adrs):
        p = self.p
        sk_adrs = adrs.copy()
        sk_adrs.set_type_and_clear(WOTS_PRF)
        sk_adrs.set_keypair(adrs.get_keypair())
        tmp = b""
        for i in range(p.wlen):
            sk_adrs.set_chain(i)
            sk = self.hs.PRF(pk_seed, sk_seed, sk_adrs)
            adrs.set_chain(i)
            tmp += self._chain(sk, 0, p.w - 1, pk_seed, adrs)
        pk_adrs = adrs.copy()
        pk_adrs.set_type_and_clear(WOTS_PK)
        pk_adrs.set_keypair(adrs.get_keypair())
        return self.hs.T(pk_seed, pk_adrs, tmp)

    def _wots_sign(self, M, sk_seed, pk_seed, adrs):
        p = self.p
        msg = self._wots_msg(M)
        sk_adrs = adrs.copy()
        sk_adrs.set_type_and_clear(WOTS_PRF)
        sk_adrs.set_keypair(adrs.get_keypair())
        sig = b""
        for i in range(p.wlen):
            sk_adrs.set_chain(i)
            sk = self.hs.PRF(pk_seed, sk_seed, sk_adrs)
            adrs.set_chain(i)
            sig += self._chain(sk, 0, msg[i], pk_seed, adrs)
        return sig

    def _wots_pk_from_sig(self, sig, M, pk_seed, adrs):
        p, n = self.p, self.p.n
        msg = self._wots_msg(M)
        tmp = b""
        for i in range(p.wlen):
            adrs.set_chain(i)
            tmp += self._chain(sig[i * n:(i + 1) * n], msg[i], p.w - 1 - msg[i], pk_seed, adrs)
        pk_adrs = adrs.copy()
        pk_adrs.set_type_and_clear(WOTS_PK)
        pk_adrs.set_keypair(adrs.get_keypair())
        return self.hs.T(pk_seed, pk_adrs, tmp)

    # ---------------- XMSS ----------------
    def _xmss_node(self, sk_seed, i, z, pk_seed, adrs):
        if z == 0:
            adrs.set_type_and_clear(WOTS_HASH)
            adrs.set_keypair(i)
            return self._wots_pkgen(sk_seed, pk_seed, adrs)
        l = self._xmss_node(sk_seed, 2 * i, z - 1, pk_seed, adrs)
        r = self._xmss_node(sk_seed, 2 * i + 1, z - 1, pk_seed, adrs)
        adrs.set_type_and_clear(TREE)
        adrs.set_tree_height(z)
        adrs.set_tree_index(i)
        return self.hs.H(pk_seed, adrs, l + r)

    def _xmss_sign(self, M, sk_seed, idx, pk_seed, adrs):
        auth = b""
        for j in range(self.p.hp):
            k = (idx >> j) ^ 1
            auth += self._xmss_node(sk_seed, k, j, pk_seed, adrs)
        adrs.set_type_and_clear(WOTS_HASH)
        adrs.set_keypair(idx)
        return self._wots_sign(M, sk_seed, pk_seed, adrs) + auth

    def _xmss_pk_from_sig(self, idx, sig_xmss, M, pk_seed, adrs):
        p, n = self.p, self.p.n
        adrs.set_type_and_clear(WOTS_HASH)
        adrs.set_keypair(idx)
        sig = sig_xmss[:p.wlen * n]
        auth = sig_xmss[p.wlen * n:]
        node = self._wots_pk_from_sig(sig, M, pk_seed, adrs)
        adrs.set_type_and_clear(TREE)
        adrs.set_tree_index(idx)
        for k in range(p.hp):
            adrs.set_tree_height(k + 1)
            a_k = auth[k * n:(k + 1) * n]
            if (idx >> k) & 1 == 0:
                adrs.set_tree_index(adrs.get_tree_index() // 2)
                node = self.hs.H(pk_seed, adrs, node + a_k)
            else:
                adrs.set_tree_index((adrs.get_tree_index() - 1) // 2)
                node = self.hs.H(pk_seed, adrs, a_k + node)
        return node

    # ---------------- hypertree ----------------
    def _ht_sign(self, M, sk_seed, pk_seed, idx_tree, idx_leaf):
        p = self.p
        adrs = ADRS()
        adrs.set_tree(idx_tree)
        sig_tmp = self._xmss_sign(M, sk_seed, idx_leaf, pk_seed, adrs)
        sig_ht = sig_tmp
        root = self._xmss_pk_from_sig(idx_leaf, sig_tmp, M, pk_seed, adrs)
        for j in range(1, p.d):
            idx_leaf = idx_tree % (1 << p.hp)
            idx_tree >>= p.hp
            adrs.set_layer(j)
            adrs.set_tree(idx_tree)
            sig_tmp = self._xmss_sign(root, sk_seed, idx_leaf, pk_seed, adrs)
            sig_ht += sig_tmp
            if j < p.d - 1:
                root = self._xmss_pk_from_sig(idx_leaf, sig_tmp, root, pk_seed, adrs)
        return sig_ht

    def _ht_verify(self, M, sig_ht, pk_seed, idx_tree, idx_leaf, pk_root):
        p, n = self.p, self.p.n
        xs = (p.hp + p.wlen) * n
        adrs = ADRS()
        adrs.set_tree(idx_tree)
        node = self._xmss_pk_from_sig(idx_leaf, sig_ht[:xs], M, pk_seed, adrs)
        for j in range(1, p.d):
            idx_leaf = idx_tree % (1 << p.hp)
            idx_tree >>= p.hp
            adrs.set_layer(j)
            adrs.set_tree(idx_tree)
            node = self._xmss_pk_from_sig(idx_leaf, sig_ht[j * xs:(j + 1) * xs], node, pk_seed, adrs)
        return node == pk_root

    # ---------------- FORS ----------------
    def _fors_skgen(self, sk_seed, pk_seed, adrs, idx):
        sk_adrs = adrs.copy()
        sk_adrs.set_type_and_clear(FORS_PRF)
        sk_adrs.set_keypair(adrs.get_keypair())
        sk_adrs.set_tree_index(idx)
        return self.hs.PRF(pk_seed, sk_seed, sk_adrs)

    def _fors_node(self, sk_seed, i, z, pk_seed, adrs):
        if z == 0:
            sk = self._fors_skgen(sk_seed, pk_seed, adrs, i)
            adrs.set_tree_height(0)
            adrs.set_tree_index(i)
            return self.hs.F(pk_seed, adrs, sk)
        l = self._fors_node(sk_seed, 2 * i, z - 1, pk_seed, adrs)
        r = self._fors_node(sk_seed, 2 * i + 1, z - 1, pk_seed, adrs)
        adrs.set_tree_height(z)
        adrs.set_tree_index(i)
        return self.hs.H(pk_seed, adrs, l + r)

    def _fors_sign(self, md, sk_seed, pk_seed, adrs):
        p = self.p
        idx = base_2b(md, p.a, p.k)
        out = b""
        for i in range(p.k):
            out += self._fors_skgen(sk_seed, pk_seed, adrs, (i << p.a) + idx[i])
            for j in range(p.a):
                s = (idx[i] >> j) ^ 1
                out += self._fors_node(sk_seed, (i << (p.a - j)) + s, j, pk_seed, adrs)
        return out

    def _fors_pk_from_sig(self, sig_fors, md, pk_seed, adrs):
        p, n = self.p, self.p.n
        idx = base_2b(md, p.a, p.k)
        roots = b""
        for i in range(p.k):
            base = i * (p.a + 1) * n
            sk = sig_fors[base:base + n]
            adrs.set_tree_height(0)
            adrs.set_tree_index((i << p.a) + idx[i])
            node = self.hs.F(pk_seed, adrs, sk)
            for j in range(p.a):
                a_j = sig_fors[base + (j + 1) * n:base + (j + 2) * n]
                adrs.set_tree_height(j + 1)
                if (idx[i] >> j) & 1 == 0:
                    adrs.set_tree_index(adrs.get_tree_index() // 2)
                    node = self.hs.H(pk_seed, adrs, node + a_j)
                else:
                    adrs.set_tree_index((adrs.get_tree_index() - 1) // 2)
                    node = self.hs.H(pk_seed, adrs, a_j + node)
            roots += node
        pk_adrs = adrs.copy()
        pk_adrs.set_type_and_clear(FORS_ROOTS)
        pk_adrs.set_keypair(adrs.get_keypair())
        return self.hs.T(pk_seed, pk_adrs, roots)

    # ---------------- top level ----------------
    def _split_digest(self, digest):
        p = self.p
        ka = (p.k * p.a + 7) // 8
        tb = (p.h - p.hp + 7) // 8
        lb = (p.hp + 7) // 8
        md = digest[:ka]
        idx_tree = int.from_bytes(digest[ka:ka + tb], "big") % (1 << (p.h - p.hp))
        idx_leaf = int.from_bytes(digest[ka + tb:ka + tb + lb], "big") % (1 << p.hp)
        return md, idx_tree, idx_leaf

    def keygen_from_seeds(self, sk_seed: bytes, sk_prf: bytes, pk_seed: bytes):
        p = self.p
        adrs = ADRS()
        adrs.set_layer(p.d - 1)
        pk_root = self._xmss_node(sk_seed, 0, p.hp, pk_seed, adrs)
        sk = sk_seed + sk_prf + pk_seed + pk_root
        pk = pk_seed + pk_root
        return pk, sk

    def sign_internal(self, M: bytes, sk: bytes, addrnd: bytes | None = None) -> bytes:
        p, n = self.p, self.p.n
        sk_seed, sk_prf, pk_seed, pk_root = (sk[i * n:(i + 1) * n] for i in range(4))
        opt_rand = pk_seed if addrnd is None else addrnd
        R = self.hs.prf_msg(sk_prf, opt_rand, M)
        md, idx_tree, idx_leaf = self._split_digest(self.hs.h_msg(R, pk_seed, pk_root, M))
        adrs = ADRS()
        adrs.set_tree(idx_tree)
        adrs.set_type_and_clear(FORS_TREE)
        adrs.set_keypair(idx_leaf)
        sig_fors = self._fors_sign(md, sk_seed, pk_seed, adrs)
        pk_fors = self._fors_pk_from_sig(sig_fors, md, pk_seed, adrs)
        sig_ht = self._ht_sign(pk_fors, sk_seed, pk_seed, idx_tree, idx_leaf)
        return R + sig_fors + sig_ht

    def verify_internal(self, M: bytes, sig: bytes, pk: bytes) -> bool:
        p, n = self.p, self.p.n
        if len(sig) != p.sig_bytes or len(pk) != 2 * n:
            return False
        pk_seed, pk_root = pk[:n], pk[n:]
        R = sig[:n]
        fl = p.k * (1 + p.a) * n
        sig_fors, sig_ht = sig[n:n + fl], sig[n + fl:]
        md, idx_tree, idx_leaf = self._split_digest(self.hs.h_msg(R, pk_seed, pk_root, M))
        adrs = ADRS()
        adrs.set_tree(idx_tree)
        adrs.set_type_and_clear(FORS_TREE)
        adrs.set_keypair(idx_leaf)
        pk_fors = self._fors_pk_from_sig(sig_fors, md, pk_seed, adrs)
        return self._ht_verify(pk_fors, sig_ht, pk_seed, idx_tree, idx_leaf, pk_root)

    # FIPS 205 Algorithms 22 / 24 (pure, with context string)
    @staticmethod
    def encode_pure(M: bytes, ctx: bytes = b"") -> bytes:
        if len(ctx) > 255:
            raise ValueError("ctx too long")
        return bytes([0, len(ctx)]) + ctx + M

    def sign(self, M, sk, ctx=b"", addrnd=None):
        return self.sign_internal(self.encode_pure(M, ctx), sk, addrnd)

    def verify(self, M, sig, pk, ctx=b""):
        if len(ctx) > 255:
            return False
        return self.verify_internal(self.encode_pure(M, ctx), sig, pk)
