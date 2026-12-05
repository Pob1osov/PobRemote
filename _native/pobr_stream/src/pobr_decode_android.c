/* PobR: Android 侧的 H.264/HEVC 解码器。
 * 不用 FFmpeg，而是把 Annex-B 访问单元喂给 AMediaCodec，走 **ByteBuffer 输出**
 * （COLOR_FormatYUV420SemiPlanar / Planar），在 C 里转成 RGBA8888，这样 Dart 侧
 * 可以继续沿用 decodeImageFromPixels 的 ui.Image 通路，StreamPage 不用改。
 *
 * 为什么不用 Surface + AImageReader：MuMu（x86_64, Android 15）上的
 *   E ACodec: [OMX.google.hevc.decoder] setPortMode on output to
 *             DynamicANWBuffer failed w/ err -1010
 * 之后始终不产出可用的 AImage，画面永远停在“等待画面”。ByteBuffer 输出不依赖
 * ANativeWindow，软/硬解都能稳定拿到 YUV。
 *
 * 注意：NDK 并没有公开 AMediaCodec_getOutputImage（r28 头文件里查不到），
 * 所以这里只能自己按 stride / slice-height 解析 NV12(NV21)/I420。
 *
 * 只在 Android 上编译（NDK），Windows 构建会跳过本文件。 */
#if defined(__ANDROID__)

#include <android/log.h>
#include <dlfcn.h>
#include <media/NdkImage.h>
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaFormat.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "pobr_decode.h"
#include "pobr_stream.h"

#define POBR_LOG_TAG "PobrStream"
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, POBR_LOG_TAG, __VA_ARGS__)
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, POBR_LOG_TAG, __VA_ARGS__)
#define LOGW(...) __android_log_print(ANDROID_LOG_WARN, POBR_LOG_TAG, __VA_ARGS__)

#define POBR_MAX_CSD 3

/* 诊断计数：确认“媒体包进来 → 解码器拿到输出 → 交出一帧”到底断在哪一段。 */
static int g_dSubmits = 0;
static int g_dInGot = 0;
static int g_dInMiss = 0;
static int g_dOutBuf = 0;
static int g_dTryAgain = 0;
static int g_dFmtChanged = 0;
static int g_dProduced = 0;
static int g_dErrors = 0;
static int g_dChromaMissing = 0;
static int g_dGreenDrops = 0;

/* frameworks/native 的 OMX_COLOR_Format 值，NDK 没导出这些常量 */
#define POBR_COLOR_PLANAR 19          /* OMX_COLOR_FormatYUV420Planar (I420) */
#define POBR_COLOR_SEMIPLANAR 21      /* OMX_COLOR_FormatYUV420SemiPlanar (NV12) */
#define POBR_COLOR_FLEXIBLE 0x7F420888 /* OMX_COLOR_FormatYUV420Flexible */

/* 用字面量而不是宏：AMEDIAFORMAT_KEY_SLICE_HEIGHT 是 API 28 才引入的符号，
 * 用字面量可以保持对 android-24 设备的兼容。 */
#define POBR_KEY_STRIDE "stride"
#define POBR_KEY_SLICE_HEIGHT "slice-height"

struct PobrDecoder {
    int format;            /* POBR_VIDEO_H264 / POBR_VIDEO_HEVC */
    int requestedWidth;
    int requestedHeight;
    int width;             /* 实际输出尺寸 */
    int height;

    AMediaCodec* codec;

    int codecStarted;
    int failed;
    int drainLimitWarned;
    int imageFailures;
    int outputFrames;
    int colorFormat;       /* 输出颜色格式，来自 format changed */
    int stride;
    int sliceHeight;

    uint8_t* csd[POBR_MAX_CSD];
    size_t csdLen[POBR_MAX_CSD];
    int csdCount;

    int requestKeyframe;
    /* 连续多少帧「Y 有内容但 chroma 全 0」——MuMu 的 OMX 硬解在某些会话里只填 Y 平面，
     * 这时按 UV=0 转出来就是整屏纯绿，必须丢帧而不是交给上层。 */
    int chromaMissingStreak;
    /* 通知上层向上游要 IDR（丢帧后重新对齐 GOP）。 */
    int keyframeWanted;
    int codecRestarts;
    int64_t lastPtsUs;
    int64_t lastFramePtsUs;
};

static void set_err(char* err, int errSize, const char* message) {
    if (err == NULL || errSize <= 0) {
        return;
    }
    snprintf(err, (size_t)errSize, "%s", message);
}

/* 从 Annex-B 里收集 SPS/PPS（HEVC 还有 VPS），返回收集到的参数集个数。 */
static int collect_parameter_sets(PobrDecoder* decoder, const uint8_t* data, int length) {
    const int hevc = decoder->format == POBR_VIDEO_HEVC;
    int i = 0;
    int found = 0;

    while (i + 3 <= length && found < POBR_MAX_CSD) {
        int scLen = 0;
        if (i + 4 <= length && data[i] == 0 && data[i + 1] == 0 && data[i + 2] == 0 && data[i + 3] == 1) {
            scLen = 4;
        }
        else if (data[i] == 0 && data[i + 1] == 0 && data[i + 2] == 1) {
            scLen = 3;
        }
        else {
            i++;
            continue;
        }

        const int nalStart = i + scLen;
        if (nalStart >= length) {
            break;
        }

        int nalType;
        if (hevc) {
            nalType = (data[nalStart] >> 1) & 0x3f;
        }
        else {
            nalType = data[nalStart] & 0x1f;
        }

        int nalEnd = nalStart;
        while (nalEnd + 3 <= length) {
            if (data[nalEnd] == 0 && data[nalEnd + 1] == 0 && data[nalEnd + 2] == 1) {
                break;
            }
            if (nalEnd + 4 <= length && data[nalEnd] == 0 && data[nalEnd + 1] == 0 &&
                data[nalEnd + 2] == 0 && data[nalEnd + 3] == 1) {
                break;
            }
            nalEnd++;
        }
        if (nalEnd + 3 > length) {
            nalEnd = length;
        }

        const int isParam = hevc ? (nalType == 32 || nalType == 33 || nalType == 34)
                                 : (nalType == 7 || nalType == 8);
        if (isParam) {
            /* 保留 4 字节起始码，MediaCodec 的 csd 要求 Annex-B 形式 */
            const int payloadLen = nalEnd - nalStart;
            const size_t total = (size_t)payloadLen + 4;
            uint8_t* buf = (uint8_t*)malloc(total);
            if (buf != NULL) {
                buf[0] = 0;
                buf[1] = 0;
                buf[2] = 0;
                buf[3] = 1;
                memcpy(buf + 4, data + nalStart, (size_t)payloadLen);
                free(decoder->csd[decoder->csdCount]);
                decoder->csd[decoder->csdCount] = buf;
                decoder->csdLen[decoder->csdCount] = total;
                decoder->csdCount++;
                found++;
            }
        }

        i = nalEnd;
    }

    return found;
}

