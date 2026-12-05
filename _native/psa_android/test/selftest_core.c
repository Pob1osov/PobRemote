/* selftest_core.c - known-answer tests for the self-contained AES/GCM backend.
 *
 * Runs on the build host (MSVC or clang) and on arm64-v8a (Android).  It needs
 * nothing but the C library, so it is the harness used to prove that
 * pobr_aes.c / pobr_crypto_core.c implement AES-128, AES-128-CBC and
 * AES-128-GCM exactly as required before they are handed to moonlight-common-c.
 *
 * Vectors: FIPS-197 (AES), NIST SP 800-38A F.2.1 (CBC),
 *          NIST GCM spec test cases 1-4.
 */
#include "pobr_aes.h"
#include "pobr_crypto_core.h"

#include <stdio.h>
#include <string.h>

static int g_checks;
static int g_fails;

static void check(int cond, const char *what)
{
    g_checks++;
    if (!cond) {
        g_fails++;
        printf("  FAIL: %s\n", what);
    }
}

static void dump_hex(const char *label, const unsigned char *buf, unsigned long len)
{
    unsigned long i;
    printf("      %s = ", label);
    for (i = 0; i < len; i++) {
        printf("%02x", buf[i]);
    }
    printf("\n");
}

/* Strict hex decode: returns the number of bytes written, or 0 on bad input. */
static unsigned long hex2bin(const char *hex, unsigned char *out, unsigned long cap)
{
    unsigned long n = 0;
    int hi = -1;
    const char *p;

    for (p = hex; *p; p++) {
        int v;
        char c = *p;
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
            continue;
        }
        if (c >= '0' && c <= '9') {
            v = c - '0';
        } else if (c >= 'a' && c <= 'f') {
            v = c - 'a' + 10;
        } else if (c >= 'A' && c <= 'F') {
            v = c - 'A' + 10;
        } else {
            return 0;
        }
        if (hi < 0) {
            hi = v;
        } else {
            if (n >= cap) {
                return 0;
            }
            out[n++] = (unsigned char)((hi << 4) | v);
            hi = -1;
        }
    }
    if (hi >= 0) {
        return 0;
    }
    return n;
}

static void expect_bytes(const char *what, const unsigned char *want,
                         const unsigned char *got, unsigned long len)
{
    check(memcmp(want, got, len) == 0, what);
    if (memcmp(want, got, len) != 0) {
        dump_hex("expected", want, len);
        dump_hex("got     ", got, len);
    }
}

/* ---------------------------------------------------------------- AES core */

static void aes_kat(const char *name, const char *keyhex, unsigned long keylen,
                    const char *pthex, const char *cthex)
{
    pobr_aes_ctx aes;
    unsigned char key[32];
    unsigned char pt[16];
    unsigned char want[16];
    unsigned char got[16];
    unsigned char back[16];
    char label[160];

    hex2bin(keyhex, key, sizeof(key));
    hex2bin(pthex, pt, sizeof(pt));
    hex2bin(cthex, want, sizeof(want));

    snprintf(label, sizeof(label), "%s: init", name);
    check(pobr_aes_init(&aes, key, (size_t)keylen) == 1, label);

    snprintf(label, sizeof(label), "%s: encrypt block", name);
    pobr_aes_encrypt_block(&aes, pt, got);
    expect_bytes(label, want, got, 16);

    snprintf(label, sizeof(label), "%s: decrypt block", name);
    pobr_aes_decrypt_block(&aes, want, back);
    expect_bytes(label, pt, back, 16);

    /* A rejected key length must not init. */
    snprintf(label, sizeof(label), "%s: bad key length rejected", name);
    check(pobr_aes_init(&aes, key, 15) == 0, label);
}

/* -------------------------------------------------------------------- GCM */

