// PobR: Windows CNG (bcrypt) 版的 mcc 加密实现。
// 目的：不引入 OpenSSL/mbedTLS，直接用 Windows 自带加密提供者完成 AES-128-GCM/CBC 与随机数。
// 上游 moonlight-common-c 的 src/PlatformCrypto.c 在本工程中被排除出编译，其余源码保持原样。
#include "Limelight-internal.h"

#ifdef _WIN32

#include <windows.h>
#include <bcrypt.h>

#pragma comment(lib, "bcrypt.lib")

#define CNG_OK(status) (((NTSTATUS)(status)) >= 0)

typedef struct _POBR_CNG_CTX {
    BCRYPT_ALG_HANDLE alg;
    BCRYPT_KEY_HANDLE key;
    int algorithm;
    unsigned char keyBytes[32];
    int keyLen;
} POBR_CNG_CTX;

// 与上游一致：调用方保证 inputData 至少有 ROUND_TO_PKCS7_PADDED_LEN 的空间。
static int addPkcs7PaddingInPlace(unsigned char* plaintext, int plaintextLen) {
    int paddedLength = ROUND_TO_PKCS7_PADDED_LEN(plaintextLen);
    unsigned char paddingByte = (unsigned char)(16 - (plaintextLen % 16));

    memset(&plaintext[plaintextLen], paddingByte, paddedLength - plaintextLen);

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

static POBR_CNG_CTX* cngGet(PPLT_CRYPTO_CONTEXT ctx) {
    return (POBR_CNG_CTX*)ctx->ctx;
}

static bool cngPrepare(PPLT_CRYPTO_CONTEXT ctx, int algorithm, unsigned char* key, int keyLength) {
    POBR_CNG_CTX* cng = cngGet(ctx);
    NTSTATUS status;

    if (keyLength <= 0 || keyLength > (int)sizeof(cng->keyBytes)) {
        return false;
    }

    if (cng->alg == NULL) {
        LPCWSTR chainMode = (algorithm == ALGORITHM_AES_GCM) ? BCRYPT_CHAIN_MODE_GCM : BCRYPT_CHAIN_MODE_CBC;

        status = BCryptOpenAlgorithmProvider(&cng->alg, BCRYPT_AES_ALGORITHM, NULL, 0);
        if (!CNG_OK(status)) {
            cng->alg = NULL;
            Limelog("CNG: BCryptOpenAlgorithmProvider failed (0x%08x)\n", (unsigned int)status);
            return false;
        }

        status = BCryptSetProperty(cng->alg, BCRYPT_CHAINING_MODE, (PUCHAR)chainMode,
                                   (ULONG)((wcslen(chainMode) + 1) * sizeof(WCHAR)), 0);
        if (!CNG_OK(status)) {
            Limelog("CNG: BCryptSetProperty(chaining mode) failed (0x%08x)\n", (unsigned int)status);
            BCryptCloseAlgorithmProvider(cng->alg, 0);
            cng->alg = NULL;
            return false;
        }

        cng->algorithm = algorithm;
    }

    if (cng->key == NULL || cng->keyLen != keyLength || memcmp(cng->keyBytes, key, (size_t)keyLength) != 0) {
        if (cng->key != NULL) {
            BCryptDestroyKey(cng->key);
            cng->key = NULL;
        }

        status = BCryptGenerateSymmetricKey(cng->alg, &cng->key, NULL, 0, key, (ULONG)keyLength, 0);
        if (!CNG_OK(status)) {
            cng->key = NULL;
            Limelog("CNG: BCryptGenerateSymmetricKey failed (0x%08x)\n", (unsigned int)status);
            return false;
        }

        memcpy(cng->keyBytes, key, (size_t)keyLength);
        cng->keyLen = keyLength;
    }

    return true;
}

// GCM 加解密：nonce/tag 长度每次都可以不同，因此把 authInfo 放在每次调用里。
static bool cngGcmCipher(PPLT_CRYPTO_CONTEXT ctx, bool encrypt, int algorithm,
                         unsigned char* key, int keyLength,
                         unsigned char* iv, int ivLength,
                         unsigned char* tag, int tagLength,
                         unsigned char* inputData, int inputDataLength,
                         unsigned char* outputData, int* outputDataLength) {
    POBR_CNG_CTX* cng = cngGet(ctx);
    BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO authInfo;
    unsigned char* scratch = NULL;
    unsigned char* out = outputData;
    ULONG outLength = 0;
    NTSTATUS status;

    if (tag == NULL || tagLength <= 0 || iv == NULL || ivLength <= 0) {
        return false;
    }

    if (!cngPrepare(ctx, algorithm, key, keyLength)) {
        return false;
    }

    // 原地加解密时使用临时缓冲，避免 CNG 对重叠缓冲的未定义行为。
    if (outputData == inputData) {
        scratch = (unsigned char*)malloc((size_t)(inputDataLength > 0 ? inputDataLength : 1));
        if (scratch == NULL) {
            return false;
        }
        out = scratch;
    }

    BCRYPT_INIT_AUTH_MODE_INFO(authInfo);
    authInfo.pbNonce = iv;
    authInfo.cbNonce = (ULONG)ivLength;
    authInfo.pbAuthData = NULL;
    authInfo.cbAuthData = 0;
    authInfo.pbTag = tag;
    authInfo.cbTag = (ULONG)tagLength;
    authInfo.pbMacContext = NULL;
    authInfo.cbMacContext = 0;
    authInfo.cbAAD = 0;
    authInfo.cbData = 0;
    authInfo.dwFlags = 0;

    if (encrypt) {
        status = BCryptEncrypt(cng->key, inputData, (ULONG)inputDataLength, &authInfo,
                               NULL, 0, out, (ULONG)(inputDataLength > 0 ? inputDataLength : 1), &outLength, 0);
    }
    else {
        status = BCryptDecrypt(cng->key, inputData, (ULONG)inputDataLength, &authInfo,
                               NULL, 0, out, (ULONG)(inputDataLength > 0 ? inputDataLength : 1), &outLength, 0);
    }

    if (!CNG_OK(status) || (int)outLength != inputDataLength) {
        Limelog("CNG: GCM %s failed (status 0x%08x, out %u/%d)\n",
                encrypt ? "encrypt" : "decrypt", (unsigned int)status, (unsigned int)outLength, inputDataLength);
        free(scratch);
        return false;
    }

    if (scratch != NULL) {
        memcpy(outputData, scratch, (size_t)inputDataLength);
        free(scratch);
    }

    *outputDataLength = (int)outLength;
    return true;
}

// CBC 加解密：上游只在两处使用，都是整包调用。
//  - 加密：InputStream.c 传入 CIPHER_FLAG_PAD_TO_BLOCK_SIZE（调用方缓冲已按 PKCS7 预留）
//  - 解密：AudioStream.c 传入 CIPHER_FLAG_RESET_IV | CIPHER_FLAG_FINISH
static bool cngCbcCipher(PPLT_CRYPTO_CONTEXT ctx, bool encrypt, int algorithm,
                         unsigned char* key, int keyLength,
                         unsigned char* iv, int ivLength,
                         unsigned char* inputData, int inputDataLength,
                         unsigned char* outputData, int* outputDataLength, int flags) {
    POBR_CNG_CTX* cng = cngGet(ctx);
    unsigned char ivCopy[16];
    unsigned char* scratch = NULL;
    unsigned char* out = outputData;
    ULONG outLength = 0;
    NTSTATUS status;
    int capacity;

    if (iv == NULL || ivLength != 16) {
        return false;
    }

    if (!cngPrepare(ctx, algorithm, key, keyLength)) {
        return false;
    }

    if (encrypt && (flags & CIPHER_FLAG_PAD_TO_BLOCK_SIZE)) {
        inputDataLength = addPkcs7PaddingInPlace(inputData, inputDataLength);
    }

    capacity = ROUND_TO_PKCS7_PADDED_LEN(inputDataLength > 0 ? inputDataLength : 16);

    if (outputData == inputData) {
        scratch = (unsigned char*)malloc((size_t)capacity);
        if (scratch == NULL) {
            return false;
        }
        out = scratch;
    }

    memcpy(ivCopy, iv, sizeof(ivCopy));

    if (encrypt) {
        status = BCryptEncrypt(cng->key, inputData, (ULONG)inputDataLength, NULL,
                               ivCopy, (ULONG)sizeof(ivCopy), out, (ULONG)capacity, &outLength, 0);
    }
    else {
        status = BCryptDecrypt(cng->key, inputData, (ULONG)inputDataLength, NULL,
                               ivCopy, (ULONG)sizeof(ivCopy), out, (ULONG)capacity, &outLength, 0);
    }

    if (!CNG_OK(status)) {
        Limelog("CNG: CBC %s failed (status 0x%08x)\n", encrypt ? "encrypt" : "decrypt", (unsigned int)status);
        free(scratch);
        return false;
    }

    // 解密且要求收尾时去掉 PKCS7 填充。
    if (!encrypt && (flags & CIPHER_FLAG_FINISH)) {
        if (outLength == 0 || (outLength % 16) != 0) {
            free(scratch);
            return false;
        }

        int pad = out[outLength - 1];
        if (pad <= 0 || pad > 16 || (int)outLength < pad) {
            Limelog("CNG: CBC decrypt produced invalid PKCS7 padding (%d)\n", pad);
            free(scratch);
            return false;
        }

        outLength -= (ULONG)pad;
    }

    if (scratch != NULL) {
        memcpy(outputData, scratch, (size_t)outLength);
        free(scratch);
    }

    *outputDataLength = (int)outLength;
    return true;
}

PPLT_CRYPTO_CONTEXT PltCreateCryptoContext(unsigned char replayWindowCount) {
    PPLT_CRYPTO_CONTEXT ctx = (PPLT_CRYPTO_CONTEXT)calloc(1, sizeof(*ctx) + (replayWindowCount * sizeof(REPLAY_WINDOW)));
    POBR_CNG_CTX* cng;

    if (!ctx) {
        return NULL;
    }

    cng = (POBR_CNG_CTX*)calloc(1, sizeof(*cng));
    if (!cng) {
        free(ctx);
        return NULL;
    }

    ctx->replayWindowCount = replayWindowCount;
    ctx->ctx = (EVP_CIPHER_CTX*)cng;
    ctx->initialized = false;

    return ctx;
}

void PltDestroyCryptoContext(PPLT_CRYPTO_CONTEXT ctx) {
    POBR_CNG_CTX* cng;

    if (!ctx) {
        return;
    }

    cng = cngGet(ctx);
    if (cng) {
        if (cng->key) {
            BCryptDestroyKey(cng->key);
        }
        if (cng->alg) {
            BCryptCloseAlgorithmProvider(cng->alg, 0);
        }
        free(cng);
    }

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
        return cngGcmCipher(ctx, true, algorithm, key, keyLength, iv, ivLength, tag, tagLength,
                            inputData, inputDataLength, outputData, outputDataLength);
    }
    else if (algorithm == ALGORITHM_AES_CBC) {
        return cngCbcCipher(ctx, true, algorithm, key, keyLength, iv, ivLength,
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
        if (!cngGcmCipher(ctx, false, algorithm, key, keyLength, iv, ivLength, tag, tagLength,
                          inputData, inputDataLength, outputData, outputDataLength)) {
            return false;
        }

        recordSuccessfulAuthenticatedDecryption(ctx, flags, replayWindowIndex, sequenceNumber);
        return true;
    }
    else if (algorithm == ALGORITHM_AES_CBC) {
        return cngCbcCipher(ctx, false, algorithm, key, keyLength, iv, ivLength,
                            inputData, inputDataLength, outputData, outputDataLength, flags);
    }

    LC_ASSERT(false);
    return false;
}

void PltGenerateRandomData(unsigned char* data, int length) {
    NTSTATUS status = BCryptGenRandom(NULL, data, (ULONG)length, BCRYPT_USE_SYSTEM_PREFERRED_RNG);
    if (!CNG_OK(status)) {
        Limelog("CNG: BCryptGenRandom failed (0x%08x)\n", (unsigned int)status);
        LC_ASSERT(false);
    }
}

#else

#error "pobr_platform_crypto_win.c 目前只实现 Windows (CNG) 后端。"

#endif
