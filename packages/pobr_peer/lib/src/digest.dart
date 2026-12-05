import 'dart:convert';
import 'dart:typed_data';

/// 纯 Dart 的 SHA-256 实现（运行时零第三方依赖）。
///
/// 只依赖 dart:typed_data 与 dart:convert，用于上传/下载后的完整性校验。
class Sha256 {
  Sha256._();

  static const List<int> _k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
    0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
    0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static const int _mask = 0xffffffff;

  /// 计算 [data] 的 SHA-256，返回 32 字节摘要。
  static Uint8List digest(List<int> data) {
    final _Sha256State state = _Sha256State();
    state.update(data);
    return state.close();
  }

  /// 计算 [data] 的 SHA-256，返回小写十六进制字符串。
  static String hex(List<int> data) => _toHex(digest(data));

  /// 计算字符串 UTF-8 字节的 SHA-256，返回小写十六进制字符串。
  static String hexOfString(String value) => hex(utf8.encode(value));

  /// 增量式计算大文件摘要。
  static Sha256Streaming streaming() => Sha256Streaming();

  static String _toHex(List<int> bytes) {
    final StringBuffer buffer = StringBuffer();
    for (final int byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static int _rotr(int value, int bits) =>
      ((value >> bits) | (value << (32 - bits))) & _mask;
}

/// 增量式 SHA-256。
class Sha256Streaming {
  Sha256Streaming();

  final _Sha256State _state = _Sha256State();

  /// 追加一段字节。
  void add(List<int> chunk) => _state.update(chunk);

  /// 结束计算，返回 32 字节摘要。只能调用一次。
  Uint8List close() => _state.close();

  /// 结束计算，返回小写十六进制字符串。
  String closeHex() => Sha256._toHex(close());
}

class _Sha256State {
  final Uint32List _h = Uint32List.fromList(<int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ]);

  final Uint8List _buffer = Uint8List(64);
  final Uint32List _w = Uint32List(64);
  int _bufferLength = 0;
  int _totalBytes = 0;
  bool _closed = false;

  void update(List<int> data) {
    if (_closed) {
      throw StateError('SHA-256 已经结束');
    }
    int offset = 0;
    _totalBytes += data.length;
    if (_bufferLength > 0) {
      final int need = 64 - _bufferLength;
      final int take = data.length < need ? data.length : need;
      _buffer.setRange(_bufferLength, _bufferLength + take, data);
      _bufferLength += take;
      offset = take;
      if (_bufferLength == 64) {
        _process(_buffer, 0);
        _bufferLength = 0;
      }
    }
    while (offset + 64 <= data.length) {
      _process(data, offset);
      offset += 64;
    }
    if (offset < data.length) {
      final int remaining = data.length - offset;
      _buffer.setRange(0, remaining, data.sublist(offset));
      _bufferLength = remaining;
    }
  }

  Uint8List close() {
    if (_closed) {
      throw StateError('SHA-256 已经结束');
    }
    final int bitLength = _totalBytes * 8;
    final List<int> padding = <int>[0x80];
    int padLength = 64 - ((_bufferLength + 9) % 64);
    if (padLength == 64) padLength = 0;
    for (int i = 0; i < padLength; i++) {
      padding.add(0);
    }
    for (int i = 7; i >= 0; i--) {
      padding.add((bitLength >> (i * 8)) & 0xff);
    }
    // 避免 update 更新 _totalBytes 影响长度字段，这里直接处理。
    final int total = _totalBytes;
    update(padding);
    _totalBytes = total;
    _closed = true;
    final Uint8List out = Uint8List(32);
    for (int i = 0; i < 8; i++) {
      final int word = _h[i];
      out[i * 4] = (word >> 24) & 0xff;
      out[i * 4 + 1] = (word >> 16) & 0xff;
      out[i * 4 + 2] = (word >> 8) & 0xff;
      out[i * 4 + 3] = word & 0xff;
    }
    return out;
  }

  void _process(List<int> data, int offset) {
    final Uint32List w = _w;
    for (int i = 0; i < 16; i++) {
      final int base = offset + i * 4;
      w[i] = (data[base] << 24) |
          (data[base + 1] << 16) |
          (data[base + 2] << 8) |
          data[base + 3];
    }
    for (int i = 16; i < 64; i++) {
      final int w15 = w[i - 15];
      final int w2 = w[i - 2];
      final int s0 = Sha256._rotr(w15, 7) ^ Sha256._rotr(w15, 18) ^ (w15 >> 3);
      final int s1 = Sha256._rotr(w2, 17) ^ Sha256._rotr(w2, 19) ^ (w2 >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    int a = _h[0];
    int b = _h[1];
    int c = _h[2];
    int d = _h[3];
    int e = _h[4];
    int f = _h[5];
    int g = _h[6];
    int h = _h[7];
    for (int i = 0; i < 64; i++) {
      final int s1 = Sha256._rotr(e, 6) ^ Sha256._rotr(e, 11) ^ Sha256._rotr(e, 25);
      final int ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final int temp1 = (h + s1 + ch + Sha256._k[i] + w[i]) & 0xffffffff;
      final int s0 = Sha256._rotr(a, 2) ^ Sha256._rotr(a, 13) ^ Sha256._rotr(a, 22);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int temp2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }
    _h[0] = (_h[0] + a) & 0xffffffff;
    _h[1] = (_h[1] + b) & 0xffffffff;
    _h[2] = (_h[2] + c) & 0xffffffff;
    _h[3] = (_h[3] + d) & 0xffffffff;
    _h[4] = (_h[4] + e) & 0xffffffff;
    _h[5] = (_h[5] + f) & 0xffffffff;
    _h[6] = (_h[6] + g) & 0xffffffff;
    _h[7] = (_h[7] + h) & 0xffffffff;
  }
}