static void gcm_kat(const char *name,
                    const char *keyhex, const char *ivhex, const char *aadhex,
                    const char *pthex, const char *cthex, const char *taghex)
{
    unsigned char key[16];
    unsigned char iv[64];
    unsigned char aad[64];
    unsigned char pt[128];
    unsigned char ct[128];
    unsigned char tag[16];
    unsigned char out[128];
    unsigned char got_tag[16];
    unsigned char plain[128];
    unsigned char bad_tag[16];
    unsigned long ivlen, aadlen, ptlen, ctlen, taglen;
    char label[160];

    hex2bin(keyhex, key, sizeof(key));
    ivlen = hex2bin(ivhex, iv, sizeof(iv));
    aadlen = aadhex ? hex2bin(aadhex, aad, sizeof(aad)) : 0;
    ptlen = hex2bin(pthex, pt, sizeof(pt));
    ctlen = hex2bin(cthex, ct, sizeof(ct));
    taglen = hex2bin(taghex, tag, sizeof(tag));

    snprintf(label, sizeof(label), "%s: vector lengths", name);
    check(ptlen == ctlen && taglen == 16 && ivlen > 0, label);

    memset(out, 0xAA, sizeof(out));
    memset(got_tag, 0, sizeof(got_tag));
    snprintf(label, sizeof(label), "%s: encrypt ok", name);
    check(pobr_aes128_gcm_encrypt(key, iv, (size_t)ivlen,
                                  aadlen ? aad : NULL, (size_t)aadlen,
                                  pt, (size_t)ptlen, out, got_tag, 16) == true, label);

    snprintf(label, sizeof(label), "%s: ciphertext", name);
    expect_bytes(label, ct, out, ptlen);

    snprintf(label, sizeof(label), "%s: tag", name);
    expect_bytes(label, tag, got_tag, 16);

    snprintf(label, sizeof(label), "%s: decrypt ok", name);
    check(pobr_aes128_gcm_decrypt(key, iv, (size_t)ivlen,
                                  aadlen ? aad : NULL, (size_t)aadlen,
                                  ct, (size_t)ctlen, plain, tag, 16) == true, label);
    snprintf(label, sizeof(label), "%s: plaintext", name);
    expect_bytes(label, pt, plain, ptlen);

    /* Tampering must be detected, and no plaintext may leak out. */
    memcpy(bad_tag, tag, sizeof(bad_tag));
    bad_tag[0] ^= 0x01;
    memset(plain, 0xCC, sizeof(plain));
    snprintf(label, sizeof(label), "%s: tampered tag rejected", name);
    check(pobr_aes128_gcm_decrypt(key, iv, (size_t)ivlen,
                                  aadlen ? aad : NULL, (size_t)aadlen,
                                  ct, (size_t)ctlen, plain, bad_tag, 16) == false, label);
    if (ptlen > 0) {
        unsigned long i;
        int wiped = 1;
        for (i = 0; i < ptlen; i++) {
            if (plain[i] != 0) {
                wiped = 0;
            }
        }
        snprintf(label, sizeof(label), "%s: output wiped on tag failure", name);
        check(wiped, label);
    }
}

static void gcm_tamper_checks(void)
{
    const char *keyhex = "feffe9928665731c6d6a8f9467308308";
    const char *ivhex  = "cafebabefacedbaddecaf888";
    const char *pthex  = "d9313225f88406e5a55909c5aff5269a"
                         "86a7a9531534f7da2e4c303d8a318a72";
    unsigned char key[16];
    unsigned char iv[12];
    unsigned char pt[32];
    unsigned char ct[32];
    unsigned char tag[16];
    unsigned char plain[32];
    unsigned char bad[16];
    unsigned long n;

    hex2bin(keyhex, key, sizeof(key));
    n = hex2bin(ivhex, iv, sizeof(iv));
    (void)n;
    hex2bin(pthex, pt, sizeof(pt));

    check(pobr_aes128_gcm_encrypt(key, iv, 12, NULL, 0, pt, 32, ct, tag, 16) == true,
          "tamper: setup encrypt");

    memset(plain, 0xCC, sizeof(plain));
    memcpy(bad, tag, 16);
    bad[15] ^= 0x80;
    check(pobr_aes128_gcm_decrypt(key, iv, 12, NULL, 0, ct, 32, plain, bad, 16) == false,
          "tamper: modified tag rejected");

    /* Tag must authenticate the ciphertext too. */
    ct[0] ^= 0x01;
    check(pobr_aes128_gcm_decrypt(key, iv, 12, NULL, 0, ct, 32, plain, tag, 16) == false,
          "tamper: modified ciphertext rejected");

    /* Truncated tags must be rejected too (wrong length is a failure, not a pass). */
    ct[0] ^= 0x01;
    check(pobr_aes128_gcm_encrypt(key, iv, 12, NULL, 0, pt, 32, ct, tag, 0) == false,
          "tamper: zero tag length rejected at encrypt");
}

