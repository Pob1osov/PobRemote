/*
 * pobr_stream - native streaming core for PobRemote.
 *
 * Wraps moonlight-common-c (RTSP/RTP handshake, depacketizing, FEC, video
 * decryption) and decodes the resulting H.264/HEVC stream with FFmpeg. The
 * decoded picture is exposed as tightly packed RGBA8888 that the Dart side
 * turns into a Flutter image.
 */
#ifndef POBR_STREAM_H
#define POBR_STREAM_H

#include <stdint.h>

#if defined(_WIN32)
#  ifdef POBR_STREAM_EXPORTS
#    define POBR_API __declspec(dllexport)
#  else
#    define POBR_API __declspec(dllimport)
#  endif
#else
#  define POBR_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef struct PobrStreamHandle PobrStreamHandle;

/* Video codecs accepted by PobrStreamConfig::videoFormat. */
#define POBR_VIDEO_H264 0x0001
#define POBR_VIDEO_HEVC 0x0100

/* Stage callback: fired while the connection is being set up, then once with
 * stage == NULL right before the first frame arrives. */
typedef void (*PobrStageCallback)(void* user, const char* stage);
/* Log callback: human readable diagnostics (already chatty, rate limited). */
typedef void (*PobrLogCallback)(void* user, int level, const char* message);
/* Termination callback: called exactly once per successful start when the
 * session drops. errorCode 0 means a clean stop requested by us. */
typedef void (*PobrTerminatedCallback)(void* user, int errorCode, const char* message);

typedef struct PobrStreamConfig {
    const char* host;            /* host PC address, text form (IPv4/IPv6) */
    const char* appVersion;      /* /serverinfo "appversion"                */
    const char* gfeVersion;      /* /serverinfo "GfeVersion", may be NULL   */
    const char* rtspSessionUrl;  /* sessionUrl0 from /launch or /resume     */
    int serverCodecModeSupport;  /* /serverinfo "ServerCodecModeSupport"    */
    int width;                   /* requested stream size                   */
    int height;
    int fps;
    int bitrateKbps;
    int videoFormat;             /* POBR_VIDEO_H264 or POBR_VIDEO_HEVC      */
    int audioEnabled;            /* 0 keeps audio off the pipe entirely     */
    unsigned char riKey[16];     /* rikey handed to /launch (16 bytes)      */
    unsigned char riKeyIv[16];   /* first 4 bytes = big endian rikeyid      */
} PobrStreamConfig;

typedef struct PobrFrame {
    const uint8_t* pixels;        /* RGBA8888, valid until the next call   */
    int width;
    int height;
    int stride;                   /* bytes per row (width * 4)             */
    uint64_t presentationTimeUs;
    uint32_t sequence;
} PobrFrame;

typedef struct PobrStreamStats {
    uint32_t decodedFrames;
    uint32_t droppedFrames;
    uint32_t queuedFrames;
    double lastDecodeMs;
    double averageDecodeMs;
    int videoFormat;              /* negotiated format, 0 until setup       */
    int streamWidth;
    int streamHeight;
    int connected;
} PobrStreamStats;

POBR_API PobrStreamHandle* pobr_stream_create(void);
POBR_API void pobr_stream_destroy(PobrStreamHandle* handle);
POBR_API void pobr_stream_set_callbacks(PobrStreamHandle* handle,
                                        PobrStageCallback stage,
                                        PobrLogCallback log,
                                        PobrTerminatedCallback terminated,
                                        void* user);

/* Connects and blocks until the stream is up or fails. Returns 0 on success. */
POBR_API int pobr_stream_start(PobrStreamHandle* handle, const PobrStreamConfig* config);
/* Tears the session down; safe to call from another thread than start. */
POBR_API void pobr_stream_stop(PobrStreamHandle* handle);

/* Pulls the newest decoded frame. Returns 1 when a frame was produced, 0 when
 * the picture did not change since the previous call, < 0 on fatal error. */
POBR_API int pobr_stream_next_frame(PobrStreamHandle* handle, PobrFrame* out);
POBR_API int pobr_stream_get_stats(PobrStreamHandle* handle, PobrStreamStats* out);
POBR_API const char* pobr_stream_last_error(PobrStreamHandle* handle);

/* Connection events are queued inside the native library and polled from Dart.
 * They are never delivered through a pointer callback because the Dart side reads
 * them on another thread, after the C stack buffer is long gone. */
#define POBR_EVENT_NONE 0
#define POBR_EVENT_STAGE 1        /* text = stage name, empty text = first frame soon */
#define POBR_EVENT_LOG 2          /* text = log line */
#define POBR_EVENT_TERMINATED 3   /* errorCode + text */
#define POBR_EVENT_TEXT_MAX 320

typedef struct PobrStreamEvent {
    int type;
    int level;
    int errorCode;
    char text[POBR_EVENT_TEXT_MAX];
} PobrStreamEvent;

/* Pops the oldest queued event. Returns 1 when out was filled, 0 when empty. */
POBR_API int pobr_stream_poll_event(PobrStreamHandle* handle, PobrStreamEvent* out);

/* Input. Mouse coordinates are absolute inside the stream surface. */
POBR_API int pobr_stream_send_mouse_move(PobrStreamHandle* handle, int deltaX, int deltaY);
POBR_API int pobr_stream_send_mouse_position(PobrStreamHandle* handle, int x, int y,
                                             int referenceWidth, int referenceHeight);
POBR_API int pobr_stream_send_mouse_button(PobrStreamHandle* handle, int button, int pressed);
POBR_API int pobr_stream_send_key(PobrStreamHandle* handle, int keyCode, int pressed, int modifiers);
POBR_API int pobr_stream_send_text(PobrStreamHandle* handle, const char* utf8);
POBR_API int pobr_stream_send_scroll(PobrStreamHandle* handle, int clicks);

/* 多点触控：eventType 用 LI_TOUCH_EVENT_*，x/y 为 0..1 归一化坐标，
 * rotation 传 LI_ROT_UNKNOWN(0xFFFF) 表示未知。返回 0 成功，负值失败
 * （被控端不支持时返回 LI_ERR_UNSUPPORTED）。 */
POBR_API int pobr_stream_send_touch(PobrStreamHandle* handle, int eventType, int pointerId,
                                    float x, float y, float pressure,
                                    float contactAreaMajor, float contactAreaMinor, int rotation);
/* 被控端能力位（x-ss-general.featureFlags）；bit 0x01 = 支持笔/多点触控。未连接时返回 0。 */
POBR_API int pobr_stream_host_feature_flags(PobrStreamHandle* handle);

#ifdef __cplusplus
}
#endif

#endif /* POBR_STREAM_H */
