/* pobr_decode_check: sanity check the FFmpeg decoder wrapper.
 *
 * With no arguments it exercises the defensive paths of the public API.
 * With "<file.h264|file.hevc>" it decodes a real Annex-B elementary stream and
 * verifies that frames come out, then dumps the last one as PPM.
 */
#include "pobr_stream.h"
#include "pobr_decode.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static unsigned char* read_file(const char* path, int* outSize) {
    FILE* f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    fseek(f, 0, SEEK_SET);
    if (size <= 0) { fclose(f); return NULL; }
    unsigned char* data = (unsigned char*)malloc((size_t)size);
    if (!data) { fclose(f); return NULL; }
    size_t got = fread(data, 1, (size_t)size, f);
    fclose(f);
    *outSize = (int)got;
    return data;
}

/* Locate the next Annex-B start code (00 00 01 or 00 00 00 01).
 * Returns the offset of the first NAL header byte, and stores the offset of the
 * start code prefix itself in *prefixStart so access units can be cut at a real
 * boundary that begins with a start code. */
static int next_start_code(const unsigned char* data, int size, int from, int* prefixLen, int* prefixStart) {
    for (int i = from; i + 3 < size; ++i) {
        if (data[i] == 0 && data[i + 1] == 0) {
            if (data[i + 2] == 1) { *prefixLen = 3; *prefixStart = i; return i + 3; }
            if (i + 3 < size && data[i + 2] == 0 && data[i + 3] == 1) { *prefixLen = 4; *prefixStart = i; return i + 4; }
        }
    }
    return -1;
}

static int write_ppm(const char* path, const unsigned char* rgba, int width, int height, int stride) {
    FILE* f = fopen(path, "wb");
    if (!f) return -1;
    fprintf(f, "P6\n%d %d\n255\n", width, height);
    for (int y = 0; y < height; ++y) {
        const unsigned char* row = rgba + (size_t)y * (size_t)stride;
        for (int x = 0; x < width; ++x) {
            fputc(row[x * 4 + 0], f);
            fputc(row[x * 4 + 1], f);
            fputc(row[x * 4 + 2], f);
        }
    }
    fclose(f);
    return 0;
}

static int decode_stream(const char* path) {
    int size = 0;
    unsigned char* data = read_file(path, &size);
    if (!data) { printf("FAIL cannot read %s\n", path); return 1; }

    const int isHevc = strstr(path, ".hevc") != NULL || strstr(path, ".h265") != NULL;
    const int format = isHevc ? POBR_VIDEO_HEVC : POBR_VIDEO_H264;

    char err[512];
    memset(err, 0, sizeof(err));
    PobrDecoder* dec = pobr_decoder_create(format, 1920, 1080, err, (int)sizeof(err));
    if (!dec) { printf("FAIL decoder create: %s\n", err); free(data); return 1; }

    const int capacity = 1920 * 1080 * 4;
    unsigned char* rgba = (unsigned char*)malloc((size_t)capacity);
    if (!rgba) { pobr_decoder_destroy(dec); free(data); return 1; }

    int decoded = 0;
    int submitted = 0;
    int outW = 0, outH = 0, outStride = 0;
    int pos = 0;
    int auStart = -1;
    int sawVcl = 0;
    unsigned long long pts = 0;

    while (pos < size) {
        int prefixLen = 0;
        int prefixStart = -1;
        int nalStart = next_start_code(data, size, pos, &prefixLen, &prefixStart);
        if (nalStart < 0) break;
        int nalType = data[nalStart] & 0x1F;
        if (isHevc) nalType = (data[nalStart] >> 1) & 0x3F;

        const int isVcl = isHevc ? (nalType < 32) : (nalType == 1 || nalType == 5);
        if (isVcl && sawVcl) {
            /* flush the previous access unit: cut it at this start code */
            int length = prefixStart - auStart;
            if (length > 0) {
                double ms = 0;
                int r = pobr_decoder_submit(dec, data + auStart, length, pts, rgba, capacity,
                                            &outW, &outH, &outStride, &ms, err, (int)sizeof(err));
                submitted++;
                if (r == 1) decoded++;
                if (r < 0) { printf("decode error: %s\n", err); break; }
                pts += 16667;
            }
            auStart = prefixStart;
            sawVcl = 0;
        }
        if (auStart < 0) auStart = prefixStart;
        if (isVcl) sawVcl = 1;
        pos = nalStart + 1;
    }

    if (auStart >= 0 && auStart < size) {
        double ms = 0;
        int r = pobr_decoder_submit(dec, data + auStart, size - auStart, pts, rgba, capacity,
                                    &outW, &outH, &outStride, &ms, err, (int)sizeof(err));
        submitted++;
        if (r == 1) decoded++;
        if (r < 0) printf("decode error: %s\n", err);
    }

    printf("submitted=%d decoded=%d size=%dx%d\n", submitted, decoded, outW, outH);
    if (decoded > 0) {
        char outPath[1024];
        snprintf(outPath, sizeof(outPath), "%s.ppm", path);
        if (write_ppm(outPath, rgba, outW, outH, outStride) == 0) printf("wrote %s\n", outPath);
    }

    free(rgba);
    pobr_decoder_destroy(dec);
    free(data);
    return decoded > 0 ? 0 : 1;
}

int main(int argc, char** argv) {
    if (argc >= 2) {
        int rc = decode_stream(argv[1]);
        printf("decode file rc=%d\n", rc);
        return rc;
    }

    char err[512];
    memset(err, 0, sizeof(err));

    PobrStreamHandle* handle = pobr_stream_create();
    if (!handle) { printf("FAIL create\n"); return 1; }
    printf("create ok\n");

    PobrStreamStats s;
    memset(&s, 0, sizeof(s));
    int rc = pobr_stream_get_stats(handle, &s);
    printf("get_stats rc=%d connected=%d\n", rc, s.connected);

    PobrFrame f;
    memset(&f, 0, sizeof(f));
    rc = pobr_stream_next_frame(handle, &f);
    printf("next_frame on idle rc=%d\n", rc);

    rc = pobr_stream_send_key(handle, 0x0041, 0x03, 0);
    printf("send_key without session rc=%d\n", rc);
    rc = pobr_stream_send_mouse_button(handle, 1, 1);
    printf("send_mouse_button without session rc=%d\n", rc);

    const char* e = pobr_stream_last_error(handle);
    printf("last_error=%s\n", e ? e : "<null>");

    pobr_stream_destroy(handle);

    PobrStreamConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    PobrStreamHandle* h2 = pobr_stream_create();
    rc = pobr_stream_start(h2, &cfg);
    printf("start with empty cfg rc=%d err=%s\n", rc, pobr_stream_last_error(h2));
    pobr_stream_destroy(h2);

    printf("decode check done\n");
    return 0;
}
