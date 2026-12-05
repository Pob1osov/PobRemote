/* PobR: Android/POSIX 侧的串流核心（与 src/pobr_stream.c 的 Windows 版一一对应）。
 * 语义保持一致，只替换 Win32 原语：CRITICAL_SECTION/SRWLOCK -> pthread_mutex_t，
 * InterlockedXxx -> __atomic，QueryPerformanceCounter -> clock_gettime。
 * Windows 构建通过 CMake 的通配也会抓到这个文件，因此整体用 #if 排除。 */
#if !defined(_WIN32)

#include <pthread.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "Limelight.h"
#include "pobr_stream.h"
#include "pobr_decode.h"

#if defined(__ANDROID__)
#include <android/log.h>
#define POBR_DBG(...) __android_log_print(ANDROID_LOG_INFO, "PobrStream", __VA_ARGS__)
#else
#define POBR_DBG(...) ((void)0)
#endif

/* 诊断计数（进程内单会话，够用），帮助定位“已连接但无画面”停在哪一段。 */
static int g_duCalls = 0;
static int g_duDropped = 0;
static int g_nextCalls = 0;
static int g_nextReturned = 0;
static double g_nextLastLog = 0.0;

#define POBR_FRAME_BUFFERS 3
#define POBR_HOST_MAX 96
#define POBR_VERSION_MAX 96
#define POBR_URL_MAX 512
#define POBR_ERROR_MAX 320
#define POBR_EVENT_QUEUE 256

struct PobrStreamHandle {
    pthread_mutex_t lock;
    PobrStageCallback stageCb;
    PobrLogCallback logCb;
    PobrTerminatedCallback terminatedCb;
    void* user;

    char host[POBR_HOST_MAX];
    char appVersion[POBR_VERSION_MAX];
    char gfeVersion[POBR_VERSION_MAX];
    char rtspUrl[POBR_URL_MAX];
    PobrStreamConfig config;

    PobrDecoder* decoder;
    uint8_t* buffers[POBR_FRAME_BUFFERS];
    int bufferCapacity;
    int busy[POBR_FRAME_BUFFERS];
    int front;
    int delivered;
    uint32_t sequence;
    uint64_t frontPtsUs;

    uint32_t decodedFrames;
    uint32_t droppedFrames;
    double lastDecodeMs;
    double averageDecodeMs;
    int streamWidth;
    int streamHeight;
    int negotiatedFormat;

    volatile int connected;
    volatile int stopping;
    volatile int terminatedError;
    char lastError[POBR_ERROR_MAX];

    pthread_mutex_t stateLock;
    volatile int startInFlight;

    /* Event queue polled by Dart (see pobr_stream_poll_event). */
    PobrStreamEvent events[POBR_EVENT_QUEUE];
    int eventHead;
    int eventCount;
    pthread_mutex_t eventLock;
};

static PobrStreamHandle* g_active = NULL;

static void copy_text(char* dst, size_t capacity, const char* src) {
    if (dst == NULL || capacity == 0) {
        return;
    }
    dst[0] = '\0';
    if (src != NULL) {
        size_t len = strlen(src);
        if (len >= capacity) {
            len = capacity - 1;
        }
        memcpy(dst, src, len);
        dst[len] = '\0';
    }
}

static void publish_error(PobrStreamHandle* handle, const char* message) {
    if (handle != NULL && message != NULL) {
        copy_text(handle->lastError, sizeof(handle->lastError), message);
    }
}

static void push_event(PobrStreamHandle* handle, int type, int level, int errorCode,
                       const char* text) {
    if (handle == NULL) {
        return;
    }
    pthread_mutex_lock(&handle->eventLock);
    if (handle->eventCount >= POBR_EVENT_QUEUE) {
        /* drop the oldest so the newest events always survive */
        handle->eventHead = (handle->eventHead + 1) % POBR_EVENT_QUEUE;
        handle->eventCount--;
    }
    int slot = (handle->eventHead + handle->eventCount) % POBR_EVENT_QUEUE;
    PobrStreamEvent* ev = &handle->events[slot];
    ev->type = type;
    ev->level = level;
    ev->errorCode = errorCode;
    copy_text(ev->text, sizeof(ev->text), text);
    handle->eventCount++;
    pthread_mutex_unlock(&handle->eventLock);
}

static void emit_log(PobrStreamHandle* handle, const char* message) {
    if (handle != NULL && handle->logCb != NULL) {
        handle->logCb(handle->user, 0, message);
    }
}

static double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1000000.0;
}

