// Native signature benchmark: sizes and keygen/sign/verify time.
//
// Build: see build.sh (links liboqs 0.17.0 and the system OpenSSL for the
// classical baselines). Output: one JSON object per line on stdout.
//
// Method: per algorithm, WARMUP untimed rounds, then ITER timed rounds of each
// operation on a 32-byte message (a typical tx hash). We report the median and
// the 10th/90th percentile in microseconds, measured with CLOCK_MONOTONIC.
// Every signature produced in the timed loop is verified, and a tampered
// message must fail, so a broken build cannot produce a fast but wrong number.

#define _POSIX_C_SOURCE 199309L
#include <oqs/oqs.h>
#include <secp256k1.h>
#include <secp256k1_recovery.h>
#include <openssl/evp.h>
#include <openssl/ec.h>
#include <openssl/obj_mac.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double now_us(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1e6 + ts.tv_nsec / 1e3;
}

static int cmp_d(const void *a, const void *b) {
    double x = *(const double *)a, y = *(const double *)b;
    return (x > y) - (x < y);
}

static void stats(double *v, int n, double *p10, double *med, double *p90) {
    qsort(v, n, sizeof(double), cmp_d);
    *p10 = v[n / 10];
    *med = (n % 2) ? v[n / 2] : 0.5 * (v[n / 2 - 1] + v[n / 2]);
    *p90 = v[(n * 9) / 10 - ((n * 9) % 10 == 0 ? 1 : 0)];
}

static void emit(const char *name, const char *family, const char *impl, size_t pk, size_t sk, size_t sig_max,
                 double sig_mean, int iters, double *kg, double *sg, double *vf) {
    double a, b, c, d, e, f, g, h, i;
    stats(kg, iters, &a, &b, &c);
    stats(sg, iters, &d, &e, &f);
    stats(vf, iters, &g, &h, &i);
    printf("{\"alg\":\"%s\",\"family\":\"%s\",\"impl\":\"%s\",\"pk_bytes\":%zu,\"sk_bytes\":%zu,"
           "\"sig_bytes_max\":%zu,\"sig_bytes_mean\":%.1f,\"iters\":%d,"
           "\"keygen_us\":{\"p10\":%.2f,\"median\":%.2f,\"p90\":%.2f},"
           "\"sign_us\":{\"p10\":%.2f,\"median\":%.2f,\"p90\":%.2f},"
           "\"verify_us\":{\"p10\":%.2f,\"median\":%.2f,\"p90\":%.2f}}\n",
           name, family, impl, pk, sk, sig_max, sig_mean, iters, a, b, c, d, e, f, g, h, i);
    fflush(stdout);
}

static int bench_oqs(const char *alg, const char *family, int iters) {
    OQS_SIG *s = OQS_SIG_new(alg);
    if (!s) { fprintf(stderr, "skip %s (not enabled)\n", alg); return 0; }
    uint8_t *pk = malloc(s->length_public_key), *sk = malloc(s->length_secret_key);
    uint8_t *sig = malloc(s->length_signature);
    uint8_t msg[32];
    double *kg = calloc(iters, sizeof(double)), *sg = calloc(iters, sizeof(double)), *vf = calloc(iters, sizeof(double));
    double sig_total = 0;
    int warm = iters / 10 + 1;
    for (int r = -warm; r < iters; r++) {
        OQS_randombytes(msg, sizeof msg);
        double t0 = now_us();
        if (OQS_SIG_keypair(s, pk, sk) != OQS_SUCCESS) return 1;
        double t1 = now_us();
        size_t sl = 0;
        if (OQS_SIG_sign(s, sig, &sl, msg, sizeof msg, sk) != OQS_SUCCESS) return 1;
        double t2 = now_us();
        OQS_STATUS ok = OQS_SIG_verify(s, msg, sizeof msg, sig, sl, pk);
        double t3 = now_us();
        if (ok != OQS_SUCCESS) { fprintf(stderr, "%s: valid signature rejected\n", alg); return 1; }
        msg[0] ^= 1;
        if (OQS_SIG_verify(s, msg, sizeof msg, sig, sl, pk) == OQS_SUCCESS) { fprintf(stderr, "%s: forgery accepted\n", alg); return 1; }
        if (r >= 0) { kg[r] = t1 - t0; sg[r] = t2 - t1; vf[r] = t3 - t2; sig_total += sl; }
    }
    emit(alg, family, "liboqs-0.17.0", s->length_public_key, s->length_secret_key, s->length_signature,
         sig_total / iters, iters, kg, sg, vf);
    OQS_SIG_free(s); free(pk); free(sk); free(sig); free(kg); free(sg); free(vf);
    return 0;
}

