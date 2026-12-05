/// PobR 对等服务的协议常量与无依赖工具函数。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'errors.dart';
import 'models.dart';

/// 协议常量。字符串值和端口都是双端契约的一部分。
abstract final class PeerProtocol {
  /// /api/ping 里的 app 标识。
  static const String appName = 'pobr-peer';

  /// 服务端与客户端版本，同时出现在 X-Pobr-Server 响应头。
  static const String version = '0.0.110';

  /// 默认服务端口；被占用时从 defaultPort 起依次 +1。
  static const int defaultPort = 47995;

  /// 最多尝试多少个连续端口（47995..48034）。
  static const int maxPortAttempts = 40;

  /// UDP 广播发现端口。
  static const int beaconPort = 47996;

  /// 访问码长度（6 位数字）。
  static const int accessCodeLength = 6;

  /// 客户端携带访问码的请求头。
  static const String tokenHeader = 'X-Pobr-Token';

  /// 上传文件名请求头（percent-encoded UTF-8，避免非 ASCII 头问题）。
  static const String filenameHeader = 'X-Filename';

  /// 服务端标识响应头。
  static const String serverHeader = 'X-Pobr-Server';

  /// WebSocket 终端路径。
  static const String terminalPath = '/ws/terminal';

  /// HTTP API 前缀。
  static const String apiPrefix = '/api';

  /// 服务端标识头的值。
  static const String serverIdentity = 'pobr-peer/0.0.110';

  /// 心跳间隔（终端 WebSocket）。
  static const Duration defaultHeartbeatInterval = Duration(seconds: 20);

  /// 终端会话判定掉线的空闲时间（3 个心跳周期）。
  static const Duration defaultTerminalIdleTimeout = Duration(seconds: 75);

  /// 默认单次上传上限：4 GiB。
  static const int defaultMaxUploadBytes = 4 * 1024 * 1024 * 1024;

  /// 缩略图直通的单文件上限：8 MiB（服务端不做缩放，见 README）。
  static const int maxThumbnailBytes = 8 * 1024 * 1024;

  /// 缩略图允许的图片扩展名。
  static const List<String> imageExtensions = <String>[
    '.png',
    '.jpg',
    '.jpeg',
    '.gif',
    '.webp',
    '.bmp',
  ];

  /// 扩展名到 Content-Type。
  static const Map<String, String> contentTypeByExtension = <String, String>{
    '.png': 'image/png',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.gif': 'image/gif',
    '.webp': 'image/webp',
    '.bmp': 'image/bmp',
    '.txt': 'text/plain; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.html': 'text/html; charset=utf-8',
    '.pdf': 'application/pdf',
    '.zip': 'application/zip',
    '.mp4': 'video/mp4',
    '.mkv': 'video/x-matroska',
  };

  /// 生成 6 位访问码（首位非 0，方便显示成 6 位数字）。
  static String generateAccessCode({Random? random}) {
    final Random rng = random ?? Random.secure();
    final StringBuffer buffer = StringBuffer();
    buffer.write(1 + rng.nextInt(9));
    for (int i = 1; i < accessCodeLength; i++) {
      buffer.write(rng.nextInt(10));
    }
    return buffer.toString();
  }

  /// 是否刚好 6 位数字。
  static bool isAccessCode(String value) {
    return RegExp(r'^[0-9]{6}$').hasMatch(value);
  }

