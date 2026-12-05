/* pobr_probe: start a stream from a session descriptor file and dump decoded frames to PPM. */
#include "pobr_stream.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>

static int g_frames = 0;
static int g_maxFrames = 3;
static int g_writeFrames = 5;
static int g_idleTimeoutSec = 20;
static const char* g_outDir = ".";
static volatile int g_done = 0;

static void on_stage(void* user, const char* stage) {
    (void)user;
    printf("[stage] %s\n", stage ? stage : "<first-frame>");
    fflush(stdout);
}

static void on_log(void* user, int level, const char* message) {
    (void)user;
    printf("[log %d] %s\n", level, message ? message : "");
    fflush(stdout);
}

static void on_terminated(void* user, int code, const char* message) {
    (void)user;
    printf("[terminated] code=%d message=%s\n", code, message ? message : "");
    fflush(stdout);
    g_done = 1;
}

static void write_ppm(const char* dir, int index, const PobrFrame* frame) {
    char path[1024];
    snprintf(path, sizeof(path), "%s/frame_%03d.ppm", dir, index);
    FILE* f = fopen(path, "wb");
    if (!f) { printf("cannot open %s\n", path); return; }
    fprintf(f, "P6\n%d %d\n255\n", frame->width, frame->height);
    for (int y = 0; y < frame->height; ++y) {
        const unsigned char* row = frame->pixels + (size_t)y * (size_t)frame->stride;
        for (int x = 0; x < frame->width; ++x) {
            unsigned char rgb[3] = { row[x * 4 + 0], row[x * 4 + 1], row[x * 4 + 2] };
            fwrite(rgb, 1, 3, f);
        }
    }
    fclose(f);
    printf("wrote %s (%dx%d)\n", path, frame->width, frame->height);
    fflush(stdout);
}

