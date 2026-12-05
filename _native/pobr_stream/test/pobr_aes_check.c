/* PobR: AES-128 / GCM / CBC 自检（测试向量由 Node crypto 与 NIST 交叉核对）。
 * 仅开发期使用，不进入发布产物。 */
#include <stdio.h>
#include <string.h>

#include "pobr_aes.h"

static int failures = 0;

static int hex2bin(const char* hex, unsigned char* out, int maxLen) {
    int len = 0;
    while (hex[0] && hex[1] && len < maxLen) {
        unsigned int v = 0;
        if (sscanf_s(hex, "%2x", &v) != 1) {
            return -1;
        }
        out[len++] = (unsigned char)v;
        hex += 2;
    }
    return len;
}

static void expect(const char* name, const unsigned char* got, const unsigned char* want, int len) {
    if (memcmp(got, want, (size_t)len) != 0) {
        printf("FAIL %s\n  got  ", name);
        for (int i = 0; i < len; i++) printf("%02x", got[i]);
        printf("\n  want ");
        for (int i = 0; i < len; i++) printf("%02x", want[i]);
        printf("\n");
        failures++;
    }
    else {
        printf("ok   %s\n", name);
    }
}

static void checkGcmCase(const char* label,
                         const char* keyHex, const unsigned char* iv, int ivLen,
                         const unsigned char* pt, int ptLen,
                         const char* wantCtHex, const char* wantTagHex) {
    unsigned char key[16];
    unsigned char wantCt[256];
    unsigned char wantTag[16];
    unsigned char ct[256];
    unsigned char back[256];
    unsigned char tag[16];
    char name[96];

    hex2bin(keyHex, key, 16);
    hex2bin(wantCtHex, wantCt, (int)sizeof(wantCt));
    hex2bin(wantTagHex, wantTag, 16);

    if (!pobr_aes128_gcm_encrypt(key, iv, ivLen, pt, ptLen, ct, tag, 16)) {
        printf("FAIL %s encrypt returned 0\n", label);
        failures++;
        return;
    }
    snprintf(name, sizeof(name), "%s ciphertext", label);
    expect(name, ct, wantCt, ptLen);
    snprintf(name, sizeof(name), "%s tag", label);
    expect(name, tag, wantTag, 16);

    if (!pobr_aes128_gcm_decrypt(key, iv, ivLen, ct, ptLen, tag, 16, back)) {
        printf("FAIL %s decrypt returned 0\n", label);
        failures++;
        return;
    }
    snprintf(name, sizeof(name), "%s roundtrip", label);
    expect(name, back, pt, ptLen);

    /* 篡改 tag 必须被拒绝 */
    tag[0] ^= 0x01;
    if (pobr_aes128_gcm_decrypt(key, iv, ivLen, ct, ptLen, tag, 16, back)) {
        printf("FAIL %s tampered tag accepted\n", label);
        failures++;
    }
    else {
        snprintf(name, sizeof(name), "%s rejects tampered tag", label);
        printf("ok   %s\n", name);
    }
}

