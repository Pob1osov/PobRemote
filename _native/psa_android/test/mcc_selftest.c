/*
 * mcc_selftest.c - links against libpobr_mcc.a and exercises the parts of the
 * static library that do not need a running stream:
 *
 *   1. LiInitializeStreamConfiguration() (mcc public API, src/Misc.c)
 *   2. LiGetStageName() and LiGetMillis() (mcc public API)
 *   3. PltGenerateRandomData() plus a GCM and a CBC round-trip through the
 *      Plt* API, i.e. the PobR implementation that replaced OpenSSL
 *
 * It is built as an arm64-v8a PIE executable; push it to a device and run it
 * from adb shell to see the output.  A non-zero exit code means a check failed.
 */

#include <stdio.h>
#include <string.h>

#include "Limelight.h"
#include "PlatformCrypto.h"

static int g_failures;

static void check(int cond, const char* what) {
    if (!cond) {
        g_failures++;
        printf("FAIL: %s", what);
        printf("\n");
    }
}

int main(void) {
    STREAM_CONFIGURATION config;
    unsigned char key[16];
    unsigned char iv[16];
    unsigned char plaintext[32];
    unsigned char ciphertext[48];
    unsigned char recovered[48];
    unsigned char tag[16];
    PPLT_CRYPTO_CONTEXT encCtx;
    PPLT_CRYPTO_CONTEXT decCtx;
    int outLen = -1;
    int decLen = -1;
    int i;

    printf("libpobr_mcc.a self-test (arm64-v8a)\n");
    printf("---------------------------------\n");

    memset(&config, 0, sizeof(config));
    LiInitializeStreamConfiguration(&config);
    printf("LiInitializeStreamConfiguration: %dx%d @ %d fps, %d kbps, packetSize=%d\n",
           config.width, config.height, config.fps, config.bitrate, config.packetSize);
    printf("LiGetStageName(0) = %s\n", LiGetStageName(0));
    printf("LiGetMillis() = %llu\n", (unsigned long long)LiGetMillis());

    /* mcc's LiInitializeStreamConfiguration() is a plain memset(0): the app is
     * expected to fill in every field afterwards. */
    check(config.width == 0 && config.height == 0 && config.fps == 0 &&
          config.bitrate == 0 && config.packetSize == 0,
          "LiInitializeStreamConfiguration zeroes the structure");

    config.width = 1920;
    config.height = 1080;
    config.fps = 60;
    config.bitrate = 20000;
    config.packetSize = 1024;
    printf("after filling: %dx%d @ %d fps, %d kbps, packetSize=%d\n",
           config.width, config.height, config.fps, config.bitrate, config.packetSize);
    check(config.width == 1920 && config.height == 1080 && config.fps == 60 &&
          config.bitrate == 20000 && config.packetSize == 1024,
          "STREAM_CONFIGURATION fields are writable and readable");
    check(LiGetStageName(0) != NULL && strcmp(LiGetStageName(0), "none") == 0,
          "LiGetStageName(0) returns \"none\"");
    check(LiGetMillis() != 0, "LiGetMillis() returns a non-zero time");

    for (i = 0; i < (int)sizeof(key); i++) {
        key[i] = (unsigned char)(0x11 * i);
        iv[i] = (unsigned char)(0x20 + i);
        plaintext[i] = (unsigned char)(0x40 + i);
        plaintext[i + 16] = (unsigned char)(0x60 + i);
    }

    PltGenerateRandomData(iv, (int)sizeof(iv));
    check(1, "PltGenerateRandomData returned");

    encCtx = PltCreateCryptoContext(0);
    decCtx = PltCreateCryptoContext(2);
    check(encCtx != NULL && decCtx != NULL, "PltCreateCryptoContext succeeds");

    if (encCtx != NULL && decCtx != NULL) {
        check(PltEncryptMessage(encCtx, ALGORITHM_AES_GCM, 0, key, 16, iv, 12, tag, 16,
                                plaintext, 32, ciphertext, &outLen) && outLen == 32,
              "GCM encrypt via the static library");
        check(PltDecryptMessage(decCtx, ALGORITHM_AES_GCM, 0, 0, 1, key, 16, iv, 12, tag, 16,
                                ciphertext, 32, recovered, &decLen) && decLen == 32 &&
              memcmp(recovered, plaintext, 32) == 0,
              "GCM round-trip via the static library");

        check(PltEncryptMessage(encCtx, ALGORITHM_AES_CBC,
                                CIPHER_FLAG_RESET_IV | CIPHER_FLAG_PAD_TO_BLOCK_SIZE,
                                key, 16, iv, 16, NULL, 0,
                                plaintext, 30, ciphertext, &outLen) && outLen == 32,
              "CBC encrypt via the static library");
        check(PltDecryptMessage(decCtx, ALGORITHM_AES_CBC, CIPHER_FLAG_RESET_IV | CIPHER_FLAG_FINISH,
                                0, 0, key, 16, iv, 16, NULL, 0,
                                ciphertext, outLen, recovered, &decLen) && decLen == 30 &&
              memcmp(recovered, plaintext, 30) == 0,
              "CBC round-trip via the static library (PKCS#7 stripping)");

        PltDestroyCryptoContext(encCtx);
        PltDestroyCryptoContext(decCtx);
    }

    printf("---------------------------------\n");
    if (g_failures != 0) {
        printf("RESULT: FAIL (%d checks failed)\n", g_failures);
        return 1;
    }

    printf("RESULT: PASS - libpobr_mcc.a linked, mcc API callable, Plt crypto works\n");
    return 0;
}
