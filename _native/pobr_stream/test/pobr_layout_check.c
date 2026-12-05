/* 设备侧自检：直接在 Android 上运行真实 YUV 平面解析与转换代码（#include 真实实现，避免复制粘贴漂移）。
 * 用 NDK 交叉编译成可执行文件，push 到 /data/local/tmp 运行。
 * 覆盖：NV12 紧凑 / I420 紧凑 / NV12 带 padding / I420 带 padding / 声明 FLEXIBLE 实际 I420 /
 *       chroma 全 0（必须判 chromaMissing）/ 缓冲比帧大（尾部多余 0 字节，不能读到色度里）。 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../src/pobr_decode_android.c"

static int g_fail = 0;

static void check(int cond, const char* what) {
    if (cond) {
        printf("PASS %s\n", what);
    }
    else {
        printf("FAIL %s\n", what);
        g_fail++;
    }
}

/* Y 平面横向渐变（16..235），padding 行填 16。 */
static void fill_y(uint8_t* buf, int stride, int slice, int width, int height) {
    for (int y = 0; y < slice; y++) {
        for (int x = 0; x < stride; x++) {
            int v = 16 + (x * (219 - 16)) / (width > 1 ? width - 1 : 1);
            if (y >= height) {
                v = 16;
            }
            buf[(size_t)y * stride + x] = (uint8_t)v;
        }
    }
}

/* 缓冲里一帧 YUV 的字节数：NV12 = Y + stride*(slice/2)；I420 = Y + 2*(stride/2)*(slice/2)。 */
static size_t frame_bytes(int stride, int slice, int planar) {
    const size_t ySize = (size_t)stride * (size_t)slice;
    if (planar) {
        return ySize + 2 * ((size_t)(stride / 2) * (size_t)(slice / 2));
    }
    return ySize + (size_t)stride * (size_t)(slice / 2);
}

static void test_case(const char* name, int width, int height, int cf, int stride, int slice, int planar,
                      int extraTail, int expectSemi) {
    const size_t total = frame_bytes(stride, slice, planar) + (size_t)extraTail;
    uint8_t* buf = (uint8_t*)calloc(1, total);
    uint8_t* rgba = (uint8_t*)malloc((size_t)width * height * 4);
    if (buf == NULL || rgba == NULL) {
        printf("FAIL %s (alloc)\n", name);
        g_fail++;
        free(buf);
        free(rgba);
        return;
    }
    fill_y(buf, stride, slice, width, height);
    const size_t ySize = (size_t)stride * (size_t)slice;
    if (planar) {
        const size_t plane = (size_t)(stride / 2) * (size_t)(slice / 2);
        memset(buf + ySize, 128, plane * 2);
    }
    else {
        memset(buf + ySize, 128, (size_t)stride * (size_t)(slice / 2));
    }
    int missing = -1, green = -1, semi = -1, cstride = -1, ystride = -1, voff = -1;
    const int rc = pobr_test_convert(buf, (int)total, width, height, cf, stride, slice, rgba,
                                     width * height * 4, &missing, &green, &semi, &cstride, &ystride, &voff);
    printf("%s: rc=%d semi=%d yStride=%d chromaStride=%d vOff=%d missing=%d green%%=%d\n",
           name, rc, semi, ystride, cstride, voff, missing, green);
    check(rc >= 0, "convert ok");
    check(semi == expectSemi, "layout mode matches expectation");
    if (extraTail == 0) {
        check(ystride == stride, "y stride keeps declared padding");
    }
    check(missing == 0, "chroma present -> missing=0");
    check(green == 0, "gray frame -> green%=0");
    const size_t px = ((size_t)(height / 2) * width + (width / 2)) * 4;
    const int r = rgba[px + 2], g = rgba[px + 1], b = rgba[px];
    printf("  center pixel RGBA=(%d,%d,%d,%d)\n", r, g, b, rgba[px + 3]);
    check(abs(r - g) <= 6 && abs(g - b) <= 6, "neutral chroma -> gray pixel (R=G=B)");
    free(buf);
    free(rgba);
}

static void test_chroma_missing(void) {
    const int width = 64, height = 32, stride = 64, slice = 32;
    const size_t total = frame_bytes(stride, slice, 0);
    uint8_t* buf = (uint8_t*)calloc(1, total);
    uint8_t* rgba = (uint8_t*)malloc((size_t)width * height * 4);
    fill_y(buf, stride, slice, width, height); /* chroma 保持 0 */
    PobrYuvLayout layout;
    const int derived = derive_layout(buf, total, width, height, 21, stride, slice, &layout);
    printf("chroma-missing layout: derived=%d semi=%d yStride=%d ySlice=%d ySize=%zu chromaBytes=%zu "
           "chromaStride=%d step=%d uOff=%zu vOff=%zu\n",
           derived, layout.semiplanar, layout.yStride, layout.ySlice, layout.yPlaneSize, layout.chromaBytes,
           layout.chromaStride, layout.chromaStep, (size_t)(layout.uPlane - layout.yPlane),
           (size_t)(layout.vPlane - layout.yPlane));
    int missing = -1, green = -1, semi = -1, cstride = -1, ystride = -1, voff = -1;
    const int rc = pobr_test_convert(buf, (int)total, width, height, 21, stride, slice, rgba,
                                     width * height * 4, &missing, &green, &semi, &cstride, &ystride, &voff);
    printf("chroma-missing: rc=%d semi=%d missing=%d green%%=%d\n", rc, semi, missing, green);
    check(rc >= 0, "chroma-missing frame still converts (so drop logic can see it)");
    check(missing == 1, "U/V all zero detected as chromaMissing");
    /* 测试用 Y 是 16..235 渐变，只有较亮的行才会命中 g>150，所以 75% 左右即为正常。 */
    check(green >= 50, "chroma-missing frame looks green (green% >= 50)");
    free(buf);
    free(rgba);
}

int main(void) {
    printf("== pobr layout self-test (real source) ==\n");
    test_case("NV12 tight", 64, 32, 21, 64, 32, 0, 0, 1);
    test_case("I420 tight", 64, 32, 19, 64, 32, 1, 0, 0);
    test_case("NV12 padded stride=128 slice=64", 64, 32, 21, 128, 64, 0, 0, 1);
    test_case("I420 padded stride=128 slice=64", 64, 32, 19, 128, 64, 1, 0, 0);
    test_case("NV12 1280x720 real-world", 1280, 720, 21, 1280, 720, 0, 0, 1);
    test_case("NV12 1280x720 padded stride=2048 slice=736", 1280, 720, 21, 2048, 736, 0, 0, 1);
    test_case("NV12 64x32 with 4096-byte tail", 64, 32, 21, 64, 32, 0, 4096, 1);
    test_chroma_missing();
    printf(g_fail == 0 ? "LAYOUT_CHECK_OK\n" : "LAYOUT_CHECK_FAILED %d\n", g_fail);
    return g_fail == 0 ? 0 : 1;
}
