/* PobR: 精简 AES-128 / GCM 实现。纯 C，无外部依赖。 */
#include "pobr_aes.h"

#include <string.h>

static uint8_t g_sbox[256];
static uint8_t g_invSbox[256];
static int g_ready = 0;

static uint8_t xtime(uint8_t a) {
    return (uint8_t)((a << 1) ^ ((a & 0x80) ? 0x1b : 0x00));
}

static uint8_t gf_mul8(uint8_t a, uint8_t b) {
    uint8_t r = 0;
    while (b) {
        if (b & 1) {
            r ^= a;
        }
        a = xtime(a);
        b >>= 1;
    }
    return r;
}

static uint8_t gf_inv8(uint8_t a) {
    if (a == 0) {
        return 0;
    }
    /* a^254 = a^-1 */
    uint8_t result = 1;
    uint8_t base = a;
    int exp = 254;
    while (exp > 0) {
        if (exp & 1) {
            result = gf_mul8(result, base);
        }
        base = gf_mul8(base, base);
        exp >>= 1;
    }
    return result;
}

static uint8_t rotl8(uint8_t a, int n) {
    return (uint8_t)((a << n) | (a >> (8 - n)));
}

static void build_tables(void) {
    if (g_ready) {
        return;
    }
    for (int x = 0; x < 256; x++) {
        uint8_t inv = gf_inv8((uint8_t)x);
        uint8_t s = (uint8_t)(inv ^ rotl8(inv, 1) ^ rotl8(inv, 2) ^ rotl8(inv, 3) ^ rotl8(inv, 4) ^ 0x63);
        g_sbox[x] = s;
        g_invSbox[s] = (uint8_t)x;
    }
    g_ready = 1;
}

void pobr_aes128_init(PobrAes128* aes, const uint8_t key[POBR_AES128_KEYLEN]) {
    build_tables();

    uint8_t* w = aes->roundKey;
    memcpy(w, key, 16);

    uint8_t rcon = 1;
    for (int i = 4; i < 44; i++) {
        uint8_t temp[4];
        memcpy(temp, w + (i - 1) * 4, 4);
        if (i % 4 == 0) {
            uint8_t first = temp[0];
            temp[0] = (uint8_t)(g_sbox[temp[1]] ^ rcon);
            temp[1] = g_sbox[temp[2]];
            temp[2] = g_sbox[temp[3]];
            temp[3] = g_sbox[first];
            rcon = xtime(rcon);
        }
        w[i * 4 + 0] = (uint8_t)(w[(i - 4) * 4 + 0] ^ temp[0]);
        w[i * 4 + 1] = (uint8_t)(w[(i - 4) * 4 + 1] ^ temp[1]);
        w[i * 4 + 2] = (uint8_t)(w[(i - 4) * 4 + 2] ^ temp[2]);
        w[i * 4 + 3] = (uint8_t)(w[(i - 4) * 4 + 3] ^ temp[3]);
    }
}

static void add_round_key(uint8_t state[16], const uint8_t* rk) {
    for (int i = 0; i < 16; i++) {
        state[i] ^= rk[i];
    }
}

static void sub_bytes(uint8_t state[16]) {
    for (int i = 0; i < 16; i++) {
        state[i] = g_sbox[state[i]];
    }
}

static void inv_sub_bytes(uint8_t state[16]) {
    for (int i = 0; i < 16; i++) {
        state[i] = g_invSbox[state[i]];
    }
}

/* 列主序：state[c*4 + r] */
static void shift_rows(uint8_t s[16]) {
    uint8_t t[16];
    for (int c = 0; c < 4; c++) {
        for (int r = 0; r < 4; r++) {
            int src = ((c + r) % 4) * 4 + r;
            t[c * 4 + r] = s[src];
        }
    }
    memcpy(s, t, 16);
}

static void inv_shift_rows(uint8_t s[16]) {
    uint8_t t[16];
    for (int c = 0; c < 4; c++) {
        for (int r = 0; r < 4; r++) {
            int src = ((c - r + 4) % 4) * 4 + r;
            t[c * 4 + r] = s[src];
        }
    }
    memcpy(s, t, 16);
}

static void mix_columns(uint8_t s[16]) {
    for (int c = 0; c < 4; c++) {
        uint8_t* col = s + c * 4;
        uint8_t a0 = col[0], a1 = col[1], a2 = col[2], a3 = col[3];
        col[0] = (uint8_t)(xtime(a0) ^ (xtime(a1) ^ a1) ^ a2 ^ a3);
        col[1] = (uint8_t)(a0 ^ xtime(a1) ^ (xtime(a2) ^ a2) ^ a3);
        col[2] = (uint8_t)(a0 ^ a1 ^ xtime(a2) ^ (xtime(a3) ^ a3));
        col[3] = (uint8_t)((xtime(a0) ^ a0) ^ a1 ^ a2 ^ xtime(a3));
    }
}

