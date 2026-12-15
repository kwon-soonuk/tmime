// Tiny liboqs CLI used to cross-check the Python FIPS 205 reference.
//   slh_tool sign   ALG MSG_HEX CTX_HEX              -> "PK_HEX SIG_HEX"
//   slh_tool verify ALG PK_HEX MSG_HEX CTX_HEX SIG_HEX -> "1" or "0"
#include <oqs/oqs.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static size_t unhex(const char *h, uint8_t **out) {
    size_t n = strlen(h) / 2;
    *out = malloc(n ? n : 1);
    for (size_t i = 0; i < n; i++) sscanf(h + 2 * i, "%2hhx", &(*out)[i]);
    return n;
}

static void hex(const uint8_t *b, size_t n) {
    for (size_t i = 0; i < n; i++) printf("%02x", b[i]);
}

int main(int argc, char **argv) {
    if (argc < 5) return 2;
    OQS_init();
    OQS_SIG *s = OQS_SIG_new(argv[2]);
    if (!s) return 3;
    if (!strcmp(argv[1], "sign")) {
        uint8_t *m, *c;
        size_t ml = unhex(argv[3], &m), cl = unhex(argv[4], &c);
        uint8_t *pk = malloc(s->length_public_key), *sk = malloc(s->length_secret_key), *sig = malloc(s->length_signature);
        size_t sl;
        if (OQS_SIG_keypair(s, pk, sk) != OQS_SUCCESS) return 4;
        if (OQS_SIG_sign_with_ctx_str(s, sig, &sl, m, ml, c, cl, sk) != OQS_SUCCESS) return 5;
        hex(pk, s->length_public_key);
        printf(" ");
        hex(sig, sl);
        printf("\n");
        return 0;
    }
    if (!strcmp(argv[1], "verify") && argc == 7) {
        uint8_t *pk, *m, *c, *sig;
        unhex(argv[3], &pk);
        size_t ml = unhex(argv[4], &m), cl = unhex(argv[5], &c), sl = unhex(argv[6], &sig);
        printf("%d\n", OQS_SIG_verify_with_ctx_str(s, m, ml, sig, sl, c, cl, pk) == OQS_SUCCESS);
        return 0;
    }
    return 2;
}