static const char* stage_name(int stage) {
    switch (stage) {
    case STAGE_PLATFORM_INIT: return "platform-init";
    case STAGE_NAME_RESOLUTION: return "name-resolution";
    case STAGE_AUDIO_STREAM_INIT: return "audio-init";
    case STAGE_RTSP_HANDSHAKE: return "rtsp-handshake";
    case STAGE_CONTROL_STREAM_INIT: return "control-init";
    case STAGE_VIDEO_STREAM_INIT: return "video-init";
    case STAGE_INPUT_STREAM_INIT: return "input-init";
    case STAGE_CONTROL_STREAM_START: return "control-start";
    case STAGE_VIDEO_STREAM_START: return "video-start";
    case STAGE_AUDIO_STREAM_START: return "audio-start";
    case STAGE_INPUT_STREAM_START: return "input-start";
    default: return "unknown";
    }
}

/* ---------------------------------------------------------------- decoder */

static void ensure_buffers_locked(PobrStreamHandle* handle, int width, int height) {
    if (width <= 0 || height <= 0) {
        return;
    }
    const int needed = width * height * 4;
    if (handle->bufferCapacity >= needed) {
        return;
    }
    for (int i = 0; i < POBR_FRAME_BUFFERS; i++) {
        free(handle->buffers[i]);
        handle->buffers[i] = (uint8_t*)malloc((size_t)needed);
        handle->busy[i] = 0;
        if (handle->buffers[i] == NULL) {
            handle->bufferCapacity = 0;
            return;
        }
    }
    handle->bufferCapacity = needed;
    handle->front = -1;
    handle->delivered = -1;
}

static int dr_setup(int videoFormat, int width, int height, int redrawRate, void* context, int drFlags) {
    (void)redrawRate;
    (void)drFlags;
    PobrStreamHandle* handle = (PobrStreamHandle*)context;
    if (handle == NULL) {
        return -1;
    }
    if (handle->decoder != NULL) {
        pobr_decoder_destroy(handle->decoder);
        handle->decoder = NULL;
    }
    char err[POBR_ERROR_MAX];
    err[0] = '\0';
    handle->decoder = pobr_decoder_create(videoFormat, width, height, err, sizeof(err));
    if (handle->decoder == NULL) {
        publish_error(handle, err);
        emit_log(handle, err);
        return -1;
    }
    pthread_mutex_lock(&handle->lock);
    handle->negotiatedFormat = videoFormat;
    handle->streamWidth = width;
    handle->streamHeight = height;
    ensure_buffers_locked(handle, width, height);
    pthread_mutex_unlock(&handle->lock);
    char buf[160];
    snprintf(buf, sizeof(buf), "decoder ready: format=0x%x %dx%d", videoFormat, width, height);
    emit_log(handle, buf);
    return 0;
}

static void dr_start(void) {}

static void dr_stop(void) {}

static void dr_cleanup(void) {}