static void close_codec(PobrDecoder* decoder) {
    if (decoder->codec != NULL) {
        if (decoder->codecStarted) {
            AMediaCodec_stop(decoder->codec);
        }
        AMediaCodec_delete(decoder->codec);
        decoder->codec = NULL;
    }
    decoder->codecStarted = 0;
}

static AMediaFormat* build_format(PobrDecoder* decoder, int colorFormat) {
    const char* mime = decoder->format == POBR_VIDEO_HEVC ? "video/hevc" : "video/avc";

    AMediaFormat* fmt = AMediaFormat_new();
    AMediaFormat_setString(fmt, AMEDIAFORMAT_KEY_MIME, mime);
    AMediaFormat_setInt32(fmt, AMEDIAFORMAT_KEY_WIDTH, decoder->requestedWidth);
    AMediaFormat_setInt32(fmt, AMEDIAFORMAT_KEY_HEIGHT, decoder->requestedHeight);
    AMediaFormat_setInt32(fmt, AMEDIAFORMAT_KEY_MAX_INPUT_SIZE, 4 * 1024 * 1024);
    if (colorFormat > 0) {
        AMediaFormat_setInt32(fmt, AMEDIAFORMAT_KEY_COLOR_FORMAT, colorFormat);
    }
    if (decoder->csdCount > 0) {
        AMediaFormat_setBuffer(fmt, "csd-0", decoder->csd[0], decoder->csdLen[0]);
    }
    if (decoder->csdCount > 1) {
        AMediaFormat_setBuffer(fmt, "csd-1", decoder->csd[1], decoder->csdLen[1]);
    }
    if (decoder->csdCount > 2) {
        AMediaFormat_setBuffer(fmt, "csd-2", decoder->csd[2], decoder->csdLen[2]);
    }
    return fmt;
}

/* 依次尝试 NV12 / I420 / 不定颜色格式：不同设备对 color-format 的支持不一样。 */
static int start_codec(PobrDecoder* decoder, char* err, int errSize) {
    const char* mime = decoder->format == POBR_VIDEO_HEVC ? "video/hevc" : "video/avc";
    const int candidates[3] = { POBR_COLOR_SEMIPLANAR, POBR_COLOR_PLANAR, 0 };
    media_status_t lastResult = AMEDIA_ERROR_UNKNOWN;

    decoder->colorFormat = POBR_COLOR_FLEXIBLE;
    decoder->stride = 0;
    decoder->sliceHeight = 0;

    /* MuMu 上的 "OMX.qcom.video.decoder.avc" 在不同会话里给出的 chroma 平面不一致
     * （实测同一份代码一次正常、一次 chroma 全 0 → 整屏纯绿）。优先用 AOSP 的 C2 软解，
     * 它的 ByteBuffer 输出布局是固定的 I420；拿不到再退回按 MIME 选择。 */
    const char* c2Name = decoder->format == POBR_VIDEO_HEVC ? "c2.android.hevc.decoder"
                                                            : "c2.android.avc.decoder";

    for (int attempt = 0; attempt < 3; attempt++) {
        const int colorFormat = candidates[attempt];
        decoder->codec = AMediaCodec_createCodecByName(c2Name);
        if (decoder->codec != NULL) {
            LOGI("using codec by name: %s", c2Name);
        }
        else {
            decoder->codec = AMediaCodec_createDecoderByType(mime);
        }
        if (decoder->codec == NULL) {
            LOGE("no decoder for %s", mime);
            set_err(err, errSize, "no MediaCodec decoder available");
            return -1;
        }

        AMediaFormat* fmt = build_format(decoder, colorFormat);
        /* 关键：surface 传 NULL，走 ByteBuffer 输出（MuMu 上 ANWBuffer 端口模式会失败）。 */
        lastResult = AMediaCodec_configure(decoder->codec, fmt, NULL, NULL, 0);
        AMediaFormat_delete(fmt);

        if (lastResult == AMEDIA_OK) {
            lastResult = AMediaCodec_start(decoder->codec);
            if (lastResult == AMEDIA_OK) {
                decoder->codecStarted = 1;
                decoder->colorFormat = colorFormat > 0 ? colorFormat : POBR_COLOR_FLEXIBLE;
                LOGI("decoder started (bytebuffer): %s %dx%d csd=%d colorFormat=0x%x", mime,
                     decoder->requestedWidth, decoder->requestedHeight, decoder->csdCount,
                     (unsigned)decoder->colorFormat);
                return 0;
            }
        }

        LOGE("codec attempt failed: colorFormat=0x%x status=%d", (unsigned)colorFormat,
             (int)lastResult);
        close_codec(decoder);
    }

    LOGE("no usable decoder configuration for %s", mime);
    set_err(err, errSize, "AMediaCodec configure/start failed");
    return -1;
}

/* 把 YUV(420) 平面转成 RGBA8888，BT.709 limited range（Sunshine 默认输出）。
 * 支持 NV12（semiplanar，UV 交错）与 I420（planar）。 */
/* NDK r28 的 NdkMediaCodec.h 没有声明 AMediaCodec_getOutputImage，但 libmediandk.so
 * 在运行时通常仍导出它。拿到 AImage 后，平面指针 / rowStride / pixelStride 都是显式的，
 * 不用再猜 I420 / NV12 / 对齐，这是唯一稳定的取色度方式。 */
typedef media_status_t (*PobrGetOutputImageFn)(AMediaCodec*, size_t, AImage**);

static PobrGetOutputImageFn g_getOutputImage = NULL;
static int g_getOutputImageResolved = 0;
static int g_imagePathFrames = 0;
static int g_imagePathFailures = 0;

static void resolve_get_output_image(void) {
    if (g_getOutputImageResolved) {
        return;
    }
    g_getOutputImageResolved = 1;
    void* lib = dlopen("libmediandk.so", RTLD_NOW);
    if (lib != NULL) {
        g_getOutputImage = (PobrGetOutputImageFn)dlsym(lib, "AMediaCodec_getOutputImage");
    }
    LOGI("AMediaCodec_getOutputImage %s", g_getOutputImage != NULL ? "available" : "MISSING");
}