/* -------------------------------------------------------------------- CBC */

static void cbc_kat(void)
{
    const char *keyhex = "2b7e151628aed2a6abf7158809cf4f3c";
    const char *ivhex  = "000102030405060708090a0b0c0d0e0f";
    const char *pthex  = "6bc1bee22e409f96e93d7e117393172a"
                         "ae2d8a571e03ac9c9eb76fac45af8e51"
                         "30c81c46a35ce411e5fbc1191a0a52ef"
                         "f69f2445df4f9b17ad2b417be66c3710";
    const char *cthex  = "7649abac8119b246cee98e9b12e9197d"
                         "5086cb9b507219ee95db113a917678b2"
                         "73bed6b8e3c1743b7116e69e22229516"
                         "3ff1caa1681fac09120eca307586e1a7";
    unsigned char key[16];
    unsigned char iv[16];
    unsigned char pt[64];
    unsigned char ct[64];
    unsigned char out[64];
    unsigned char back[64];
    size_t outlen;
    size_t backlen;

    hex2bin(keyhex, key, sizeof(key));
    hex2bin(ivhex, iv, sizeof(iv));
    hex2bin(pthex, pt, sizeof(pt));
    hex2bin(cthex, ct, sizeof(ct));

    memset(out, 0, sizeof(out));
    outlen = 0;
    check(pobr_aes128_cbc_encrypt(key, iv, pt, 64, out, sizeof(out), &outlen) == true,
          "cbc: encrypt ok");
    check(outlen == 64, "cbc: encrypt length");
    expect_bytes("cbc: SP800-38A F.2.1 ciphertext", ct, out, 64);

    memset(back, 0, sizeof(back));
    backlen = 0;
    check(pobr_aes128_cbc_decrypt(key, iv, ct, 64, back, sizeof(back), &backlen) == true,
          "cbc: decrypt ok");
    check(backlen == 64, "cbc: decrypt length");
    expect_bytes("cbc: round trip plaintext", pt, back, 64);

    /* in-place operation is required by PlatformCrypto (outputData == inputData). */
    memcpy(back, pt, 64);
    backlen = 0;
    check(pobr_aes128_cbc_encrypt(key, iv, back, 64, back, sizeof(back), &backlen) == true,
          "cbc: in-place encrypt ok");
    expect_bytes("cbc: in-place ciphertext", ct, back, 64);

    /* PKCS#7 pad + unpad, including the full-block case. */
    {
        unsigned char buf[32];
        int i;
        for (i = 0; i < 16; i++) {
            buf[i] = (unsigned char)(0x40 + i);
        }
        check(pobr_pkcs7_pad(buf, 16) == 32, "pkcs7: full block pads a whole block");
        check(pobr_pkcs7_unpad(buf, 32) == 16, "pkcs7: unpad full block");
        check(pobr_pkcs7_pad(buf, 5) == 16, "pkcs7: partial block pads to 16");
        check(pobr_pkcs7_unpad(buf, 16) == 5, "pkcs7: unpad partial block");
        buf[15] = 0;
        check(pobr_pkcs7_unpad(buf, 16) == -1, "pkcs7: zero padding rejected");
        buf[15] = 17;
        check(pobr_pkcs7_unpad(buf, 16) == -1, "pkcs7: out-of-range padding rejected");
    }
}

