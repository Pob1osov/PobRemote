/* pobr_crypto_core.c - AES-128-CBC / AES-128-GCM on top of pobr_aes.c.
 *
 * GHASH is the bit-serial Algorithm 1 from the GCM specification, operating on
 * the 128-bit field element stored as two big-endian 64-bit halves.  Slow but
 * small and straightforward to verify against the NIST vectors.
 */
#include "pobr_crypto_core.h"

#include "pobr_aes.h"

#include <stdlib.h>
#include <string.h>
#include <time.h>

#if defined(_WIN32)
#include <stdlib.h> /* rand_s */
#if !defined(_CRT_RAND_S)
#error "build with /D_CRT_RAND_S so that rand_s() is declared"
#endif
#else
#include <fcntl.h>
#include <unistd.h>
#endif

/* ------------------------------------------------------------------ */
/* PKCS#7                                                              */
/* ------------------------------------------------------------------ */

int pobr_pkcs7_pad(uint8_t *buf, int len) {
    int padded;
    uint8_t padByte;
    int i;

    if (buf == NULL || len < 0) {
        return -1;
    }

    padded = POBR_PKCS7_PADDED_LEN(len);
    padByte = (uint8_t)(16 - (len % 16));

    for (i = len; i < padded; i++) {
        buf[i] = padByte;
    }

    return padded;
}

int pobr_pkcs7_unpad(const uint8_t *buf, int len) {
    int pad;
    int i;

    if (buf == NULL || len <= 0 || (len % 16) != 0) {
        return -1;
    }

    pad = buf[len - 1];
    if (pad <= 0 || pad > 16 || pad > len) {
        return -1;
    }

    /* The whole padding run must be identical (constant time is not required
     * here because the packet is already authenticated, but check anyway). */
    for (i = len - pad; i < len; i++) {
        if (buf[i] != (uint8_t)pad) {
            return -1;
        }
    }

    return len - pad;
}

/* ------------------------------------------------------------------ */
/* CBC                                                                 */
/* ------------------------------------------------------------------ */

bool pobr_aes128_cbc_encrypt(const uint8_t key[16], const uint8_t iv[16],
                             const uint8_t *in, size_t inlen,
                             uint8_t *out, size_t outcap, size_t *outlen) {
    pobr_aes_ctx aes;
    uint8_t chain[16];
    size_t off;

    if (key == NULL || iv == NULL || in == NULL || out == NULL || outlen == NULL) {
        return false;
    }
    if (inlen == 0 || (inlen % 16) != 0 || outcap < inlen) {
        return false;
    }
    if (!pobr_aes_init(&aes, key, POBR_AES128_KEYLEN)) {
        return false;
    }

    memcpy(chain, iv, 16);
    for (off = 0; off < inlen; off += 16) {
        uint8_t blk[16];
        int i;

        for (i = 0; i < 16; i++) {
            blk[i] = (uint8_t)(in[off + i] ^ chain[i]);
        }
        pobr_aes_encrypt_block(&aes, blk, out + off);
        memcpy(chain, out + off, 16);
    }

    *outlen = inlen;
    return true;
}

bool pobr_aes128_cbc_decrypt(const uint8_t key[16], const uint8_t iv[16],
                             const uint8_t *in, size_t inlen,
                             uint8_t *out, size_t outcap, size_t *outlen) {
    pobr_aes_ctx aes;
    uint8_t chain[16];
    size_t off;

    if (key == NULL || iv == NULL || in == NULL || out == NULL || outlen == NULL) {
        return false;
    }
    if (inlen == 0 || (inlen % 16) != 0 || outcap < inlen) {
        return false;
    }
    if (!pobr_aes_init(&aes, key, POBR_AES128_KEYLEN)) {
        return false;
    }

    memcpy(chain, iv, 16);
    for (off = 0; off < inlen; off += 16) {
        uint8_t ct[16];
        int i;

        /* save the ciphertext block first: in and out may alias */
        memcpy(ct, in + off, 16);
        pobr_aes_decrypt_block(&aes, ct, out + off);
        for (i = 0; i < 16; i++) {
            out[off + i] ^= chain[i];
        }
        memcpy(chain, ct, 16);
    }

    *outlen = inlen;
    return true;
}

/* ------------------------------------------------------------------ */
/* GCM: GHASH                                                          */
/* ------------------------------------------------------------------ */

typedef struct {
    uint64_t h_hi;
    uint64_t h_lo;
    uint64_t y_hi;
    uint64_t y_lo;
} pobr_ghash_ctx;

static uint64_t load_be64(const uint8_t *p) {
    return ((uint64_t)p[0] << 56) | ((uint64_t)p[1] << 48) |
           ((uint64_t)p[2] << 40) | ((uint64_t)p[3] << 32) |
           ((uint64_t)p[4] << 24) | ((uint64_t)p[5] << 16) |
           ((uint64_t)p[6] << 8) | (uint64_t)p[7];
}

