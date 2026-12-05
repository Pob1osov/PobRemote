/// 极简 ANSI 转义解析：把终端输出切成带样式的片段。
///
/// 只做 SGR（颜色/粗体/下划线）解析，其它 CSI/OSC 序列直接丢弃；
/// 不做光标定位、清屏或任何终端模拟（UI 用等宽文本渲染即可）。
library;

import 'dart:math';

/// 一段文本的样式。
class AnsiStyle {
  const AnsiStyle({
    this.foreground,
    this.background,
    this.bold = false,
    this.dim = false,
    this.italic = false,
    this.underline = false,
    this.inverse = false,
  });

  /// ARGB 前景色；null 表示默认色。
  final int? foreground;

  /// ARGB 背景色；null 表示默认色。
  final int? background;
  final bool bold;
  final bool dim;
  final bool italic;
  final bool underline;
  final bool inverse;

  static const AnsiStyle none = AnsiStyle();

  AnsiStyle copyWith({
    int? foreground,
    int? background,
    bool? bold,
    bool? dim,
    bool? italic,
    bool? underline,
    bool? inverse,
    bool clearForeground = false,
    bool clearBackground = false,
  }) {
    return AnsiStyle(
      foreground: clearForeground ? null : (foreground ?? this.foreground),
      background: clearBackground ? null : (background ?? this.background),
      bold: bold ?? this.bold,
      dim: dim ?? this.dim,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      inverse: inverse ?? this.inverse,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AnsiStyle &&
        other.foreground == foreground &&
        other.background == background &&
        other.bold == bold &&
        other.dim == dim &&
        other.italic == italic &&
        other.underline == underline &&
        other.inverse == inverse;
  }

  @override
  int get hashCode => Object.hash(
    foreground,
    background,
    bold,
    dim,
    italic,
    underline,
    inverse,
  );

  @override
  String toString() => 'AnsiStyle(fg=' +
      foreground.toString() +
      ', bold=' +
      bold.toString() +
      ')';
}

/// 带样式的文本片段。
class AnsiSpan {
  const AnsiSpan(this.text, this.style);

  final String text;
  final AnsiStyle style;

  @override
  String toString() => 'AnsiSpan(' + text.length.toString() + ' chars)';
}

/// 标准 16 色（xterm 调色板，ARGB）。
const List<int> ansiBasicColors = <int>[
  0xFF000000,
  0xFFCD3131,
  0xFF0DBC79,
  0xFFE5E510,
  0xFF2472C8,
  0xFFBC3FBC,
  0xFF11A8CD,
  0xFFE5E5E5,
  0xFF666666,
  0xFFF14C4C,
  0xFF23D18B,
  0xFFF5F543,
  0xFF3B8EEA,
  0xFFD670D6,
  0xFF29B8DB,
  0xFFFFFFFF,
];

/// 256 色调色板（ARGB）。
List<int> ansi256Palette() {
  final List<int> palette = List<int>.filled(256, 0xFFFFFFFF);
  for (int i = 0; i < 16; i++) {
    palette[i] = ansiBasicColors[i];
  }
  const List<int> steps = <int>[0, 95, 135, 175, 215, 255];
  int index = 16;
  for (int r = 0; r < 6; r++) {
    for (int g = 0; g < 6; g++) {
      for (int b = 0; b < 6; b++) {
        palette[index] = 0xFF000000 |
            (steps[r] << 16) |
            (steps[g] << 8) |
            steps[b];
        index++;
      }
    }
  }
  for (int i = 0; i < 24; i++) {
    final int level = 8 + i * 10;
    palette[index] = 0xFF000000 | (level << 16) | (level << 8) | level;
    index++;
  }
  return palette;
}

/// 有状态的 ANSI 解析器：可以按网络分片喂入，样式跨分片保留。
class AnsiParser {
  AnsiParser({AnsiStyle initial = AnsiStyle.none}) : _style = initial;