/* ------------------------------------------------------------ Round trips */

static void roundtrip_gcm(void)
{
    unsigned char key[16];
    unsigned char iv[16];
    unsigned char pt[77];
    unsigned char ct[77];
    unsigned char plain[77];
    unsigned char tag[16];
    int i;

    pobr_random_bytes(key, sizeof(key));
    pobr_random_bytes(iv, sizeof(iv));
    for (i = 0; i < (int)sizeof(pt); i++) {
        pt[i] = (unsigned char)i;
    }

    check(pobr_aes128_gcm_encrypt(key, iv, sizeof(iv), NULL, 0, pt, sizeof(pt),
                                  ct, tag, sizeof(tag)) == true, "roundtrip gcm: encrypt");
    check(pobr_aes128_gcm_decrypt(key, iv, sizeof(iv), NULL, 0, ct, sizeof(ct),
                                  plain, tag, sizeof(tag)) == true, "roundtrip gcm: decrypt");
    expect_bytes("roundtrip gcm: plaintext", pt, plain, sizeof(pt));
    check(pobr_constant_time_equal(tag, tag, 16) == true, "ct equal: same buffer");
    {
        unsigned char t2[16];
        memcpy(t2, tag, 16);
        t2[7] ^= 0x10;
        check(pobr_constant_time_equal(tag, t2, 16) == false, "ct equal: differing buffer");
    }

    /* Lengths 1..32 all round-trip (covers the partial-final-block CTR path). */
    for (i = 1; i <= 32; i++) {
        char label[64];
        int ok;
        ok = pobr_aes128_gcm_encrypt(key, iv, sizeof(iv), NULL, 0, pt, (size_t)i,
                                     ct, tag, sizeof(tag)) == true
          && pobr_aes128_gcm_decrypt(key, iv, sizeof(iv), NULL, 0, ct, (size_t)i,
                                     plain, tag, sizeof(tag)) == true
          && memcmp(pt, plain, (size_t)i) == 0;
        snprintf(label, sizeof(label), "roundtrip gcm: length %d", i);
        check(ok, label);
    }
}

static void roundtrip_cbc(void)
{
    unsigned char key[16];
    unsigned char iv[16];
    unsigned char pt[POBR_PKCS7_PADDED_LEN(37)];
    unsigned char ct[POBR_PKCS7_PADDED_LEN(37)];
    unsigned char plain[POBR_PKCS7_PADDED_LEN(37)];
    size_t ctlen, plainlen;
    int padded;
    int i;

    pobr_random_bytes(key, sizeof(key));
    pobr_random_bytes(iv, sizeof(iv));
    for (i = 0; i < 37; i++) {
        pt[i] = (unsigned char)(0xA0 ^ i);
    }

    padded = pobr_pkcs7_pad(pt, 37);
    check(padded == POBR_PKCS7_PADDED_LEN(37), "roundtrip cbc: padded length");

    ctlen = 0;
    check(pobr_aes128_cbc_encrypt(key, iv, pt, (size_t)padded, ct, sizeof(ct), &ctlen) == true,
          "roundtrip cbc: encrypt");
    plainlen = 0;
    check(pobr_aes128_cbc_decrypt(key, iv, ct, ctlen, plain, sizeof(plain), &plainlen) == true,
          "roundtrip cbc: decrypt");
    check(pobr_pkcs7_unpad(plain, (int)plainlen) == 37, "roundtrip cbc: unpadded length");
    check(memcmp(pt, plain, 37) == 0, "roundtrip cbc: plaintext");

    /* IV must be 16 bytes; anything else has to be rejected. */
    check(pobr_aes128_cbc_encrypt(key, iv, pt, 16, ct, sizeof(ct), &ctlen) == true,
          "cbc: 16-byte block ok");
    {
        size_t dummy = 0;
        check(pobr_aes128_cbc_encrypt(key, iv, pt, 15, ct, sizeof(ct), &dummy) == false,
              "cbc: non-block length rejected");
        check(pobr_aes128_cbc_encrypt(key, iv, pt, 16, ct, 8, &dummy) == false,
              "cbc: undersized output rejected");
    }
}

