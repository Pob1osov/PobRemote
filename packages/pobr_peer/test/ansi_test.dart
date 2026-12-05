import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

void main() {
  group('AnsiParser', () {
    test('纯文本原样输出', () {
      final AnsiParser parser = AnsiParser();
      final List<AnsiSpan> spans = parser.feed('hello world');
      expect(spans.length, 1);
      expect(spans.single.text, 'hello world');
      expect(spans.single.style.foreground, isNull);
    });

    test('解析基本前景色与重置', () {
      final AnsiParser parser = AnsiParser();
      final List<AnsiSpan> spans = parser.feed('a\x1b[31mred\x1b[0mnormal');
      expect(spans.length, 3);
      expect(spans[0].text, 'a');
      expect(spans[1].text, 'red');
      expect(spans[1].style.foreground, ansiBasicColors[1]);
      expect(spans[2].text, 'normal');
      expect(spans[2].style.foreground, isNull);
    });

    test('支持 256 色与 truecolor 扩展', () {
      final AnsiParser parser = AnsiParser();
      final List<AnsiSpan> spans =
          parser.feed('\x1b[38;5;196mX\x1b[48;2;1;2;3mY');
      expect(spans[0].style.foreground, ansi256Palette()[196]);
      final int background = spans[1].style.background!;
      expect((background >> 16) & 0xff, 1);
      expect((background >> 8) & 0xff, 2);
      expect(background & 0xff, 3);
    });

    test('样式跨分片保留，未完成转义序列被缓存', () {
      final AnsiParser parser = AnsiParser();
      expect(parser.feed('\x1b[3').isEmpty, isTrue);
      final List<AnsiSpan> spans = parser.feed('1mred');
      expect(spans.single.text, 'red');
      expect(spans.single.style.foreground, ansiBasicColors[1]);
    });

    test('丢弃非 SGR 的 CSI 序列', () {
      final AnsiParser parser = AnsiParser();
      final List<AnsiSpan> spans =
          parser.feed('a\x1b[2Kb\x1b[1;1Hc');
      expect(spans.map((AnsiSpan s) => s.text).join(), 'abc');
    });

    test('strip 去掉所有转义', () {
      expect(AnsiParser.strip('\x1b[32mok\x1b[0m!'), 'ok!');
    });
  });

  group('ProgressThrottle', () {
    test('按时间间隔节流', () async {
      final ProgressThrottle throttle =
          ProgressThrottle(interval: const Duration(milliseconds: 40));
      expect(throttle.shouldReport(0, force: true), isTrue);
      expect(throttle.shouldReport(0), isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(throttle.shouldReport(10), isTrue);
      expect(throttle.shouldReport(10), isFalse);
    });

    test('百分比与字节格式', () {
      expect(ProgressThrottle.percent(50, 200), 25);
      expect(ProgressThrottle.percent(1, 0), isNull);
      expect(ProgressThrottle.percent(999, 100), 100);
      expect(ProgressThrottle.formatBytes(0), '0 B');
      expect(ProgressThrottle.formatBytes(1536), contains('KB'));
      expect(ProgressThrottle.formatBytes(2 * 1024 * 1024), contains('MB'));
    });
  });
}