  AnsiStyle _style;
  String _pending = '';
  static final List<int> _palette = ansi256Palette();

  /// 当前样式。
  AnsiStyle get style => _style;

  /// 喂入一段文本，返回可渲染的片段。
  List<AnsiSpan> feed(String chunk) {
    if (chunk.isEmpty) return const <AnsiSpan>[];
    final String text = _pending + chunk;
    _pending = '';
    final List<AnsiSpan> spans = <AnsiSpan>[];
    final StringBuffer buffer = StringBuffer();
    int index = 0;
    void flush() {
      if (buffer.isEmpty) return;
      spans.add(AnsiSpan(buffer.toString(), _style));
      buffer.clear();
    }

    while (index < text.length) {
      final int escape = text.indexOf('\u001b', index);
      if (escape < 0) {
        buffer.write(text.substring(index));
        break;
      }
      if (escape > index) buffer.write(text.substring(index, escape));
      final int next = escape + 1;
      if (next >= text.length) {
        _pending = text.substring(escape);
        break;
      }
      final String kind = text[next];
      if (kind == '[') {
        final int end = _findCsiEnd(text, next + 1);
        if (end < 0) {
          _pending = text.substring(escape);
          break;
        }
        final String sequence = text.substring(next + 1, end);
        final String terminator = text[end];
        if (terminator == 'm') {
          flush();
          _applySgr(sequence);
        }
        // 其它 CSI（光标、清屏）丢弃。
        index = end + 1;
        continue;
      }
      if (kind == ']') {
        // OSC：以 BEL 或 ST 结束。
        final int bel = text.indexOf('\u0007', next + 1);
        final int st = text.indexOf('\u001b\\', next + 1);
        int end = -1;
        int width = 1;
        if (bel >= 0 && (st < 0 || bel < st)) {
          end = bel;
          width = 1;
        } else if (st >= 0) {
          end = st;
          width = 2;
        }
        if (end < 0) {
          _pending = text.substring(escape);
          break;
        }
        index = end + width;
        continue;
      }
      // 其它 2 字节转义（ESC ( B 等）：
      if (next + 1 >= text.length) {
        _pending = text.substring(escape);
        break;
      }
      index = next + 2;
    }
    flush();
    return spans;
  }

  /// 仅去掉转义序列，保留纯文本（用于复制/日志）。
  static String strip(String text) {
    return text
        .replaceAll(RegExp('\u001b\\[[0-9;?]*[A-Za-z]'), '')
        .replaceAll(RegExp('\u001b\\][^\u0007]*\u0007'), '')
        .replaceAll('\u001b', '');
  }

  static int _findCsiEnd(String text, int from) {
    for (int i = from; i < text.length; i++) {
      final int code = text.codeUnitAt(i);
      if (code >= 0x40 && code <= 0x7E) return i;
    }
    return -1;
  }