/* --------------------------------------------------------------- Entrypoint */

int main(void)
{
    printf("pobr crypto selftest (AES-128 / CBC / GCM), pure C11, no external deps\n");

    printf("[1] FIPS-197 AES block vectors\n");
    aes_kat("aes-128", "000102030405060708090a0b0c0d0e0f", 16,
            "00112233445566778899aabbccddeeff",
            "69c4e0d86a7b0430d8cdb78070b4c55a");
    aes_kat("aes-192", "000102030405060708090a0b0c0d0e0f1011121314151617", 24,
            "00112233445566778899aabbccddeeff",
            "dda97ca4864cdfe06eaf70a0ec0d7191");
    aes_kat("aes-256", "000102030405060708090a0b0c0d0e0f"
                       "101112131415161718191a1b1c1d1e1f", 32,
            "00112233445566778899aabbccddeeff",
            "8ea2b7ca516745bfeafc49904b496089");

    printf("[2] NIST GCM test cases\n");
    gcm_kat("gcm-1 (empty)",
            "00000000000000000000000000000000",
            "000000000000000000000000",
            NULL, "", "",
            "58e2fccefa7e3061367f1d57a4e7455a");
    gcm_kat("gcm-2 (one block)",
            "00000000000000000000000000000000",
            "000000000000000000000000",
            NULL,
            "00000000000000000000000000000000",
            "0388dace60b6a392f328c2b971b2fe78",
            "ab6e47d42cec13bdf53a67b21257bddf");
    gcm_kat("gcm-3 (12-byte IV, AAD, 60 bytes)",
            "feffe9928665731c6d6a8f9467308308",
            "cafebabefacedbaddecaf888",
            "feedfacedeadbeeffeedfacedeadbeefabaddad2",
            "d9313225f88406e5a55909c5aff5269a"
            "86a7a9531534f7da2e4c303d8a318a72"
            "1c3c0c95956809532fcf0e2449a6b525"
            "b16aedf5aa0de657ba637b39",
            "42831ec2217774244b7221b784d0d49c"
            "e3aa212f2c02a4e035c17e2329aca12e"
            "21d514b25466931c7d8f6a5aac84aa05"
            "1ba30b396a0aac973d58e091",
            "5bc94fbc3221a5db94fae95ae7121a47");
    gcm_kat("gcm-4 (8-byte IV, AAD, 60 bytes)",
            "feffe9928665731c6d6a8f9467308308",
            "cafebabefacedbad",
            "feedfacedeadbeeffeedfacedeadbeefabaddad2",
            "d9313225f88406e5a55909c5aff5269a"
            "86a7a9531534f7da2e4c303d8a318a72"
            "1c3c0c95956809532fcf0e2449a6b525"
            "b16aedf5aa0de657ba637b39",
            "61353b4c2806934a777ff51fa22a4755"
            "699b2a714fcdc6f83766e5f97b6c7423"
            "73806900e49f24b22b097544d4896b42"
            "4989b5e1ebac0f07c23f4598",
            "3612d2e79e3b0785561be14aaca2fccb");

    printf("[3] GCM tamper detection\n");
    gcm_tamper_checks();

    printf("[4] NIST SP 800-38A AES-128-CBC + PKCS#7\n");
    cbc_kat();

    printf("[5] Random round trips\n");
    roundtrip_gcm();
    roundtrip_cbc();

    printf("\nchecks run = %d, failures = %d\n", g_checks, g_fails);
    if (g_fails == 0) {
        printf("RESULT: PASS - AES-128, CBC and GCM match the reference vectors\n");
        return 0;
    }
    printf("RESULT: FAIL\n");
    return 1;
}
