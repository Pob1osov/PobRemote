// PobR: POSIX/Android 版的 mcc 加密实现。
// 与 pobr_platform_crypto_win.c 行为一致（同样的 replay window 语义与 PKCS7 规则），
// 底层换成自带的 AES-128（GCM/CBC）与 /dev/urandom，不引入 OpenSSL。
#include "Limelight-internal.h"

#ifndef _WIN32

#include "pobr_aes.h"

#include <fcntl.h>
#include <unistd.h>

typedef struct _POBR_AES_CTX {
    PobrAes128 aes;
    int hasKey;
    unsigned char keyBytes[32];
    int keyLen;
} POBR_AES_CTX;

// 与上游一致：调用方保证 inputData 至少有 ROUND_TO_PKCS7_PADDED_LEN 的空间。
static int addPkcs7PaddingInPlace(unsigned char* plaintext, int plaintextLen) {
    int paddedLength = ROUND_TO_PKCS7_PADDED_LEN(plaintextLen);
    unsigned char paddingByte = (unsigned char)(paddedLength - plaintextLen);

    memset(&plaintext[plaintextLen], paddingByte, (size_t)(paddedLength - plaintextLen));

    return paddedLength;
}

static bool isReplayedMessage(PPLT_CRYPTO_CONTEXT ctx, int algorithm, int flags, unsigned char replayWindowIndex, unsigned int sequenceNumber) {
    if (algorithm == ALGORITHM_AES_CBC || (flags & CIPHER_FLAG_NO_REPLAY_CHECK)) {
        return false;
    }

    if (replayWindowIndex >= ctx->replayWindowCount) {
        LC_ASSERT(false);
        return true;
    }

    PREPLAY_WINDOW window = &ctx->replayWindows[replayWindowIndex];
    if (!window->decryptedAuthedMessage) {
        return false;
    }

    uint32_t diff = sequenceNumber - window->lastDecryptedAuthedSeqNum;
    if (diff > 0 && diff < 0x80000000) {
        return false;
    }

    if (diff == 0) {
        return true;
    }

    uint32_t offset = window->lastDecryptedAuthedSeqNum - sequenceNumber;
    if (offset >= REPLAY_WINDOW_SIZE) {
        return true;
    }

    int wordIndex = (int)(offset / 64);
    int bitIndex = (int)(offset % 64);
    return (window->replayWindow[wordIndex] & ((uint64_t)1 << bitIndex)) != 0;
}

