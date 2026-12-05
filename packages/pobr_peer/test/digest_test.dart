import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

void main() {
  group('Sha256 已知向量', () {
    test('空输入', () {
      expect(
        Sha256.hex(const <int>[]),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
    });

    test('abc', () {
      expect(
        Sha256.hexOfString('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('The quick brown fox jumps over the lazy dog', () {
      expect(
        Sha256.hexOfString('The quick brown fox jumps over the lazy dog'),
        'd7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592',
      );
    });

    test('448 位消息（两块边界）', () {
      expect(
        Sha256.hexOfString('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });
  });

  group('Sha256 增量计算', () {
    test('按各种分片大小结果一致', () {
      final Random random = Random(42);
      final Uint8List data = Uint8List.fromList(
        List<int>.generate(3000, (int i) => random.nextInt(256)),
      );
      final String expected = Sha256.hex(data);
      for (final int chunk in <int>[1, 7, 63, 64, 65, 997, 3000]) {
        final Sha256Streaming streaming = Sha256.streaming();
        for (int offset = 0; offset < data.length; offset += chunk) {
          final int end =
              offset + chunk > data.length ? data.length : offset + chunk;
          streaming.add(data.sublist(offset, end));
        }
        expect(streaming.closeHex(), expected, reason: 'chunk=' + chunk.toString());
      }
    });

    test('UTF-8 中文', () {
      final String text = 'PobR 对等服务';
      expect(Sha256.hexOfString(text), Sha256.hex(utf8.encode(text)));
    });
  });
}
