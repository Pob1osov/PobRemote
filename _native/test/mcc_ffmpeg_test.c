/*
 * mcc_ffmpeg_test.c - proves that (a) moonlight-common-c (mcc) static lib
 * links + runs inside an MSVC x64 process and (b) FFmpeg decodes a local mp4
 * to yuv420p inside the very same process.
 *
 * Part A: mcc public API (Limelight.h) - LiInitializeStreamConfiguration,
 *         LiGetMillis, LiGetStageName - plus PltGenerateRandomData /
 *         PltEncryptMessage from PlatformCrypto.h, which forces libcrypto
 *         (OpenSSL 3.x) code to be pulled out of the static archive and run.
 * Part B: FFmpeg 9.x decode of the first 10 frames of a generated testsrc mp4,
 *         converted to AV_PIX_FMT_YUV420P.
 */

#define _CRT_SECURE_NO_WARNINGS

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

/* --- mcc public + internal crypto headers (include root = mcc\src) --- */
#include <Limelight.h>
#include <PlatformCrypto.h>

/* --- FFmpeg: C API, must not be compiled as C++ --- */
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/imgutils.h>
#include <libavutil/pixdesc.h>
#include <libswscale/swscale.h>

#define TARGET_FRAMES 10

static int part_a_mcc(void)
{
    STREAM_CONFIGURATION cfg;
    unsigned char rnd[16];
    unsigned char plain[16];
    unsigned char cipher[32];
    int cipherLen = 0;
    PPLT_CRYPTO_CONTEXT ctx;
    int i;

    printf("=== PART A: moonlight-common-c static library ===\n");

    LiInitializeStreamConfiguration(&cfg);
    printf("[mcc] LiInitializeStreamConfiguration: %dx%d @ %d fps, bitrate=%d kbps, packetSize=%d, streamingRemotely=%d\n",
           cfg.width, cfg.height, cfg.fps, cfg.bitrate, cfg.packetSize, cfg.streamingRemotely);
    if (cfg.width <= 0 || cfg.height <= 0) {
        printf("[mcc] FAIL: stream configuration was not initialised\n");
        return 1;
    }

    printf("[mcc] LiGetMillis()            = %llu\n", (unsigned long long)LiGetMillis());
    printf("[mcc] LiGetStageName(0)        = '%s'\n", LiGetStageName(0));

    /* Force OpenSSL (libcrypto) code into the link and exercise it. */
    memset(rnd, 0, sizeof(rnd));
    PltGenerateRandomData(rnd, (int)sizeof(rnd));
    printf("[mcc] PltGenerateRandomData    = %02x%02x%02x%02x... (RAND_bytes via libcrypto)\n",
           rnd[0], rnd[1], rnd[2], rnd[3]);

    ctx = PltCreateCryptoContext(1);
    if (ctx == NULL) {
        printf("[mcc] FAIL: PltCreateCryptoContext returned NULL\n");
        return 1;
    }
    for (i = 0; i < (int)sizeof(plain); i++) {
        plain[i] = (unsigned char)(i * 7 + 1);
    }
    memset(cipher, 0, sizeof(cipher));
    {
        unsigned char key[16] = { 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15 };
        unsigned char iv[16]  = { 0 };

        if (!PltEncryptMessage(ctx, ALGORITHM_AES_CBC,
                               CIPHER_FLAG_RESET_IV | CIPHER_FLAG_FINISH | CIPHER_FLAG_PAD_TO_BLOCK_SIZE,
                               key, (int)sizeof(key), iv, (int)sizeof(iv),
                               NULL, 0, plain, (int)sizeof(plain), cipher, &cipherLen)) {
            printf("[mcc] FAIL: PltEncryptMessage (AES-128-CBC) failed\n");
            PltDestroyCryptoContext(ctx);
            return 1;
        }
    }
    printf("[mcc] PltEncryptMessage AES-CBC: %d bytes in -> %d bytes out, first block %02x%02x%02x%02x\n",
           (int)sizeof(plain), cipherLen, cipher[0], cipher[1], cipher[2], cipher[3]);
    PltDestroyCryptoContext(ctx);

    if (cipherLen != 32) {
        printf("[mcc] FAIL: expected 32-byte PKCS#7 padded output\n");
        return 1;
    }
    printf("=== PART A: OK ===\n\n");
    return 0;
}

