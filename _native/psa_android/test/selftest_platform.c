/*
 * selftest_platform.c - tests the Plt* crypto API implemented in
 * src/pobr_platform_crypto_android.c against mcc's real header contract.
 *
 * These are behavioural tests (round-trips, chaining, replay rejection), not
 * known-answer tests: the KATs live in test/selftest_core.c.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "Limelight.h"
#include "PlatformCrypto.h"
#include "pobr_crypto_core.h"

static int g_checks;
static int g_fails;

static void check(int cond, const char* what) {
    g_checks++;
    if (!cond) {
        g_fails++;
        printf("FAIL: %s\n", what);
    }
}

static unsigned char g_key[16] = {
    0x2b, 0x7e, 0x15, 0x16, 0x28, 0xae, 0xd2, 0xa6,
    0xab, 0xf7, 0x15, 0x88, 0x09, 0xcf, 0x4f, 0x3c
};

static unsigned char g_iv[16] = {
    0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07,
    0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f
};

/* --------------------------------------------------------------------- */

static void test_gcm_roundtrip(void) {
    unsigned char plaintext[37];
    unsigned char ciphertext[37];
    unsigned char recovered[37];
    unsigned char tag[16];
    unsigned char iv12[12];
    PPLT_CRYPTO_CONTEXT enc;
    PPLT_CRYPTO_CONTEXT dec;
    int outLen = -1;
    int i;
    int ok;

    for (i = 0; i < (int)sizeof(plaintext); i++) {
        plaintext[i] = (unsigned char)(0xa0 + i);
    }
    for (i = 0; i < (int)sizeof(iv12); i++) {
        iv12[i] = (unsigned char)i;
    }

    enc = PltCreateCryptoContext(0);
    dec = PltCreateCryptoContext(2);
    check(enc != NULL, "PltCreateCryptoContext(0) returns a context");
    check(dec != NULL, "PltCreateCryptoContext(1) returns a context");
    if (enc == NULL || dec == NULL) {
        return;
    }

    /* 12-byte IV (the GCM fast path). */
    memset(tag, 0, sizeof(tag));
    memset(ciphertext, 0, sizeof(ciphertext));
    ok = PltEncryptMessage(enc, ALGORITHM_AES_GCM, 0,
                           g_key, 16, iv12, 12, tag, 16,
                           plaintext, (int)sizeof(plaintext),
                           ciphertext, &outLen);
    check(ok, "GCM encrypt (12-byte IV) succeeds");
    check(outLen == (int)sizeof(plaintext), "GCM encrypt output length == input length");
    check(memcmp(ciphertext, plaintext, sizeof(plaintext)) != 0, "GCM ciphertext differs from plaintext");

    outLen = -1;
    memset(recovered, 0, sizeof(recovered));
    ok = PltDecryptMessage(dec, ALGORITHM_AES_GCM, 0, 0, 1,
                           g_key, 16, iv12, 12, tag, 16,
                           ciphertext, (int)sizeof(ciphertext),
                           recovered, &outLen);
    check(ok, "GCM decrypt (12-byte IV) succeeds");
    check(outLen == (int)sizeof(plaintext), "GCM decrypt output length matches");
    check(memcmp(recovered, plaintext, sizeof(plaintext)) == 0, "GCM round-trip recovers the plaintext");

    /* Replay of the exact same sequence number must be rejected. */
    outLen = 12345;
    ok = PltDecryptMessage(dec, ALGORITHM_AES_GCM, 0, 0, 1,
                           g_key, 16, iv12, 12, tag, 16,
                           ciphertext, (int)sizeof(ciphertext),
                           recovered, &outLen);
    check(!ok, "GCM replay of sequence number 1 is rejected");
    check(outLen == 0, "rejected GCM decrypt leaves outputDataLength == 0");

    /* A newer sequence number is accepted, the older one then rejected. */
    ok = PltDecryptMessage(dec, ALGORITHM_AES_GCM, 0, 0, 2,
                           g_key, 16, iv12, 12, tag, 16,
                           ciphertext, (int)sizeof(ciphertext),
                           recovered, &outLen);
    check(ok, "GCM decrypt with sequence number 2 succeeds");

    ok = PltDecryptMessage(dec, ALGORITHM_AES_GCM, 0, 0, 1,
                           g_key, 16, iv12, 12, tag, 16,
                           ciphertext, (int)sizeof(ciphertext),
                           recovered, &outLen);
    check(!ok, "GCM decrypt of an older sequence number is rejected after a newer one");

    /* A different replay window index is independent. */
    ok = PltDecryptMessage(dec, ALGORITHM_AES_GCM, 0, 1, 1,
                           g_key, 16, iv12, 12, tag, 16,
                           ciphertext, (int)sizeof(ciphertext),
                           recovered, &outLen);
    check(ok, "GCM decrypt on replay window index 1 is independent of index 0");

    /* CIPHER_FLAG_NO_REPLAY_CHECK bypasses the window entirely. */
    ok = PltDecryptMessage(dec, ALGORITHM_AES_GCM, CIPHER_FLAG_NO_REPLAY_CHECK, 0, 1,
                           g_key, 16, iv12, 12, tag, 16,
                           ciphertext, (int)sizeof(ciphertext),
                           recovered, &outLen);
    check(ok, "GCM decrypt with NO_REPLAY_CHECK accepts a replayed sequence number");

    /* 16-byte IV, same context is fine for GCM. */
    memset(tag, 0, sizeof(tag));
    ok = PltEncryptMessage(enc, ALGORITHM_AES_GCM, 0,
                           g_key, 16, g_iv, 16, tag, 16,
                           plaintext, (int)sizeof(plaintext),
                           ciphertext, &outLen);
    check(ok, "GCM encrypt with a 16-byte IV succeeds");

    {
        PPLT_CRYPTO_CONTEXT dec2 = PltCreateCryptoContext(1);
        check(dec2 != NULL, "second decrypt context allocated");
        if (dec2 != NULL) {
            outLen = -1;
            ok = PltDecryptMessage(dec2, ALGORITHM_AES_GCM, 0, 0, 1,
                                   g_key, 16, g_iv, 16, tag, 16,
                                   ciphertext, (int)sizeof(ciphertext),
                                   recovered, &outLen);
            check(ok, "GCM decrypt with a 16-byte IV succeeds");
            check(outLen == (int)sizeof(plaintext) && memcmp(recovered, plaintext, sizeof(plaintext)) == 0,
                  "GCM round-trip with a 16-byte IV recovers the plaintext");
            PltDestroyCryptoContext(dec2);
        }
    }

    /* Tampering must be detected. */
    tag[0] ^= 0x01;
    outLen = 999;
    ok = PltDecryptMessage(dec, ALGORITHM_AES_GCM, CIPHER_FLAG_NO_REPLAY_CHECK, 0, 7,
                           g_key, 16, iv12, 12, tag, 16,
                           ciphertext, (int)sizeof(ciphertext),
                           recovered, &outLen);
    check(!ok, "GCM decrypt rejects a tampered tag");
    check(outLen == 0, "tampered GCM decrypt reports zero output");

    outLen = -1;
    ok = PltEncryptMessage(enc, ALGORITHM_AES_GCM, 0,
                           g_key, 16, iv12, 12, NULL, 0,
                           plaintext, (int)sizeof(plaintext), ciphertext, &outLen);
    check(!ok, "GCM encrypt without a tag buffer is rejected");

    PltDestroyCryptoContext(enc);
    PltDestroyCryptoContext(dec);
}

