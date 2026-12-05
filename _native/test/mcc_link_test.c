/*
 * mcc_link_test.c - minimal proof that the moonlight-common-c static library
 * (built with MSVC x64, Release) can be compiled against, linked into, and
 * called from a plain Visual C++ console program.
 *
 * Build: see build_test.cmd (cl /MD ... moonlight-common-c.lib enet.lib libcrypto.lib)
 */
#define _CRT_SECURE_NO_WARNINGS

#include <stdio.h>
#include <string.h>
#include <stdint.h>

#include <Limelight.h>
#include <PlatformCrypto.h>

static int g_failures = 0;

static void check(int cond, const char* what)
{
    printf("  [%s] %s\n", cond ? "ok  " : "FAIL", what);
    if (!cond) {
        g_failures++;
    }
}

int main(void)
{
    STREAM_CONFIGURATION cfg;
    uint64_t t0, t1;
    unsigned char key[16], iv[16], plain[16], cipher[64], tag[16];
    unsigned char rnd[16];
    int cipherLen = 0;
    PPLT_CRYPTO_CONTEXT ctx = NULL;
    int i;

    printf("moonlight-common-c static-link smoke test (MSVC x64)\n");
    printf("===================================================\n");

    /* ---- 1. exported symbol from src/Misc.c ---------------------------- */
    LiInitializeStreamConfiguration(&cfg);
    printf("LiInitializeStreamConfiguration -> width=%d height=%d fps=%d bitrate=%d packetSize=%d streamingRemotely=%d audioConfiguration=%d\n",
           cfg.width, cfg.height, cfg.fps, cfg.bitrate, cfg.packetSize,
           cfg.streamingRemotely, cfg.audioConfiguration);
    check(cfg.width > 0 && cfg.height > 0, "LiInitializeStreamConfiguration produced sane width/height");
    check(cfg.bitrate > 0, "LiInitializeStreamConfiguration produced a default bitrate");

    /* ---- 2. exported symbol from src/Connection.c ---------------------- */
    printf("LiGetStageName(0) -> \"%s\"\n", LiGetStageName(0));
    check(LiGetStageName(0) != NULL, "LiGetStageName returned a non-NULL stage name");

    /* ---- 3. exported symbol from src/Misc.c (timing) ------------------- */
    t0 = LiGetMillis();
    for (i = 0; i < 200000; i++) {
        (void)LiGetMillis();
    }
    t1 = LiGetMillis();
    printf("LiGetMillis: t0=%llu t1=%llu delta=%llu ms\n",
           (unsigned long long)t0, (unsigned long long)t1, (unsigned long long)(t1 - t0));
    check(t1 >= t0, "LiGetMillis is monotonic over 200k calls");

    /* ---- 4. OpenSSL-backed crypto path (src/PlatformCrypto.c) ---------- */
    PltGenerateRandomData(rnd, sizeof(rnd));
    printf("PltGenerateRandomData -> %02x%02x%02x%02x...\n", rnd[0], rnd[1], rnd[2], rnd[3]);
    check(1, "PltGenerateRandomData executed (libcrypto linked)");

    for (i = 0; i < 16; i++) {
        key[i] = (unsigned char)(0x10 + i);
        iv[i] = (unsigned char)(0xA0 + i);
        plain[i] = (unsigned char)i;
    }
    memset(tag, 0, sizeof(tag));

    ctx = PltCreateCryptoContext(1);
    check(ctx != NULL, "PltCreateCryptoContext returned a context");
    if (ctx != NULL) {
        cipherLen = (int)sizeof(cipher);
        check(PltEncryptMessage(ctx, ALGORITHM_AES_CBC,
                                CIPHER_FLAG_RESET_IV | CIPHER_FLAG_FINISH | CIPHER_FLAG_PAD_TO_BLOCK_SIZE,
                                key, sizeof(key), iv, sizeof(iv), tag, 0,
                                plain, sizeof(plain), cipher, &cipherLen) ? 1 : 0,
              "PltEncryptMessage(AES-128-CBC) reported success");
        printf("PltEncryptMessage -> cipherLen=%d (expected 32 with PKCS#7 padding)\n", cipherLen);
        check(cipherLen == 32, "AES-128-CBC output is one padded block pair (32 bytes)");

        PltDestroyCryptoContext(ctx);
        check(1, "PltDestroyCryptoContext executed");
    }

    printf("===================================================\n");
    if (g_failures == 0) {
        printf("RESULT: PASS - static lib linked, exported symbols called, libcrypto path exercised\n");
        return 0;
    }

    printf("RESULT: FAIL - %d check(s) failed\n", g_failures);
    return 1;
}