static void store_be64(uint8_t *p, uint64_t v) {
    int i;

    for (i = 7; i >= 0; i--) {
        p[i] = (uint8_t)(v & 0xff);
        v >>= 8;
    }
}

static void ghash_init(pobr_ghash_ctx *g, const uint8_t h[16]) {
    g->h_hi = load_be64(h);
    g->h_lo = load_be64(h + 8);
    g->y_hi = 0;
    g->y_lo = 0;
}

/* Y = (Y ^ X) * H in GF(2^128), reduction polynomial x^128 + x^7 + x^2 + x + 1. */
static void ghash_block(pobr_ghash_ctx *g, const uint8_t block[16]) {
    uint64_t x_hi = g->y_hi ^ load_be64(block);
    uint64_t x_lo = g->y_lo ^ load_be64(block + 8);
    uint64_t z_hi = 0;
    uint64_t z_lo = 0;
    uint64_t v_hi = g->h_hi;
    uint64_t v_lo = g->h_lo;
    int i;

    for (i = 0; i < 128; i++) {
        uint64_t bit = (i < 64) ? ((x_hi >> (63 - i)) & 1u) : ((x_lo >> (127 - i)) & 1u);

        if (bit) {
            z_hi ^= v_hi;
            z_lo ^= v_lo;
        }

        /* V = V >> 1, XOR R when the shifted-out bit was 1 */
        if (v_lo & 1u) {
            v_lo = (v_lo >> 1) | (v_hi << 63);
            v_hi = (v_hi >> 1) ^ 0xe100000000000000ULL;
        } else {
            v_lo = (v_lo >> 1) | (v_hi << 63);
            v_hi = v_hi >> 1;
        }
    }

    g->y_hi = z_hi;
    g->y_lo = z_lo;
}

/* Absorbs data, zero-padding the final partial block. */
static void ghash_absorb(pobr_ghash_ctx *g, const uint8_t *data, size_t len) {
    uint8_t block[16];
    size_t off = 0;

    while (off + 16 <= len) {
        ghash_block(g, data + off);
        off += 16;
    }

    if (off < len) {
        size_t n = len - off;

        memset(block, 0, sizeof(block));
        memcpy(block, data + off, n);
        ghash_block(g, block);
    }
}

static void ghash_finish(const pobr_ghash_ctx *g, uint8_t out[16]) {
    store_be64(out, g->y_hi);
    store_be64(out + 8, g->y_lo);
}

/* ------------------------------------------------------------------ */
/* GCM: CTR + tag                                                      */
/* ------------------------------------------------------------------ */

static void inc32(uint8_t ctr[16]) {
    int i;

    for (i = 15; i >= 12; i--) {
        ctr[i] = (uint8_t)(ctr[i] + 1);
        if (ctr[i] != 0) {
            break;
        }
    }
}

static void gcm_compute_tag(const pobr_aes_ctx *aes, const uint8_t h[16], const uint8_t j0[16],
                            const uint8_t *aad, size_t aadlen,
                            const uint8_t *ct, size_t ctlen,
                            uint8_t tag[16]) {
    pobr_ghash_ctx g;
    uint8_t lenblk[16];
    uint8_t s[16];
    uint8_t mask[16];
    int i;

    ghash_init(&g, h);
    if (aadlen > 0) {
        ghash_absorb(&g, aad, aadlen);
    }
    if (ctlen > 0) {
        ghash_absorb(&g, ct, ctlen);
    }

    memset(lenblk, 0, sizeof(lenblk));
    store_be64(lenblk, (uint64_t)aadlen * 8);
    store_be64(lenblk + 8, (uint64_t)ctlen * 8);
    ghash_absorb(&g, lenblk, 16);
    ghash_finish(&g, s);

    pobr_aes_encrypt_block(aes, j0, mask);
    for (i = 0; i < 16; i++) {
        tag[i] = (uint8_t)(s[i] ^ mask[i]);
    }
}

/* Derives J0 for the given IV length. */
static void gcm_make_j0(const uint8_t h[16], const uint8_t *iv, size_t ivlen, uint8_t j0[16]) {
    if (ivlen == 12) {
        memcpy(j0, iv, 12);
        j0[12] = 0;
        j0[13] = 0;
        j0[14] = 0;
        j0[15] = 1;
    } else {
        pobr_ghash_ctx g;
        uint8_t lenblk[16];

        ghash_init(&g, h);
        ghash_absorb(&g, iv, ivlen);
        memset(lenblk, 0, sizeof(lenblk));
        store_be64(lenblk + 8, (uint64_t)ivlen * 8);
        ghash_absorb(&g, lenblk, 16);
        ghash_finish(&g, j0);
    }
}

