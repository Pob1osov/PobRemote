/// Sunshine 的 `sunshine.conf` 是 `key = value` 纯文本，HTTP API
/// (`GET/POST /api/config`) 里所有值都以**字符串**传输（见 confighttp.cpp:1570-1589
/// 与 config.cpp:1020-1042 的 parse_config），因此这里集中放字符串 <-> 强类型的转换。
library;

/// sunshine.conf 中枚举值的统一抽象：`wire` 是写入文件的原文，`label` 是中文显示名。
abstract interface class ConfigEnum {
  /// 写回 `sunshine.conf` 的原始字面量（大小写与 Sunshine 源码中的比较值一致）。
  String get wire;

  /// 中文显示名，供 UI 下拉框使用。
  String get label;
}

/// 在枚举集合里按原文查值（大小写不敏感），未知值返回 `null`。
T? configEnumFrom<T extends ConfigEnum>(Iterable<T> values, Object? raw) {
  if (raw == null) return null;
  final String text = raw.toString().trim().toLowerCase();
  if (text.isEmpty) return null;
  for (final T value in values) {
    // 用不区分大小写比较：locale 的原文是 en_GB / zh_TW / pt_BR 这类混合大小写，
    // 而 Sunshine 文件名里同义写法大小写并不固定。
    if (value.wire.toLowerCase() == text) return value;
  }
  return null;
}

/// 解析布尔值。Sunshine 的 Web UI 写 `enabled` / `disabled`，
/// 而 config.cpp 的 bool_f 同时接受 `true` / `false`，旧版文件里还可能出现 0/1。
bool? parseConfigBool(Object? raw) {
  if (raw == null) return null;
  if (raw is bool) return raw;
  switch (raw.toString().trim().toLowerCase()) {
    case 'enabled':
    case 'true':
    case '1':
    case 'yes':
    case 'on':
      return true;
    case 'disabled':
    case 'false':
    case '0':
    case 'no':
    case 'off':
      return false;
  }
  return null;
}

/// 布尔值写回文件时统一用 Web UI 的写法，保证与网页控制台完全一致。
String formatConfigBool(bool value) => value ? 'enabled' : 'disabled';

/// 解析整数，兼容 `28`、`"28"`、`0xA0` 与前后空白。
int? parseIntValue(Object? raw) {
  if (raw == null) return null;
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  String text = raw.toString().trim();
  if (text.length >= 2 &&
      (text.startsWith('"') && text.endsWith('"') ||
          text.startsWith("'") && text.endsWith("'"))) {
    text = text.substring(1, text.length - 1).trim();
  }
  if (text.isEmpty) return null;
  if (text.startsWith('0x') || text.startsWith('0X')) {
    return int.tryParse(text.substring(2), radix: 16);
  }
  return int.tryParse(text);
}

/// 解析浮点数（键 `minimum_fps_target`、`key_repeat_frequency`）。
double? parseDoubleValue(Object? raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  final String text = raw.toString().trim();
  if (text.isEmpty) return null;
  return double.tryParse(text);
}

/// 去掉列表两端的方括号。Sunshine 的 list_*_f 会忽略开头的 `[`，
/// 但结尾的 `]` 需要自己剥掉（config.cpp:1395-1432）。
String _stripListBrackets(String text) {
  String out = text.trim();
  if (out.startsWith('[')) out = out.substring(1);
  if (out.endsWith(']')) out = out.substring(0, out.length - 1);
  return out;
}

/// 解析列表类字符串。兼容 `[a,b]`、`a,b`（`csrf_allowed_origins` 就是纯逗号分隔）
/// 以及空串。空串返回空列表。
List<String> parseStringList(Object? raw) {
  if (raw == null) return <String>[];
  final String body = _stripListBrackets(raw.toString());
  return body
      .split(',')
      .map((String e) => e.trim())
      .where((String e) => e.isNotEmpty)
      .toList(growable: false);
}

/// 写出带方括号的字符串列表（如 `[1280x720,1920x1080]`）。
String formatStringList(Iterable<String> values) =>
    '[' + values.join(',') + ']';

/// 写出纯逗号分隔的列表（`csrf_allowed_origins` 的格式，不能带方括号）。
String formatCommaList(Iterable<String> values) => values.join(',');

/// 解析整数列表，兼容 `[0x10,0xA0]` 这种十六进制写法（键 `keybindings`、`fps`）。
List<int>? parseIntList(Object? raw) {
  if (raw == null) return null;
  final List<String> parts = parseStringList(raw);
  if (parts.isEmpty) return <int>[];
  final List<int> out = <int>[];
  for (final String part in parts) {
    final int? value = parseIntValue(part);
    if (value == null) return null;
    out.add(value);
  }
  return out;
}

/// 写出十进制整数列表（`fps = [60,90,120]`）。
String formatIntList(Iterable<int> values) => '[' + values.join(',') + ']';

/// 写出十六进制整数列表，与网页控制台默认值 `[0x10,0xA0,...]` 保持一致。
String formatHexIntList(Iterable<int> values) => '[' +
    values.map((int v) => '0x' + v.toRadixString(16).toUpperCase()).join(',') +
    ']';

/// 去掉首尾空白，空则返回 `null`（仅对可选字符串键使用）。
String? trimToNull(String? value) {
  if (value == null) return null;
  final String trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