static int dr_submit_decode_unit(PDECODE_UNIT decodeUnit) {
    PobrStreamHandle* handle = __atomic_load_n(&g_active, __ATOMIC_SEQ_CST);
    if (handle == NULL || handle->decoder == NULL || decodeUnit == NULL) {
        return DR_OK;
    }

    int total = 0;
    for (PLENTRY entry = decodeUnit->bufferList; entry != NULL; entry = entry->next) {
        if (entry->length > 0) {
            total += entry->length;
        }
    }
    if (total <= 0) {
        return DR_OK;
    }

    __atomic_add_fetch(&g_duCalls, 1, __ATOMIC_RELAXED);
    if (g_duCalls == 1) {
        POBR_DBG("DU first len=%d front=%d capacity=%d", total, handle->front,
                 handle->bufferCapacity);
    }
    else if (g_duCalls % 60 == 0) {
        POBR_DBG("DU n=%d len=%d dropped=%d front=%d delivered=%d", g_duCalls, total,
                 handle->droppedFrames, handle->front, handle->delivered);
    }

    int slot = -1;
    pthread_mutex_lock(&handle->lock);
    ensure_buffers_locked(handle, handle->streamWidth, handle->streamHeight);
    if (handle->bufferCapacity > 0) {
        for (int i = 0; i < POBR_FRAME_BUFFERS; i++) {
            if (!handle->busy[i] && i != handle->front) {
                slot = i;
                break;
            }
        }
    }
    if (slot < 0) {
        handle->droppedFrames++;
        pthread_mutex_unlock(&handle->lock);
        return DR_OK;
    }
    const int capacity = handle->bufferCapacity;
    uint8_t* target = handle->buffers[slot];
    pthread_mutex_unlock(&handle->lock);

    /* moonlight-common-c hands us the access unit as a list of chunks; the
     * decoder wants one contiguous Annex-B buffer. */
    uint8_t* staging = (uint8_t*)malloc((size_t)total);
    if (staging == NULL) {
        return DR_OK;
    }
    int offset = 0;
    for (PLENTRY entry = decodeUnit->bufferList; entry != NULL; entry = entry->next) {
        if (entry->length > 0) {
            memcpy(staging + offset, entry->data, (size_t)entry->length);
            offset += entry->length;
        }
    }

    int outWidth = 0;
    int outHeight = 0;
    int outStride = 0;
    double decodeMs = 0.0;
    char err[POBR_ERROR_MAX];
    err[0] = '\0';
    const double started = now_ms();
    const int produced = pobr_decoder_submit(handle->decoder, staging, total,
                                             decodeUnit->presentationTimeUs, target, capacity,
                                             &outWidth, &outHeight, &outStride, &decodeMs,
                                             err, sizeof(err));
    free(staging);

    /* 解码器丢掉坏帧（chroma 全 0）或重建 codec 后会请求 IDR，向上游要一个关键帧。 */
    if (pobr_decoder_take_keyframe_request(handle->decoder)) {
        LiRequestIdrFrame();
    }

    if (produced < 0) {
        if (err[0] != '\0') {
            publish_error(handle, err);
        }
        return DR_OK;
    }
    if (produced == 0) {
        return DR_OK;
    }

    pthread_mutex_lock(&handle->lock);
    handle->front = slot;
    handle->sequence++;
    handle->frontPtsUs = decodeUnit->presentationTimeUs;
    handle->decodedFrames++;
    handle->streamWidth = outWidth;
    handle->streamHeight = outHeight;
    handle->lastDecodeMs = now_ms() - started;
    handle->averageDecodeMs = handle->averageDecodeMs <= 0.0
                                  ? handle->lastDecodeMs
                                  : handle->averageDecodeMs * 0.85 + handle->lastDecodeMs * 0.15;
    pthread_mutex_unlock(&handle->lock);
    return DR_OK;
}

/* ------------------------------------------------------- connection events */

static void cl_stage_starting(int stage) {
    PobrStreamHandle* handle = __atomic_load_n(&g_active, __ATOMIC_SEQ_CST);
    if (handle == NULL) {
        return;
    }
    push_event(handle, POBR_EVENT_STAGE, 0, 0, stage_name(stage));
    if (handle->stageCb != NULL) {
        handle->stageCb(handle->user, stage_name(stage));
    }
}

static void cl_stage_complete(int stage) {
    (void)stage;
}

static void cl_stage_failed(int stage, int errorCode) {
    PobrStreamHandle* handle = __atomic_load_n(&g_active, __ATOMIC_SEQ_CST);
    if (handle == NULL) {
        return;
    }
    char buf[POBR_ERROR_MAX];
    snprintf(buf, sizeof(buf), "stage %s failed (code %d)", stage_name(stage), errorCode);
    publish_error(handle, buf);
    push_event(handle, POBR_EVENT_LOG, 2, errorCode, buf);
    emit_log(handle, buf);
}

static void cl_connection_started(void) {
    PobrStreamHandle* handle = __atomic_load_n(&g_active, __ATOMIC_SEQ_CST);
    if (handle == NULL) {
        return;
    }
    __atomic_store_n(&handle->connected, 1, __ATOMIC_SEQ_CST);
    push_event(handle, POBR_EVENT_STAGE, 0, 0, "");
    if (handle->stageCb != NULL) {
        handle->stageCb(handle->user, NULL);
    }
}

static void cl_connection_terminated(int errorCode) {
    PobrStreamHandle* handle = __atomic_load_n(&g_active, __ATOMIC_SEQ_CST);
    if (handle == NULL) {
        return;
    }
    __atomic_store_n(&handle->connected, 0, __ATOMIC_SEQ_CST);
    __atomic_store_n(&handle->terminatedError, errorCode, __ATOMIC_SEQ_CST);
    char buf[POBR_ERROR_MAX];
    if (errorCode == 0) {
        snprintf(buf, sizeof(buf), "session ended");
    }
    else {
        snprintf(buf, sizeof(buf), "session ended with error %d", errorCode);
    }
    publish_error(handle, buf);
    push_event(handle, POBR_EVENT_TERMINATED, 2, errorCode, buf);
    emit_log(handle, buf);
    if (handle->terminatedCb != NULL) {
        handle->terminatedCb(handle->user, errorCode, buf);
    }
}

