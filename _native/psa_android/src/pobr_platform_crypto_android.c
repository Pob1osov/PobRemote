/*
 * pobr_platform_crypto_android.c
 *
 * Drop-in replacement for moonlight-common-c's src/PlatformCrypto.c for the
 * PobR Android build.  It implements the exact same Plt* contract (see
 * src/PlatformCrypto.h) on top of src/pobr_crypto_core.c instead of OpenSSL,
 * so the static library has no external crypto dependency at all.
 *
 * Behavioural notes (matched against upstream PlatformCrypto.c):
 *   - Only AES-128 is used.  keyLength must be 16.
 *   - GCM is stateless per call: the IV is supplied for every message and
 *     CIPHER_FLAG_RESET_IV is only required when the IV length changes.
 *   - CBC is streaming: if the context is already initialised and
 *     CIPHER_FLAG_RESET_IV is *not* set, the last ciphertext block of the
 *     previous call is used as the IV of this call (InputStream.c relies on
 *     this for the pre-Gen7 CBC mode).
 *   - CIPHER_FLAG_PAD_TO_BLOCK_SIZE pads the plaintext in place with PKCS#7,
 *     CIPHER_FLAG_FINISH strips the padding when decrypting.
 *   - The replay window logic is a verbatim copy of the upstream helpers
 *     (PlatformCrypto.c:267-359) minus the LC_ASSERT() calls, which are
 *     no-ops in Release builds anyway and would add a Limelog dependency.
 */

#include <stdlib.h>
#include <string.h>

#include "Limelight.h"
#include "PlatformCrypto.h"
#include "pobr_crypto_core.h"

/* Private state hung off PLT_CRYPTO_CONTEXT.ctx (an oilly typed pointer). */
typedef struct _POBR_AES_CTX {
    unsigned char lastIv[POBR_AES128_IVLEN];
} POBR_AES_CTX;

static POBR_AES_CTX* pobrGetCtx(PPLT_CRYPTO_CONTEXT ctx) {
    return (POBR_AES_CTX*)ctx->ctx;
}

/* ------------------------------------------------------------------------- */
/* Replay window (verbatim from upstream PlatformCrypto.c)                    */
/* ------------------------------------------------------------------------- */

static bool isReplayedMessage(PPLT_CRYPTO_CONTEXT ctx, int algorithm, int flags, unsigned char replayWindowIndex, unsigned int sequenceNumber) {
    PREPLAY_WINDOW window;
    uint32_t diff;
    uint32_t offset;
    int wordIndex;
    int bitIndex;

    if (algorithm == ALGORITHM_AES_CBC || (flags & CIPHER_FLAG_NO_REPLAY_CHECK)) {
        return false;
    }

    if (replayWindowIndex >= ctx->replayWindowCount) {
        return true;
    }

    window = &ctx->replayWindows[replayWindowIndex];
    if (!window->decryptedAuthedMessage) {
        return false;
    }

    diff = sequenceNumber - window->lastDecryptedAuthedSeqNum;
    if (diff > 0 && diff < 0x80000000) {
        /* Newer sequence number */
        return false;
    }

    if (diff == 0) {
        /* Duplicate of highest received sequence number */
        return true;
    }

    /* Packet is older than lastDecryptedAuthedSeqNum */
    offset = window->lastDecryptedAuthedSeqNum - sequenceNumber;
    if (offset >= REPLAY_WINDOW_SIZE) {
        return true;
    }

    wordIndex = (int)(offset / 64);
    bitIndex = (int)(offset % 64);
    return (window->replayWindow[wordIndex] & ((uint64_t)1 << bitIndex)) != 0;
}

static void shiftReplayWindow(PREPLAY_WINDOW window, uint32_t shift) {
    int wordShift;
    int bitShift;
    int i;

    if (shift >= REPLAY_WINDOW_SIZE) {
        memset(window->replayWindow, 0, sizeof(window->replayWindow));
        window->replayWindow[0] = 1;
        return;
    }

    wordShift = (int)(shift / 64);
    bitShift = (int)(shift % 64);

    for (i = REPLAY_WINDOW_WORDS - 1; i >= 0; i--) {
        uint64_t val = 0;
        if (i >= wordShift) {
            val = window->replayWindow[i - wordShift] << bitShift;
            if (bitShift > 0 && i > wordShift) {
                val |= window->replayWindow[i - wordShift - 1] >> (64 - bitShift);
            }
        }
        window->replayWindow[i] = val;
    }

    window->replayWindow[0] |= 1;
}

