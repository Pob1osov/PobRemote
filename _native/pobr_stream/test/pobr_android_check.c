/* PobR: 设备侧冒烟测试 —— 在 Android 上 dlopen libpobr_stream.so，检查导出符号、
 * 句柄生命周期，并跑一遍 AES-128 GCM/CBC 的 NIST 已知向量（验证 bionic 上算法正确）。
 * 用法：adb push 到 /data/local/tmp 后执行 ./pobr_android_check
 * 退出码 0 表示全部通过。 */
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <stdint.h>

typedef struct PobrStreamHandle PobrStreamHandle;
typedef struct PobrStreamStats {
    uint32_t decodedFrames;
    uint32_t droppedFrames;
    uint32_t queuedFrames;
    double lastDecodeMs;
    double averageDecodeMs;
    int videoFormat;
    int streamWidth;
    int streamHeight;
    int connected;
} PobrStreamStats;

typedef PobrStreamHandle* (*fn_create)(void);
typedef void (*fn_destroy)(PobrStreamHandle*);
typedef int (*fn_stats)(PobrStreamHandle*, PobrStreamStats*);
typedef const char* (*fn_last_error)(PobrStreamHandle*);
typedef int (*fn_next_frame)(PobrStreamHandle*, void*);
typedef int (*fn_mouse_move)(PobrStreamHandle*, int, int);
typedef int (*fn_scroll)(PobrStreamHandle*, int);
typedef int (*fn_gcm_encrypt)(const uint8_t*, const uint8_t*, int, const uint8_t*, int,
                              uint8_t*, uint8_t*, int);
typedef int (*fn_gcm_decrypt)(const uint8_t*, const uint8_t*, int, const uint8_t*, int,
                              const uint8_t*, int, uint8_t*);
typedef void (*fn_cbc_encrypt)(const void*, uint8_t*, const uint8_t*, uint8_t*, int);
typedef void (*fn_cbc_decrypt)(const void*, uint8_t*, const uint8_t*, uint8_t*, int);

static int failures;

static void check_hex(const char* what, const uint8_t* got, const uint8_t* want, int len) {
    if (memcmp(got, want, (size_t)len) == 0) {
        printf("  PASS %s\n", what);
        return;
    }
    printf("  FAIL %s\n    got  ", what);
    for (int i = 0; i < len; i++) printf("%02x", got[i]);
    printf("\n    want ");
    for (int i = 0; i < len; i++) printf("%02x", want[i]);
    printf("\n");
    failures++;
}

