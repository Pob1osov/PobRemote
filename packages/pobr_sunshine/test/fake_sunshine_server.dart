import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 假服务器记录的一条请求。
class RecordedRequest {
  RecordedRequest({
    required this.method,
    required this.path,
    required this.contentType,
    required this.authorization,
    required this.body,
    required this.headers,
  });

  /// HTTP 方法（GET/POST/DELETE）。
  final String method;

  /// 请求路径（不含查询串）。
  final String path;

  /// Content-Type 的 mimeType（如 application/json）。
  final String? contentType;

  /// Authorization 头原文。
  final String? authorization;

  /// 请求体原文。
  final String body;

  /// 全部请求头（名字转小写）。
  final Map<String, String> headers;

  /// 请求体解析出的 JSON 对象；空体或非对象返回 null。
  Map<String, dynamic>? get json {
    final String trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    final Object? decoded = jsonDecode(trimmed);
    if (decoded is Map<String, dynamic>) return decoded;
    return null;
  }

  @override
  String toString() => method + ' ' + path;
}

/// 按 confighttp.cpp 的真实行为实现的最小 Sunshine HTTP 假服务器。
///
/// 只实现本包用到的端点，但路由、鉴权、Content-Type 校验、响应 JSON 结构
/// 都与源码一致：
/// * Basic Auth 失败 -> 401 + WWW-Authenticate + {"status_code":401,...}
///   （confighttp.cpp:604-623、648-689）；
/// * 带体的 POST/DELETE 必须是 application/json，否则 400
///   Content type mismatch（confighttp.cpp:737-761）；
/// * POST /api/config 是整体覆盖语义（confighttp.cpp:1624-1662）；
/// * GET /api/apps 返回整个 apps.json（含 env，confighttp.cpp:1084-1135）。
class FakeSunshine {
  FakeSunshine({this.username = 'admin', this.password = 'secret'});

  /// 谎报的平台名（真实响应里是 SUNSHINE_PLATFORM）。
  static const String platform = 'windows';

  /// 谎报的版本号。
  static const String version = 'v2026.1031.121458.墨鱼';

  /// 期望的用户名。
  final String username;

  /// 期望的密码。
  final String password;

  /// 按到达顺序记录的全部请求。
  final List<RecordedRequest> requests = <RecordedRequest>[];

  /// sunshine.conf 的键值；GET /api/config 会平铺进响应。
  Map<String, String> config = <String, String>{};

  /// apps.json 的顶层 env。
  Map<String, dynamic> env = <String, dynamic>{};

  /// apps.json 的 apps 数组。
  List<Map<String, dynamic>> apps = <Map<String, dynamic>>[];

  /// GET /api/clients/list 返回的 named_certs。
  List<Map<String, dynamic>> clients = <Map<String, dynamic>>[];

  /// GET /api/pin 返回的等待配对列表。
  List<Map<String, dynamic>> pairings = <Map<String, dynamic>>[];

  /// POST /api/pin 的 status 值；false 模拟 PIN 错误或超时。
  bool pinResult = true;

  /// 非空时 GET /api/pin 直接返回这个状态码 + 空响应体。
  ///
  /// 用来模拟只注册了 POST /api/pin 的精简分支：本机实测的墨鱼版对
  /// GET 返回 444（Underow 的“没有注册处理器”），响应体为空。
  int? pinListStatus;

  /// GET /api/pin 返回 200 但响应体为空（模拟代理拦截或错误实现）。
  bool pinListEmptyBody = false;

  /// 非空时 GET /api/pin 原样返回这段文本（200，text/plain），
  /// 用来模拟命中了网页而不是 API。
  String? pinListBody;

  /// 不带 `pairing_id` 的 POST /api/pin 返回的 status 值（字符串形式）。
  ///
  /// 精简分支只用 `name` + `pin` 提交，没有匹配的配对会话时返回
  /// `{"status":"false"}`，成功时返回 `{"status":"true"}`。
  String pinByNameResult = 'true';