static int hex_value(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

/* Decode exactly 16 bytes from a 32 character hex string. */
static int parse_hex16(const char* text, unsigned char out[16]) {
    if (!text || strlen(text) < 32) return -1;
    for (int i = 0; i < 16; ++i) {
        int hi = hex_value(text[i * 2]);
        int lo = hex_value(text[i * 2 + 1]);
        if (hi < 0 || lo < 0) return -1;
        out[i] = (unsigned char)((hi << 4) | lo);
    }
    return 0;
}

typedef struct SessionFile {
    char host[256];
    char rtsp[1024];
    char appVersion[128];
    int codecMask;
    int width;
    int height;
    int fps;
    int bitrateKbps;
    int videoFormat;
    unsigned char riKey[16];
    unsigned char riKeyIv[16];
} SessionFile;

static void trim_eol(char* s) {
    size_t n = strlen(s);
    while (n > 0 && (s[n - 1] == '\n' || s[n - 1] == '\r' || s[n - 1] == ' ' || s[n - 1] == '\t')) {
        s[--n] = '\0';
    }
}

static int load_session(const char* path, SessionFile* out) {
    memset(out, 0, sizeof(*out));
    out->codecMask = 0x1;
    out->width = 1920;
    out->height = 1080;
    out->fps = 60;
    out->bitrateKbps = 20000;
    out->videoFormat = POBR_VIDEO_H264;

    FILE* f = fopen(path, "rb");
    if (!f) { printf("cannot open session file %s\n", path); return -1; }

    char line[2048];
    while (fgets(line, sizeof(line), f)) {
        trim_eol(line);
        char* eq = strchr(line, '=');
        if (!eq) continue;
        *eq = '\0';
        const char* key = line;
        const char* value = eq + 1;
        if (strcmp(key, "host") == 0) snprintf(out->host, sizeof(out->host), "%s", value);
        else if (strcmp(key, "rtsp") == 0) snprintf(out->rtsp, sizeof(out->rtsp), "%s", value);
        else if (strcmp(key, "appVersion") == 0) snprintf(out->appVersion, sizeof(out->appVersion), "%s", value);
        else if (strcmp(key, "codecMask") == 0) out->codecMask = (int)strtol(value, NULL, 0);
        else if (strcmp(key, "width") == 0) out->width = atoi(value);
        else if (strcmp(key, "height") == 0) out->height = atoi(value);
        else if (strcmp(key, "fps") == 0) out->fps = atoi(value);
        else if (strcmp(key, "bitrateKbps") == 0) out->bitrateKbps = atoi(value);
        else if (strcmp(key, "videoFormat") == 0) out->videoFormat = (int)strtol(value, NULL, 0);
        else if (strcmp(key, "rikey") == 0) parse_hex16(value, out->riKey);
        else if (strcmp(key, "rikeyiv") == 0) parse_hex16(value, out->riKeyIv);
    }
    fclose(f);

    if (out->host[0] == '\0' || out->rtsp[0] == '\0') {
        printf("session file is missing host or rtsp\n");
        return -1;
    }
    return 0;
}

int main(int argc, char** argv) {
    if (argc < 2) {
        printf("usage: pobr_probe <session.txt> [outdir] [maxframes] [writeframes] [idletimeoutsec]\n");
        return 2;
    }
    SessionFile session;
    if (load_session(argv[1], &session) != 0) return 2;
    if (argc >= 3) g_outDir = argv[2];
    if (argc >= 4) g_maxFrames = atoi(argv[3]);
    if (argc >= 5) g_writeFrames = atoi(argv[4]);
    if (argc >= 6) g_idleTimeoutSec = atoi(argv[5]);
    if (g_writeFrames > g_maxFrames) g_writeFrames = g_maxFrames;

    printf("session: host=%s rtsp=%s app=%s %dx%d@%d fmt=0x%x mask=0x%x\n",
           session.host, session.rtsp, session.appVersion, session.width, session.height,
           session.fps, session.videoFormat, session.codecMask);
    printf("rikey=");
    for (int i = 0; i < 16; ++i) printf("%02x", session.riKey[i]);
    printf(" iv=");
    for (int i = 0; i < 16; ++i) printf("%02x", session.riKeyIv[i]);
    printf("\n");
    fflush(stdout);

    PobrStreamHandle* handle = pobr_stream_create();
    if (!handle) { printf("create failed\n"); return 1; }
    pobr_stream_set_callbacks(handle, on_stage, on_log, on_terminated, NULL);

    PobrStreamConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.host = session.host;
    cfg.appVersion = session.appVersion;
    cfg.gfeVersion = NULL;
    cfg.rtspSessionUrl = session.rtsp;
    cfg.serverCodecModeSupport = session.codecMask;
    cfg.width = session.width;
    cfg.height = session.height;
    cfg.fps = session.fps;
    cfg.bitrateKbps = session.bitrateKbps;
    cfg.videoFormat = session.videoFormat;
    cfg.audioEnabled = 0;
    memcpy(cfg.riKey, session.riKey, sizeof(cfg.riKey));
    memcpy(cfg.riKeyIv, session.riKeyIv, sizeof(cfg.riKeyIv));

    int rc = pobr_stream_start(handle, &cfg);
    printf("start rc=%d last_error=%s\n", rc, pobr_stream_last_error(handle));
    fflush(stdout);
    if (rc != 0) { pobr_stream_destroy(handle); return 1; }

    const ULONGLONG startTick = GetTickCount64();
    ULONGLONG lastFrameTick = startTick;
    ULONGLONG lastReportTick = startTick;
    while (!g_done && g_frames < g_maxFrames) {
        PobrFrame frame;
        memset(&frame, 0, sizeof(frame));
        int got = pobr_stream_next_frame(handle, &frame);
        if (got == 1) {
            if (g_frames < g_writeFrames) {
                write_ppm(g_outDir, g_frames, &frame);
            }
            g_frames++;
            lastFrameTick = GetTickCount64();
        } else {
            /* Keep the polling loop cheap but do not busy-spin: mcc needs real
             * wall-clock time for the host to start sending video. */
            Sleep(2);
        }

        const ULONGLONG now = GetTickCount64();
        if (now - lastReportTick >= 1000) {
            PobrStreamStats live;
            memset(&live, 0, sizeof(live));
            pobr_stream_get_stats(handle, &live);
            printf("[t=%llus] frames=%d decoded=%u dropped=%u connected=%d\n",
                   (unsigned long long)((now - startTick) / 1000), g_frames,
                   live.decodedFrames, live.droppedFrames, live.connected);
            fflush(stdout);
            lastReportTick = now;
        }

        if (now - lastFrameTick > (ULONGLONG)g_idleTimeoutSec * 1000ULL &&
            now - startTick > 5000ULL) {
            printf("no frames for %d s, giving up\n", g_idleTimeoutSec);
            break;
        }
    }
    const ULONGLONG elapsedMs = GetTickCount64() - startTick;

    PobrStreamStats stats;
    memset(&stats, 0, sizeof(stats));
    pobr_stream_get_stats(handle, &stats);
    printf("stats: decoded=%u dropped=%u queued=%u avg=%.2fms fmt=%d %dx%d connected=%d elapsed=%.2fs frames_written=%d\n",
           stats.decodedFrames, stats.droppedFrames, stats.queuedFrames, stats.averageDecodeMs,
           stats.videoFormat, stats.streamWidth, stats.streamHeight, stats.connected,
           (double)elapsedMs / 1000.0, g_frames < g_writeFrames ? g_frames : g_writeFrames);
    fflush(stdout);

    pobr_stream_stop(handle);
    pobr_stream_destroy(handle);
    return g_frames > 0 ? 0 : 1;
}
