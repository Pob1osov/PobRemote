#ifndef POBR_DECODE_H
#define POBR_DECODE_H

#include <stdint.h>

typedef struct PobrDecoder PobrDecoder;

/* videoFormat: POBR_VIDEO_H264 / POBR_VIDEO_HEVC (see pobr_stream.h). */
PobrDecoder* pobr_decoder_create(int videoFormat, int width, int height, char* err, int errSize);
void pobr_decoder_destroy(PobrDecoder* decoder);

/* Feeds one Annex-B access unit. On a produced picture the decoded RGBA8888
 * frame is written into rgbaOut (capacity must hold at least
 * width*height*4 bytes for the size reported by pobr_decoder_size).
 * Returns 1 when a frame was produced, 0 when the decoder needs more input,
 * and <0 on a fatal decoder error. */
int pobr_decoder_submit(PobrDecoder* decoder, const uint8_t* annexb, int length,
                        uint64_t presentationTimeUs, uint8_t* rgbaOut, int rgbaCapacity,
                        int* outWidth, int* outHeight, int* outStride,
                        double* outDecodeMs, char* err, int errSize);

void pobr_decoder_size(const PobrDecoder* decoder, int* width, int* height);
int pobr_decoder_format(const PobrDecoder* decoder);
void pobr_decoder_request_keyframe(PobrDecoder* decoder);

/* 解码器内部请求重新对齐 GOP（丢帧 / 重建 codec）时返回 1 并清标志；
 * 上层应据此调用 LiRequestIdrFrame()。Windows（FFmpeg）实现恒返回 0。 */
int pobr_decoder_take_keyframe_request(PobrDecoder* decoder);

#endif /* POBR_DECODE_H */