static int convert_image(AImage* image, int cropW, int cropH, uint8_t* rgba, int outStrideBytes,
                         int* outWidth, int* outHeight) {
    uint8_t* yData = NULL;
    uint8_t* uData = NULL;
    uint8_t* vData = NULL;
    int yLen = 0, uLen = 0, vLen = 0;
    if (AImage_getPlaneData(image, 0, &yData, &yLen) != AMEDIA_OK || yData == NULL) {
        return 0;
    }
    int hasChroma = 1;
    if (AImage_getPlaneData(image, 1, &uData, &uLen) != AMEDIA_OK || uData == NULL ||
        AImage_getPlaneData(image, 2, &vData, &vLen) != AMEDIA_OK || vData == NULL) {
        hasChroma = 0;
    }
    int32_t yRow = 0, uRow = 0, vRow = 0;
    int32_t yPix = 1, uPix = 1, vPix = 1;
    AImage_getPlaneRowStride(image, 0, &yRow);
    AImage_getPlanePixelStride(image, 0, &yPix);
    if (hasChroma) {
        AImage_getPlaneRowStride(image, 1, &uRow);
        AImage_getPlanePixelStride(image, 1, &uPix);
        AImage_getPlaneRowStride(image, 2, &vRow);
        AImage_getPlanePixelStride(image, 2, &vPix);
    }
    if (yRow <= 0) {
        yRow = cropW;
    }
    if (!hasChroma || uRow <= 0) {
        uRow = yRow / 2;
        vRow = uRow;
    }
    if (uPix <= 0) uPix = 1;
    if (vPix <= 0) vPix = 1;

    for (int y = 0; y < cropH; y++) {
        const uint8_t* yRowPtr = yData + (size_t)y * (size_t)yRow;
        uint8_t* dst = rgba + (size_t)y * (size_t)outStrideBytes;
        const uint8_t* uRowPtr = hasChroma ? uData + (size_t)(y / 2) * (size_t)uRow : NULL;
        const uint8_t* vRowPtr = hasChroma ? vData + (size_t)(y / 2) * (size_t)vRow : NULL;
        int d = 0;
        int e = 0;
        for (int x = 0; x < cropW; x++) {
            if ((x & 1) == 0) {
                if (hasChroma) {
                    const int cx = x / 2;
                    int uIdx = cx * uPix;
                    int vIdx = cx * vPix;
                    if (uIdx >= uLen) uIdx = uLen - 1;
                    if (vIdx >= vLen) vIdx = vLen - 1;
                    d = (int)uRowPtr[uIdx] - 128;
                    e = (int)vRowPtr[vIdx] - 128;
                }
                else {
                    d = 0;
                    e = 0;
                }
            }
            int luma = (int)yRowPtr[(size_t)x * (size_t)yPix] - 16;
            if (luma < 0) luma = 0;
            const int c = 298 * luma;
            int r = (c + 459 * e + 128) >> 8;
            int g = (c - 55 * d - 136 * e + 128) >> 8;
            int b = (c + 541 * d + 128) >> 8;
            dst[0] = (uint8_t)(r < 0 ? 0 : (r > 255 ? 255 : r));
            dst[1] = (uint8_t)(g < 0 ? 0 : (g > 255 ? 255 : g));
            dst[2] = (uint8_t)(b < 0 ? 0 : (b > 255 ? 255 : b));
            dst[3] = 255;
            dst += 4;
        }
    }
    if (outWidth != NULL) *outWidth = cropW;
    if (outHeight != NULL) *outHeight = cropH;
    return 1;
}

static void log_buffer_diag(const uint8_t* buf, size_t bufSize, size_t dataOffset, int width, int height,
                            int stride, int sliceHeight, unsigned colorFormat) {
    static int diagCount = 0;
    diagCount++;
    if (diagCount > 3 && (diagCount % 300) != 0) {
        return;
    }
    if (stride <= 0) stride = width;
    if (sliceHeight <= 0) sliceHeight = height;
    const size_t ySize = (size_t)stride * (size_t)sliceHeight;
    const size_t chromaSize = (size_t)(stride / 2) * (size_t)(sliceHeight / 2);

    int avgHead = 0;
    int headN = (int)(bufSize < 4096 ? bufSize : 4096);
    for (int i = 0; i < headN; i++) avgHead += buf[i];
    if (headN > 0) avgHead /= headN;

    int avgYMid = 0;
    int avgU = -1, avgV = -1, avgTail = -1;
    if (ySize + 256 <= bufSize) {
        for (int i = 0; i < 256; i++) avgYMid += buf[ySize - 256 + i];
        avgYMid /= 256;
        for (int i = 0; i < 256; i++) avgU += buf[ySize + i] + 1;
        avgU /= 256;
    }
    if (ySize + chromaSize + 256 <= bufSize) {
        for (int i = 0; i < 256; i++) avgV += buf[ySize + chromaSize + i] + 1;
        avgV /= 256;
    }
    if (bufSize >= 512) {
        int t = 0;
        for (int i = 0; i < 256; i++) t += buf[bufSize - 256 + i];
        avgTail = t / 256;
    }
    LOGI("diag off=%zu bufSize=%zu ySize=%zu chroma=%zu cf=0x%x avgHead=%d avgYend=%d avgU=%d avgV=%d "
         "avgTail=%d bytesAtY=%d,%d,%d,%d bytesAtU=%d,%d,%d,%d",
         dataOffset, bufSize, ySize, chromaSize, colorFormat, avgHead, avgYMid, avgU, avgV, avgTail,
         ySize < bufSize ? buf[ySize] : -1, ySize + 1 < bufSize ? buf[ySize + 1] : -1,
         ySize + 2 < bufSize ? buf[ySize + 2] : -1, ySize + 3 < bufSize ? buf[ySize + 3] : -1,
         ySize < bufSize ? buf[ySize] : -1, ySize + chromaSize < bufSize ? buf[ySize + chromaSize] : -1,
         ySize + 2 * chromaSize < bufSize ? buf[ySize + 2 * chromaSize] : -1,
         bufSize > 0 ? buf[bufSize - 1] : -1);

    /* 找 chroma 到底写在哪：从 ySize 起每 64KB 采 256 字节，打印第一段均值非 0 的偏移 */
    size_t offset = ySize;
    for (int step = 0; step < 8 && offset + 256 <= bufSize; step++) {
        int sum = 0;
        for (int i = 0; i < 256; i++) sum += buf[offset + i];
        if (sum != 0) {
            LOGI("diag chroma at offset=%zu avg=%d (ySize=%zu)", offset, sum / 256, ySize);
            break;
        }
        offset += 65536;
        if (step == 7) {
            LOGI("diag chroma all zero from ySize=%zu to %zu", ySize, offset);
        }
    }
}

