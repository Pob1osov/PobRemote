/* pobr_aes.h - self-contained AES (FIPS-197) for the PobR Android crypto backend.
 * No OpenSSL / mbedTLS dependency; used because moonlight-common-c normally gets its
 * AES through libcrypto and the Android build must not pull a crypto provider in.
 */
#ifndef POBR_AES_H
#define POBR_AES_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#define POBR_AES_BLOCKLEN 16

typedef struct {
    uint8_t rk[240];  /* encryption round keys (16 * (nr + 1) bytes used) */
    uint8_t drk[240]; /* decryption round keys (already InvMixColumns'ed)   */
    int nr;           /* number of rounds: 10 / 12 / 14                     */
} pobr_aes_ctx;

/* keylen may be 16, 24 or 32. Returns 1 on success, 0 on bad arguments. */
int  pobr_aes_init(pobr_aes_ctx *ctx, const uint8_t *key, size_t keylen);

void pobr_aes_encrypt_block(const pobr_aes_ctx *ctx,
                            const uint8_t in[POBR_AES_BLOCKLEN],
                            uint8_t out[POBR_AES_BLOCKLEN]);

void pobr_aes_decrypt_block(const pobr_aes_ctx *ctx,
                            const uint8_t in[POBR_AES_BLOCKLEN],
                            uint8_t out[POBR_AES_BLOCKLEN]);

#ifdef __cplusplus
}
#endif

#endif /* POBR_AES_H */