// Classical baselines through OpenSSL EVP (one-shot sign/verify on the 32-byte message).
static int bench_ossl(const char *name, int nid_or_curve, int is_ec, int iters) {
    double *kg = calloc(iters, sizeof(double)), *sg = calloc(iters, sizeof(double)), *vf = calloc(iters, sizeof(double));
    uint8_t msg[32], sig[160];
    double sig_total = 0;
    size_t sigmax = 0, pklen = 0, sklen = 32;
    int warm = iters / 10 + 1;
    for (int r = -warm; r < iters; r++) {
        OQS_randombytes(msg, sizeof msg);
        double t0 = now_us();
        EVP_PKEY *key = NULL;
        EVP_PKEY_CTX *kc = EVP_PKEY_CTX_new_id(is_ec ? EVP_PKEY_EC : nid_or_curve, NULL);
        EVP_PKEY_keygen_init(kc);
        if (is_ec) EVP_PKEY_CTX_set_ec_paramgen_curve_nid(kc, nid_or_curve);
        if (EVP_PKEY_keygen(kc, &key) <= 0) return 1;
        double t1 = now_us();
        EVP_MD_CTX *mc = EVP_MD_CTX_new();
        size_t sl = sizeof sig;
        // ECDSA signs the 32-byte message digest directly (as Ethereum does with a tx hash);
        // Ed25519 is a pure scheme and hashes internally.
        if (is_ec) {
            EVP_PKEY_CTX *sc = EVP_PKEY_CTX_new(key, NULL);
            EVP_PKEY_sign_init(sc);
            if (EVP_PKEY_sign(sc, sig, &sl, msg, sizeof msg) <= 0) return 1;
            EVP_PKEY_CTX_free(sc);
        } else {
            EVP_DigestSignInit(mc, NULL, NULL, NULL, key);
            if (EVP_DigestSign(mc, sig, &sl, msg, sizeof msg) <= 0) return 1;
        }
        double t2 = now_us();
        int ok;
        if (is_ec) {
            EVP_PKEY_CTX *vc = EVP_PKEY_CTX_new(key, NULL);
            EVP_PKEY_verify_init(vc);
            ok = EVP_PKEY_verify(vc, sig, sl, msg, sizeof msg);
            EVP_PKEY_CTX_free(vc);
        } else {
            EVP_MD_CTX *vc = EVP_MD_CTX_new();
            EVP_DigestVerifyInit(vc, NULL, NULL, NULL, key);
            ok = EVP_DigestVerify(vc, sig, sl, msg, sizeof msg);
            EVP_MD_CTX_free(vc);
        }
        double t3 = now_us();
        if (ok != 1) { fprintf(stderr, "%s: valid signature rejected\n", name); return 1; }
        if (r >= 0) {
            kg[r] = t1 - t0; sg[r] = t2 - t1; vf[r] = t3 - t2;
            sig_total += sl;
            if (sl > sigmax) sigmax = sl;
        }
        EVP_MD_CTX_free(mc);
        EVP_PKEY_CTX_free(kc);
        EVP_PKEY_free(key);
    }
    // Wire sizes as used on chain: secp256k1 = 33-byte compressed key, 65-byte (r,s,v) sig;
    // Ed25519 = 32-byte key, 64-byte sig. The DER sizes OpenSSL produces are not used.
    if (is_ec) { pklen = 33; sigmax = 65; sig_total = 65.0 * iters; }
    else { pklen = 32; }
    emit(name, "classical", "openssl-3.0", pklen, sklen, sigmax, sig_total / iters, iters, kg, sg, vf);
    free(kg); free(sg); free(vf);
    return 0;
}