  /// 非空时精简分支的 POST /api/pin 直接返回该状态码 + 空响应体。
  int? pinByNameStatus;

  /// 非空时精简分支的 POST /api/pin 原样返回这段文本（200，text/plain）。
  String? pinByNameRawBody;

  /// POST /api/restart 时直接断开连接（模拟服务端来不及回复）。
  bool destroyOnRestart = false;

  /// 模拟“还没有设置账号”：GET /api/config 返回 307 -> /welcome 且无响应体。
  /// 真实实例上未初始化账号时就是这样（源码注释写 302，实测 307）。
  bool redirectToWelcome = false;

  /// 模拟 200 但响应体为空（代理拦截/错误实现），客户端不应静默当成空配置。
  bool emptyConfigResponse = false;

  /// 让 /api/pin 的 status 用字符串 'true'/'false' 返回。
  /// 本机实测的 Sunshine 分支把 status 序列化成字符串，上游源码是 JSON bool。
  bool pinStatusAsString = false;

  /// 最近一次 POST /api/config 提交后落盘的键值。
  Map<String, String>? savedConfig;

  /// 需要 application/json 的端点（confighttp.cpp 里调用 check_content_type 的）。
  static const Set<String> jsonEndpoints = <String>{
    '/api/config',
    '/api/apps',
    '/api/pin',
    '/api/clients/unpair',
    '/api/clients/update',
  };

  HttpServer? _server;

  /// 监听端口。
  int get port => _server?.port ?? 0;

  /// 供 SunshineClient 使用的地址。
  String get baseUrl => 'http://127.0.0.1:' + port.toString();

  /// 启动服务器（随机空闲端口，仅回环）。
  Future<void> start() async {
    final HttpServer server =
        await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen(
      (HttpRequest request) {
        _handle(request).catchError((Object error) {});
      },
      onError: (Object error) {},
    );
  }

  /// 关闭服务器。
  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  /// 已发生请求的 METHOD /path 序列。
  List<String> get sequence =>
      requests.map((RecordedRequest r) => r.toString()).toList();

  /// 清空请求记录。
  void clearRequests() => requests.clear();