static void recordSuccessfulAuthenticatedDecryption(PPLT_CRYPTO_CONTEXT ctx, int flags, unsigned char replayWindowIndex, unsigned int sequenceNumber) {
    PREPLAY_WINDOW window;
    uint32_t diff;

    if (flags & CIPHER_FLAG_NO_REPLAY_CHECK) {
        return;
    }

    if (replayWindowIndex >= ctx->replayWindowCount) {
        return;
    }

    window = &ctx->replayWindows[replayWindowIndex];
    if (!window->decryptedAuthedMessage) {
        window->decryptedAuthedMessage = true;
        window->lastDecryptedAuthedSeqNum = sequenceNumber;
        memset(window->replayWindow, 0, sizeof(window->replayWindow));
        window->replayWindow[0] = 1;
        return;
    }

    diff = sequenceNumber - window->lastDecryptedAuthedSeqNum;
    if (diff > 0 && diff < 0x80000000) {
        shiftReplayWindow(window, diff);
        window->lastDecryptedAuthedSeqNum = sequenceNumber;
    }
    else if (diff >= 0x80000000) {
        uint32_t offset = window->lastDecryptedAuthedSeqNum - sequenceNumber;
        int wordIndex;
        int bitIndex;

        if (offset >= REPLAY_WINDOW_SIZE) {
            return;
        }

        wordIndex = (int)(offset / 64);
        bitIndex = (int)(offset % 64);
        window->replayWindow[wordIndex] |= ((uint64_t)1 << bitIndex);
    }
}

/* ------------------------------------------------------------------------- */
/* CBC                                                                        */
/* ------------------------------------------------------------------------- */

static bool cbcEncrypt(PPLT_CRYPTO_CONTEXT ctx, POBR_AES_CTX* priv, int flags,
                       unsigned char* key, int keyLength,
                       unsigned char* iv, int ivLength,
                       unsigned char* inputData, int inputDataLength,
                       unsigned char* outputData, int* outputDataLength) {
    unsigned char chain[POBR_AES128_IVLEN];
    size_t outLen = 0;
    int len;

    if (key == NULL || keyLength != POBR_AES128_KEYLEN) {
        return false;
    }

    if (iv == NULL || ivLength != POBR_AES128_IVLEN) {
        return false;
    }

    if (inputDataLength < 0 || inputDataLength > (0x7fffffff - 16)) {
        return false;
    }

    len = inputDataLength;

    if (flags & CIPHER_FLAG_PAD_TO_BLOCK_SIZE) {
        len = pobr_pkcs7_pad(inputData, len);
    }

    if (len <= 0 || (len % POBR_AES128_IVLEN) != 0) {
        return false;
    }

    if (!ctx->initialized || (flags & CIPHER_FLAG_RESET_IV)) {
        memcpy(chain, iv, POBR_AES128_IVLEN);
    }
    else {
        memcpy(chain, priv->lastIv, POBR_AES128_IVLEN);
    }

    if (!pobr_aes128_cbc_encrypt((const uint8_t*)key, chain,
                                 (const uint8_t*)inputData, (size_t)len,
                                 (uint8_t*)outputData, (size_t)len, &outLen)) {
        return false;
    }

    if (outLen != (size_t)len) {
        return false;
    }

    /* Chain the next message off the last ciphertext block. */
    memcpy(priv->lastIv, outputData + outLen - POBR_AES128_IVLEN, POBR_AES128_IVLEN);
    ctx->initialized = true;

    *outputDataLength = (int)outLen;
    return true;
}

