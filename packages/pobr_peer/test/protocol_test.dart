import 'dart:math';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

void main() {
  group('访问码', () {
    test('生成 6 位数字且首位非 0', () {
      final Random random = Random(7);
      for (int i = 0; i < 200; i++) {
        final String code = PeerProtocol.generateAccessCode(random: random);
        expect(code.length, 6);
        expect(PeerProtocol.isAccessCode(code), isTrue, reason: code);
        expect(code.startsWith('0'), isFalse);
      }
    });

    test('normalizeAccessCode 接受空格与连字符', () {
      expect(PeerProtocol.normalizeAccessCode('123 456'), '123456');
      expect(PeerProtocol.normalizeAccessCode('123-456'), '123456');
      expect(PeerProtocol.normalizeAccessCode(' 123456 '), '123456');
      expect(PeerProtocol.normalizeAccessCode('12345'), isNull);
      expect(PeerProtocol.normalizeAccessCode('abcdef'), isNull);
    });

    test('constantTimeEquals 区分长度与内容', () {
      expect(PeerProtocol.constantTimeEquals('123456', '123456'), isTrue);
      expect(PeerProtocol.constantTimeEquals('123456', '123457'), isFalse);
      expect(PeerProtocol.constantTimeEquals('123456', '1234567'), isFalse);
      expect(PeerProtocol.constantTimeEquals('', ''), isTrue);
    });
  });

  group('token 提取', () {
    test('优先 X-Pobr-Token 头', () {
      expect(
        PeerProtocol.extractToken(<String, String>{
          'x-pobr-token': 'abc',
          'Authorization': 'Bearer def',
        }),
        'abc',
      );
    });

    test('Authorization: Bearer', () {
      expect(
        PeerProtocol.extractToken(<String, String>{
          'Authorization': 'Bearer def',
        }),
        'def',
      );
    });

    test('查询参数兜底', () {
      expect(
        PeerProtocol.extractToken(
          <String, String>{},
          uri: Uri.parse('http://127.0.0.1:47995/ws/terminal?token=xyz'),
        ),
        'xyz',
      );
    });

    test('没有任何 token 返回 null', () {
      expect(PeerProtocol.extractToken(<String, String>{}), isNull);
    });
  });

  group('文件名清洗', () {
    test('普通文件名原样返回', () {
      expect(PeerProtocol.sanitizeFileName('hello world.txt'), 'hello world.txt');
      expect(PeerProtocol.sanitizeFileName('  报告-2026.pdf '), '报告-2026.pdf');
    });

    test('拒绝路径分隔符、非法字符与保留名', () {
      for (final String bad in <String>[
        '../x.txt',
        'a/b.txt',
        'a\\b.txt',
        'a:b.txt',
        'a*b.txt',
        'a?.txt',
        'a|.txt',
        'a<b.txt',
        'a"b.txt',
        'a.txt:stream',
        'trailing.',
        'CON',
        'con.txt',
        'NUL',
        'COM1.log',
      ]) {
        expect(
          () => PeerProtocol.sanitizeFileName(bad),
          throwsA(isA<PeerBadRequestException>()),
          reason: bad,
        );
      }
    });

    test('拒绝空名与 . / ..', () {
      for (final String bad in <String>['', '   ', '.', '..']) {
        expect(
          () => PeerProtocol.sanitizeFileName(bad),
          throwsA(isA<PeerBadRequestException>()),
          reason: bad,
        );
      }
    });
  });

  group('URL 与 Content-Type', () {
    test('apiUri 拼接', () {
      final Uri uri = PeerProtocol.apiUri(
        Uri.parse('http://127.0.0.1:47995'),
        '/api/fs/list',
        query: <String, String>{'path': 'a b'},
      );
      expect(uri.toString(), 'http://127.0.0.1:47995/api/fs/list?path=a+b');
    });

    test('terminalUri 使用 ws 并带 token/shell', () {
      final Uri uri = PeerProtocol.terminalUri(
        Uri.parse('http://192.168.1.8:47995'),
        token: '123456',
        shell: PeerShell.cmd,
        cols: 100,
        rows: 40,
      );
      expect(uri.scheme, 'ws');
      expect(uri.path, '/ws/terminal');
      expect(uri.queryParameters['token'], '123456');
      expect(uri.queryParameters['shell'], 'cmd');
      expect(uri.queryParameters['cols'], '100');
      expect(uri.queryParameters['rows'], '40');
    });

    test('contentTypeFor 常见扩展名', () {
      expect(PeerProtocol.contentTypeFor('a.PNG'), 'image/png');
      expect(PeerProtocol.contentTypeFor('a.txt'), 'text/plain; charset=utf-8');
      expect(PeerProtocol.contentTypeFor('a.unknown'), 'application/octet-stream');
      expect(PeerProtocol.contentTypeFor('noext'), 'application/octet-stream');
      expect(PeerProtocol.isImageFileName('x.JPG'), isTrue);
      expect(PeerProtocol.isImageFileName('x.exe'), isFalse);
    });
  });

  group('JSON 封装', () {
    test('decodeJsonObject 接受对象并拒绝数组', () {
      expect(PeerProtocol.decodeJsonObject('{"a":1}'), <String, Object?>{'a': 1});
      expect(
        () => PeerProtocol.decodeJsonObject('[1,2]'),
        throwsA(isA<PeerProtocolException>()),
      );
      expect(
        () => PeerProtocol.decodeJsonObject('not json'),
        throwsA(isA<PeerProtocolException>()),
      );
    });
  });
}