  Future<void> _handle(HttpRequest request) async {
    final String body = await utf8.decoder.bind(request).join();
    final Map<String, String> headers = <String, String>{};
    request.headers.forEach((String name, List<String> values) {
      headers[name.toLowerCase()] = values.join(', ');
    });
    requests.add(RecordedRequest(
      method: request.method,
      path: request.uri.path,
      contentType: request.headers.contentType?.mimeType,
      authorization: request.headers.value(HttpHeaders.authorizationHeader),
      body: body,
      headers: headers,
    ));

    final String path = request.uri.path;
    final String method = request.method;

    // GET /api/configLocale 免鉴权（confighttp.cpp:1598-1607）。
    if (path == '/api/configLocale') {
      await _json(request, <String, dynamic>{'status': true, 'locale': 'zh'});
      return;
    }

    // 未设置账号时服务端在鉴权阶段就重定向到 /welcome（confighttp.cpp:657-661），
    // 因此重定向分支必须放在鉴权之前。
    if (redirectToWelcome && path == '/api/config' && method == 'GET') {
      request.response.statusCode = HttpStatus.temporaryRedirect;
      request.response.headers.set(HttpHeaders.locationHeader, '/welcome');
      await request.response.close();
      return;
    }

    final String expected =
        'Basic ' + base64Encode(utf8.encode(username + ':' + password));
    if (request.headers.value(HttpHeaders.authorizationHeader) != expected) {
      request.response.statusCode = HttpStatus.unauthorized;
      request.response.headers.set(HttpHeaders.wwwAuthenticateHeader,
          'Basic realm="Sunshine Gamestream Host", charset="UTF-8"');
      await _json(
        request,
        <String, dynamic>{
          'status_code': 401,
          'status': false,
          'error': 'Unauthorized',
        },
        statusCode: 401,
      );
      return;
    }

    final String? mime = request.headers.contentType?.mimeType;
    if (body.trim().isNotEmpty &&
        jsonEndpoints.contains(path) &&
        mime != 'application/json') {
      await _json(
        request,
        <String, dynamic>{
          'status_code': 400,
          'status': false,
          'error': 'Content type mismatch',
        },
        statusCode: 400,
      );
      return;
    }

    if (path == '/api/config') {
      if (method == 'GET') {
        if (emptyConfigResponse) {
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
          return;
        }
        final Map<String, dynamic> payload = <String, dynamic>{
          'status': true,
          'platform': platform,
          'version': version,
        };
        config.forEach((String key, String value) => payload[key] = value);
        await _json(request, payload);
        return;
      }
      if (method == 'POST') {
        final Map<String, dynamic>? submitted = _body(body);
        if (submitted == null) {
          await _json(request, _bad('invalid JSON body'), statusCode: 400);
          return;
        }
        final Map<String, String> saved = <String, String>{};
        submitted.forEach((String key, dynamic value) {
          if (value == null) return;
          if (value is String) {
            if (value.isEmpty) return;
            saved[key] = value;
          } else {
            saved[key] = jsonEncode(value);
          }
        });
        savedConfig = saved;
        // 整体覆盖，不是增量合并。
        config = Map<String, String>.from(saved);
        await _json(request, <String, dynamic>{'status': true});
        return;
      }
    }

    if (path == '/api/apps') {
      if (method == 'GET') {
        await _json(request, <String, dynamic>{'env': env, 'apps': apps});
        return;
      }
      if (method == 'POST') {
        final Map<String, dynamic>? submitted = _body(body);
        if (submitted == null || submitted['name'] == null) {
          await _json(request, _bad("missing 'name'"), statusCode: 400);
          return;
        }
        final Object? rawIndex = submitted['index'];
        final int index = rawIndex is int ? rawIndex : -1;
        final Map<String, dynamic> app =
            Map<String, dynamic>.from(submitted)..remove('index');
        if (index == -1) {
          apps.add(app);
        } else if (index >= 0 && index < apps.length) {
          apps[index] = app;
        } else {
          await _json(
            request,
            _bad("'index' " +
                index.toString() +
                ' out of range, max index is ' +
                (apps.length - 1).toString()),
            statusCode: 400,
          );
          return;
        }
        // 服务端按 name 排序（confighttp.cpp:1270-1330）。
        apps.sort((Map<String, dynamic> a, Map<String, dynamic> b) =>
            (a['name']?.toString() ?? '').toLowerCase().compareTo(
                (b['name']?.toString() ?? '').toLowerCase()));
        await _json(request, <String, dynamic>{'status': true});
        return;
      }
    }

    if (path == '/api/apps/close' && method == 'POST') {
      await _json(request, <String, dynamic>{'status': true});
      return;
    }

    if (path.startsWith('/api/apps/') && method == 'DELETE') {
      final int? index = int.tryParse(path.substring('/api/apps/'.length));
      if (index == null || index < 0 || index >= apps.length) {
        await _json(request, _bad("'index' out of range"), statusCode: 400);
        return;
      }
      apps.removeAt(index);
      await _json(request, <String, dynamic>{
        'status': true,
        'result': 'application ' + index.toString() + ' deleted',
      });
      return;
    }

    if (path == '/api/clients/list' && method == 'GET') {
      await _json(
        request,
        <String, dynamic>{'named_certs': clients, 'status': true},
      );
      return;
    }

    if (path == '/api/clients/unpair' && method == 'POST') {
      await _json(request, <String, dynamic>{'status': true});
      return;
    }

    if (path == '/api/clients/unpair-all' && method == 'POST') {
      await _json(request, <String, dynamic>{'status': true});
      return;
    }

    if (path == '/api/clients/update' && method == 'POST') {
      await _json(request, <String, dynamic>{'status': true});
      return;
    }

    if (path == '/api/pin') {
      if (method == 'GET') {
        // 精简分支对未注册的 GET 路由返回非 200（本机实测 444 空体）。
        final int? listStatus = pinListStatus;
        if (listStatus != null) {
          request.response.statusCode = listStatus;
          await request.response.close();
          return;
        }
        if (pinListEmptyBody) {
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
          return;
        }
        final String? rawList = pinListBody;
        if (rawList != null) {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentType = ContentType.text;
          request.response.write(rawList);
          await request.response.close();
          return;
        }
        await _json(request, <String, dynamic>{'pairings': pairings});
        return;
      }
      final Map<String, dynamic>? submitted = _body(body);
      final String id = submitted?['pairing_id']?.toString() ?? '';
      if (id.isEmpty) {
        // 精简分支：只提交 name + pin，没有 pairing_id，也没有待批列表。
        final String pinByName = submitted?['pin']?.toString() ?? '';
        if (!RegExp(r'^[0-9]{4}$').hasMatch(pinByName)) {
          await _json(
            request,
            _bad('PIN must contain exactly 4 numeric digits'),
            statusCode: 400,
          );
          return;
        }
        final String nameByName = submitted?['name']?.toString() ?? '';
        final int nameByNameBytes = utf8.encode(nameByName).length;
        if (nameByNameBytes < 1 || nameByNameBytes > 128) {
          await _json(
            request,
            _bad('Client name must contain between 1 and 128 bytes'),
            statusCode: 400,
          );
          return;
        }
        final int? byNameStatus = pinByNameStatus;
        if (byNameStatus != null) {
          request.response.statusCode = byNameStatus;
          await request.response.close();
          return;
        }
        final String? rawByName = pinByNameRawBody;
        if (rawByName != null) {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentType = ContentType.text;
          request.response.write(rawByName);
          await request.response.close();
          return;
        }
        await _json(
          request,
          <String, dynamic>{'status': pinByNameResult},
        );
        return;
      }
      if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(id)) {
        await _json(
          request,
          _bad('pairing_id must contain exactly 32 hexadecimal characters'),
          statusCode: 400,
        );
        return;
      }
      if (method == 'DELETE') {
        await _json(request, <String, dynamic>{'status': true});
        return;
      }
      final String pin = submitted?['pin']?.toString() ?? '';
      if (!RegExp(r'^[0-9]{4}$').hasMatch(pin)) {
        await _json(
          request,
          _bad('PIN must contain exactly 4 numeric digits'),
          statusCode: 400,
        );
        return;
      }
      final String name = submitted?['name']?.toString() ?? '';
      final int nameBytes = utf8.encode(name).length;
      if (nameBytes < 1 || nameBytes > 128) {
        await _json(
          request,
          _bad('Client name must contain between 1 and 128 bytes'),
          statusCode: 400,
        );
        return;
      }
      await _json(request, <String, dynamic>{
        'status': pinStatusAsString ? (pinResult ? 'true' : 'false') : pinResult,
      });
      return;
    }

    if (path == '/api/restart' && method == 'POST') {
      if (destroyOnRestart) {
        final Socket socket =
            await request.response.detachSocket(writeHeaders: false);
        socket.destroy();
        return;
      }
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
      return;
    }

    if (path == '/api/logs' && method == 'GET') {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.text;
      request.response.write('fake log line');
      await request.response.close();
      return;
    }

    await _json(
      request,
      <String, dynamic>{'status_code': 404, 'error': 'Not found'},
      statusCode: 404,
    );
  }

  static Map<String, dynamic> _bad(String message) => <String, dynamic>{
        'status_code': 400,
        'status': false,
        'error': message,
      };

  static Map<String, dynamic>? _body(String body) {
    final String trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<void> _json(
    HttpRequest request,
    Map<String, dynamic> payload, {
    int statusCode = 200,
  }) async {
    final List<int> bytes = utf8.encode(jsonEncode(payload));
    request.response.statusCode = statusCode;
    request.response.headers.contentType = ContentType.json;
    request.response.contentLength = bytes.length;
    request.response.add(bytes);
    await request.response.close();
  }
}