  /// 用户可能输入 "123 456" / "123-456"，统一成 6 位数字；不合法返回 null。
  static String? normalizeAccessCode(String raw) {
    final String digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != accessCodeLength) return null;
    return digits;
  }

  /// 常数时间字符串比较，避免通过响应时间猜测访问码。
  static bool constantTimeEquals(String a, String b) {
    final List<int> left = utf8.encode(a);
    final List<int> right = utf8.encode(b);
    int diff = left.length ^ right.length;
    final int length = left.length > right.length ? left.length : right.length;
    for (int i = 0; i < length; i++) {
      final int l = i < left.length ? left[i] : 0;
      final int r = i < right.length ? right[i] : 0;
      diff |= l ^ r;
    }
    return diff == 0;
  }

  /// 从请求头（或 WebSocket 查询参数）取 token。
  ///
  /// 支持三种写法：X-Pobr-Token 头、Authorization: Bearer xxx、?token=xxx。
  static String? extractToken(
    Map<String, String> headers, {
    Uri? uri,
  }) {
    final String? direct = _headerValue(headers, tokenHeader);
    if (direct != null && direct.isNotEmpty) return direct;
    final String? auth = _headerValue(headers, 'Authorization');
    if (auth != null && auth.isNotEmpty) {
      final String trimmed = auth.trim();
      if (trimmed.toLowerCase().startsWith('bearer ')) {
        return trimmed.substring(7).trim();
      }
      return trimmed;
    }
    if (uri != null) {
      final String? queryToken = uri.queryParameters['token'];
      if (queryToken != null && queryToken.isNotEmpty) return queryToken;
    }
    return null;
  }

  static String? _headerValue(Map<String, String> headers, String name) {
    final String lower = name.toLowerCase();
    for (final MapEntry<String, String> entry in headers.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  /// 文件名安全检查：拒绝路径分隔符、控制字符、Windows 保留名。
  static String sanitizeFileName(String raw) {
    final String name = raw.trim();
    if (name.isEmpty) {
      throw PeerBadRequestException('文件名不能为空');
    }
    if (name == '.' || name == '..') {
      throw PeerBadRequestException('文件名不能是 . 或 ..');
    }
    if (RegExp(r'[<>:"/\\|?*\x00-\x1F]').hasMatch(name)) {
      throw PeerBadRequestException('文件名包含非法字符：' + name);
    }
    if (name.endsWith('.') || name.endsWith(' ')) {
      throw PeerBadRequestException('文件名不能以点或空格结尾：' + name);
    }
    final String base =
        (name.contains('.') ? name.substring(0, name.indexOf('.')) : name)
            .toUpperCase();
    const Set<String> reserved = <String>{
      'CON',
      'PRN',
      'AUX',
      'NUL',
      'COM1',
      'COM2',
      'COM3',
      'COM4',
      'COM5',
      'COM6',
      'COM7',
      'COM8',
      'COM9',
      'LPT1',
      'LPT2',
      'LPT3',
      'LPT4',
      'LPT5',
      'LPT6',
      'LPT7',
      'LPT8',
      'LPT9',
    };
    if (reserved.contains(base)) {
      throw PeerBadRequestException('Windows 保留文件名：' + name);
    }
    return name;
  }

  /// 扩展名 -> Content-Type；未知返回 application/octet-stream。
  static String contentTypeFor(String fileName) {
    final int dot = fileName.lastIndexOf('.');
    if (dot < 0) return 'application/octet-stream';
    final String ext = fileName.substring(dot).toLowerCase();
    return contentTypeByExtension[ext] ?? 'application/octet-stream';
  }

  /// 是否是允许直通缩略图的图片。
  static bool isImageFileName(String fileName) {
    final int dot = fileName.lastIndexOf('.');
    if (dot < 0) return false;
    return imageExtensions.contains(fileName.substring(dot).toLowerCase());
  }

  /// 构造 API URL（path 必须以 / 开头）。
  static Uri apiUri(Uri baseUri, String path, {Map<String, String>? query}) {
    final Uri normalized = baseUri.replace(
      path: path,
      queryParameters: query == null || query.isEmpty ? null : query,
    );
    return normalized;
  }

  /// 构造终端 WebSocket URL。
  static Uri terminalUri(
    Uri baseUri, {
    required String token,
    PeerShell shell = PeerShell.powerShell,
    int cols = 120,
    int rows = 30,
  }) {
    return baseUri.replace(
      scheme: baseUri.scheme == 'https' ? 'wss' : 'ws',
      path: terminalPath,
      queryParameters: <String, String>{
        'token': token,
        'shell': shell.wireName,
        'cols': cols.toString(),
        'rows': rows.toString(),
      },
    );
  }

  /// 把 JSON 文本解析成对象；格式不对抛 PeerProtocolException。
  static Map<String, Object?> decodeJsonObject(String body, {String label = '响应'}) {
    if (body.trim().isEmpty) {
      throw PeerProtocolException(label + '为空');
    }
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException catch (error) {
      throw PeerProtocolException(label + '不是合法 JSON', cause: error);
    }
    if (decoded is Map<String, Object?>) return decoded;
    if (decoded is Map) {
      return decoded.map<String, Object?>(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>(key.toString(), value),
      );
    }
    throw PeerProtocolException(label + '不是 JSON 对象');
  }

  /// 统一响应 JSON 编码。
  static String encodeJson(Object? value) => jsonEncode(value);

  /// 规范化 UPnP 协议名（TCP/UDP）。
  static String normalizeTransportProtocol(String? value) {
    return (value ?? 'TCP').toUpperCase() == 'UDP' ? 'UDP' : 'TCP';
  }

  /// 路径是否明显是绝对路径（用于服务端给 UI 的提示）。
  static bool looksAbsolute(String path) {
    if (path.isEmpty) return false;
    if (Platform.isWindows) {
      return RegExp(r'^([A-Za-z]:[\\/]|\\\\)').hasMatch(path);
    }
    return path.startsWith('/');
  }
}