int main(void) {
    const char* path = "/data/local/tmp/libpobr_stream.so";
    void* lib = dlopen(path, RTLD_NOW);
    if (!lib) {
        printf("dlopen(%s) failed: %s\n", path, dlerror());
        return 2;
    }
    printf("dlopen OK: %s\n", path);

    const char* symbols[] = {
        "pobr_stream_create", "pobr_stream_destroy", "pobr_stream_set_callbacks",
        "pobr_stream_start", "pobr_stream_stop", "pobr_stream_next_frame",
        "pobr_stream_get_stats", "pobr_stream_last_error", "pobr_stream_poll_event",
        "pobr_stream_send_mouse_move", "pobr_stream_send_mouse_position",
        "pobr_stream_send_mouse_button", "pobr_stream_send_key",
        "pobr_stream_send_text", "pobr_stream_send_scroll",
        "pobr_aes128_init", "pobr_aes128_encrypt_block", "pobr_aes128_decrypt_block",
        "pobr_aes128_cbc_encrypt", "pobr_aes128_cbc_decrypt",
        "pobr_aes128_gcm_encrypt", "pobr_aes128_gcm_decrypt",
    };
    int missing = 0;
    for (size_t i = 0; i < sizeof(symbols) / sizeof(symbols[0]); i++) {
        if (!dlsym(lib, symbols[i])) {
            printf("  MISSING %s\n", symbols[i]);
            missing++;
        }
    }
    if (missing == 0) {
        printf("  PASS all %zu symbols resolved\n", sizeof(symbols) / sizeof(symbols[0]));
    } else {
        failures += missing;
    }

    /* 句柄生命周期：create -> stats -> next_frame -> 输入 -> last_error -> destroy */
    fn_create create = (fn_create)dlsym(lib, "pobr_stream_create");
    fn_destroy destroy = (fn_destroy)dlsym(lib, "pobr_stream_destroy");
    fn_stats stats = (fn_stats)dlsym(lib, "pobr_stream_get_stats");
    fn_next_frame next_frame = (fn_next_frame)dlsym(lib, "pobr_stream_next_frame");
    fn_last_error last_error = (fn_last_error)dlsym(lib, "pobr_stream_last_error");
    fn_mouse_move mouse_move = (fn_mouse_move)dlsym(lib, "pobr_stream_send_mouse_move");
    fn_scroll scroll = (fn_scroll)dlsym(lib, "pobr_stream_send_scroll");

    PobrStreamHandle* h = create();
    if (!h) {
        printf("  FAIL pobr_stream_create returned NULL\n");
        dlclose(lib);
        return 3;
    }
    printf("  PASS pobr_stream_create\n");

    PobrStreamStats st;
    memset(&st, 0, sizeof(st));
    int rc = stats(h, &st);
    printf("  %s get_stats rc=%d connected=%d decoded=%u\n",
           rc == 0 ? "PASS" : "FAIL", rc, st.connected, st.decodedFrames);
    if (rc != 0) failures++;

    void* frameBuf[8];
    rc = next_frame(h, frameBuf);
    printf("  %s next_frame(no session) rc=%d\n", rc == 0 ? "PASS" : "FAIL", rc);
    if (rc != 0) failures++;

    rc = mouse_move(h, 1, 1);
    printf("  INFO send_mouse_move rc=%d\n", rc);
    rc = scroll(h, 1);
    printf("  INFO send_scroll rc=%d\n", rc);

    const char* err = last_error(h);
    if (err) printf("  PASS last_error=\"%s\"\n", err);

    destroy(h);
    printf("  PASS pobr_stream_destroy\n");

    /* AES-128-GCM NIST SP 800-38D test case 1（96 位 IV） */
    fn_gcm_encrypt gcm_enc = (fn_gcm_encrypt)dlsym(lib, "pobr_aes128_gcm_encrypt");
    fn_gcm_decrypt gcm_dec = (fn_gcm_decrypt)dlsym(lib, "pobr_aes128_gcm_decrypt");
    uint8_t key[16] = {0};
    uint8_t iv[12] = {0};
    uint8_t pt[16] = {0};
    uint8_t ct[16], tag[16], back[16];
    static const uint8_t wantCt[16] = {0x03, 0x88, 0xda, 0xce, 0x60, 0xb6, 0xa3, 0x92,
                                       0xf3, 0x28, 0xc2, 0xb9, 0x71, 0xb2, 0xfe, 0x78};
    static const uint8_t wantTag[16] = {0xab, 0x6e, 0x47, 0xd4, 0x2c, 0xec, 0x13, 0xbd,
                                        0xf5, 0x3a, 0x67, 0xb2, 0x12, 0x57, 0xbd, 0xdf};
    if (gcm_enc && gcm_dec) {
        int ok = gcm_enc(key, iv, 12, pt, 16, ct, tag, 16);
        printf("  %s gcm_encrypt rc=%d\n", ok == 1 ? "PASS" : "FAIL", ok);
        if (ok != 1) failures++;
        check_hex("gcm ct (NIST case 1)", ct, wantCt, 16);
        check_hex("gcm tag (NIST case 1)", tag, wantTag, 16);
        memset(back, 0, sizeof(back));
        ok = gcm_dec(key, iv, 12, ct, 16, tag, 16, back);
        printf("  %s gcm_decrypt roundtrip rc=%d\n", ok == 1 ? "PASS" : "FAIL", ok);
        if (ok != 1) failures++;
        tag[0] ^= 0x01;
        ok = gcm_dec(key, iv, 12, ct, 16, tag, 16, back);
        printf("  %s gcm_decrypt rejects tampered tag rc=%d\n", ok == 0 ? "PASS" : "FAIL", ok);
        if (ok != 0) failures++;
    } else {
        printf("  FAIL gcm symbols missing\n");
        failures++;
    }

    /* AES-128-CBC：FIPS-197 二块向量 key=2b7e... pt=6bc1... iv=000102... */
    uint8_t cbcKey[16] = {0x2b, 0x7e, 0x15, 0x16, 0x28, 0xae, 0xd2, 0xa6,
                          0xab, 0xf7, 0x15, 0x88, 0x09, 0xcf, 0x4f, 0x3c};
    uint8_t cbcIv[16] = {0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07,
                         0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f};
    uint8_t cbcPt[16] = {0x6b, 0xc1, 0xbe, 0xe2, 0x2e, 0x40, 0x9f, 0x96,
                         0xe9, 0x3d, 0x7e, 0x11, 0x73, 0x93, 0x17, 0x2a};
    static const uint8_t wantCbc[16] = {0x76, 0x49, 0xab, 0xac, 0x81, 0x19, 0xb2, 0x46,
                                        0xce, 0xe9, 0x8e, 0x9b, 0x12, 0xe9, 0x19, 0x7d};
    /* 轮密钥结构 176 字节；init 签名是 (PobrAes128*, key)，这里按 ABI 传 176 字节缓冲 */
    typedef void (*fn_init)(void*, const uint8_t*);
    fn_init init = (fn_init)dlsym(lib, "pobr_aes128_init");
    fn_cbc_encrypt cbc_enc = (fn_cbc_encrypt)dlsym(lib, "pobr_aes128_cbc_encrypt");
    fn_cbc_decrypt cbc_dec = (fn_cbc_decrypt)dlsym(lib, "pobr_aes128_cbc_decrypt");
    if (init && cbc_enc && cbc_dec) {
        uint8_t aes[176];
        uint8_t out[16];
        uint8_t ivCopy[16];
        init(aes, cbcKey);
        memcpy(ivCopy, cbcIv, 16);
        cbc_enc(aes, ivCopy, cbcPt, out, 16);
        check_hex("cbc encrypt (FIPS-197)", out, wantCbc, 16);
        memcpy(ivCopy, cbcIv, 16);
        uint8_t dec[16];
        cbc_dec(aes, ivCopy, out, dec, 16);
        check_hex("cbc decrypt roundtrip", dec, cbcPt, 16);
    } else {
        printf("  FAIL cbc symbols missing\n");
        failures++;
    }

    dlclose(lib);
    if (failures == 0) {
        printf("ANDROID_CHECK_OK\n");
        return 0;
    }
    printf("ANDROID_CHECK_FAILED failures=%d\n", failures);
    return 1;
}