static void inv_mix_columns(uint8_t s[16]) {
    for (int c = 0; c < 4; c++) {
        uint8_t* col = s + c * 4;
        uint8_t a0 = col[0], a1 = col[1], a2 = col[2], a3 = col[3];
        col[0] = (uint8_t)(gf_mul8(a0, 14) ^ gf_mul8(a1, 11) ^ gf_mul8(a2, 13) ^ gf_mul8(a3, 9));
        col[1] = (uint8_t)(gf_mul8(a0, 9) ^ gf_mul8(a1, 14) ^ gf_mul8(a2, 11) ^ gf_mul8(a3, 13));
        col[2] = (uint8_t)(gf_mul8(a0, 13) ^ gf_mul8(a1, 9) ^ gf_mul8(a2, 14) ^ gf_mul8(a3, 11));
        col[3] = (uint8_t)(gf_mul8(a0, 11) ^ gf_mul8(a1, 13) ^ gf_mul8(a2, 9) ^ gf_mul8(a3, 14));
    }
}

void pobr_aes128_encrypt_block(const PobrAes128* aes, const uint8_t in[16], uint8_t out[16]) {
    uint8_t s[16];
    memcpy(s, in, 16);
    add_round_key(s, aes->roundKey);
    for (int round = 1; round <= 9; round++) {
        sub_bytes(s);
        shift_rows(s);
        mix_columns(s);
        add_round_key(s, aes->roundKey + round * 16);
    }
    sub_bytes(s);
    shift_rows(s);
    add_round_key(s, aes->roundKey + 160);
    memcpy(out, s, 16);
}

void pobr_aes128_decrypt_block(const PobrAes128* aes, const uint8_t in[16], uint8_t out[16]) {
    uint8_t s[16];
    memcpy(s, in, 16);
    add_round_key(s, aes->roundKey + 160);
    for (int round = 9; round >= 1; round--) {
        inv_shift_rows(s);
        inv_sub_bytes(s);
        add_round_key(s, aes->roundKey + round * 16);
        inv_mix_columns(s);
    }
    inv_shift_rows(s);
    inv_sub_bytes(s);
    add_round_key(s, aes->roundKey);
    memcpy(out, s, 16);
}

void pobr_aes128_cbc_encrypt(const PobrAes128* aes, uint8_t iv[16],
                             const uint8_t* in, uint8_t* out, int inLen) {
    uint8_t chain[16];
    memcpy(chain, iv, 16);
    for (int offset = 0; offset + 16 <= inLen; offset += 16) {
        uint8_t block[16];
        for (int i = 0; i < 16; i++) {
            block[i] = (uint8_t)(in[offset + i] ^ chain[i]);
        }
        pobr_aes128_encrypt_block(aes, block, out + offset);
        memcpy(chain, out + offset, 16);
    }
}

void pobr_aes128_cbc_decrypt(const PobrAes128* aes, uint8_t iv[16],
                             const uint8_t* in, uint8_t* out, int inLen) {
    uint8_t chain[16];
    memcpy(chain, iv, 16);
    for (int offset = 0; offset + 16 <= inLen; offset += 16) {
        uint8_t block[16];
        pobr_aes128_decrypt_block(aes, in + offset, block);
        for (int i = 0; i < 16; i++) {
            out[offset + i] = (uint8_t)(block[i] ^ chain[i]);
        }
        memcpy(chain, in + offset, 16);
    }
}

/* -------------------------------------------------------------------- GCM */

/* z = x * y in GF(2^128)，位串按 GCM 约定（第一个字节的最高位是最高次项）。 */
static void gf_mul128(uint8_t z[16], const uint8_t x[16], const uint8_t y[16]) {
    uint8_t v[16];
    uint8_t acc[16];
    memcpy(v, y, 16);
    memset(acc, 0, 16);
    for (int i = 0; i < 128; i++) {
        if ((x[i >> 3] >> (7 - (i & 7))) & 1) {
            for (int j = 0; j < 16; j++) {
                acc[j] ^= v[j];
            }
        }
        uint8_t lsb = (uint8_t)(v[15] & 1);
        for (int j = 15; j > 0; j--) {
            v[j] = (uint8_t)((v[j] >> 1) | ((v[j - 1] & 1) << 7));
        }
        v[0] >>= 1;
        if (lsb) {
            v[0] ^= 0xe1;
        }
    }
    memcpy(z, acc, 16);
}

static void ghash_update(uint8_t x[16], const uint8_t h[16], const uint8_t* data, int len) {
    int offset = 0;
    while (offset < len) {
        uint8_t block[16];
        int chunk = len - offset;
        if (chunk > 16) {
            chunk = 16;
        }
        memset(block, 0, 16);
        memcpy(block, data + offset, (size_t)chunk);
        for (int i = 0; i < 16; i++) {
            x[i] ^= block[i];
        }
        gf_mul128(x, x, h);
        offset += chunk;
    }
}