/* ---------- YUV 平面布局解析 ----------
 *
 * Android 的 ByteBuffer 输出里，一帧的有效范围是 [info.offset, info.offset + info.size)：
 * 亮度平面 = data + 0 .. stride*sliceHeight，色度从 ySize 之后开始。但真实设备上：
 *   - 平面之间可能有对齐填充（色度起点 > ySize）；
 *   - 色度行步长可能是 stride（NV12）或 stride/2（I420），也可能带对齐；
 *   - colorFormat 可能是 Flexible(0x7F420888)，布局只能从实际字节数推断。
 * 所以这里一律用「实际可用字节数」反推色度行步长，而不是假定 stride/2。
 * 早期版本假定 uPlane = buf + stride*sliceHeight 且行步长固定 stride/2，一旦某个会话
 * 带偏移/填充就把亮度数据当色度读，转出来正是整屏纯绿。 */
typedef struct {
    const uint8_t* yPlane;
    const uint8_t* uPlane;
    const uint8_t* vPlane;
    int yStride;
    int ySlice;
    int chromaStride; /* semiplanar：一行 UV 的字节数；planar：色度一行字节数 */
    int chromaStep;   /* 2 = semiplanar 交错(UVUV)，1 = planar 独立平面 */
    int semiplanar;
    size_t yPlaneSize;
    size_t chromaBytes;
} PobrYuvLayout;