static void cl_log(const char* format, ...) {
    PobrStreamHandle* handle = __atomic_load_n(&g_active, __ATOMIC_SEQ_CST);
    if (handle == NULL || handle->logCb == NULL || format == NULL) {
        return;
    }
    char message[512];
    va_list args;
    va_start(args, format);
    vsnprintf(message, sizeof(message), format, args);
    va_end(args);
    push_event(handle, POBR_EVENT_LOG, 1, 0, message);
    handle->logCb(handle->user, 1, message);
}

/* ---------------------------------------------------------------- exports */

PobrStreamHandle* pobr_stream_create(void) {
    PobrStreamHandle* handle = (PobrStreamHandle*)calloc(1, sizeof(PobrStreamHandle));
    if (handle == NULL) {
        return NULL;
    }
    pthread_mutex_init(&handle->lock, NULL);
    pthread_mutex_init(&handle->stateLock, NULL);
    pthread_mutex_init(&handle->eventLock, NULL);
    handle->front = -1;
    handle->delivered = -1;
    return handle;
}

void pobr_stream_destroy(PobrStreamHandle* handle) {
    if (handle == NULL) {
        return;
    }
    if (__atomic_load_n(&handle->startInFlight, __ATOMIC_SEQ_CST) != 0) {
        pobr_stream_stop(handle);
    }
    if (handle->decoder != NULL) {
        pobr_decoder_destroy(handle->decoder);
        handle->decoder = NULL;
    }
    for (int i = 0; i < POBR_FRAME_BUFFERS; i++) {
        free(handle->buffers[i]);
    }
    pthread_mutex_destroy(&handle->lock);
    pthread_mutex_destroy(&handle->stateLock);
    pthread_mutex_destroy(&handle->eventLock);
    free(handle);
}

void pobr_stream_set_callbacks(PobrStreamHandle* handle, PobrStageCallback stage,
                               PobrLogCallback log, PobrTerminatedCallback terminated,
                               void* user) {
    if (handle == NULL) {
        return;
    }
    handle->stageCb = stage;
    handle->logCb = log;
    handle->terminatedCb = terminated;
    handle->user = user;
}