static void ghash_lengths(uint8_t x[16], const uint8_t h[16], uint64_t aadBits, uint64_t textBits) {
    uint8_t block[16];
    for (int i = 0; i < 8; i++) {
        block[i] = (uint8_t)(aadBits >> (56 - i * 8));
        block[8 + i] = (uint8_t)(textBits >> (56 - i * 8));
    }
    for (int i = 0; i < 16; i++) {
        x[i] ^= block[i];
    }
    gf_mul128(x, x, h);
}

static void ctr_inc32(uint8_t counter[16]) {
    for (int i = 15; i >= 12; i--) {
        counter[i]++;
        if (counter[i] != 0) {
            break;
        }
    }
}

static void gcm_compute_tag(const PobrAes128* aes, const uint8_t h[16], const uint8_t j0[16],
                            const uint8_t* cipher, int len, uint8_t tag[16]) {
    uint8_t s[16];
    uint8_t ek[16];
    memset(s, 0, 16);
    ghash_update(s, h, cipher, len);
    ghash_lengths(s, h, 0, (uint64_t)len * 8);
    pobr_aes128_encrypt_block(aes, j0, ek);
    for (int i = 0; i < 16; i++) {
        tag[i] = (uint8_t)(s[i] ^ ek[i]);
    }
}

static int gcm_setup(const uint8_t key[POBR_AES128_KEYLEN], const uint8_t* iv, int ivLen,
                     PobrAes128* aes, uint8_t h[16], uint8_t j0[16]) {
    uint8_t zero[16];
    if (iv == NULL || ivLen <= 0 || ivLen > 16) {
        return 0;
    }
    memset(zero, 0, 16);
    pobr_aes128_init(aes, key);
    pobr_aes128_encrypt_block(aes, zero, h);

    memset(j0, 0, 16);
    if (ivLen == 12) {
        memcpy(j0, iv, 12);
        j0[15] = 1;
    }
    else {
        /* 非 96 位 IV：J0 = GHASH_H(IV || 0^pad || [0^64 || len(IV)_bits]) */
        ghash_update(j0, h, iv, ivLen);
        ghash_lengths(j0, h, 0, (uint64_t)ivLen * 8);
    }
    return 1;
}

int pobr_aes128_gcm_encrypt(const uint8_t key[POBR_AES128_KEYLEN],
                            const uint8_t* iv, int ivLen,
                            const uint8_t* in, int inLen,
                            uint8_t* out, uint8_t* tag, int tagLen) {
    PobrAes128 aes;
    uint8_t h[16];
    uint8_t j0[16];
    uint8_t counter[16];

    if (tag == NULL || tagLen <= 0 || tagLen > 16) {
        return 0;
    }
    if (!gcm_setup(key, iv, ivLen, &aes, h, j0)) {
        return 0;
    }
    memcpy(counter, j0, 16);

    int offset = 0;
    while (offset < inLen) {
        uint8_t stream[16];
        int chunk = inLen - offset;
        if (chunk > 16) {
            chunk = 16;
        }
        ctr_inc32(counter);
        pobr_aes128_encrypt_block(&aes, counter, stream);
        for (int i = 0; i < chunk; i++) {
            out[offset + i] = (uint8_t)(in[offset + i] ^ stream[i]);
        }
        offset += chunk;
    }

    uint8_t fullTag[16];
    gcm_compute_tag(&aes, h, j0, out, inLen, fullTag);
    memcpy(tag, fullTag, (size_t)tagLen);
    return 1;
}

int pobr_aes128_gcm_decrypt(const uint8_t key[POBR_AES128_KEYLEN],
                            const uint8_t* iv, int ivLen,
                            const uint8_t* in, int inLen,
                            const uint8_t* tag, int tagLen,
                            uint8_t* out) {
    PobrAes128 aes;
    uint8_t h[16];
    uint8_t j0[16];
    uint8_t counter[16];
    uint8_t computed[16];
    uint8_t diff = 0;

    if (tag == NULL || tagLen <= 0 || tagLen > 16) {
        return 0;
    }
    if (!gcm_setup(key, iv, ivLen, &aes, h, j0)) {
        return 0;
    }

    gcm_compute_tag(&aes, h, j0, in, inLen, computed);
    for (int i = 0; i < tagLen; i++) {
        diff |= (uint8_t)(computed[i] ^ tag[i]);
    }
    if (diff != 0) {
        return 0;
    }

    memcpy(counter, j0, 16);
    int offset = 0;
    while (offset < inLen) {
        uint8_t stream[16];
        int chunk = inLen - offset;
        if (chunk > 16) {
            chunk = 16;
        }
        ctr_inc32(counter);
        pobr_aes128_encrypt_block(&aes, counter, stream);
        for (int i = 0; i < chunk; i++) {
            out[offset + i] = (uint8_t)(in[offset + i] ^ stream[i]);
        }
        offset += chunk;
    }
    return 1;
}