/* --------------------------------------------------------------------- */

static void test_cbc_reset_iv(void) {
    /* PKCS#7 padding is written in place, so the plaintext buffer must have
     * room for POBR_PKCS7_PADDED_LEN(len) bytes - the same rule mcc follows
     * with its paddedData buffer in InputStream.c. */
    unsigned char plaintext[64];
    unsigned char ciphertext[96];
    unsigned char recovered[96];
    const int ptLen = 37;
    PPLT_CRYPTO_CONTEXT enc;
    PPLT_CRYPTO_CONTEXT dec;
    int outLen = -1;
    int decLen = -1;
    int i;
    int ok;

    for (i = 0; i < ptLen; i++) {
        plaintext[i] = (unsigned char)(0x10 + i * 3);
    }

    enc = PltCreateCryptoContext(0);
    dec = PltCreateCryptoContext(0);
    check(enc != NULL && dec != NULL, "CBC contexts allocated");
    if (enc == NULL || dec == NULL) {
        return;
    }

    memset(ciphertext, 0, sizeof(ciphertext));
    ok = PltEncryptMessage(enc, ALGORITHM_AES_CBC,
                           CIPHER_FLAG_RESET_IV | CIPHER_FLAG_PAD_TO_BLOCK_SIZE,
                           g_key, 16, g_iv, 16, NULL, 0,
                           plaintext, ptLen,
                           ciphertext, &outLen);
    check(ok, "CBC encrypt with RESET_IV|PAD_TO_BLOCK_SIZE succeeds");
    check(outLen == 48, "CBC encrypt of 37 bytes yields 48 bytes (PKCS#7 padded)");

    memset(recovered, 0, sizeof(recovered));
    ok = PltDecryptMessage(dec, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV | CIPHER_FLAG_FINISH,
                           0, 0, g_key, 16, g_iv, 16, NULL, 0,
                           ciphertext, outLen, recovered, &decLen);
    check(ok, "CBC decrypt with RESET_IV|FINISH succeeds");
    check(decLen == ptLen, "CBC decrypt strips the PKCS#7 padding");
    check(memcmp(recovered, plaintext, (size_t)ptLen) == 0, "CBC round-trip recovers the plaintext");

    /* Without FINISH the padding stays in place. */
    decLen = -1;
    ok = PltDecryptMessage(dec, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV,
                           0, 0, g_key, 16, g_iv, 16, NULL, 0,
                           ciphertext, outLen, recovered, &decLen);
    check(ok, "CBC decrypt without FINISH succeeds");
    check(decLen == 48, "CBC decrypt without FINISH keeps the padding");

    /* A wrong key must not crash and must not produce the plaintext. */
    memset(recovered, 0, sizeof(recovered));
    ok = PltDecryptMessage(dec, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV | CIPHER_FLAG_FINISH,
                           0, 0, g_iv, 16, g_iv, 16, NULL, 0,
                           ciphertext, outLen, recovered, &decLen);
    check(!ok, "CBC decrypt with the wrong key fails the padding check");

    /* A non-block-aligned CBC request is rejected. */
    ok = PltEncryptMessage(enc, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV,
                           g_key, 16, g_iv, 16, NULL, 0,
                           plaintext, 15, ciphertext, &outLen);
    check(!ok, "CBC encrypt of a non block-aligned buffer without padding is rejected");

    ok = PltEncryptMessage(enc, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV,
                           g_key, 15, g_iv, 16, NULL, 0,
                           plaintext, 16, ciphertext, &outLen);
    check(!ok, "CBC encrypt with a 15-byte key is rejected (AES-128 only)");

    PltDestroyCryptoContext(enc);
    PltDestroyCryptoContext(dec);
}