static const char *pix_fmt_name(int fmt)
{
    const char *n = av_get_pix_fmt_name((enum AVPixelFormat)fmt);
    return n ? n : "unknown";
}

static int part_b_decode(const char *path)
{
    AVFormatContext *fmt = NULL;
    AVCodecContext *dec = NULL;
    const AVCodec *codec = NULL;
    AVPacket *pkt = NULL;
    AVFrame *frame = NULL;
    AVFrame *yuv = NULL;
    struct SwsContext *sws = NULL;
    unsigned char *yuvBuf = NULL;
    int yuvBufSize = 0;
    int streamIndex = -1;
    int frames = 0;
    int width = 0, height = 0;
    int srcFmt = -1;
    int ret, eof = 0;
    int i;

    printf("=== PART B: FFmpeg decode ===\n");
    printf("[ffmpeg] av_version_info() = %s\n", av_version_info());

    ret = avformat_open_input(&fmt, path, NULL, NULL);
    if (ret < 0) {
        char err[AV_ERROR_MAX_STRING_SIZE] = { 0 };
        av_strerror(ret, err, sizeof(err));
        printf("[ffmpeg] FAIL: avformat_open_input('%s'): %s\n", path, err);
        return 1;
    }
    ret = avformat_find_stream_info(fmt, NULL);
    if (ret < 0) {
        printf("[ffmpeg] FAIL: avformat_find_stream_info: %d\n", ret);
        avformat_close_input(&fmt);
        return 1;
    }

    ret = av_find_best_stream(fmt, AVMEDIA_TYPE_VIDEO, -1, -1, &codec, 0);
    if (ret < 0 || codec == NULL) {
        printf("[ffmpeg] FAIL: no video stream / decoder (ret=%d)\n", ret);
        avformat_close_input(&fmt);
        return 1;
    }
    streamIndex = ret;
    printf("[ffmpeg] container=%s  video codec=%s  stream#%d\n",
           fmt->iformat->name, codec->name, streamIndex);

    dec = avcodec_alloc_context3(codec);
    if (!dec) {
        printf("[ffmpeg] FAIL: avcodec_alloc_context3\n");
        avformat_close_input(&fmt);
        return 1;
    }
    if ((ret = avcodec_parameters_to_context(dec, fmt->streams[streamIndex]->codecpar)) < 0) {
        printf("[ffmpeg] FAIL: avcodec_parameters_to_context: %d\n", ret);
        goto done;
    }
    if ((ret = avcodec_open2(dec, codec, NULL)) < 0) {
        printf("[ffmpeg] FAIL: avcodec_open2: %d\n", ret);
        goto done;
    }
    width = dec->width;
    height = dec->height;
    printf("[ffmpeg] decoder opened: %dx%d, coded=%dx%d, pix_fmt=%s\n",
           dec->width, dec->height, dec->coded_width, dec->coded_height,
           pix_fmt_name(dec->pix_fmt));

    pkt = av_packet_alloc();
    frame = av_frame_alloc();
    yuv = av_frame_alloc();
    if (!pkt || !frame || !yuv) {
        printf("[ffmpeg] FAIL: allocation\n");
        goto done;
    }

    while (frames < TARGET_FRAMES) {
        if (!eof) {
            ret = av_read_frame(fmt, pkt);
            if (ret == AVERROR_EOF) {
                eof = 1;
                avcodec_send_packet(dec, NULL);
            } else if (ret < 0) {
                printf("[ffmpeg] FAIL: av_read_frame: %d\n", ret);
                goto done;
            } else {
                if (pkt->stream_index == streamIndex) {
                    ret = avcodec_send_packet(dec, pkt);
                    if (ret < 0 && ret != AVERROR(EAGAIN)) {
                        printf("[ffmpeg] FAIL: avcodec_send_packet: %d\n", ret);
                        av_packet_unref(pkt);
                        goto done;
                    }
                }
                av_packet_unref(pkt);
            }
        }

        ret = avcodec_receive_frame(dec, frame);
        if (ret == AVERROR(EAGAIN)) {
            if (eof) {
                break;
            }
            continue;
        }
        if (ret == AVERROR_EOF) {
            break;
        }
        if (ret < 0) {
            printf("[ffmpeg] FAIL: avcodec_receive_frame: %d\n", ret);
            goto done;
        }

        srcFmt = frame->format;
        if (frame->format != AV_PIX_FMT_YUV420P) {
            /* Convert to the required yuv420p planar layout. */
            if (!sws) {
                yuvBufSize = av_image_get_buffer_size(AV_PIX_FMT_YUV420P,
                                                      frame->width, frame->height, 1);
                if (yuvBufSize <= 0) {
                    printf("[ffmpeg] FAIL: av_image_get_buffer_size\n");
                    goto done;
                }
                yuvBuf = (unsigned char *)av_malloc((size_t)yuvBufSize);
                if (!yuvBuf) {
                    printf("[ffmpeg] FAIL: av_malloc %d\n", yuvBufSize);
                    goto done;
                }
                av_image_fill_arrays(yuv->data, yuv->linesize, yuvBuf,
                                     AV_PIX_FMT_YUV420P, frame->width, frame->height, 1);
                yuv->format = AV_PIX_FMT_YUV420P;
                yuv->width = frame->width;
                yuv->height = frame->height;
                sws = sws_getContext(frame->width, frame->height, (enum AVPixelFormat)frame->format,
                                     frame->width, frame->height, AV_PIX_FMT_YUV420P,
                                     SWS_BILINEAR, NULL, NULL, NULL);
                if (!sws) {
                    printf("[ffmpeg] FAIL: sws_getContext\n");
                    goto done;
                }
            }
#pragma warning(suppress : 4996)
            sws_scale(sws, (const uint8_t * const *)frame->data, frame->linesize, 0,
                      frame->height, yuv->data, yuv->linesize);
            width = yuv->width;
            height = yuv->height;
        } else {
            width = frame->width;
            height = frame->height;
        }

        /* Touch the Y plane so the decode is provably real. */
        {
            unsigned char *ydata = (frame->format != AV_PIX_FMT_YUV420P) ? yuv->data[0] : frame->data[0];
            int ystride = (frame->format != AV_PIX_FMT_YUV420P) ? yuv->linesize[0] : frame->linesize[0];
            uint64_t sum = 0;
            int n = width * height;

            for (i = 0; i < height; i++) {
                const unsigned char *row = ydata + (size_t)i * (size_t)ystride;
                int x;
                for (x = 0; x < width; x++) {
                    sum += row[x];
                }
            }
            if (frames < 3 || frames == TARGET_FRAMES - 1) {
                printf("[ffmpeg] frame %d: %dx%d %s (src pix_fmt=%s) mean Y=%.2f\n",
                       frames, width, height, "yuv420p", pix_fmt_name(srcFmt),
                       n > 0 ? (double)sum / (double)n : 0.0);
            }
        }

        frames++;
        av_frame_unref(frame);
    }

    printf("[ffmpeg] decoded frames = %d (requested %d)\n", frames, TARGET_FRAMES);
    printf("[ffmpeg] width x height  = %d x %d\n", width, height);
    printf("[ffmpeg] output format   = yuv420p (source decoder format: %s)\n", pix_fmt_name(srcFmt));

    if (frames < TARGET_FRAMES) {
        printf("[ffmpeg] FAIL: decoded only %d frames\n", frames);
        goto done;
    }

    printf("=== PART B: OK ===\n");
    ret = 0;
    goto cleanup;

done:
    ret = 1;
cleanup:
    if (sws) sws_freeContext(sws);
    if (yuvBuf) av_free(yuvBuf);
    av_frame_free(&yuv);
    av_frame_free(&frame);
    av_packet_free(&pkt);
    avcodec_free_context(&dec);
    avformat_close_input(&fmt);
    return ret;
}

int main(int argc, char **argv)
{
    const char *path = (argc > 1) ? argv[1] : "test_2s.mp4";
    int rcA, rcB;

    printf("mcc + FFmpeg static-link / decode proof (MSVC x64)\n");
    printf("------------------------------------------------\n");
    rcA = part_a_mcc();
    rcB = part_b_decode(path);

    printf("------------------------------------------------\n");
    printf("RESULT: mcc=%s  ffmpeg=%s\n", rcA == 0 ? "OK" : "FAIL", rcB == 0 ? "OK" : "FAIL");
    return (rcA == 0 && rcB == 0) ? 0 : 1;
}