int pobr_stream_start(PobrStreamHandle* handle, const PobrStreamConfig* config) {
    if (handle == NULL || config == NULL) {
        return -1;
    }
    pthread_mutex_lock(&handle->stateLock);
    if (handle->startInFlight || __atomic_load_n(&handle->connected, __ATOMIC_SEQ_CST) != 0) {
        pthread_mutex_unlock(&handle->stateLock);
        publish_error(handle, "a session is already running");
        return -1;
    }
    handle->startInFlight = 1;
    __atomic_store_n(&handle->stopping, 0, __ATOMIC_SEQ_CST);
    __atomic_store_n(&handle->terminatedError, 0, __ATOMIC_SEQ_CST);
    pthread_mutex_unlock(&handle->stateLock);

    copy_text(handle->host, sizeof(handle->host), config->host);
    copy_text(handle->appVersion, sizeof(handle->appVersion), config->appVersion);
    copy_text(handle->gfeVersion, sizeof(handle->gfeVersion), config->gfeVersion);
    copy_text(handle->rtspUrl, sizeof(handle->rtspUrl), config->rtspSessionUrl);
    handle->config = *config;
    handle->config.host = handle->host;
    handle->config.appVersion = handle->appVersion;
    handle->config.gfeVersion = handle->gfeVersion;
    handle->config.rtspSessionUrl = handle->rtspUrl;

    __atomic_store_n(&g_active, handle, __ATOMIC_SEQ_CST);

    STREAM_CONFIGURATION streamConfig;
    LiInitializeStreamConfiguration(&streamConfig);
    streamConfig.width = config->width;
    streamConfig.height = config->height;
    streamConfig.fps = config->fps;
    streamConfig.bitrate = config->bitrateKbps;
    streamConfig.packetSize = 1024;
    streamConfig.streamingRemotely = STREAM_CFG_AUTO;
    streamConfig.audioConfiguration = AUDIO_CONFIGURATION_STEREO;
    streamConfig.clientRefreshRateX100 = config->fps * 100;
    streamConfig.encryptionFlags = ENCFLG_ALL;
    streamConfig.colorSpace = 0;
    streamConfig.colorRange = 0;
    int formats = POBR_VIDEO_H264;
#if defined(__ANDROID__)
    /* Android 侧先固定用 H.264：MuMu 上的 OMX.google.hevc.decoder 是软解，
     * 720p60 的 HEVC 既慢又不稳定；H.264 软/硬解都更可靠。
     * 只有调用方显式指定 POBR_VIDEO_HEVC 时才继续协商 HEVC。 */
    if (config->videoFormat == POBR_VIDEO_HEVC) {
        formats |= POBR_VIDEO_HEVC;
    }
#else
    if ((config->serverCodecModeSupport & SCM_MASK_HEVC) != 0 || config->videoFormat == POBR_VIDEO_HEVC) {
        formats |= POBR_VIDEO_HEVC;
    }
#endif
    streamConfig.supportedVideoFormats = formats;
    memcpy(streamConfig.remoteInputAesKey, config->riKey, sizeof(streamConfig.remoteInputAesKey));
    memcpy(streamConfig.remoteInputAesIv, config->riKeyIv, sizeof(streamConfig.remoteInputAesIv));

    SERVER_INFORMATION serverInfo;
    LiInitializeServerInformation(&serverInfo);
    serverInfo.address = handle->host;
    serverInfo.serverInfoAppVersion = handle->appVersion;
    serverInfo.serverInfoGfeVersion = handle->gfeVersion[0] != '\0' ? handle->gfeVersion : NULL;
    serverInfo.rtspSessionUrl = handle->rtspUrl;
    serverInfo.serverCodecModeSupport = config->serverCodecModeSupport;

    DECODER_RENDERER_CALLBACKS videoCallbacks;
    LiInitializeVideoCallbacks(&videoCallbacks);
    videoCallbacks.setup = dr_setup;
    videoCallbacks.start = dr_start;
    videoCallbacks.stop = dr_stop;
    videoCallbacks.cleanup = dr_cleanup;
    videoCallbacks.submitDecodeUnit = dr_submit_decode_unit;
    videoCallbacks.capabilities = 0;

    CONNECTION_LISTENER_CALLBACKS listener;
    LiInitializeConnectionCallbacks(&listener);
    listener.stageStarting = cl_stage_starting;
    listener.stageComplete = cl_stage_complete;
    listener.stageFailed = cl_stage_failed;
    listener.connectionStarted = cl_connection_started;
    listener.connectionTerminated = cl_connection_terminated;
    listener.logMessage = cl_log;

    const int result = LiStartConnection(&serverInfo, &streamConfig, &listener, &videoCallbacks,
                                         NULL, handle, 0, NULL, 0);
    if (result != 0) {
        char buf[POBR_ERROR_MAX];
        snprintf(buf, sizeof(buf), "LiStartConnection failed with code %d", result);
        publish_error(handle, buf);
        emit_log(handle, buf);
        __atomic_store_n(&g_active, NULL, __ATOMIC_SEQ_CST);
        handle->startInFlight = 0;
        return result;
    }

    handle->startInFlight = 0;
    return 0;
}

void pobr_stream_stop(PobrStreamHandle* handle) {
    if (handle == NULL) {
        return;
    }
    __atomic_store_n(&handle->stopping, 1, __ATOMIC_SEQ_CST);
    if (handle->startInFlight) {
        LiInterruptConnection();
    }
    if (__atomic_load_n(&handle->connected, __ATOMIC_SEQ_CST) != 0) {
        LiStopConnection();
        __atomic_store_n(&handle->connected, 0, __ATOMIC_SEQ_CST);
    }
    __atomic_store_n(&g_active, NULL, __ATOMIC_SEQ_CST);
}

int pobr_stream_next_frame(PobrStreamHandle* handle, PobrFrame* out) {
    if (handle == NULL || out == NULL) {
        return -1;
    }
    __atomic_add_fetch(&g_nextCalls, 1, __ATOMIC_RELAXED);
    pthread_mutex_lock(&handle->lock);
    if (handle->front < 0 || handle->front == handle->delivered) {
        const double nowFrameLog = now_ms();
        if (g_nextCalls % 300 == 0 || (nowFrameLog - g_nextLastLog) >= 2000.0) {
            g_nextLastLog = nowFrameLog;
            POBR_DBG("NEXT calls=%d returned=%d front=%d delivered=%d decoded=%d",
                     g_nextCalls, g_nextReturned, handle->front, handle->delivered,
                     handle->decodedFrames);
        }
        pthread_mutex_unlock(&handle->lock);
        return 0;
    }
    if (handle->delivered >= 0) {
        handle->busy[handle->delivered] = 0;
    }
    const int index = handle->front;
    handle->busy[index] = 1;
    handle->delivered = index;
    out->pixels = handle->buffers[index];
    out->width = handle->streamWidth;
    out->height = handle->streamHeight;
    out->stride = handle->streamWidth * 4;
    out->presentationTimeUs = handle->frontPtsUs;
    out->sequence = handle->sequence;
    __atomic_add_fetch(&g_nextReturned, 1, __ATOMIC_RELAXED);
    if (g_nextReturned == 1) {
        POBR_DBG("NEXT first frame %dx%d stride=%d seq=%u", out->width, out->height, out->stride,
                 (unsigned)out->sequence);
    }
    pthread_mutex_unlock(&handle->lock);
    return 1;
}