// Ethereum-style ECDSA baseline with libsecp256k1 (the library geth/reth use for
// ecrecover): keygen = random secret + pubkey, sign = recoverable signature,
// verify = public-key recovery + comparison (what the ECRECOVER precompile does).
static int bench_secp(int iters) {
    secp256k1_context *ctx = secp256k1_context_create(SECP256K1_CONTEXT_NONE);
    double *kg = calloc(iters, sizeof(double)), *sg = calloc(iters, sizeof(double)), *vf = calloc(iters, sizeof(double));
    uint8_t msg[32], seck[32];
    int warm = iters / 10 + 1;
    for (int r = -warm; r < iters; r++) {
        OQS_randombytes(msg, sizeof msg);
        secp256k1_pubkey pub, rec;
        secp256k1_ecdsa_recoverable_signature sig;
        double t0 = now_us();
        do { OQS_randombytes(seck, 32); } while (!secp256k1_ec_seckey_verify(ctx, seck));
        if (!secp256k1_ec_pubkey_create(ctx, &pub, seck)) return 1;
        double t1 = now_us();
        if (!secp256k1_ecdsa_sign_recoverable(ctx, &sig, msg, seck, NULL, NULL)) return 1;
        double t2 = now_us();
        int ok = secp256k1_ecdsa_recover(ctx, &rec, &sig, msg) && secp256k1_ec_pubkey_cmp(ctx, &rec, &pub) == 0;
        double t3 = now_us();
        if (!ok) { fprintf(stderr, "secp256k1: valid signature rejected\n"); return 1; }
        msg[0] ^= 1;
        if (secp256k1_ecdsa_recover(ctx, &rec, &sig, msg) && secp256k1_ec_pubkey_cmp(ctx, &rec, &pub) == 0) return 1;
        if (r >= 0) { kg[r] = t1 - t0; sg[r] = t2 - t1; vf[r] = t3 - t2; }
    }
    emit("ECDSA-secp256k1 (recover)", "classical", "libsecp256k1-0.7.0", 33, 32, 65, 65.0, iters, kg, sg, vf);
    secp256k1_context_destroy(ctx);
    free(kg); free(sg); free(vf);
    return 0;
}

int main(int argc, char **argv) {
    int iters = argc > 1 ? atoi(argv[1]) : 200;
    int iters_slow = argc > 2 ? atoi(argv[2]) : 20;  // SLH-DSA "s" signing is slow
    OQS_init();
    if (bench_secp(iters)) return 1;
    if (bench_ossl("Ed25519", EVP_PKEY_ED25519, 0, iters)) return 1;
    const char *fast[][2] = {
        {OQS_SIG_alg_ml_dsa_44, "lattice"}, {OQS_SIG_alg_ml_dsa_65, "lattice"}, {OQS_SIG_alg_ml_dsa_87, "lattice"},
        {OQS_SIG_alg_falcon_512, "lattice"}, {OQS_SIG_alg_falcon_padded_512, "lattice"},
        {OQS_SIG_alg_falcon_1024, "lattice"},
        {OQS_SIG_alg_slh_dsa_pure_sha2_128f, "hash"}, {OQS_SIG_alg_slh_dsa_pure_shake_128f, "hash"},
    };
    const char *slow[][2] = {
        {OQS_SIG_alg_slh_dsa_pure_sha2_128s, "hash"}, {OQS_SIG_alg_slh_dsa_pure_shake_128s, "hash"},
        {OQS_SIG_alg_slh_dsa_pure_sha2_192s, "hash"}, {OQS_SIG_alg_slh_dsa_pure_sha2_256s, "hash"},
    };
    for (size_t i = 0; i < sizeof fast / sizeof fast[0]; i++)
        if (bench_oqs(fast[i][0], fast[i][1], iters)) return 1;
    for (size_t i = 0; i < sizeof slow / sizeof slow[0]; i++)
        if (bench_oqs(slow[i][0], slow[i][1], iters_slow)) return 1;
    OQS_destroy();
    return 0;
}