static int clamp_int(int v, int lo, int hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

/* 抽样色度平面，判断它「像不像真的色度」：整块 0 / 只有零星非零、或均值接近纯黑，
 * 都说明这个指针根本没落在色度上（典型是读到了亮度数据 → 转出来纯绿）。 */
static int chroma_plausible(const uint8_t* plane, int rowStride, int rows, int cols, int step) {
    if (plane == NULL || rows < 2 || cols < 2 || rowStride <= 0) {
        return 0;
    }
    const int rowStep = rows > 16 ? rows / 16 : 1;
    const int colStep = cols > 16 ? cols / 16 : 1;
    int sum = 0;
    int nonzero = 0;
    int samples = 0;
    for (int r = 0; r < rows; r += rowStep) {
        const uint8_t* row = plane + (size_t)r * (size_t)rowStride;
        for (int c = 0; c < cols; c += colStep) {
            const int v = row[(size_t)c * (size_t)step];
            sum += v;
            if (v != 0) {
                nonzero++;
            }
            samples++;
        }
    }
    if (samples == 0) {
        return 0;
    }
    if (nonzero * 4 < samples) {
        return 0;
    }
    const int mean = sum / samples;
    return mean >= 24 && mean <= 248;
}

/* 按 colorFormat + 实际字节数推导平面布局；成功返回 1，失败返回 0。 */
/* 一个候选的 YUV 平面布局：Y 的行步长/行数，以及色度平面的行步长。 */
typedef struct {
    int yStride;
    int ySlice;
    int chromaStride;
    int semiplanar;
    size_t yPlaneSize;
    size_t chromaBytes;
    size_t planarPlaneBytes;
    int score;
} PobrLayoutCand;

/* 评估「Y 取 ys/yh、色度按给定步长」是否和缓冲区实际内容吻合。
 * 色度不吻合的候选取 0 分；吻合的按 平面/NV12 与「是否声明的格式」加权。 */
static int score_candidate(const uint8_t* data, size_t dataSize, int width, int height, int ys, int yh,
                           int planarStride, int semiStride, int preferredSemi, PobrLayoutCand* out) {
    if (data == NULL || out == NULL || ys < width || yh < height || width < 2 || height < 2) {
        return 0;
    }
    const size_t ySize = (size_t)ys * (size_t)yh;
    if (ySize >= dataSize) {
        return 0;
    }
    const size_t chromaBytes = dataSize - ySize;
    const int chromaRows = yh / 2;
    const int chromaCols = width / 2;
    if (chromaRows <= 0 || chromaCols <= 0) {
        return 0;
    }
    const uint8_t* uv = data + ySize;

    int planarOk = 0;
    const size_t planeBytes = (size_t)planarStride * (size_t)chromaRows;
    if (planarStride >= chromaCols && planeBytes * 2 <= chromaBytes &&
        chroma_plausible(uv, planarStride, chromaRows, chromaCols, 1) &&
        chroma_plausible(uv + planeBytes, planarStride, chromaRows, chromaCols, 1)) {
        planarOk = 1;
    }
    int semiOk = 0;
    if (semiStride >= chromaCols * 2 && (size_t)semiStride * (size_t)chromaRows <= chromaBytes &&
        chroma_plausible(uv, semiStride, chromaRows, chromaCols, 2)) {
        semiOk = 1;
    }
    if (!planarOk && !semiOk) {
        return 0;
    }

    memset(out, 0, sizeof(*out));
    out->yStride = ys;
    out->ySlice = yh;
    out->yPlaneSize = ySize;
    out->chromaBytes = chromaBytes;
    /* 声明的格式优先；两种都成立时才按声明走，否则按唯一成立的那种。 */
    int useSemi;
    if (preferredSemi) {
        useSemi = semiOk ? 1 : 0;
    }
    else {
        useSemi = planarOk ? 0 : 1;
    }
    out->semiplanar = useSemi;
    out->chromaStride = useSemi ? semiStride : planarStride;
    out->planarPlaneBytes = useSemi ? 0 : planeBytes;
    out->score = (planarOk ? 2 : 0) + (semiOk ? 4 : 0) + 1;

    /* 第二个候选在相同布局下不会被选中，这里只在候选之间比较 score。 */
    return 1;
}

static int derive_layout(const uint8_t* data, size_t dataSize, int width, int height, int colorFormat,
                         int stride, int sliceHeight, PobrYuvLayout* out) {
    if (data == NULL || out == NULL || dataSize == 0 || width <= 0 || height <= 0) {
        return 0;
    }
    memset(out, 0, sizeof(*out));
    int ys = stride > 0 ? stride : width;
    int yh = sliceHeight > 0 ? sliceHeight : height;
    if (ys < width || yh < height) {
        ys = width;
        yh = height;
    }
    const int declaredSemi = colorFormat != POBR_COLOR_PLANAR;

    /* 同时评估「带对齐（stride/sliceHeight）」与「紧凑（width/height）」两种 Y 布局，
     * 色度行步长分别试「自然值」和「由剩余字节数反推的值」。
     * 某个会话里 OMX 软解写出的 chroma 位置和声明不一致，只认一种就会整屏纯绿。 */
    PobrLayoutCand best;
    memset(&best, 0, sizeof(best));
    int bestScore = 0;
    int bestSemi = declaredSemi;
    const int yOptions = 2;
    for (int o = 0; o < yOptions; o++) {
        const int cys = (o == 0) ? ys : width;
        const int cyh = (o == 0) ? yh : height;
        const size_t cySize = (size_t)cys * (size_t)cyh;
        if (cySize >= dataSize) {
            continue;
        }
        const size_t cchroma = dataSize - cySize;
        const int crows = cyh / 2;
        if (crows <= 0) {
            continue;
        }
        /* 色度行步长的候选：自然值（stride 或 stride/2）、由字节数反推、以及宽度本身的两种对齐。 */
        int planarHints[3];
        int semiHints[3];
        planarHints[0] = cys / 2;
        planarHints[1] = (int)((cchroma / 2) / (size_t)crows);
        planarHints[2] = width / 2;
        semiHints[0] = cys;
        semiHints[1] = (int)(cchroma / (size_t)crows);
        semiHints[2] = width;
        for (int h = 0; h < 3; h++) {
            for (int v = 0; v < 3; v++) {
                if (planarHints[h] <= 0 || semiHints[v] <= 0) {
                    continue;
                }
                PobrLayoutCand cand;
                if (!score_candidate(data, dataSize, width, height, cys, cyh, planarHints[h], semiHints[v],
                                     declaredSemi, &cand)) {
                    continue;
                }
                if (cand.score > bestScore) {
                    bestScore = cand.score;
                    best = cand;
                }
            }
        }
    }
    if (bestScore == 0) {
        /* 色度平面不可信（常见：解码器没写 chroma，全 0）。仍按声明格式建一个布局，
         * 让 convert_frame 把它识别成 chromaMissing 并触发丢帧/重建，而不是在这里静默丢帧。 */
        const int crows = yh / 2;
        if (crows <= 0) {
            return 0;
        }
        const size_t chromaBytes = dataSize > (size_t)ys * (size_t)yh ? dataSize - (size_t)ys * (size_t)yh : 0;
        if (chromaBytes == 0) {
            return 0;
        }
        best.yStride = ys;
        best.ySlice = yh;
        best.yPlaneSize = (size_t)ys * (size_t)yh;
        best.chromaBytes = chromaBytes;
        best.semiplanar = declaredSemi != 0;
        best.chromaStride = declaredSemi ? (int)(chromaBytes / (size_t)crows) : (int)((chromaBytes / 2) / (size_t)crows);
        if (best.chromaStride <= 0) {
            return 0;
        }
        LOGW("derive_layout: chroma implausible, falling back to declared cf=0x%x %dx%d ySize=%zu chromaBytes=%zu mode=%s",
             colorFormat, width, height, best.yPlaneSize, chromaBytes, best.semiplanar ? "NV12" : "I420");
    }
    bestSemi = best.semiplanar;

    out->yPlane = data;
    out->yStride = best.yStride;
    out->ySlice = best.ySlice;
    out->yPlaneSize = best.yPlaneSize;
    out->chromaBytes = best.chromaBytes;
    out->semiplanar = bestSemi;
    /* 注意：色度起点必须取 best.yPlaneSize（候选路径与兜底路径都填了这个字段）；
     * 之前这里用另一个只候选路径才赋值的局部变量，兜底时色度指针会指回 Y 平面。 */
    if (bestSemi) {
        out->uPlane = data + best.yPlaneSize;
        out->vPlane = data + best.yPlaneSize + 1;
        out->chromaStride = best.chromaStride;
        out->chromaStep = 2;
    }
    else {
        const size_t planarPlaneBytes = (size_t)best.chromaStride * (size_t)(best.ySlice / 2);
        out->uPlane = data + best.yPlaneSize;
        out->vPlane = data + best.yPlaneSize + planarPlaneBytes;
        out->chromaStride = best.chromaStride;
        out->chromaStep = 1;
    }
    return 1;
}

static void log_layout(const PobrYuvLayout* l, unsigned colorFormat, size_t offset, size_t dataSize,
                       int width, int height) {
    static size_t lastOffset = (size_t)-1;
    static int lastStride = -1;
    static int lastSlice = -1;
    static int lastCf = -1;
    static long frames = 0;
    frames++;
    const int same = lastOffset == offset && lastStride == l->yStride && lastSlice == l->ySlice &&
                     lastCf == (int)colorFormat;
    if (same && frames > 3) {
        return;
    }
    lastOffset = offset;
    lastStride = l->yStride;
    lastSlice = l->ySlice;
    lastCf = (int)colorFormat;
    LOGI("layout cf=0x%x %dx%d off=%zu size=%zu yStride=%d ySlice=%d ySize=%zu chromaBytes=%zu mode=%s "
         "chromaStride=%d step=%d vOff=%zu",
         colorFormat, width, height, offset, dataSize, l->yStride, l->ySlice, l->yPlaneSize,
         l->chromaBytes, l->semiplanar ? "NV12" : "I420", l->chromaStride, l->chromaStep,
         (size_t)(l->vPlane - l->yPlane));
}

/* 把一帧 YUV 转成 RGBA8888（BT.709 limited range）。
 * *outChromaMissing 置 1：U/V 两个平面都接近 0（解码器没写色度），这种帧转出来必然纯绿。
 * *outGreenPct 输出「饱和绿像素占比」，仅用于日志与兜底判定。 */
static int convert_frame(const PobrYuvLayout* l, int width, int height, uint8_t* rgba, int outStride,
                         int* outChromaMissing, int* outGreenPct) {
    if (outChromaMissing != NULL) {
        *outChromaMissing = 0;
    }
    if (outGreenPct != NULL) {
        *outGreenPct = 0;
    }
    if (l == NULL || l->yPlane == NULL || l->uPlane == NULL || l->vPlane == NULL) {
        return 0;
    }
    if (width <= 0 || height <= 0 || outStride < width * 4 || l->yStride < width) {
        return 0;
    }

    const int chromaRows = height / 2;
    const int chromaCols = width / 2;
    const int step = l->chromaStep;
    const int rowStepC = chromaRows > 16 ? chromaRows / 16 : 1;
    const int colStepC = chromaCols > 16 ? chromaCols / 16 : 1;
    int uSum = 0;
    int vSum = 0;
    int samples = 0;
    for (int r = 0; r < chromaRows; r += rowStepC) {
        const uint8_t* uRow = l->uPlane + (size_t)r * (size_t)l->chromaStride;
        const uint8_t* vRow = l->vPlane + (size_t)r * (size_t)l->chromaStride;
        for (int c = 0; c < chromaCols; c += colStepC) {
            uSum += uRow[(size_t)c * (size_t)step];
            vSum += vRow[(size_t)c * (size_t)step];
            samples++;
        }
    }
    if (samples > 0 && outChromaMissing != NULL) {
        /* 合法 YUV 的中性色度是 128；U/V 均值同时 <=8 只可能是解码器没写色度。 */
        if ((uSum / samples) <= 8 && (vSum / samples) <= 8) {
            *outChromaMissing = 1;
        }
    }

    const int sampleRowStep = height > 240 ? height / 240 : 1;
    int greenPx = 0;
    int greenSamples = 0;
    for (int y = 0; y < height; y++) {
        const uint8_t* yRow = l->yPlane + (size_t)y * (size_t)l->yStride;
        const uint8_t* uRow = l->uPlane + (size_t)(y / 2) * (size_t)l->chromaStride;
        const uint8_t* vRow = l->vPlane + (size_t)(y / 2) * (size_t)l->chromaStride;
        uint8_t* dst = rgba + (size_t)y * (size_t)outStride;
        const int sampleRow = (y % sampleRowStep) == 0;

        for (int x = 0; x < width; x += 2) {
            const int cx = x / 2;
            const size_t ci = (size_t)cx * (size_t)step;
            const int d = (int)uRow[ci] - 128;
            const int e = (int)vRow[ci] - 128;
            const int rAdd = 459 * e + 128;
            const int gAdd = -55 * d - 136 * e + 128;
            const int bAdd = 541 * d + 128;

            int luma = (int)yRow[x] - 16;
            if (luma < 0) luma = 0;
            int c = 298 * luma;
            int r = clamp_int((c + rAdd) >> 8, 0, 255);
            int g = clamp_int((c + gAdd) >> 8, 0, 255);
            int b = clamp_int((c + bAdd) >> 8, 0, 255);
            dst[0] = (uint8_t)r;
            dst[1] = (uint8_t)g;
            dst[2] = (uint8_t)b;
            dst[3] = 255;
            if (sampleRow) {
                greenSamples++;
                if (g > 150 && r < 90 && b < 90) {
                    greenPx++;
                }
            }

            if (x + 1 < width) {
                luma = (int)yRow[x + 1] - 16;
                if (luma < 0) luma = 0;
                c = 298 * luma;
                r = clamp_int((c + rAdd) >> 8, 0, 255);
                g = clamp_int((c + gAdd) >> 8, 0, 255);
                b = clamp_int((c + bAdd) >> 8, 0, 255);
                dst[4] = (uint8_t)r;
                dst[5] = (uint8_t)g;
                dst[6] = (uint8_t)b;
                dst[7] = 255;
            }
            dst += 8;
        }
    }
    if (outGreenPct != NULL && greenSamples > 0) {
        *outGreenPct = (greenPx * 100) / greenSamples;
    }
    return 1;
}

/* 把 codec 里已经排队的输出全部取出来；最后一张图写进 rgbaOut。 */
static int drain_outputs(PobrDecoder* decoder, uint8_t* rgbaOut, int rgbaCapacity,
                         int* outWidth, int* outHeight, int* outStride) {
    int produced = 0;
    int guard = 0;

    for (;;) {
        if (++guard > 64) {
            if (!decoder->drainLimitWarned) {
                decoder->drainLimitWarned = 1;
                LOGE("output drain reached 64 buffers in one submit");
            }
            break;
        }

        AMediaCodecBufferInfo info;
        ssize_t outIndex = AMediaCodec_dequeueOutputBuffer(decoder->codec, &info, 0);
        if (outIndex == AMEDIACODEC_INFO_TRY_AGAIN_LATER) {
            g_dTryAgain++;
            break;
        }
        if (outIndex == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED ||
            outIndex == AMEDIACODEC_INFO_OUTPUT_BUFFERS_CHANGED) {
            g_dFmtChanged++;
            if (outIndex == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
                AMediaFormat* fmt = AMediaCodec_getOutputFormat(decoder->codec);
                if (fmt != NULL) {
                    int32_t w = 0, h = 0, colorFormat = 0, stride = 0, sliceHeight = 0;
                    if (AMediaFormat_getInt32(fmt, AMEDIAFORMAT_KEY_WIDTH, &w) &&
                        AMediaFormat_getInt32(fmt, AMEDIAFORMAT_KEY_HEIGHT, &h) && w > 0 && h > 0) {
                        decoder->width = w;
                        decoder->height = h;
                    }
                    if (AMediaFormat_getInt32(fmt, AMEDIAFORMAT_KEY_COLOR_FORMAT, &colorFormat)) {
                        decoder->colorFormat = colorFormat;
                    }
                    if (AMediaFormat_getInt32(fmt, POBR_KEY_STRIDE, &stride)) {
                        decoder->stride = stride;
                    }
                    if (AMediaFormat_getInt32(fmt, POBR_KEY_SLICE_HEIGHT, &sliceHeight)) {
                        decoder->sliceHeight = sliceHeight;
                    }
                    LOGI("output format changed: %dx%d colorFormat=0x%x stride=%d sliceHeight=%d",
                         (int)w, (int)h, (unsigned)colorFormat, (int)stride, (int)sliceHeight);
                    AMediaFormat_delete(fmt);
                }
            }
            continue;
        }
        if (outIndex < 0) {
            break;
        }
        g_dOutBuf++;
        if (g_dOutBuf <= 5) {
            LOGI("out #%d idx=%d size=%d flags=0x%x pts=%lld", g_dOutBuf, (int)outIndex,
                 (int)info.size, (unsigned)info.flags, (long long)info.presentationTimeUs);
        }

        if ((info.flags & AMEDIACODEC_BUFFER_FLAG_CODEC_CONFIG) != 0) {
            AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
            continue;
        }

        if (info.size == 0) {
            AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
            if ((info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM) != 0) {
                break;
            }
            continue;
        }

        resolve_get_output_image();
        if (g_getOutputImage != NULL) {
            AImage* image = NULL;
            if (g_getOutputImage(decoder->codec, (size_t)outIndex, &image) == AMEDIA_OK && image != NULL) {
                int imgW = 0;
                int imgH = 0;
                AImage_getWidth(image, &imgW);
                AImage_getHeight(image, &imgH);
                int cw = decoder->width > 0 ? decoder->width : imgW;
                int ch = decoder->height > 0 ? decoder->height : imgH;
                if (imgW > 0 && cw > imgW) cw = imgW;
                if (imgH > 0 && ch > imgH) ch = imgH;
                if (cw > 0 && ch > 0 && cw * ch * 4 <= rgbaCapacity) {
                    const int imgOutStride = cw * 4;
                    int iw = 0;
                    int ih = 0;
                    if (convert_image(image, cw, ch, rgbaOut, imgOutStride, &iw, &ih)) {
                        g_imagePathFrames++;
                        if (g_imagePathFrames == 1 || g_imagePathFrames % 300 == 0) {
                            LOGI("image-path frames=%d crop=%dx%d image=%dx%d", g_imagePathFrames, iw, ih,
                                 imgW, imgH);
                        }
                        decoder->lastFramePtsUs = (int64_t)info.presentationTimeUs;
                        if (outWidth != NULL) *outWidth = iw;
                        if (outHeight != NULL) *outHeight = ih;
                        if (outStride != NULL) *outStride = imgOutStride;
                        decoder->outputFrames++;
                        produced = 1;
                        AImage_delete(image);
                        AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
                        continue;
                    }
                }
                g_imagePathFailures++;
                if (g_imagePathFailures <= 5) {
                    LOGE("image path failed: image=%dx%d crop=%dx%d cap=%d", imgW, imgH, cw, ch,
                         rgbaCapacity);
                }
                AImage_delete(image);
            }
            else if (g_imagePathFailures < 5) {
                g_imagePathFailures++;
                LOGE("getOutputImage failed idx=%d", (int)outIndex);
            }
        }

        size_t bufSize = 0;
        uint8_t* buf = AMediaCodec_getOutputBuffer(decoder->codec, (size_t)outIndex, &bufSize);
        if (buf == NULL || bufSize == 0) {
            decoder->imageFailures++;
            if (decoder->imageFailures <= 5) {
                LOGE("getOutputBuffer failed: buf=%p size=%zu infoSize=%d flags=0x%x",
                     (void*)buf, bufSize, (int)info.size, (unsigned)info.flags);
            }
            AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
            continue;
        }

        /* 一帧的有效数据是 [info.offset, info.offset + info.size)，不是整个缓冲区。
         * 早期版本直接用 buf 基址、长度用 bufSize，一旦某会话 offset != 0，
         * Y/UV 全部错位，把亮度当色度读 → 整屏纯绿。 */
        const size_t dataOffset = info.offset > 0 ? (size_t)info.offset : 0;
        if (dataOffset >= bufSize) {
            LOGE("output offset out of range: off=%zu bufSize=%zu", dataOffset, bufSize);
            AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
            continue;
        }
        const uint8_t* data = buf + dataOffset;
        size_t dataSize = bufSize - dataOffset;
        if (info.size > 0 && (size_t)info.size <= dataSize) {
            dataSize = (size_t)info.size;
        }

        const int width = decoder->width > 0 ? decoder->width : decoder->requestedWidth;
        const int height = decoder->height > 0 ? decoder->height : decoder->requestedHeight;

        log_buffer_diag(data, dataSize, dataOffset, width, height, decoder->stride, decoder->sliceHeight,
                        decoder->colorFormat);

        if (width * height * 4 <= rgbaCapacity) {
            PobrYuvLayout layout;
            if (!derive_layout(data, dataSize, width, height, decoder->colorFormat, decoder->stride,
                               decoder->sliceHeight, &layout)) {
                if (g_dErrors++ < 5) {
                    LOGE("derive_layout failed: %dx%d cf=0x%x off=%zu size=%zu stride=%d slice=%d", width,
                         height, (unsigned)decoder->colorFormat, dataOffset, dataSize, decoder->stride,
                         decoder->sliceHeight);
                }
                AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
                continue;
            }
            log_layout(&layout, (unsigned)decoder->colorFormat, dataOffset, dataSize, width, height);

            const int outStrideBytes = width * 4;
            int chromaMissing = 0;
            int greenPct = 0;
            const int converted = convert_frame(&layout, width, height, rgbaOut, outStrideBytes,
                                                &chromaMissing, &greenPct);
            if (converted && chromaMissing) {
                /* U/V 均值同时 <= 8：解码器没写色度，转出来必然整屏纯绿。
                 * 丢掉这一帧、保留上一帧，并向上游要一个 IDR。 */
                g_dChromaMissing++;
                decoder->chromaMissingStreak++;
                decoder->keyframeWanted = 1;
                if (g_dChromaMissing <= 5 || g_dChromaMissing % 120 == 0) {
                    LOGE("chroma missing (U/V ~ 0): drop frame streak=%d total=%d %dx%d mode=%s off=%zu size=%zu",
                         decoder->chromaMissingStreak, g_dChromaMissing, width, height,
                         layout.semiplanar ? "NV12" : "I420", dataOffset, dataSize);
                }
                AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
                continue;
            }
            if (converted && greenPct >= 50) {
                /* 兜底：即使平面参数看起来合理，只要转出来的画面过半像素是饱和绿，
                 * 就说明布局判定仍然不对（把亮度/填充当色度读了），丢帧并大声记录。 */
                g_dGreenDrops++;
                decoder->keyframeWanted = 1;
                if (g_dGreenDrops <= 10 || g_dGreenDrops % 60 == 0) {
                    LOGE("GREEN FRAME dropped: greenPct=%d mode=%s cf=0x%x off=%zu size=%zu "
                         "yStride=%d ySlice=%d chromaStride=%d step=%d total=%d",
                         greenPct, layout.semiplanar ? "NV12" : "I420", (unsigned)decoder->colorFormat,
                         dataOffset, dataSize, layout.yStride, layout.ySlice, layout.chromaStride,
                         layout.chromaStep, g_dGreenDrops);
                }
                AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
                continue;
            }
            if (converted) {
                decoder->chromaMissingStreak = 0;
                decoder->lastFramePtsUs = (int64_t)info.presentationTimeUs;
                if (outWidth != NULL) {
                    *outWidth = width;
                }
                if (outHeight != NULL) {
                    *outHeight = height;
                }
                if (outStride != NULL) {
                    *outStride = outStrideBytes;
                }
                decoder->outputFrames++;
                if (decoder->outputFrames == 1 || decoder->outputFrames % 120 == 0) {
                    LOGI("frames=%d %dx%d pts=%lld", decoder->outputFrames, width, height,
                         (long long)info.presentationTimeUs);
                }
                produced = 1;
            }
        }
        else if (decoder->outputFrames == 0) {
            LOGE("rgba buffer too small: %dx%d need=%d capacity=%d", width, height, width * height * 4,
                 rgbaCapacity);
        }
        AMediaCodec_releaseOutputBuffer(decoder->codec, (size_t)outIndex, false);
    }

    return produced;
}

PobrDecoder* pobr_decoder_create(int videoFormat, int width, int height, char* err, int errSize) {
    PobrDecoder* decoder = (PobrDecoder*)calloc(1, sizeof(PobrDecoder));
    if (decoder == NULL) {
        set_err(err, errSize, "out of memory");
        return NULL;
    }
    decoder->format = videoFormat;
    decoder->requestedWidth = width > 0 ? width : 1920;
    decoder->requestedHeight = height > 0 ? height : 1080;
    decoder->width = decoder->requestedWidth;
    decoder->height = decoder->requestedHeight;
    return decoder;
}

void pobr_decoder_destroy(PobrDecoder* decoder) {
    if (decoder == NULL) {
        return;
    }
    close_codec(decoder);
    for (int i = 0; i < POBR_MAX_CSD; i++) {
        free(decoder->csd[i]);
    }
    free(decoder);
}

int pobr_decoder_submit(PobrDecoder* decoder, const uint8_t* annexb, int length,
                        uint64_t presentationTimeUs, uint8_t* rgbaOut, int rgbaCapacity,
                        int* outWidth, int* outHeight, int* outStride,
                        double* outDecodeMs, char* err, int errSize) {
    (void)outDecodeMs;

    if (decoder == NULL || annexb == NULL || length <= 0 || rgbaOut == NULL) {
        return -1;
    }
    if (decoder->failed) {
        return -1;
    }

    g_dSubmits++;
    if (g_dSubmits == 1) {
        LOGI("SUBMIT first len=%d format=0x%x %dx%d", length, (unsigned)decoder->format,
             decoder->requestedWidth, decoder->requestedHeight);
    }

    if (!decoder->codecStarted) {
        /* 首个访问单元里通常带 SPS/PPS，先抽出来再建解码器，兼容要求 csd 的设备。 */
        collect_parameter_sets(decoder, annexb, length);
        if (start_codec(decoder, err, errSize) != 0) {
            decoder->failed = 1;
            return -1;
        }
    }

    /* 连续拿不到 chroma → 这个 codec 实例的输出平面坏了（MuMu OMX 会话级问题）：
     * 用已缓存的 csd 重建一次，并向上游要 IDR，让新实例从关键帧开始。 */
    if (decoder->codecStarted && decoder->codec != NULL && decoder->chromaMissingStreak >= 30) {
        decoder->codecRestarts++;
        LOGI("chroma missing streak=%d: restarting codec (#%d)", decoder->chromaMissingStreak,
             decoder->codecRestarts);
        close_codec(decoder);
        decoder->chromaMissingStreak = 0;
        decoder->keyframeWanted = 1;
        if (start_codec(decoder, err, errSize) != 0) {
            decoder->failed = 1;
            return -1;
        }
    }

    /* 先把上次留下的输出取干净，再喂新的，避免输出队列堆积。 */
    int produced = drain_outputs(decoder, rgbaOut, rgbaCapacity, outWidth, outHeight, outStride);

    ssize_t inIndex = AMediaCodec_dequeueInputBuffer(decoder->codec, 0);
    if (inIndex < 0) {
        g_dInMiss++;
        return produced ? 1 : 0;
    }
    size_t inSize = 0;
    uint8_t* inBuf = AMediaCodec_getInputBuffer(decoder->codec, (size_t)inIndex, &inSize);
    if (inBuf == NULL || (int)inSize < length) {
        /* 输入缓冲不够大：把空缓冲还回去，不要塞半个访问单元（会破坏时间线）。 */
        LOGE("input buffer too small: inSize=%zu need=%d", inSize, length);
        g_dErrors++;
        g_dInMiss++;
        AMediaCodec_queueInputBuffer(decoder->codec, (size_t)inIndex, 0, 0, presentationTimeUs, 0);
        return produced ? 1 : 0;
    }
    g_dInGot++;
    memcpy(inBuf, annexb, (size_t)length);
    if (AMediaCodec_queueInputBuffer(decoder->codec, (size_t)inIndex, 0, (size_t)length,
                                     presentationTimeUs, 0) != AMEDIA_OK) {
        LOGE("queueInputBuffer failed");
        return produced ? 1 : 0;
    }
    decoder->lastPtsUs = (int64_t)presentationTimeUs;

    /* 立刻再取一次输出：软解往往在 queue 之后就有帧。 */
    if (drain_outputs(decoder, rgbaOut, rgbaCapacity, outWidth, outHeight, outStride)) {
        produced = 1;
    }
    if (produced) {
        g_dProduced++;
    }

    if (g_dSubmits % 60 == 0) {
        LOGI("IN n=%d inGot=%d inMiss=%d outbuf=%d tryagain=%d fmt=%d produced=%d errors=%d cf=0x%x",
             g_dSubmits, g_dInGot, g_dInMiss, g_dOutBuf, g_dTryAgain, g_dFmtChanged, g_dProduced,
             g_dErrors, (unsigned)decoder->colorFormat);
    }

    return produced;
}

void pobr_decoder_size(const PobrDecoder* decoder, int* width, int* height) {
    if (decoder == NULL) {
        return;
    }
    if (width != NULL) {
        *width = decoder->width;
    }
    if (height != NULL) {
        *height = decoder->height;
    }
}

int pobr_decoder_format(const PobrDecoder* decoder) {
    return decoder != NULL ? decoder->format : 0;
}

void pobr_decoder_request_keyframe(PobrDecoder* decoder) {
    if (decoder != NULL) {
        decoder->requestKeyframe = 1;
    }
}

/* 解码器内部（丢帧 / 重建 codec）需要重新对齐 GOP 时置位；上层取走后调用 LiRequestIdrFrame。 */
int pobr_decoder_take_keyframe_request(PobrDecoder* decoder) {
    if (decoder == NULL) {
        return 0;
    }
    const int wanted = decoder->keyframeWanted;
    decoder->keyframeWanted = 0;
    return wanted;
}


/* 仅供 test/pobr_layout_check.c 的设备侧自检：用真实 derive_layout/convert_frame 处理合成 YUV 缓冲区，
 * 验证 YUV 平面解析（NV12/I420、带 padding、chroma 全 0）与 BT.709 转换是否与期望一致。 */
int pobr_test_convert(const uint8_t* data, int dataSize, int width, int height, int colorFormat, int stride,
                      int sliceHeight, uint8_t* rgba, int rgbaCapacity, int* outMissing, int* outGreenPct,
                      int* outSemi, int* outChromaStride, int* outYStride, int* outVOff) {
    if (data == NULL || rgba == NULL || dataSize <= 0 || width <= 0 || height <= 0 ||
        rgbaCapacity < width * height * 4) {
        return -1;
    }
    PobrYuvLayout layout;
    if (!derive_layout(data, (size_t)dataSize, width, height, colorFormat, stride, sliceHeight, &layout)) {
        return -2;
    }
    if (outSemi != NULL) *outSemi = layout.semiplanar;
    if (outChromaStride != NULL) *outChromaStride = layout.chromaStride;
    if (outYStride != NULL) *outYStride = layout.yStride;
    if (outVOff != NULL) *outVOff = (int)(layout.vPlane - layout.yPlane);
    if (!convert_frame(&layout, width, height, rgba, width * 4, outMissing, outGreenPct)) {
        return -3;
    }
    return layout.semiplanar;
}

#endif /* __ANDROID__ */