int pobr_stream_get_stats(PobrStreamHandle* handle, PobrStreamStats* out) {
    if (handle == NULL || out == NULL) {
        return -1;
    }
    pthread_mutex_lock(&handle->lock);
    out->decodedFrames = handle->decodedFrames;
    out->droppedFrames = handle->droppedFrames;
    out->queuedFrames = handle->front >= 0 && handle->front != handle->delivered ? 1 : 0;
    out->lastDecodeMs = handle->lastDecodeMs;
    out->averageDecodeMs = handle->averageDecodeMs;
    out->videoFormat = handle->negotiatedFormat;
    out->streamWidth = handle->streamWidth;
    out->streamHeight = handle->streamHeight;
    out->connected = __atomic_load_n(&handle->connected, __ATOMIC_SEQ_CST);
    pthread_mutex_unlock(&handle->lock);
    return 0;
}

const char* pobr_stream_last_error(PobrStreamHandle* handle) {
    return handle != NULL ? handle->lastError : "no handle";
}

int pobr_stream_poll_event(PobrStreamHandle* handle, PobrStreamEvent* out) {
    if (handle == NULL || out == NULL) {
        return 0;
    }
    int got = 0;
    pthread_mutex_lock(&handle->eventLock);
    if (handle->eventCount > 0) {
        *out = handle->events[handle->eventHead];
        handle->eventHead = (handle->eventHead + 1) % POBR_EVENT_QUEUE;
        handle->eventCount--;
        got = 1;
    }
    pthread_mutex_unlock(&handle->eventLock);
    return got;
}

int pobr_stream_send_mouse_move(PobrStreamHandle* handle, int deltaX, int deltaY) {
    (void)handle;
    return LiSendMouseMoveEvent((short)deltaX, (short)deltaY);
}

int pobr_stream_send_mouse_position(PobrStreamHandle* handle, int x, int y,
                                    int referenceWidth, int referenceHeight) {
    (void)handle;
    return LiSendMousePositionEvent((short)x, (short)y, (short)referenceWidth, (short)referenceHeight);
}

int pobr_stream_send_mouse_button(PobrStreamHandle* handle, int button, int pressed) {
    (void)handle;
    return LiSendMouseButtonEvent(pressed ? BUTTON_ACTION_PRESS : BUTTON_ACTION_RELEASE, button);
}

int pobr_stream_send_key(PobrStreamHandle* handle, int keyCode, int pressed, int modifiers) {
    (void)handle;
    return LiSendKeyboardEvent((short)keyCode, pressed ? KEY_ACTION_DOWN : KEY_ACTION_UP, (char)modifiers);
}

int pobr_stream_send_text(PobrStreamHandle* handle, const char* utf8) {
    (void)handle;
    if (utf8 == NULL) {
        return -1;
    }
    return LiSendUtf8TextEvent(utf8, (unsigned int)strlen(utf8));
}

int pobr_stream_send_scroll(PobrStreamHandle* handle, int clicks) {
    (void)handle;
    return LiSendScrollEvent((signed char)clicks);
}

int pobr_stream_send_touch(PobrStreamHandle* handle, int eventType, int pointerId,
                           float x, float y, float pressure,
                           float contactAreaMajor, float contactAreaMinor, int rotation) {
    (void)handle;
    return LiSendTouchEvent((uint8_t)eventType, (uint32_t)pointerId, x, y, pressure,
                            contactAreaMajor, contactAreaMinor, (uint16_t)rotation);
}

int pobr_stream_host_feature_flags(PobrStreamHandle* handle) {
    (void)handle;
    return (int)LiGetHostFeatureFlags();
}

#endif /* !_WIN32 */