static void shiftReplayWindow(PREPLAY_WINDOW window, uint32_t shift) {
    if (shift >= REPLAY_WINDOW_SIZE) {
        memset(window->replayWindow, 0, sizeof(window->replayWindow));
        window->replayWindow[0] = 1;
        return;
    }

    int wordShift = (int)(shift / 64);
    int bitShift = (int)(shift % 64);

    for (int i = REPLAY_WINDOW_WORDS - 1; i >= 0; i--) {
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
    if (flags & CIPHER_FLAG_NO_REPLAY_CHECK) {
        return;
    }

    if (replayWindowIndex >= ctx->replayWindowCount) {
        LC_ASSERT(false);
        return;
    }

    PREPLAY_WINDOW window = &ctx->replayWindows[replayWindowIndex];
    if (!window->decryptedAuthedMessage) {
        window->decryptedAuthedMessage = true;
        window->lastDecryptedAuthedSeqNum = sequenceNumber;
        memset(window->replayWindow, 0, sizeof(window->replayWindow));
        window->replayWindow[0] = 1;
        return;
    }

    uint32_t diff = sequenceNumber - window->lastDecryptedAuthedSeqNum;
    if (diff > 0 && diff < 0x80000000) {
        shiftReplayWindow(window, diff);
        window->lastDecryptedAuthedSeqNum = sequenceNumber;
    }
    else if (diff >= 0x80000000) {
        uint32_t offset = window->lastDecryptedAuthedSeqNum - sequenceNumber;
        LC_ASSERT(offset < REPLAY_WINDOW_SIZE);
        int wordIndex = (int)(offset / 64);
        int bitIndex = (int)(offset % 64);
        window->replayWindow[wordIndex] |= ((uint64_t)1 << bitIndex);
    }
}

static POBR_AES_CTX* aesGet(PPLT_CRYPTO_CONTEXT ctx) {
    return (POBR_AES_CTX*)ctx->ctx;
}

static bool aesPrepare(PPLT_CRYPTO_CONTEXT ctx, unsigned char* key, int keyLength) {
    POBR_AES_CTX* impl = aesGet(ctx);

    if (keyLength != POBR_AES128_KEYLEN) {
        Limelog("PobR AES: unsupported key length %d (expect 16)\n", keyLength);
        return false;
    }

    if (!impl->hasKey || impl->keyLen != keyLength || memcmp(impl->keyBytes, key, (size_t)keyLength) != 0) {
        pobr_aes128_init(&impl->aes, key);
        memcpy(impl->keyBytes, key, (size_t)keyLength);
        impl->keyLen = keyLength;
        impl->hasKey = 1;
    }
    return true;
}

// GCM：Sunshine/moonlight 用 16 字节 tag、12 字节 IV、无 AAD。
static bool aesGcmCipher(PPLT_CRYPTO_CONTEXT ctx, bool encrypt, int algorithm,
                         unsigned char* key, int keyLength,
                         unsigned char* iv, int ivLength,
                         unsigned char* tag, int tagLength,
                         unsigned char* inputData, int inputDataLength,
                         unsigned char* outputData, int* outputDataLength) {
    unsigned char* scratch = NULL;
    unsigned char* out = outputData;
    bool ok;

    (void)algorithm;

    if (tag == NULL || tagLength < 12 || tagLength > 16 || iv == NULL || ivLength <= 0) {
        return false;
    }

    if (!aesPrepare(ctx, key, keyLength)) {
        return false;
    }

    if (outputData == inputData) {
        scratch = (unsigned char*)malloc((size_t)(inputDataLength > 0 ? inputDataLength : 1));
        if (scratch == NULL) {
            return false;
        }
        out = scratch;
    }

    if (encrypt) {
        ok = pobr_aes128_gcm_encrypt(key, iv, ivLength, inputData, inputDataLength, out, tag, tagLength) != 0;
    }
    else {
        ok = pobr_aes128_gcm_decrypt(key, iv, ivLength, inputData, inputDataLength, tag, tagLength, out) != 0;
        if (!ok) {
            Limelog("PobR AES: GCM tag mismatch (%d bytes)\n", inputDataLength);
        }
    }

    if (!ok) {
        free(scratch);
        return false;
    }

    if (scratch != NULL) {
        memcpy(outputData, scratch, (size_t)inputDataLength);
        free(scratch);
    }

    *outputDataLength = inputDataLength;
    return true;
}

static bool aesCbcCipher(PPLT_CRYPTO_CONTEXT ctx, bool encrypt, int algorithm,
                         unsigned char* key, int keyLength,
                         unsigned char* iv, int ivLength,
                         unsigned char* inputData, int inputDataLength,
                         unsigned char* outputData, int* outputDataLength, int flags) {
    unsigned char ivCopy[16];
    unsigned char* scratch = NULL;
    unsigned char* out = outputData;
    int outLength;

    (void)algorithm;

    if (iv == NULL || ivLength != 16) {
        return false;
    }

    if (!aesPrepare(ctx, key, keyLength)) {
        return false;
    }

    if (encrypt && (flags & CIPHER_FLAG_PAD_TO_BLOCK_SIZE)) {
        inputDataLength = addPkcs7PaddingInPlace(inputData, inputDataLength);
    }

    if ((inputDataLength % 16) != 0) {
        Limelog("PobR AES: CBC input not block aligned (%d)\n", inputDataLength);
        return false;
    }

    outLength = inputDataLength;

    if (outputData == inputData) {
        scratch = (unsigned char*)malloc((size_t)(outLength > 0 ? outLength : 16));
        if (scratch == NULL) {
            return false;
        }
        out = scratch;
    }

    memcpy(ivCopy, iv, sizeof(ivCopy));

    if (encrypt) {
        pobr_aes128_cbc_encrypt(&aesGet(ctx)->aes, ivCopy, inputData, out, inputDataLength);
    }
    else {
        pobr_aes128_cbc_decrypt(&aesGet(ctx)->aes, ivCopy, inputData, out, inputDataLength);

        if (flags & CIPHER_FLAG_FINISH) {
            if (outLength == 0) {
                free(scratch);
                return false;
            }
            int pad = out[outLength - 1];
            if (pad <= 0 || pad > 16 || outLength < pad) {
                Limelog("PobR AES: CBC decrypt produced invalid PKCS7 padding (%d)\n", pad);
                free(scratch);
                return false;
            }
            outLength -= pad;
        }
    }

    if (scratch != NULL) {
        memcpy(outputData, scratch, (size_t)outLength);
        free(scratch);
    }

    *outputDataLength = outLength;
    return true;
}

PPLT_CRYPTO_CONTEXT PltCreateCryptoContext(unsigned char replayWindowCount) {
    PPLT_CRYPTO_CONTEXT ctx = (PPLT_CRYPTO_CONTEXT)calloc(1, sizeof(*ctx) + (replayWindowCount * sizeof(REPLAY_WINDOW)));
    POBR_AES_CTX* impl;

    if (!ctx) {
        return NULL;
    }

    impl = (POBR_AES_CTX*)calloc(1, sizeof(*impl));
    if (!impl) {
        free(ctx);
        return NULL;
    }

    ctx->replayWindowCount = replayWindowCount;
    ctx->ctx = (EVP_CIPHER_CTX*)impl;
    ctx->initialized = false;

    return ctx;
}

void PltDestroyCryptoContext(PPLT_CRYPTO_CONTEXT ctx) {
    if (!ctx) {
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
    *outputDataLength = 0;

    if (algorithm == ALGORITHM_AES_GCM) {
        return aesGcmCipher(ctx, true, algorithm, key, keyLength, iv, ivLength, tag, tagLength,
                            inputData, inputDataLength, outputData, outputDataLength);
    }
    else if (algorithm == ALGORITHM_AES_CBC) {
        return aesCbcCipher(ctx, true, algorithm, key, keyLength, iv, ivLength,
                            inputData, inputDataLength, outputData, outputDataLength, flags);
    }

    LC_ASSERT(false);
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
    *outputDataLength = 0;

    if (isReplayedMessage(ctx, algorithm, flags, replayWindowIndex, sequenceNumber)) {
        return false;
    }

    if (algorithm == ALGORITHM_AES_GCM) {
        if (!aesGcmCipher(ctx, false, algorithm, key, keyLength, iv, ivLength, tag, tagLength,
                          inputData, inputDataLength, outputData, outputDataLength)) {
            return false;
        }

        recordSuccessfulAuthenticatedDecryption(ctx, flags, replayWindowIndex, sequenceNumber);
        return true;
    }
    else if (algorithm == ALGORITHM_AES_CBC) {
        return aesCbcCipher(ctx, false, algorithm, key, keyLength, iv, ivLength,
                            inputData, inputDataLength, outputData, outputDataLength, flags);
    }

    LC_ASSERT(false);
    return false;
}

void PltGenerateRandomData(unsigned char* data, int length) {
    static int fd = -1;
    int filled = 0;

    if (fd < 0) {
        fd = open("/dev/urandom", O_RDONLY | O_CLOEXEC);
    }

    if (fd >= 0) {
        while (filled < length) {
            ssize_t got = read(fd, data + filled, (size_t)(length - filled));
            if (got <= 0) {
                break;
            }
            filled += (int)got;
        }
    }

    if (filled < length) {
        // 兜底：全部填 0 会让配对失效，所以至少混入时间与地址熵
        static unsigned int counter = 0;
        for (int i = filled; i < length; i++) {
            counter = counter * 1664525u + 1013904223u;
            data[i] = (unsigned char)((counter >> 16) ^ (unsigned int)i);
        }
    }
}

#endif /* !_WIN32 */