static bool cbcDecrypt(PPLT_CRYPTO_CONTEXT ctx, POBR_AES_CTX* priv, int flags,
                       unsigned char* key, int keyLength,
                       unsigned char* iv, int ivLength,
                       unsigned char* inputData, int inputDataLength,
                       unsigned char* outputData, int* outputDataLength) {
    unsigned char chain[POBR_AES128_IVLEN];
    unsigned char nextIv[POBR_AES128_IVLEN];
    size_t outLen = 0;
    int len;

    if (key == NULL || keyLength != POBR_AES128_KEYLEN) {
        return false;
    }

    if (iv == NULL || ivLength != POBR_AES128_IVLEN) {
        return false;
    }

    len = inputDataLength;
    if (len <= 0 || (len % POBR_AES128_IVLEN) != 0) {
        return false;
    }

    if (!ctx->initialized || (flags & CIPHER_FLAG_RESET_IV)) {
        memcpy(chain, iv, POBR_AES128_IVLEN);
    }
    else {
        memcpy(chain, priv->lastIv, POBR_AES128_IVLEN);
    }

    /* Grab the next IV before the ciphertext may be overwritten in place. */
    memcpy(nextIv, inputData + len - POBR_AES128_IVLEN, POBR_AES128_IVLEN);

    if (!pobr_aes128_cbc_decrypt((const uint8_t*)key, chain,
                                 (const uint8_t*)inputData, (size_t)len,
                                 (uint8_t*)outputData, (size_t)len, &outLen)) {
        return false;
    }

    if (outLen != (size_t)len) {
        return false;
    }

    memcpy(priv->lastIv, nextIv, POBR_AES128_IVLEN);
    ctx->initialized = true;

    if (flags & CIPHER_FLAG_FINISH) {
        int unpadded = pobr_pkcs7_unpad((const uint8_t*)outputData, (int)outLen);

        if (unpadded < 0) {
            return false;
        }

        outLen = (size_t)unpadded;
    }

    *outputDataLength = (int)outLen;
    return true;
}

/* ------------------------------------------------------------------------- */
/* GCM                                                                        */
/* ------------------------------------------------------------------------- */

static bool gcmEncrypt(int flags, unsigned char* key, int keyLength,
                       unsigned char* iv, int ivLength,
                       unsigned char* tag, int tagLength,
                       unsigned char* inputData, int inputDataLength,
                       unsigned char* outputData, int* outputDataLength) {
    unsigned char tagBuf[POBR_GCM_TAGLEN];

    (void)flags;

    if (key == NULL || keyLength != POBR_AES128_KEYLEN) {
        return false;
    }

    if (tag == NULL || tagLength <= 0 || tagLength > POBR_GCM_TAGLEN) {
        return false;
    }

    if (iv == NULL || ivLength <= 0) {
        return false;
    }

    if (inputDataLength < 0) {
        return false;
    }

    memset(tagBuf, 0, sizeof(tagBuf));

    if (!pobr_aes128_gcm_encrypt((const uint8_t*)key, (const uint8_t*)iv, (size_t)ivLength,
                                 NULL, 0,
                                 (const uint8_t*)inputData, (size_t)inputDataLength,
                                 (uint8_t*)outputData, tagBuf, (size_t)tagLength)) {
        return false;
    }

    memcpy(tag, tagBuf, (size_t)tagLength);
    *outputDataLength = inputDataLength;
    return true;
}

