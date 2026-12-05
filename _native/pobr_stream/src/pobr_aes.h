/* PobR: 精简 AES-128 实现（ECB 块 + CBC + GCM），供 Android/POSIX 侧 mcc 加密使用。
 * 不依赖 OpenSSL：S 盒由 GF(2^8) 逆元 + 仿射变换现场生成，避免手抄表出错。 */
#ifndef POBR_AES_H
#define POBR_AES_H

#include <stdint.h>
#include <stddef.h>

#define POBR_AES128_KEYLEN 16
#define POBR_AES_BLOCK 16

typedef struct PobrAes128 {
    uint8_t roundKey[176]; /* 11 组轮密钥 */
} PobrAes128;

void pobr_aes128_init(PobrAes128* aes, const uint8_t key[POBR_AES128_KEYLEN]);
void pobr_aes128_encrypt_block(const PobrAes128* aes, const uint8_t in[16], uint8_t out[16]);
void pobr_aes128_decrypt_block(const PobrAes128* aes, const uint8_t in[16], uint8_t out[16]);

/* CBC：inLen 必须是 16 的倍数。iv 为 16 字节，调用内部复制，不会被修改。 */
void pobr_aes128_cbc_encrypt(const PobrAes128* aes, uint8_t iv[16],
                             const uint8_t* in, uint8_t* out, int inLen);
void pobr_aes128_cbc_decrypt(const PobrAes128* aes, uint8_t iv[16],
                             const uint8_t* in, uint8_t* out, int inLen);

/* AES-128-GCM（无 AAD，与 Sunshine/moonlight 控制流与视频流一致）。
 * encrypt：写出密文与 tag；decrypt：校验 tag 后写出明文，tag 不符返回 0。 */
int pobr_aes128_gcm_encrypt(const uint8_t key[POBR_AES128_KEYLEN],
                            const uint8_t* iv, int ivLen,
                            const uint8_t* in, int inLen,
                            uint8_t* out, uint8_t* tag, int tagLen);
int pobr_aes128_gcm_decrypt(const uint8_t key[POBR_AES128_KEYLEN],
                            const uint8_t* iv, int ivLen,
                            const uint8_t* in, int inLen,
                            const uint8_t* tag, int tagLen,
                            uint8_t* out);

#endif /* POBR_AES_H */
