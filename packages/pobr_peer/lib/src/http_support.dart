/// 服务端 HTTP 小工具：JSON 响应、错误响应、参数读取。
library;

import 'dart:convert';
import 'dart:io';

import 'errors.dart';
import 'protocol.dart';

/// JSON 请求体上限（上传文件不走 JSON）。
const int maxJsonBodyBytes = 1 * 1024 * 1024;

/// 写 JSON 响应：成功直接返回模型 JSON；失败用 PeerException.toJson()。
Future<void> writeJson(
  HttpResponse response,
  int status,
  Object? payload,
) async {
  final String body = jsonEncode(payload);
  final List<int> bytes = utf8.encode(body);
  response.statusCode = status;
  response.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
  response.headers.set(PeerProtocol.serverHeader, PeerProtocol.serverIdentity);
  response.headers.set('Cache-Control', 'no-store');
  response.contentLength = bytes.length;
  response.add(bytes);
  await response.close();
}

/// 写错误响应；非 4xx/5xx 的错误码统一按 500 返回（服务端不能返回 0）。
Future<void> writeError(HttpResponse response, PeerException error) async {
  int status = error.statusCode;
  if (status < 400 || status > 599) status = HttpStatus.internalServerError;
  await writeJson(response, status, error.toJson());
}

/// 请求头转成大小写不敏感查找用的 Map。
Map<String, String> requestHeaders(HttpRequest request) {
  final Map<String, String> result = <String, String>{};
  request.headers.forEach((String name, List<String> values) {
    result[name] = values.isEmpty ? '' : values.join(', ');
  });
  return result;
}

/// 必填查询参数。
String queryParam(HttpRequest request, String name) {
  final List<String>? values = request.uri.queryParametersAll[name];
  if (values == null || values.isEmpty) {
    throw PeerBadRequestException('缺少查询参数 ' + name);
  }
  return values.last;
}

/// 可选查询参数；没给返回 null。
String? optionalQueryParam(HttpRequest request, String name) {
  final List<String>? values = request.uri.queryParametersAll[name];
  if (values == null || values.isEmpty) return null;
  return values.last;
}

/// 布尔查询参数，接受 1/0/true/false/yes/no，默认 [fallback]。
bool boolParam(HttpRequest request, String name, {bool fallback = false}) {
  final String? raw = optionalQueryParam(request, name);
  if (raw == null || raw.isEmpty) return fallback;
  switch (raw.toLowerCase()) {
    case '1':
    case 'true':
    case 'yes':
    case 'on':
      return true;
    case '0':
    case 'false':
    case 'no':
    case 'off':
      return false;
    default:
      throw PeerBadRequestException('参数 ' + name + ' 不是布尔值：' + raw);
  }
}

/// 整数查询参数。
int? intParam(HttpRequest request, String name) {
  final String? raw = optionalQueryParam(request, name);
  if (raw == null || raw.trim().isEmpty) return null;
  final int? value = int.tryParse(raw.trim());
  if (value == null) {
    throw PeerBadRequestException('参数 ' + name + ' 不是整数：' + raw);
  }
  return value;
}

/// 读取并解析 JSON 请求体；空体返回空 Map。
Future<Map<String, Object?>> readJsonBody(HttpRequest request) async {
  final int declared = request.contentLength;
  if (declared > maxJsonBodyBytes) {
    throw PeerPayloadTooLargeException('JSON 请求体超过 ' + maxJsonBodyBytes.toString() + ' 字节');
  }
  final List<int> bytes = <int>[];
  await for (final List<int> chunk in request) {
    bytes.addAll(chunk);
    if (bytes.length > maxJsonBodyBytes) {
      throw PeerPayloadTooLargeException('JSON 请求体超过 ' + maxJsonBodyBytes.toString() + ' 字节');
    }
  }
  if (bytes.isEmpty) return <String, Object?>{};
  return PeerProtocol.decodeJsonObject(utf8.decode(bytes), label: '请求体');
}

/// 丢弃请求体，避免客户端写一半导致连接卡住。
Future<void> drainRequest(HttpRequest request) async {
  try {
    await request.drain<void>();
  } on Object {
    // 客户端断开时 drain 可能抛错，忽略即可。
  }
}