int main(void) {
    unsigned char key[16], pt[16], ct[16], want[16], out[32], iv[16];
    PobrAes128 aes;

    /* AES-128 单块（FIPS-197 附录 B） */
    hex2bin("000102030405060708090a0b0c0d0e0f", key, 16);
    hex2bin("00112233445566778899aabbccddeeff", pt, 16);
    hex2bin("69c4e0d86a7b0430d8cdb78070b4c55a", want, 16);
    pobr_aes128_init(&aes, key);
    pobr_aes128_encrypt_block(&aes, pt, ct);
    expect("AES-128 block", ct, want, 16);
    pobr_aes128_decrypt_block(&aes, ct, out);
    expect("AES-128 block inverse", out, pt, 16);

    /* GCM case 1：全零 key/IV，16 字节零明文（NIST） */
    {
        unsigned char zero16[16] = {0};
        unsigned char wantCt[16], wantTag[16], tag[16], back[16];
        hex2bin("0388dace60b6a392f328c2b971b2fe78", wantCt, 16);
        hex2bin("ab6e47d42cec13bdf53a67b21257bddf", wantTag, 16);
        memset(iv, 0, 12);
        if (!pobr_aes128_gcm_encrypt(zero16, iv, 12, zero16, 16, ct, tag, 16)) {
            printf("FAIL gcm1 enc\n");
            failures++;
        }
        else {
            expect("GCM-1 ciphertext", ct, wantCt, 16);
            expect("GCM-1 tag", tag, wantTag, 16);
        }
        if (!pobr_aes128_gcm_decrypt(zero16, iv, 12, ct, 16, tag, 16, back)) {
            printf("FAIL gcm1 dec\n");
            failures++;
        }
        else {
            expect("GCM-1 roundtrip", back, zero16, 16);
        }
    }

    /* GCM case 2：60 字节明文，12 字节 IV（与 Node crypto 交叉核对） */
    {
        unsigned char pt2[60];
        hex2bin("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39", pt2, 60);

        hex2bin("cafebabefacedbaddecaf888", iv, 12);
        checkGcmCase("GCM-12B-IV",
                     "feffe9928665731c6d6a8f9467308308", iv, 12, pt2, 60,
                     "42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e091",
                     "cc15abcc191161501aabab46b8fbac85");

        /* 16 字节 IV：mcc 的 ControlStream/RtspConnection 允许 ivSize 为 16 */
        hex2bin("cafebabefacedbaddecaf88800000000", iv, 16);
        checkGcmCase("GCM-16B-IV",
                     "feffe9928665731c6d6a8f9467308308", iv, 16, pt2, 60,
                     "303e936db7df6147ca6bbbf0d99f7c70147c15cac3cec82a2862278305da23d6ed118a202c8adfae08d4c399f2c47a68000d805c62737495e03521c0",
                     "daafbb8b2d93a0ccebb118536ce95daa");

        /* 8 字节 IV：非 96 位 IV 走 GHASH 派生 J0 */
        hex2bin("cafebabefacedbad", iv, 8);
        checkGcmCase("GCM-8B-IV",
                     "feffe9928665731c6d6a8f9467308308", iv, 8, pt2, 60,
                     "61353b4c2806934a777ff51fa22a4755699b2a714fcdc6f83766e5f97b6c742373806900e49f24b22b097544d4896b424989b5e1ebac0f07c23f4598",
                     "a1ce3697b50bc30ed84aa356f34b4a09");
    }

    /* GCM 空明文（仅 tag）：mcc 不会用到，但保证 tag 计算不崩 */
    {
        unsigned char tag[16];
        hex2bin("cafebabefacedbaddecaf888", iv, 12);
        if (!pobr_aes128_gcm_encrypt(key, iv, 12, NULL, 0, NULL, tag, 16)) {
            printf("FAIL gcm empty enc\n");
            failures++;
        }
        else {
            printf("ok   GCM empty plaintext\n");
        }
    }

    /* CBC：NIST SP 800-38A F.2.1 */
    {
        unsigned char cbcKey[16], cbcIv[16], cbcPt[32], cbcWant[32], cbcOut[32], cbcBack[32], ivCopy[16];
        hex2bin("2b7e151628aed2a6abf7158809cf4f3c", cbcKey, 16);
        hex2bin("000102030405060708090a0b0c0d0e0f", cbcIv, 16);
        hex2bin("6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e51", cbcPt, 32);
        hex2bin("7649abac8119b246cee98e9b12e9197d5086cb9b507219ee95db113a917678b2", cbcWant, 32);
        pobr_aes128_init(&aes, cbcKey);
        memcpy(ivCopy, cbcIv, 16);
        pobr_aes128_cbc_encrypt(&aes, ivCopy, cbcPt, cbcOut, 32);
        expect("CBC encrypt", cbcOut, cbcWant, 32);
        memcpy(ivCopy, cbcIv, 16);
        pobr_aes128_cbc_decrypt(&aes, ivCopy, cbcOut, cbcBack, 32);
        expect("CBC decrypt", cbcBack, cbcPt, 32);
    }

    printf(failures == 0 ? "ALL_PASS\n" : "HAS_FAILURES\n");
    return failures == 0 ? 0 : 1;
}
