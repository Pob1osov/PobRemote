#include "pobr_decode.h"
#include "pobr_stream.h"

#include <libavcodec/avcodec.h>
#include <libavutil/imgutils.h>
#include <libswscale/swscale.h>

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct PobrDecoder {
    AVCodecContext* ctx;
    const AVCodec* codec;
    struct SwsContext* sws;
    AVPacket* packet;
    AVFrame* frame;
    int width;
    int height;
    int format;
    int pendingKeyframe;
    uint64_t lastPtsUs;
    int framesProduced;
};

static void set_error(char* err, int errSize, const char* message) {
    if (err != NULL && errSize > 0) {
        snprintf(err, (size_t)errSize, "%s", message);
    }
}

PobrDecoder* pobr_decoder_create(int videoFormat, int width, int height, char* err, int errSize) {
    enum AVCodecID id = videoFormat == POBR_VIDEO_HEVC ? AV_CODEC_ID_HEVC : AV_CODEC_ID_H264;
    const AVCodec* codec = avcodec_find_decoder(id);
    if (codec == NULL) {
        set_error(err, errSize, "FFmpeg does not provide a decoder for the requested codec");
        return NULL;
    }

    PobrDecoder* decoder = (PobrDecoder*)calloc(1, sizeof(PobrDecoder));
    if (decoder == NULL) {
        set_error(err, errSize, "out of memory");
        return NULL;
    }
    decoder->codec = codec;
    decoder->format = videoFormat;
    decoder->width = width;
    decoder->height = height;

    decoder->ctx = avcodec_alloc_context3(codec);
    decoder->packet = av_packet_alloc();
    decoder->frame = av_frame_alloc();
    if (decoder->ctx == NULL || decoder->packet == NULL || decoder->frame == NULL) {
        set_error(err, errSize, "failed to allocate the FFmpeg decoder");
        pobr_decoder_destroy(decoder);
        return NULL;
    }

    /* Low latency: never buffer more than a couple of pictures. */
    decoder->ctx->flags |= AV_CODEC_FLAG_LOW_DELAY;
    decoder->ctx->flags2 |= AV_CODEC_FLAG2_FAST;
    decoder->ctx->thread_count = 0; /* let FFmpeg pick frame threading */
    if (width > 0 && height > 0) {
        decoder->ctx->coded_width = width;
        decoder->ctx->coded_height = height;
    }

    if (avcodec_open2(decoder->ctx, codec, NULL) < 0) {
        set_error(err, errSize, "avcodec_open2 failed");
        pobr_decoder_destroy(decoder);
        return NULL;
    }

    return decoder;
}

void pobr_decoder_destroy(PobrDecoder* decoder) {
    if (decoder == NULL) {
        return;
    }
    if (decoder->sws != NULL) {
        sws_freeContext(decoder->sws);
    }
    if (decoder->ctx != NULL) {
        avcodec_free_context(&decoder->ctx);
    }
    if (decoder->packet != NULL) {
        av_packet_free(&decoder->packet);
    }
    if (decoder->frame != NULL) {
        av_frame_free(&decoder->frame);
    }
    free(decoder);
}

void pobr_decoder_size(const PobrDecoder* decoder, int* width, int* height) {
    if (width != NULL) {
        *width = decoder != NULL ? decoder->width : 0;
    }
    if (height != NULL) {
        *height = decoder != NULL ? decoder->height : 0;
    }
}

int pobr_decoder_format(const PobrDecoder* decoder) {
    return decoder != NULL ? decoder->format : 0;
}

void pobr_decoder_request_keyframe(PobrDecoder* decoder) {
    if (decoder != NULL) {
        decoder->pendingKeyframe = 1;
    }
}

/* Windows 走 FFmpeg 软解，chroma 一定完整，不需要向上游要 IDR。 */
int pobr_decoder_take_keyframe_request(PobrDecoder* decoder) {
    (void)decoder;
    return 0;
}

static int convert_frame(PobrDecoder* decoder, const AVFrame* frame, uint8_t* rgbaOut, int rgbaCapacity,
                         int* outWidth, int* outHeight, int* outStride) {
    const int width = frame->width;
    const int height = frame->height;
    const int stride = width * 4;
    const int needed = stride * height;
    if (needed > rgbaCapacity) {
        return -2;
    }

    decoder->sws = sws_getCachedContext(decoder->sws,
                                        width, height, (enum AVPixelFormat)frame->format,
                                        width, height, AV_PIX_FMT_RGBA,
                                        SWS_POINT, NULL, NULL, NULL);
    if (decoder->sws == NULL) {
        return -3;
    }
    uint8_t* dst[4] = {rgbaOut, NULL, NULL, NULL};
    int dstStride[4] = {stride, 0, 0, 0};
    sws_scale(decoder->sws, (const uint8_t* const*)frame->data, frame->linesize, 0, height, dst, dstStride);

    decoder->width = width;
    decoder->height = height;
    if (outWidth != NULL) {
        *outWidth = width;
    }
    if (outHeight != NULL) {
        *outHeight = height;
    }
    if (outStride != NULL) {
        *outStride = stride;
    }
    return 1;
}

int pobr_decoder_submit(PobrDecoder* decoder, const uint8_t* annexb, int length,
                        uint64_t presentationTimeUs, uint8_t* rgbaOut, int rgbaCapacity,
                        int* outWidth, int* outHeight, int* outStride,
                        double* outDecodeMs, char* err, int errSize) {
    if (decoder == NULL || annexb == NULL || length <= 0) {
        return 0;
    }
    if (decoder->pendingKeyframe) {
        decoder->ctx->skip_frame = AVDISCARD_NONKEY;
    }
    else {
        decoder->ctx->skip_frame = AVDISCARD_DEFAULT;
    }

    av_packet_unref(decoder->packet);
    if (av_new_packet(decoder->packet, length) < 0) {
        set_error(err, errSize, "out of memory for the packet");
        return -1;
    }
    memcpy(decoder->packet->data, annexb, (size_t)length);
    decoder->packet->pts = (int64_t)presentationTimeUs;
    decoder->packet->dts = (int64_t)presentationTimeUs;

    int ret = avcodec_send_packet(decoder->ctx, decoder->packet);
    if (ret < 0) {
        /* A broken reference chain recovers on the next IDR. */
        return 0;
    }
    if (decoder->pendingKeyframe) {
        decoder->pendingKeyframe = 0;
        decoder->ctx->skip_frame = AVDISCARD_DEFAULT;
    }

    int produced = 0;
    for (;;) {
        ret = avcodec_receive_frame(decoder->ctx, decoder->frame);
        if (ret == AVERROR(EAGAIN) || ret == AVERROR_EOF) {
            break;
        }
        if (ret < 0) {
            set_error(err, errSize, "avcodec_receive_frame failed");
            return -1;
        }
        if (!produced) {
            int converted = convert_frame(decoder, decoder->frame, rgbaOut, rgbaCapacity,
                                          outWidth, outHeight, outStride);
            if (converted < 0) {
                av_frame_unref(decoder->frame);
                set_error(err, errSize, converted == -2 ? "frame does not fit the surface buffer"
                                                        : "sws_getCachedContext failed");
                return -1;
            }
            produced = 1;
            decoder->framesProduced++;
        }
        av_frame_unref(decoder->frame);
        if (outDecodeMs != NULL) {
            *outDecodeMs = 0.0;
        }
    }
    return produced;
}
