import 'dart:convert';

/// 终端输出的最小 ANSI 解析：支持 SGR 前景色（30-37 / 90-97）、加粗、
/// 以及清屏序列（2J / H / 3J）。其它序列直接丢弃，不把转义字符渲染出来。
class MobileAnsiSegment {
  const MobileAnsiSegment(this.text, this.style);

  final String text;
  final MobileAnsiStyle style;
}

/// 终端文本的样式子集。
class MobileAnsiStyle {
  const MobileAnsiStyle({this.color, this.bold = false});

  /// 前景色（来自标准 ANSI 调色板的其中一项），null 表示默认前景。
  final int? color;
  final bool bold;

  static const MobileAnsiStyle plain = MobileAnsiStyle();
}

/// ANSI 标准 8 色前景 + 亮色（30-37 / 90-97 映射）。
const List<int> mobileAnsiPalette = <int>[
  0xFF1B1F22, // black
  0xFFE2564D, // red
  0xFF19B36B, // green
  0xFFE3A03C, // yellow
  0xFF4E8CE8, // blue
  0xFFB269D6, // magenta
  0xFF38B8C4, // cyan
  0xFFD7E6E4, // white
  0xFF5C686A, // bright black
  0xFFFF7A70, // bright red
  0xFF56D68D, // bright green
  0xFFF2C15C, // bright yellow
  0xFF7FB2FF, // bright blue
  0xFFD497F5, // bright magenta
  0xFF6FE0EA, // bright white/cyan
  0xFFFFFFFF, // bright white
];

/// 把一段可能含 ANSI 转义的终端输出切成带样式的片段。
///
/// [clearScreen] 会在遇到清屏序列时被置为 true，调用方据此清空已有行。
List<MobileAnsiSegment> parseAnsi(
  String raw, {
  required void Function() clearScreen,
}) {
  final List<MobileAnsiSegment> segments = <MobileAnsiSegment>[];
  final StringBuffer buffer = StringBuffer();
  MobileAnsiStyle style = MobileAnsiStyle.plain;

  void flush() {
    if (buffer.isEmpty) {
      return;
    }
    segments.add(MobileAnsiSegment(buffer.toString(), style));
    buffer.clear();
  }

  int index = 0;
  while (index < raw.length) {
    final String char = raw[index];
    if (char != '\u001b') {
      buffer.write(char);
      index += 1;
      continue;
    }
    // ESC [ ... finalByte
    if (index + 1 < raw.length && raw[index + 1] == '[') {
      int end = index + 2;
      while (end < raw.length) {
        final String code = raw.codeUnitAt(end) >= 0x40 ? raw[end] : '';
        if (code.isNotEmpty) {
          break;
        }
        end += 1;
      }
      if (end >= raw.length) {
        break;
      }
      final String finalByte = raw[end];
      final String params = raw.substring(index + 2, end);
      if (finalByte == 'J' || finalByte == 'H' || finalByte == 'h') {
        flush();
        clearScreen();
      } else if (finalByte == 'm') {
        flush();
        style = _applySgr(params, style);
      }
      index = end + 1;
      continue;
    }
    index += 1;
  }
  flush();
  return segments;
}

MobileAnsiStyle _applySgr(String params, MobileAnsiStyle current) {
  if (params.isEmpty) {
    return MobileAnsiStyle.plain;
  }
  List<int> codes;
  try {
    codes = params
        .split(';')
        .map((String part) => part.isEmpty ? 0 : int.parse(part))
        .toList();
  } on FormatException {
    return current;
  }
  int? color = current.color;
  bool bold = current.bold;
  for (final int code in codes) {
    if (code == 0) {
      color = null;
      bold = false;
    } else if (code == 1) {
      bold = true;
    } else if (code == 22) {
      bold = false;
    } else if (code >= 30 && code <= 37) {
      color = code - 30;
    } else if (code >= 90 && code <= 97) {
      color = code - 90 + 8;
    } else if (code == 39) {
      color = null;
    }
  }
  return MobileAnsiStyle(color: color, bold: bold);
}

/// 去掉所有 ANSI 转义，用于纯文本复制/断言。
String stripAnsi(String raw) {
  final StringBuffer out = StringBuffer();
  for (final MobileAnsiSegment segment in parseAnsi(raw, clearScreen: () {})) {
    out.write(segment.text);
  }
  return out.toString();
}

/// 解码被控端字节流（允许非 UTF-8 时用宽松模式）。
String decodeTerminalBytes(List<int> bytes) =>
    utf8.decode(bytes, allowMalformed: true);
