/// 主控端共用的 HTTP 传输层（带 token、超时与统一错误解析）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'errors.dart';
import 'protocol.dart';

/// 一个连到被控端的 HTTP 通道。
class PeerHttpTransport {
  PeerHttpTransport({
    required this.baseUri,
    required this.token,
    this.connectTimeout = const Duration(seconds: 8),
    HttpClient? httpClient,
  }) : _client = httpClient ?? HttpClient() {
    _client.connectionTimeout = connectTimeout;
    _client.userAgent = PeerProtocol.serverIdentity;
  }

  /// 被控端根地址，例如 http://192.168.1.10:47995。
  final Uri baseUri;

  /// 6 位访问码（或其它被接受的 token）。
  final String token;
  final Duration connectTimeout;
  final HttpClient _client;
  bool _closed = false;

  /// 是否已关闭。
  bool get isClosed => _closed;

  /// 底层 HttpClient（测试可以换成自定义实现）。
  HttpClient get rawClient => _client;

  /// 拼一个 API 地址；[path] 以 /api 开头。
  Uri uri(String path, [Map<String, String>? query]) {
    final String basePath =
        baseUri.path.endsWith('/') ? baseUri.path : baseUri.path + '/';
    final String relative = path.startsWith('/') ? path.substring(1) : path;
    return baseUri.replace(
      path: basePath + relative,
      queryParameters: query == null || query.isEmpty ? null : query,
    );
  }

  /// 打开请求并带上鉴权头。
  Future<HttpClientRequest> open(String method, Uri uri) async {
    if (_closed) {
      throw PeerConnectionException('PeerHttpTransport 已关闭', path: uri.path);
    }
    try {
      final HttpClientRequest request = await _client
          .openUrl(method, uri)
          .timeout(connectTimeout);
      addAuth(request);
      return request;
    } on TimeoutException catch (error) {
      throw PeerConnectionException(
        '连接超时：' + uri.toString(),
        cause: error,
        path: uri.path,
      );
    } on SocketException catch (error) {
      throw PeerConnectionException(
        '连接失败：' + error.message,
        cause: error,
        path: uri.path,
      );
    }
  }

  /// 写入鉴权头。
  void addAuth(HttpClientRequest request) {
    request.headers.set(PeerProtocol.tokenHeader, token);
    request.headers.set('Accept', 'application/json');
    request.headers.set(PeerProtocol.serverHeader, PeerProtocol.serverIdentity);
  }

  /// close() 并加超时。
  Future<HttpClientResponse> receive(HttpClientRequest request) async {
    try {
      final HttpClientResponse response = await request.close().timeout(
        connectTimeout,
      );
      return response;
    } on TimeoutException catch (error) {
      throw PeerConnectionException('等待响应超时', cause: error);
    } on SocketException catch (error) {
      throw PeerConnectionException('连接中断：' + error.message, cause: error);
    } on HttpException catch (error) {
      throw PeerConnectionException('HTTP 错误：' + error.message, cause: error);
    }
  }

  /// 读 JSON 对象；非 2xx 时解析错误响应并抛出。
  Future<Map<String, Object?>> readJsonObject(HttpClientResponse response) async {
    final String text = await response
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw errorFrom(response.statusCode, text);
    }
    if (text.trim().isEmpty) return const <String, Object?>{};
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (error) {
      throw PeerProtocolException('响应不是 JSON：' + text, cause: error);
    }
    if (decoded is Map) {
      return decoded.map<String, Object?>(
        (Object? key, Object? value) => MapEntry<String, Object?>(key.toString(), value),
      );
    }
    throw PeerProtocolException('响应不是 JSON 对象');
  }

  /// 读全部字节；非 2xx 时抛错。
  Future<List<int>> readBytes(HttpClientResponse response) async {
    final List<int> bytes = await _collect(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw errorFrom(
        response.statusCode,
        utf8.decode(bytes, allowMalformed: true),
      );
    }
    return bytes;
  }

  /// 把状态码 + 错误体转换成异常。
  PeerException errorFrom(int status, String body) {
    String code = PeerErrorCode.internal;
    String message = 'HTTP ' + status.toString();
    String? path;
    final String trimmed = body.trim();
    if (trimmed.startsWith('{')) {
      try {
        final Object? decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final Object? error = decoded['error'];
          if (error is Map) {
            final Object? rawCode = error['code'];
            final Object? rawMessage = error['message'];
            final Object? rawPath = error['path'];
            if (rawCode is String) code = rawCode;
            if (rawMessage is String) message = rawMessage;
            if (rawPath is String) path = rawPath;
          }
        }
      } on FormatException {
        message = trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed;
      }
    } else if (trimmed.isNotEmpty) {
      message = trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed;
    }
    if (status == 401) {
      return PeerAuthException(message);
    }
    return PeerHttpException(code, message, statusCode: status, path: path);
  }

  static Future<List<int>> _collect(Stream<List<int>> stream) async {
    final List<int> result = <int>[];
    await for (final List<int> chunk in stream) {
      result.addAll(chunk);
    }
    return result;
  }

  /// 关闭底层连接。
  void close() {
    if (_closed) return;
    _closed = true;
    _client.close(force: true);
  }
}