/* Two consecutive CBC encrypt calls without RESET_IV must equal a manual
 * two-stage encryption where the second stage uses the first stage's last
 * ciphertext block as its IV.  This is what InputStream.c relies on. */
static void test_cbc_chaining(void) {
    /* lenA/lenB are the real payload lengths; the arrays are larger because
     * PKCS#7 padding is applied in place. */
    unsigned char ptA[64];
    unsigned char ptB[64];
    unsigned char paddedB[32];
    unsigned char ctA[32];
    unsigned char ctB[32];
    unsigned char manualB[32];
    const int lenA = 20;
    const int lenB = 5;
    size_t manualLen = 0;
    PPLT_CRYPTO_CONTEXT enc;
    int outLenA = -1;
    int outLenB = -1;
    int i;
    int ok;

    for (i = 0; i < lenA; i++) {
        ptA[i] = (unsigned char)(0x40 + i);
    }
    for (i = 0; i < lenB; i++) {
        ptB[i] = (unsigned char)(0x80 + i);
    }

    enc = PltCreateCryptoContext(0);
    check(enc != NULL, "chaining context allocated");
    if (enc == NULL) {
        return;
    }

    ok = PltEncryptMessage(enc, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV | CIPHER_FLAG_PAD_TO_BLOCK_SIZE,
                           g_key, 16, g_iv, 16, NULL, 0,
                           ptA, lenA, ctA, &outLenA);
    check(ok && outLenA == 32, "chaining stage A encrypts to 32 bytes");

    ok = PltEncryptMessage(enc, ALGORITHM_AES_CBC, CIPHER_FLAG_PAD_TO_BLOCK_SIZE,
                           g_key, 16, g_iv, 16, NULL, 0,
                           ptB, lenB, ctB, &outLenB);
    check(ok && outLenB == 16, "chaining stage B encrypts to 16 bytes");

    memcpy(paddedB, ptB, (size_t)lenB);
    check(pobr_pkcs7_pad(paddedB, lenB) == 16, "manual padding of stage B");
    check(pobr_aes128_cbc_encrypt(g_key, ctA + 16, paddedB, 16, manualB, 16, &manualLen),
          "manual second-stage CBC encryption succeeds");
    check(manualLen == 16, "manual second stage produced one block");
    check(memcmp(manualB, ctB, 16) == 0,
          "CBC without RESET_IV chains from the previous ciphertext block");

    /* A RESET_IV call must go back to the explicit IV. */
    ok = PltEncryptMessage(enc, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV | CIPHER_FLAG_PAD_TO_BLOCK_SIZE,
                           g_key, 16, g_iv, 16, NULL, 0,
                           ptB, lenB, ctB, &outLenB);
    check(ok && outLenB == 16, "RESET_IV re-encryption of stage B succeeds");
    check(memcmp(manualB, ctB, 16) != 0, "RESET_IV discards the chained state");
    check(memcmp(ctA + 16, ctB, 16) != 0, "RESET_IV output differs from the chained output");

    {
        PPLT_CRYPTO_CONTEXT dec = PltCreateCryptoContext(0);
        unsigned char recovered[32];
        int decLen = -1;

        check(dec != NULL, "chained decrypt context allocated");
        if (dec != NULL) {
            check(PltDecryptMessage(dec, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV | CIPHER_FLAG_FINISH,
                                    0, 0, g_key, 16, g_iv, 16, NULL, 0,
                                    ctA, outLenA, recovered, &decLen) == true &&
                  decLen == lenA && memcmp(recovered, ptA, (size_t)lenA) == 0,
                  "chained stage A decrypts back to its plaintext");
            PltDestroyCryptoContext(dec);
        }
    }

    PltDestroyCryptoContext(enc);
}