  void _applySgr(String sequence) {
    if (sequence.isEmpty) {
      _style = AnsiStyle.none;
      return;
    }
    final List<String> parts = sequence
        .replaceAll('?', '')
        .split(';');
    final List<int> codes = <int>[];
    for (final String part in parts) {
      if (part.isEmpty) {
        continue;
      }
      final int? value = int.tryParse(part);
      if (value == null) return;
      codes.add(value);
    }
    if (codes.isEmpty) {
      _style = AnsiStyle.none;
      return;
    }
    for (int i = 0; i < codes.length; i++) {
      final int code = codes[i];
      if (code == 0) {
        _style = AnsiStyle.none;
      } else if (code == 1) {
        _style = _style.copyWith(bold: true);
      } else if (code == 2) {
        _style = _style.copyWith(dim: true);
      } else if (code == 3) {
        _style = _style.copyWith(italic: true);
      } else if (code == 4) {
        _style = _style.copyWith(underline: true);
      } else if (code == 7) {
        _style = _style.copyWith(inverse: true);
      } else if (code == 21 || code == 22) {
        _style = _style.copyWith(bold: false, dim: false);
      } else if (code == 23) {
        _style = _style.copyWith(italic: false);
      } else if (code == 24) {
        _style = _style.copyWith(underline: false);
      } else if (code == 27) {
        _style = _style.copyWith(inverse: false);
      } else if (code >= 30 && code <= 37) {
        _style = _style.copyWith(foreground: ansiBasicColors[code - 30]);
      } else if (code == 39) {
        _style = _style.copyWith(clearForeground: true);
      } else if (code >= 40 && code <= 47) {
        _style = _style.copyWith(background: ansiBasicColors[code - 40]);
      } else if (code == 49) {
        _style = _style.copyWith(clearBackground: true);
      } else if (code >= 90 && code <= 97) {
        _style = _style.copyWith(foreground: ansiBasicColors[code - 90 + 8]);
      } else if (code >= 100 && code <= 107) {
        _style = _style.copyWith(background: ansiBasicColors[code - 100 + 8]);
      } else if (code == 38 || code == 48) {
        final bool foreground = code == 38;
        final int? color = _readExtendedColor(codes, i);
        if (color != null) {
          _style = foreground
              ? _style.copyWith(foreground: color)
              : _style.copyWith(background: color);
        }
        // 跳过一个或四个参数。
        if (i + 1 < codes.length) {
          if (codes[i + 1] == 5) {
            i += 2;
          } else if (codes[i + 1] == 2) {
            i += 4;
          }
        }
      }
    }
  }

  int? _readExtendedColor(List<int> codes, int index) {
    if (index + 1 >= codes.length) return null;
    final int mode = codes[index + 1];
    if (mode == 5) {
      if (index + 2 >= codes.length) return null;
      final int slot = codes[index + 2];
      if (slot < 0 || slot > 255) return null;
      return _palette[slot];
    }
    if (mode == 2) {
      if (index + 4 >= codes.length) return null;
      final int r = codes[index + 2].clamp(0, 255);
      final int g = codes[index + 3].clamp(0, 255);
      final int b = codes[index + 4].clamp(0, 255);
      return 0xFF000000 | (r << 16) | (g << 8) | b;
    }
    return null;
  }

  /// 当前调色板（测试/UI 用）。
  static List<int> get palette => List<int>.unmodifiable(_palette);
}

/// 简单的进度节流器：避免每个 64KB 分片都刷新 UI。
class ProgressThrottle {
  ProgressThrottle({this.interval = const Duration(milliseconds: 100)});

  final Duration interval;
  DateTime? _last;
  int _lastValue = -1;

  /// 是否应该回调（[force] 为 true 时总是回调）。
  bool shouldReport(int value, {bool force = false}) {
    if (force) {
      _last = DateTime.now();
      _lastValue = value;
      return true;
    }
    final DateTime now = DateTime.now();
    if (_last == null || now.difference(_last!) >= interval) {
      _last = now;
      _lastValue = value;
      return true;
    }
    return false;
  }

  /// 最后一次上报的值。
  int get lastValue => _lastValue;

  /// 百分比（0-100），未知总数时返回 null。
  static int? percent(int transferred, int? total) {
    if (total == null || total <= 0) return null;
    return ((transferred / total) * 100).clamp(0, 100).round();
  }

  /// 人类可读的字节数。
  static String formatBytes(int bytes) {
    if (bytes < 1024) return bytes.toString() + ' B';
    const List<String> units = <String>['KB', 'MB', 'GB', 'TB'];
    double value = bytes.toDouble();
    int unit = -1;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    final int decimals = value >= 100 ? 0 : (value >= 10 ? 1 : 2);
    return value.toStringAsFixed(decimals) + ' ' + units[unit];
  }

  /// 从字节里挑一个比例用于单元测试。
  static double ratio(int transferred, int total) {
    if (total <= 0) return 0;
    return min(1, max(0, transferred / total));
  }
}
