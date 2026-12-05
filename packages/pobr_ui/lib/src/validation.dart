/// 校验用户输入的 IPv4 / IPv6 字面量（不接受主机名）。
bool isValidIpLiteral(String input) {
  final value = input.trim();
  if (value.isEmpty) return false;
  if (value.contains('.')) {
    return _isValidIpv4(value);
  }
  if (value.contains(':')) {
    return _isValidIpv6(value);
  }
  return false;
}

bool _isValidIpv4(String value) {
  final parts = value.split('.');
  if (parts.length != 4) return false;
  for (final part in parts) {
    if (part.isEmpty || part.length > 3) return false;
    if (!_digits.hasMatch(part)) return false;
    if (part.length > 1 && part.startsWith('0')) {
      // 允许 "0" 与 "10"，拒绝 "01" 这类歧义写法。
      return false;
    }
    final number = int.tryParse(part);
    if (number == null || number < 0 || number > 255) return false;
  }
  return true;
}

bool _isValidIpv6(String value) {
  if (!_hexColon.hasMatch(value)) return false;
  if (value.contains(':::')) return false;
  final pieces = value.split('::');
  if (pieces.length > 2) return false;
  final hasCompression = pieces.length == 2;
  final head = pieces[0];
  final tail = hasCompression ? pieces[1] : '';
  final headGroups = head.isEmpty ? const <String>[] : head.split(':');
  final tailGroups = tail.isEmpty ? const <String>[] : tail.split(':');

  if (!hasCompression) {
    if (headGroups.length != 8) return false;
  } else {
    if (headGroups.isEmpty && tailGroups.isEmpty) return true;
    if (headGroups.length + tailGroups.length >= 8) return false;
  }

  for (final group in <String>[...headGroups, ...tailGroups]) {
    if (group.isEmpty || group.length > 4) return false;
    if (!_hexGroup.hasMatch(group)) return false;
  }
  return true;
}

final RegExp _digits = RegExp('^[0-9]+\$');
final RegExp _hexGroup = RegExp('^[0-9a-fA-F]{1,4}\$');
final RegExp _hexColon = RegExp('^[0-9a-fA-F:]+\$');

/// 校验端口范围。
bool isValidPort(int? port) => port != null && port >= 1 && port <= 65535;

/// 规范化 IP 文本（去空格、IPv6 保留原文）。
String normalizeIp(String input) => input.trim();