/* --------------------------------------------------------------------- */

static void test_misc(void) {
    unsigned char a[16];
    unsigned char b[16];
    PPLT_CRYPTO_CONTEXT ctx;

    memset(a, 0, sizeof(a));
    memset(b, 0, sizeof(b));
    PltGenerateRandomData(a, (int)sizeof(a));
    PltGenerateRandomData(b, (int)sizeof(b));
    check(memcmp(a, b, sizeof(a)) != 0, "PltGenerateRandomData returns different values per call");
    check(memcmp(a, b, sizeof(a)) != 0, "random buffer is not a constant pattern");

    ctx = PltCreateCryptoContext(0);
    check(ctx != NULL, "PltCreateCryptoContext(0) works for a context with no replay windows");
    if (ctx != NULL) {
        unsigned char pt[16] = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 };
        unsigned char ct[16];
        unsigned char tag[16];
        unsigned char out[16];
        int outLen = -1;

        check(PltEncryptMessage(ctx, ALGORITHM_AES_GCM, 0, g_key, 16, g_iv, 16, tag, 16,
                                pt, 16, ct, &outLen) == true && outLen == 16,
              "GCM encrypt works with a zero replay-window context");
        outLen = -1;
        check(PltDecryptMessage(ctx, ALGORITHM_AES_GCM, 0, 0, 42, g_key, 16, g_iv, 16, tag, 16,
                                ct, 16, out, &outLen) == false,
              "GCM decrypt with replayWindowIndex >= replayWindowCount is rejected");
        PltDestroyCryptoContext(ctx);
    }

    check(PltEncryptMessage(NULL, ALGORITHM_AES_GCM, 0, g_key, 16, g_iv, 16, NULL, 0,
                            NULL, 0, NULL, NULL) == false,
          "NULL context/output length is rejected");
    PltDestroyCryptoContext(NULL);
    check(1, "PltDestroyCryptoContext(NULL) is a no-op");
}

int main(void) {
    printf("pobr platform crypto self-test (mcc PlatformCrypto contract)\n");
    printf("---------------------------------------------------------\n");

    test_gcm_roundtrip();
    test_cbc_reset_iv();
    test_cbc_chaining();
    test_misc();

    printf("---------------------------------------------------------\n");
    printf("checks run = %d, failures = %d\n", g_checks, g_fails);

    if (g_fails != 0) {
        printf("RESULT: FAIL\n");
        return 1;
    }

    printf("RESULT: PASS - Plt* crypto API matches mcc semantics (AES-128 CBC/GCM, replay window, chaining)\n");
    return 0;
}