static void gcm_ctr_xor(const pobr_aes_ctx *aes, const uint8_t j0[16],
                        const uint8_t *in, size_t inlen, uint8_t *out) {
    uint8_t ctr[16];
    uint8_t ks[16];
    size_t off;

    memcpy(ctr, j0, 16);

    for (off = 0; off < inlen; off += 16) {
        size_t n = inlen - off;
        size_t i;

        if (n > 16) {
            n = 16;
        }

        inc32(ctr);
        pobr_aes_encrypt_block(aes, ctr, ks);
        for (i = 0; i < n; i++) {
            out[off + i] = (uint8_t)(in[off + i] ^ ks[i]);
        }
    }
}

bool pobr_aes128_gcm_encrypt(const uint8_t key[16],
                             const uint8_t *iv, size_t ivlen,
                             const uint8_t *aad, size_t aadlen,
                             const uint8_t *in, size_t inlen,
                             uint8_t *out,
                             uint8_t *tag, size_t taglen) {
    pobr_aes_ctx aes;
    uint8_t zero[16];
    uint8_t h[16];
    uint8_t j0[16];
    uint8_t fulltag[16];

    if (key == NULL || iv == NULL || ivlen == 0 || tag == NULL ||
        taglen == 0 || taglen > 16) {
        return false;
    }
    if (aadlen > 0 && aad == NULL) {
        return false;
    }
    if (inlen > 0 && (in == NULL || out == NULL)) {
        return false;
    }
    if (!pobr_aes_init(&aes, key, POBR_AES128_KEYLEN)) {
        return false;
    }

    memset(zero, 0, sizeof(zero));
    memset(h, 0, sizeof(h));
    pobr_aes_encrypt_block(&aes, zero, h);

    gcm_make_j0(h, iv, ivlen, j0);
    gcm_ctr_xor(&aes, j0, in, inlen, out);
    gcm_compute_tag(&aes, h, j0, aad, aadlen, out, inlen, fulltag);

    memcpy(tag, fulltag, taglen);
    return true;
}

bool pobr_aes128_gcm_decrypt(const uint8_t key[16],
                             const uint8_t *iv, size_t ivlen,
                             const uint8_t *aad, size_t aadlen,
                             const uint8_t *in, size_t inlen,
                             uint8_t *out,
                             const uint8_t *tag, size_t taglen) {
    pobr_aes_ctx aes;
    uint8_t zero[16];
    uint8_t h[16];
    uint8_t j0[16];
    uint8_t expect[16];

    if (key == NULL || iv == NULL || ivlen == 0 || tag == NULL ||
        taglen == 0 || taglen > 16) {
        return false;
    }
    if (aadlen > 0 && aad == NULL) {
        return false;
    }
    if (inlen > 0 && (in == NULL || out == NULL)) {
        return false;
    }
    if (!pobr_aes_init(&aes, key, POBR_AES128_KEYLEN)) {
        return false;
    }

    memset(zero, 0, sizeof(zero));
    memset(h, 0, sizeof(h));
    pobr_aes_encrypt_block(&aes, zero, h);

    gcm_make_j0(h, iv, ivlen, j0);

    /* Authenticate first: never hand unauthenticated plaintext to the caller. */
    gcm_compute_tag(&aes, h, j0, aad, aadlen, in, inlen, expect);
    if (!pobr_constant_time_equal(expect, tag, taglen)) {
        if (inlen > 0) {
            memset(out, 0, inlen);
        }
        return false;
    }

    gcm_ctr_xor(&aes, j0, in, inlen, out);
    return true;
}

bool pobr_constant_time_equal(const uint8_t *a, const uint8_t *b, size_t len) {
    uint8_t diff = 0;
    size_t i;

    if (a == NULL || b == NULL) {
        return false;
    }

    for (i = 0; i < len; i++) {
        diff |= (uint8_t)(a[i] ^ b[i]);
    }

    return diff == 0;
}

void pobr_random_bytes(uint8_t *data, size_t len) {
    size_t off = 0;

    if (data == NULL || len == 0) {
        return;
    }

#if defined(_WIN32)
    while (off < len) {
        unsigned int v = 0;
        size_t n = len - off;

        if (rand_s(&v) != 0) {
            break;
        }
        if (n > sizeof(v)) {
            n = sizeof(v);
        }
        memcpy(data + off, &v, n);
        off += n;
    }
#else
    {
        int fd = open("/dev/urandom", O_RDONLY);

        if (fd >= 0) {
            while (off < len) {
                ssize_t n = read(fd, data + off, len - off);

                if (n <= 0) {
                    break;
                }
                off += (size_t)n;
            }
            close(fd);
        }
    }
#endif

    if (off < len) {
        /* Should be unreachable on Android/Windows. Last-resort xorshift64 so
         * that we never hand out a buffer that is silently all zeroes. */
        static uint64_t state = 0;

        if (state == 0) {
            state = (uint64_t)time(NULL) ^ (uint64_t)(uintptr_t)&off;
            if (state == 0) {
                state = 0x9e3779b97f4a7c15ULL;
            }
        }

        while (off < len) {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            data[off++] = (uint8_t)(state & 0xff);
        }
    }
}
