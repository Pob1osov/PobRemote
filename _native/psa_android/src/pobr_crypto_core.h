/* pobr_crypto_core.h - AES-128-CBC / AES-128-GCM primitives with no external deps.
 *
 * This is the PobR Android replacement for the OpenSSL/mbedTLS part of
 * moonlight-common-c's src/PlatformCrypto.c.  It is plain C11 and has no
 * dependency on any library, so it can be unit-tested on the build host as well
 * as cross-compiled for arm64-v8a.
 *
 * Semantics used by mcc (see PlatformCrypto.c):
 *   - only AES-128 is used (keyLength is always 16)
 *   - GCM output length == input length, tag is separate
 *   - CBC input/output must be block aligned; PKCS#7 padding is handled by
 *     pobr_pkcs7_pad()/pobr_pkcs7_unpad() and is applied by the platform layer
 *   - no AAD is used by mcc (the parameter exists for the NIST test vectors)
 */
#ifndef POBR_CRYPTO_CORE_H
#define POBR_CRYPTO_CORE_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define POBR_AES128_KEYLEN 16
#define POBR_AES128_IVLEN  16
#define POBR_GCM_TAGLEN    16

/* PKCS#7 helpers. pobr_pkcs7_pad() writes the padding and returns the padded
 * length; the buffer must have room for POBR_PKCS7_PADDED_LEN(len) bytes.
 * pobr_pkcs7_unpad() returns the unpadded length or -1 on invalid padding. */
#define POBR_PKCS7_PADDED_LEN(x) ((((x) / 16) + 1) * 16)
int pobr_pkcs7_pad(uint8_t *buf, int len);
int pobr_pkcs7_unpad(const uint8_t *buf, int len);

/* CBC, no padding: inlen must be > 0 and a multiple of 16. Supports in == out. */
bool pobr_aes128_cbc_encrypt(const uint8_t key[16], const uint8_t iv[16],
                             const uint8_t *in, size_t inlen,
                             uint8_t *out, size_t outcap, size_t *outlen);
bool pobr_aes128_cbc_decrypt(const uint8_t key[16], const uint8_t iv[16],
                             const uint8_t *in, size_t inlen,
                             uint8_t *out, size_t outcap, size_t *outlen);

/* GCM. ivlen may be any positive length (12 is the fast path). taglen is 1..16.
 * The decrypt function authenticates before it writes any plaintext and wipes
 * the output buffer if the tag does not match. Supports in == out. */
bool pobr_aes128_gcm_encrypt(const uint8_t key[16],
                             const uint8_t *iv, size_t ivlen,
                             const uint8_t *aad, size_t aadlen,
                             const uint8_t *in, size_t inlen,
                             uint8_t *out,
                             uint8_t *tag, size_t taglen);
bool pobr_aes128_gcm_decrypt(const uint8_t key[16],
                             const uint8_t *iv, size_t ivlen,
                             const uint8_t *aad, size_t aadlen,
                             const uint8_t *in, size_t inlen,
                             uint8_t *out,
                             const uint8_t *tag, size_t taglen);

/* Constant-time comparison (tag verification). */
bool pobr_constant_time_equal(const uint8_t *a, const uint8_t *b, size_t len);

/* CSPRNG: getrandom/dev-urandom on POSIX (Android), rand_s on Windows hosts. */
void pobr_random_bytes(uint8_t *data, size_t len);

#ifdef __cplusplus
}
#endif

#endif /* POBR_CRYPTO_CORE_H */