static bool gcmDecrypt(int flags, unsigned char* key, int keyLength,
                       unsigned char* iv, int ivLength,
                       unsigned char* tag, int tagLength,
                       unsigned char* inputData, int inputDataLength,
                       unsigned char* outputData, int* outputDataLength) {
    (void)flags;

    if (key == NULL || keyLength != POBR_AES128_KEYLEN) {
        return false;
    }

    /* A tag is mandatory for GCM, both when encrypting and decrypting. */
    if (tag == NULL || tagLength <= 0 || tagLength > POBR_GCM_TAGLEN) {
        return false;
    }

    if (iv == NULL || ivLength <= 0) {
        return false;
    }

    if (inputDataLength < 0) {
        return false;
    }

    if (!pobr_aes128_gcm_decrypt((const uint8_t*)key, (const uint8_t*)iv, (size_t)ivLength,
                                 NULL, 0,
                                 (const uint8_t*)inputData, (size_t)inputDataLength,
                                 (uint8_t*)outputData,
                                 (const uint8_t*)tag, (size_t)tagLength)) {
        return false;
    }

    *outputDataLength = inputDataLength;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Public Plt* API                                                            */
/* ------------------------------------------------------------------------- */

PPLT_CRYPTO_CONTEXT PltCreateCryptoContext(unsigned char replayWindowCount) {
    PPLT_CRYPTO_CONTEXT ctx;
    POBR_AES_CTX* priv;

    ctx = (PPLT_CRYPTO_CONTEXT)calloc(1, sizeof(*ctx) + ((size_t)replayWindowCount * sizeof(REPLAY_WINDOW)));
    if (ctx == NULL) {
        return NULL;
    }

    priv = (POBR_AES_CTX*)calloc(1, sizeof(*priv));
    if (priv == NULL) {
        free(ctx);
        return NULL;
    }

    ctx->replayWindowCount = replayWindowCount;
    ctx->ctx = (EVP_CIPHER_CTX*)priv;
    ctx->initialized = false;

    return ctx;
}

void PltDestroyCryptoContext(PPLT_CRYPTO_CONTEXT ctx) {
    if (ctx == NULL) {
        return;
    }

    free(ctx->ctx);
    free(ctx);
}

bool PltEncryptMessage(PPLT_CRYPTO_CONTEXT ctx, int algorithm, int flags,
                       unsigned char* key, int keyLength,
                       unsigned char* iv, int ivLength,
                       unsigned char* tag, int tagLength,
                       unsigned char* inputData, int inputDataLength,
                       unsigned char* outputData, int* outputDataLength) {
    POBR_AES_CTX* priv;

    if (outputDataLength == NULL) {
        return false;
    }

    *outputDataLength = 0;

    if (ctx == NULL || outputData == NULL) {
        return false;
    }

    priv = pobrGetCtx(ctx);
    if (priv == NULL) {
        return false;
    }

    if (algorithm == ALGORITHM_AES_CBC) {
        return cbcEncrypt(ctx, priv, flags, key, keyLength, iv, ivLength,
                          inputData, inputDataLength, outputData, outputDataLength);
    }

    if (algorithm == ALGORITHM_AES_GCM) {
        return gcmEncrypt(flags, key, keyLength, iv, ivLength, tag, tagLength,
                          inputData, inputDataLength, outputData, outputDataLength);
    }

    return false;
}

bool PltDecryptMessage(PPLT_CRYPTO_CONTEXT ctx, int algorithm, int flags,
                       unsigned char replayWindowIndex,
                       unsigned int sequenceNumber,
                       unsigned char* key, int keyLength,
                       unsigned char* iv, int ivLength,
                       unsigned char* tag, int tagLength,
                       unsigned char* inputData, int inputDataLength,
                       unsigned char* outputData, int* outputDataLength) {
    POBR_AES_CTX* priv;

    if (outputDataLength == NULL) {
        return false;
    }

    *outputDataLength = 0;

    if (ctx == NULL || outputData == NULL) {
        return false;
    }

    priv = pobrGetCtx(ctx);
    if (priv == NULL) {
        return false;
    }

    if (algorithm == ALGORITHM_AES_CBC) {
        return cbcDecrypt(ctx, priv, flags, key, keyLength, iv, ivLength,
                          inputData, inputDataLength, outputData, outputDataLength);
    }

    if (algorithm == ALGORITHM_AES_GCM) {
        if (isReplayedMessage(ctx, algorithm, flags, replayWindowIndex, sequenceNumber)) {
            return false;
        }

        if (!gcmDecrypt(flags, key, keyLength, iv, ivLength, tag, tagLength,
                        inputData, inputDataLength, outputData, outputDataLength)) {
            return false;
        }

        recordSuccessfulAuthenticatedDecryption(ctx, flags, replayWindowIndex, sequenceNumber);
        return true;
    }

    return false;
}

void PltGenerateRandomData(unsigned char* data, int length) {
    if (data == NULL || length <= 0) {
        return;
    }

    pobr_random_bytes((uint8_t*)data, (size_t)length);
}
