import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'apps.dart';
import 'config.dart';
import 'errors.dart';
import 'pin_endpoint.dart';
import 'state.dart';

/// Sunshine 网页控制台（被控端）HTTP API 的客户端。
///
/// 事实依据是 Sunshine 源码 `src/confighttp.cpp`：
/// * 鉴权是 **HTTP Basic Auth**（confighttp.cpp:648-689），没有 `/api/login`、没有
///   session cookie。用户名比较忽略大小写，密码是 `sha256(密码 + salt)` 的十六进制；
///   客户端只需要把明文用户名/密码放进 `Authorization: Basic` 即可。
/// * CSRF 校验（confighttp.cpp:849-906）对**不带 `Origin`/`Referer` 头**的请求直接放行，
///   所以非浏览器客户端不需要 `X-CSRF-Token`。本客户端默认不发这两个头。
/// * `POST` 请求体必须是 `application/json`（confighttp.cpp:737-761），否则 400。
/// * 默认端口 47990（`port` = 47989 时的 Web UI/API 端口），HTTPS 自签证书，
///   因此默认允许自签证书。
///
/// 用法：
/// ```dart
/// final client = SunshineClient('https://127.0.0.1:47990', 'admin', 'password');
/// final config = await client.getConfig();
/// config.port = 47989;
/// await client.saveConfig(config);
/// client.close();
/// ```
class SunshineClient {
  /// 创建客户端。
  ///
  /// [baseUrl] 可写 `https://127.0.0.1:47990`、`127.0.0.1:47990`（自动补 https://）
  /// 或带路径前缀的地址。`47990` 是自签 HTTPS，[allowSelfSignedCertificates]
  /// 默认 `true`；连真实 CA 签发的证书时可设为 `false` 以启用校验。
  SunshineClient(
    this.baseUrl,
    this.username,
    this.password, {
    HttpClient? httpClient,
    this.allowSelfSignedCertificates = true,
    this.requestTimeout = const Duration(seconds: 30),
    Map<String, String>? defaultHeaders,
  })  : _injectedHttpClient = httpClient,
        defaultHeaders = defaultHeaders ?? <String, String>{};

  /// 连接本机默认端口的便捷构造：`https://127.0.0.1:47990`。
  factory SunshineClient.local(
    String username,
    String password, {
    String host = '127.0.0.1',
    int port = 47990,
    HttpClient? httpClient,
    Duration requestTimeout = const Duration(seconds: 30),
  }) =>
      SunshineClient(
        httpBaseUrl(host, port),
        username,
        password,
        httpClient: httpClient,
        requestTimeout: requestTimeout,
      );

  /// 被控端地址，例如 `https://127.0.0.1:47990`。
  final String baseUrl;

  /// 网页控制台用户名（对应 sunshine.conf 里的 `username`）。
  final String username;

  /// 网页控制台密码（明文；Sunshine 自己比对加盐哈希）。
  final String password;

  /// 是否接受自签证书。Sunshine 默认使用 `credentials/cacert.pem` 自签证书。
  final bool allowSelfSignedCertificates;

  /// 单次 HTTP 请求超时。
  final Duration requestTimeout;

  /// 附加到每个请求上的自定义头（通常不需要；例如手工提供 `X-CSRF-Token`）。
  final Map<String, String> defaultHeaders;

  final HttpClient? _injectedHttpClient;
  HttpClient? _ownedHttpClient;
  bool _closed = false;

  /// 编码后的 Basic 鉴权头。
  String get basicAuthHeader =>
      'Basic ' + base64Encode(utf8.encode(username + ':' + password));

  String get _normalizedBase {
    String text = baseUrl.trim();
    if (!text.contains('://')) text = 'https://' + text;
    while (text.endsWith('/')) {
      text = text.substring(0, text.length - 1);
    }
    return text;
  }

  HttpClient _httpClient() {
    if (_closed) {
      throw SunshineException('SunshineClient 已关闭，请重新创建实例');
    }
    final HttpClient? injected = _injectedHttpClient;
    if (injected != null) return injected;
    return _ownedHttpClient ??= HttpClient()
      ..connectionTimeout = requestTimeout
      ..badCertificateCallback =
          ((X509Certificate cert, String host, int port) =>
              allowSelfSignedCertificates);
  }

  /// 关闭内部创建的 HttpClient。注入的 HttpClient 由调用方负责关闭。
  void close() {
    _closed = true;
    _ownedHttpClient?.close(force: true);
    _ownedHttpClient = null;
  }

  // ======================================================================
  // 配置：GET /api/config / POST /api/config
  // ======================================================================

  /// 读取 Sunshine 全量配置（`GET /api/config`）。
  ///
  /// 服务端返回的每个配置项都是顶层字符串键值（confighttp.cpp:1570-1589），
  /// 未被当前版本识别的键也会原样返回，本方法把它们放进
  /// `SunshineConfig.extra`，保证读-改-写不丢配置。
  Future<SunshineConfig> getConfig() async {
    final Map<String, dynamic> json = await _getJson('/api/config');
    _ensureStatus(json, '读取配置');
    return SunshineConfig.fromSunshineMap(json);
  }

  /// 覆盖保存 Sunshine 全量配置（`POST /api/config`）。
  ///
  /// **重要**：Sunshine 会把提交的键值**整体覆盖**写回 `sunshine.conf`
  /// （confighttp.cpp:1624-1662），未提交的键会消失（回到默认值）；
  /// 空字符串与 `null` 会被服务端跳过。因此正确用法是
  /// [getConfig] → 修改字段 → [saveConfig]，让 [SunshineConfig.extra] 一起写回。
  ///
  /// [validate] 为 `true`（默认）时先做本地范围/枚举校验，不通过抛
  /// [SunshineValidationException]；服务端只会告警不会拒绝非法值。
  Future<void> saveConfig(SunshineConfig config, {bool validate = true}) async {
    if (validate) {
      final List<String> issues = config.validate();
      if (issues.isNotEmpty) throw SunshineValidationException(issues);
    }
    final Map<String, dynamic> json =
        await _postJson('/api/config', config.toSunshineMap());
    _ensureStatus(json, '保存配置');
  }

  // ======================================================================
  // 应用：GET/POST /api/apps、DELETE /api/apps/{index}
  // ======================================================================

  /// 读取 `apps.json` 的完整内容（含必须保留的顶层 `env`）。
  Future<SunshineAppsFile> getAppsFile() async {
    final Map<String, dynamic> json = await _getJson('/api/apps');
    return SunshineAppsFile.fromJson(json);
  }

  /// 读取应用列表（`GET /api/apps` 的 `apps` 数组）。
  ///
  /// 只关心顶层 `env` 之外的场景用这个；需要保留 `env` 时用 [getAppsFile]。
  Future<List<SunshineApp>> getApps() async => (await getAppsFile()).apps;

  /// 新增或更新一个应用（`POST /api/apps`）。
  ///
  /// [index] 为 -1 时新增，否则替换该索引处的应用（索引来自 [getApps] 的顺序，
  /// 服务端保存后会按 name 重新排序，索引可能变化）。保存成功后建议重新拉取列表。
  Future<void> saveApp(SunshineApp app, {int index = -1}) async {
    if (!app.hasValidName) {
      throw SunshineValidationException(<String>['应用 name 不能为空']);
    }
    final Map<String, dynamic> json =
        await _postJson('/api/apps', app.toJson(index: index));
    _ensureStatus(json, '保存应用');
  }

  /// 删除指定索引的应用（`DELETE /api/apps/{index}`）。
  ///
  /// 索引以 [getApps] 返回的顺序为准；删除会让后面的索引前移，批量删除时应从大到小。
  Future<void> deleteApp(int index) async {
    if (index < 0) {
      throw SunshineValidationException(<String>['索引不能为负数，当前为 ' + index.toString()]);
    }
    final Map<String, dynamic> json = await _sendJson('DELETE', '/api/apps/' + index.toString());
    _ensureStatus(json, '删除应用');
  }

  /// 关闭当前正在运行的应用（`POST /api/apps/close`）。
  Future<void> closeApp() async {
    final Map<String, dynamic> json = await _sendJson('POST', '/api/apps/close');
    _ensureStatus(json, '关闭应用');
  }

  /// 用一组应用覆盖当前应用列表（增删改）。
  ///
  /// Sunshine 没有“整文件保存”的接口，只能靠 [saveApp]（按 index）/ [deleteApp]
  /// 逐个操作，所以这里按 **name** 对齐：
  /// 1. 先删除目标列表里不存在的应用（索引从大到小，避免前移）；
  /// 2. 重新拉取列表，拿到删除后的真实索引；
  /// 3. 对已存在的同名应用，内容有差异才发 `POST /api/apps`（index = 现有索引）；
  /// 4. 对目标列表里新增的应用发 `POST /api/apps`（index = -1）。
  ///
  /// 注意：apps.json 里 `name` 重复时无法确定对应关系，请保证 name 唯一。
  Future<void> saveApps(List<SunshineApp> apps) async {
    for (final SunshineApp app in apps) {
      if (!app.hasValidName) {
        throw SunshineValidationException(<String>['应用 name 不能为空']);
      }
    }

    final SunshineAppsFile current = await getAppsFile();
    final Set<String> desiredNames =
        apps.map((SunshineApp e) => e.name).toSet();

    final List<int> deleteIndexes = <int>[];
    for (int i = 0; i < current.apps.length; i++) {
      if (!desiredNames.contains(current.apps[i].name)) deleteIndexes.add(i);
    }
    for (final int index in deleteIndexes.reversed) {
      await deleteApp(index);
    }

    final List<SunshineApp> afterDelete = await getApps();
    final Map<String, int> indexByName = <String, int>{};
    for (int i = 0; i < afterDelete.length; i++) {
      indexByName[afterDelete[i].name] = i;
    }
    for (final SunshineApp target in apps) {
      final int? existing = indexByName[target.name];
      if (existing == null) {
        await saveApp(target);
      } else if (jsonEncode(afterDelete[existing].toJson()) !=
          jsonEncode(target.toJson())) {
        await saveApp(target, index: existing);
      }
    }
  }

  // ======================================================================
  // 状态与客户端：GET /api/clients/list、POST /api/clients/unpair(-all)
  // ======================================================================

  /// 读取已配对客户端列表（`GET /api/clients/list`）。
  Future<List<SunshineClientInfo>> getClients() async {
    final Map<String, dynamic> json = await _getJson('/api/clients/list');
    final List<SunshineClientInfo> clients = <SunshineClientInfo>[];
    final Object? named = json['named_certs'];
    if (named is List) {
      for (final Object? item in named) {
        if (item is Map) {
          clients.add(SunshineClientInfo.fromJson(
              item.map((Object? k, Object? v) => MapEntry(k.toString(), v))));
        }
      }
    }
    return clients;
  }

  /// 读取运行状态：组合 `GET /api/config`（版本/平台）与 `GET /api/clients/list`。
  ///
  /// Sunshine 没有独立的“进程是否在运行”端点；能成功响应就代表在运行，
  /// 因此返回的 [SunshineState.running] 恒为 `true`，连接失败会抛
  /// [SunshineNetworkException]。
  Future<SunshineState> getState() async {
    final SunshineConfig config = await getConfig();
    final List<SunshineClientInfo> clients = await getClients();
    return SunshineState(
      running: true,
      version: config.version,
      platform: config.platform,
      clients: clients,
    );
  }

  /// 探测 Sunshine 是否在运行（“连不上”返回 `false`，不抛异常）。
  ///
  /// Sunshine 没有健康检查端点，这里用 `GET /api/configLocale`
  /// （confighttp.cpp:1598-1607）做轻量探测：该端点**不需要鉴权**，
  /// 账号还没设置、密码错误、权限不足都能拿到响应，因此：
  /// - 收到任何 HTTP 响应（包括 401/403/500）→ 进程在运行，返回 `true`；
  /// - 连接被拒绝、TLS 握手失败、DNS 失败、超时 → 返回 `false`。
  Future<bool> isRunning() async {
    try {
      await _getJson('/api/configLocale');
      return true;
    } on SunshineNetworkException {
      return false;
    } on SunshineException {
      return true;
    }
  }

  /// 删除（解配对）一个已配对客户端，对应网页里的“取消配对”。
  ///
  /// 真实端点是 `POST /api/clients/unpair`（confighttp.cpp:1499-1534），
  /// 请求体 `{"uuid":"..."}`；源码注释里写的 `/api/unpair` 是过时示例。
  Future<void> deleteClient(String uuid) async {
    if (uuid.trim().isEmpty) {
      throw SunshineValidationException(<String>['uuid 不能为空']);
    }
    final Map<String, dynamic> json = await _postJson(
        '/api/clients/unpair', <String, dynamic>{'uuid': uuid});
    _ensureStatus(json, '解除客户端配对');
  }

  /// 解除全部客户端配对（`POST /api/clients/unpair-all`）。
  Future<void> unpairAll() async {
    final Map<String, dynamic> json = await _sendJson('POST', '/api/clients/unpair-all');
    _ensureStatus(json, '解除全部配对');
  }

  /// 启用/禁用某个已配对客户端（`POST /api/clients/update`）。
  Future<void> updateClient(String uuid, bool enabled) async {
    final Map<String, dynamic> json = await _postJson('/api/clients/update',
        <String, dynamic>{'uuid': uuid, 'enabled': enabled});
    _ensureStatus(json, '更新客户端');
  }

  // ======================================================================
  // 配对：GET/POST/DELETE /api/pin
  // ======================================================================

  /// 读取当前等待确认的配对请求（`GET /api/pin`）。
  ///
  /// Moonlight 发起配对后，网页控制台会弹出 PIN 对话框，对应的数据就是这里。
  Future<List<SunshinePendingPairing>> getPendingPairings() async {
    final Map<String, dynamic> json = await _getJson('/api/pin');
    final List<SunshinePendingPairing> pairings = <SunshinePendingPairing>[];
    final Object? list = json['pairings'];
    if (list is List) {
      for (final Object? item in list) {
        if (item is Map) {
          pairings.add(SunshinePendingPairing.fromJson(
              item.map((Object? k, Object? v) => MapEntry(k.toString(), v))));
        }
      }
    }
    return pairings;
  }

  /// 提交 PIN 完成被控端配对确认（`POST /api/pin`）。
  ///
  /// [pairingId] 必须是 [getPendingPairings] 给出的 32 位十六进制 id；
  /// [pin] 是 Moonlight 显示的 4 位数字；[deviceName] 是客户端名（1-128 字节）。
  ///
  /// 该请求会**阻塞到 `ping_timeout`** 等待客户端完成后续握手
  /// （confighttp.cpp:1981-2023），所以默认超时给到 2 分钟；服务端在 PIN 错误、
  /// 超时或客户端取消时返回 `{"status":false}`，这里抛 [SunshineApiException]。
  Future<void> submitPin(
    String pairingId,
    String pin,
    String deviceName, {
    Duration? timeout,
  }) async {
    final String id = pairingId.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw SunshineValidationException(
          <String>['pairingId 必须是 32 位十六进制字符串，当前为 "' + pairingId + '"']);
    }
    if (!RegExp(r'^[0-9]{4}$').hasMatch(pin)) {
      throw SunshineValidationException(
          <String>['PIN 必须是 4 位数字，当前为 "' + pin + '"']);
    }
    final int nameBytes = utf8.encode(deviceName).length;
    if (nameBytes < 1 || nameBytes > 128) {
      throw SunshineValidationException(
          <String>['设备名必须是 1-128 字节，当前为 ' + nameBytes.toString() + ' 字节']);
    }

    final Map<String, dynamic> json = await _postJson(
      '/api/pin',
      <String, dynamic>{'pairing_id': id, 'pin': pin, 'name': deviceName},
      timeout: timeout ?? const Duration(minutes: 2),
    );
    if (json['status'] != true) {
      throw SunshineApiException(
        'PIN 确认失败：Sunshine 未能在超时前完成配对（PIN 错误、超时，或客户端已取消）',
        error: json['error']?.toString(),
      );
    }
  }

  /// 取消一个等待中的配对（`DELETE /api/pin`，请求体 `{"pairing_id":...}`）。
  Future<void> cancelPairing(String pairingId) async {
    final String id = pairingId.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw SunshineValidationException(
          <String>['pairingId 必须是 32 位十六进制字符串，当前为 "' + pairingId + '"']);
    }
    final Map<String, dynamic> json = await _sendJson(
        'DELETE', '/api/pin', body: <String, dynamic>{'pairing_id': id});
    _ensureStatus(json, '取消配对');
  }

  /// 探测该实例的配对端点形态（`GET /api/pin` 是否可用）。
  ///
  /// 上游官方 Sunshine 用 GET 列出待批请求；精简分支（例如本机实测的墨鱼版
  /// v2026.1031.121458）只注册了 POST，GET 会返回 444/404/405/501，或者返回
  /// 空响应/非 JSON。这些情况都**不是鉴权失败**，而是“没有列表端点”，
  /// 因此统一返回 [SunshinePinProbeResult.submitForm] 让界面切成
  /// 「名称 + 4 位 PIN」提交表单；401/403/未初始化/网络失败仍按原异常上抛，
  /// 便于界面区分“连不上”和“没有这个接口”。
  Future<SunshinePinProbeResult> probePinEndpoint() async {
    final _HttpResult result = await _request('GET', '/api/pin');
    final int code = result.statusCode;

    // 鉴权、未初始化、重定向都要按原语义上抛：它们是“需要先处理”的状态，
    // 不能伪装成“这个版本没有列表接口”。
    if (code == 401 || code == 403 || (code >= 300 && code < 400)) {
      _throwForStatus(result);
    }

    // 精简分支常见回答：路由没有注册处理器（Underflow/Undertow 的 444）、
    // 路由不存在（404）、方法不允许（405）、不支持（501）。
    if (code == 404 || code == 405 || code == 410 || code == 444 || code == 501) {
      return SunshinePinProbeResult.submitForm(
        reason: _noListReasonFor(code),
        statusCode: code,
      );
    }
    if (code != 200 && code != 204) {
      _throwForStatus(result);
      throw SunshineApiException(
        '配对接口探测失败（HTTP ' + code.toString() + '），无法确认这个 Sunshine 是否支持读取待配对请求',
        statusCode: code,
      );
    }

    final String body = result.body.trim();
    if (body.isEmpty) {
      return SunshinePinProbeResult.submitForm(
        reason: '配对请求列表接口返回了空响应（HTTP ' +
            code.toString() +
            '），读不到待配对请求，改为按「名称 + PIN」提交',
        statusCode: code,
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return SunshinePinProbeResult.submitForm(
        reason: '配对请求列表接口返回的不是 JSON（可能命中了网页而不是 API），改为按「名称 + PIN」提交',
        statusCode: code,
      );
    }
    final Map<String, dynamic> json = decoded is Map<String, dynamic>
        ? decoded
        : (decoded is Map
            ? decoded.map((Object? k, Object? v) => MapEntry(k.toString(), v))
            : <String, dynamic>{});
    if (json['pairings'] is List) {
      return const SunshinePinProbeResult.pendingList();
    }
    final String? error = json['error']?.toString();
    return SunshinePinProbeResult.submitForm(
      reason: '配对请求列表接口返回了无法识别的数据' +
          (error == null || error.isEmpty ? '' : '（' + error + '）') +
          '，改为按「名称 + PIN」提交',
      statusCode: code,
    );
  }

  /// 按「名称 + 4 位 PIN」提交配对（精简分支的 `POST /api/pin`）。
  ///
  /// 请求体是 `{"name":...,"pin":"1234"}`：`name` 是主控端要显示的名称
  /// （1-128 字节），`pin` 是主控端显示的 4 位数字。
  ///
  /// 服务端返回 `{"status":"true"}`（也接受 JSON 布尔 `true`）表示批准成功；
  /// `{"status":"false"}` 表示没有匹配的待配对请求或 PIN 不正确，抛
  /// [SunshinePinRejectedException]（文案已可直接展示）。
  Future<void> submitPinByName(
    String deviceName,
    String pin, {
    Duration? timeout,
  }) async {
    final String name = deviceName.trim();
    final int nameBytes = utf8.encode(name).length;
    if (nameBytes < 1 || nameBytes > 128) {
      throw SunshineValidationException(
          <String>['设备名必须是 1-128 字节，当前为 ' + nameBytes.toString() + ' 字节']);
    }
    final String cleanPin = pin.trim();
    if (!RegExp(r'^[0-9]{4}$').hasMatch(cleanPin)) {
      throw SunshineValidationException(
          <String>['PIN 必须是 4 位数字，当前为 "' + pin + '"']);
    }

    final _HttpResult result = await _request(
      'POST',
      '/api/pin',
      jsonBody: <String, dynamic>{'name': name, 'pin': cleanPin},
      // 精简分支的 POST 会等服务端处理完再回复，但不会像官方的
      // pairing_id 流程那样等 ping_timeout，所以 60 秒足够。
      timeout: timeout ?? const Duration(seconds: 60),
    );
    _throwForStatus(result);

    final String body = result.body.trim();
    if (body.isEmpty) {
      throw SunshineApiException(
        'Sunshine 接受了配对请求但没有返回结果（HTTP ' +
            result.statusCode.toString() +
            ' 空响应），无法确认是否批准成功；请刷新配对请求，或打开 ' +
            _normalizedBase +
            '/ 网页门户核对。',
        statusCode: result.statusCode,
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw SunshineApiException(
        'Sunshine 返回的内容不是 JSON（可能命中了网页而非 API）：' + _preview(body),
        statusCode: result.statusCode,
      );
    }
    final Map<String, dynamic> json = decoded is Map<String, dynamic>
        ? decoded
        : (decoded is Map
            ? decoded.map((Object? k, Object? v) => MapEntry(k.toString(), v))
            : <String, dynamic>{});
    final Object? status = json['status'];
    final bool ok = status == true ||
        (status is String && status.trim().toLowerCase() == 'true');
    if (!ok) {
      throw SunshinePinRejectedException(error: json['error']?.toString());
    }
  }

  /// 精简分支不提供列表端点时，生成一句可读原因。
  static String _noListReasonFor(int code) {
    final String suffix = '，改为按「名称 + PIN」提交';
    switch (code) {
      case 404:
        return '当前 Sunshine 没有配对请求列表接口（HTTP 404：该地址不存在）' + suffix;
      case 405:
        return '当前 Sunshine 不接受用 GET 读取配对请求（HTTP 405）' + suffix;
      case 410:
        return '当前 Sunshine 已经下线了配对请求列表接口（HTTP 410）' + suffix;
      case 444:
        return '当前 Sunshine 没有注册配对请求列表接口（HTTP 444：服务端直接结束了连接）' + suffix;
      case 501:
        return '当前 Sunshine 不支持配对请求列表（HTTP 501）' + suffix;
      default:
        return '当前 Sunshine 没有配对请求列表接口（HTTP ' +
            code.toString() +
            '）' +
            suffix;
    }
  }

  // ======================================================================
  // 其他控制端点
  // ======================================================================

  /// 重启 Sunshine（`POST /api/restart`）。
  ///
  /// 服务端在回复前就调用 `platf::restart()`（confighttp.cpp:2093-2107），
  /// 可能**没有任何响应体**，甚至直接断开连接；因此空响应与读取阶段的中断
  /// 都按成功处理。连接阶段失败（进程不在）仍然抛 [SunshineNetworkException]。
  Future<void> restart() async {
    await _sendJson('POST', '/api/restart',
        tolerateDisconnect: true, allowEmpty: true);
  }

  /// 读取 Web UI 界面语言（`GET /api/configLocale`，该端点**不需要鉴权**）。
  Future<String?> getLocale() async {
    final Map<String, dynamic> json = await _getJson('/api/configLocale');
    return json['locale']?.toString();
  }

  /// 读取日志文件内容（`GET /api/logs`）。
  Future<String> getLogs() async {
    final _HttpResult result = await _request('GET', '/api/logs');
    _throwForStatus(result);
    return result.body;
  }

  /// 读取 CSRF token（`GET /api/csrf-token`）。
  ///
  /// 只有在请求里带了 `Origin`/`Referer` 时才需要它；本客户端默认不带。
  Future<String?> getCsrfToken() async {
    final Map<String, dynamic> json = await _getJson('/api/csrf-token');
    return json['csrf_token']?.toString();
  }

  /// 修改网页控制台的用户名/密码（`POST /api/password`）。
  Future<void> savePassword({
    String? currentUsername,
    String? currentPassword,
    required String newUsername,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    final Map<String, dynamic> json =
        await _postJson('/api/password', <String, dynamic>{
      'currentUsername': currentUsername ?? username,
      'currentPassword': currentPassword ?? password,
      'newUsername': newUsername,
      'newPassword': newPassword,
      'confirmNewPassword': confirmNewPassword,
    });
    _ensureStatus(json, '修改账号');
  }

  /// 重置显示设备持久化状态（`POST /api/reset-display-device-persistence`）。
  Future<void> resetDisplayDevicePersistence() async {
    final Map<String, dynamic> json =
        await _sendJson('POST', '/api/reset-display-device-persistence');
    _ensureStatus(json, '重置显示设备状态');
  }

  /// 重置门户令牌（`POST /api/reset-portal-token`）。
  Future<void> resetPortalToken() async {
    final Map<String, dynamic> json = await _sendJson('POST', '/api/reset-portal-token');
    _ensureStatus(json, '重置门户令牌');
  }

  // ======================================================================
  // HTTP 细节
  // ======================================================================

  Future<Map<String, dynamic>> _getJson(String path) async {
    final _HttpResult result = await _request('GET', path);
    return _decodeJsonMap(result);
  }

  Future<Map<String, dynamic>> _postJson(String path, Object? body,
      {Duration? timeout}) async {
    final _HttpResult result =
        await _request('POST', path, jsonBody: body, timeout: timeout);
    return _decodeJsonMap(result);
  }

  Future<Map<String, dynamic>> _sendJson(String method, String path,
      {Object? body,
      bool tolerateDisconnect = false,
      bool allowEmpty = false}) async {
    final _HttpResult result = await _request(method, path,
        jsonBody: body, tolerateDisconnect: tolerateDisconnect);
    return _decodeJsonMap(result, allowEmpty: allowEmpty);
  }

  Future<_HttpResult> _request(
    String method,
    String path, {
    Object? jsonBody,
    bool tolerateDisconnect = false,
    Duration? timeout,
  }) async {
    final Duration limit = timeout ?? requestTimeout;
    final Uri uri = Uri.parse(_normalizedBase + path);
    final HttpClient client;
    try {
      client = _httpClient();
    } on SunshineException {
      rethrow;
    }

    HttpClientRequest request;
    try {
      request = await client.openUrl(method, uri).timeout(limit);
    } on TimeoutException catch (error) {
      throw SunshineNetworkException(
          '连接 Sunshine 超时：' + uri.toString(), cause: error);
    } on HandshakeException catch (error) {
      throw SunshineNetworkException(
          '与 Sunshine 的 TLS 握手失败（可能是证书问题）：' + uri.toString(),
          cause: error);
    } on SocketException catch (error) {
      throw SunshineNetworkException(
          '无法连接 Sunshine（' + uri.toString() + '）：' + error.message,
          cause: error);
    } on HttpException catch (error) {
      throw SunshineNetworkException(
          '请求 Sunshine 失败（' + uri.toString() + '）：' + error.message,
          cause: error);
    }

    // 不跟随重定向：未设置账号时服务端会 302 到 /welcome，需要识别出来。
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, basicAuthHeader);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    defaultHeaders.forEach((String key, String value) {
      request.headers.set(key, value);
    });

    if (jsonBody != null) {
      final List<int> payload = utf8.encode(jsonEncode(jsonBody));
      request.headers.contentType = ContentType.json;
      request.contentLength = payload.length;
      request.add(payload);
    }

    HttpClientResponse response;
    try {
      response = await request.close().timeout(limit);
    } on TimeoutException catch (error) {
      throw SunshineNetworkException(
          'Sunshine 未在 ' + limit.inSeconds.toString() + ' 秒内响应：' + uri.toString(),
          cause: error);
    } on HandshakeException catch (error) {
      throw SunshineNetworkException(
          '与 Sunshine 的 TLS 握手失败（可能是证书问题）：' + uri.toString(),
          cause: error);
    } on SocketException catch (error) {
      if (method == 'POST' && path == '/api/restart') {
        // 重启时服务端可能来不及回复就断开：视为成功。
        return const _HttpResult(200, '');
      }
      throw SunshineNetworkException(
          '与 Sunshine 的连接中断（' + uri.toString() + '）：' + error.message,
          cause: error);
    } on HttpException catch (error) {
      if (tolerateDisconnect) return const _HttpResult(200, '');
      throw SunshineNetworkException(
          '与 Sunshine 的连接中断（' + uri.toString() + '）：' + error.message,
          cause: error);
    }

    List<int> bytes = <int>[];
    try {
      bytes = await response
          .fold<List<int>>(<int>[], (List<int> previous, List<int> chunk) {
        previous.addAll(chunk);
        return previous;
      }).timeout(limit);
    } on TimeoutException catch (error) {
      throw SunshineNetworkException(
          '读取 Sunshine 响应超时：' + uri.toString(), cause: error);
    } on Exception catch (error) {
      if (tolerateDisconnect) {
        return _HttpResult(response.statusCode, '',
            location: response.headers.value(HttpHeaders.locationHeader));
      }
      throw SunshineNetworkException(
          '读取 Sunshine 响应失败：' + uri.toString(), cause: error);
    }
    return _HttpResult(
      response.statusCode,
      utf8.decode(bytes, allowMalformed: true),
      location: response.headers.value(HttpHeaders.locationHeader),
    );
  }

  Map<String, dynamic> _decodeJsonMap(_HttpResult result,
      {bool allowEmpty = false}) {
    _throwForStatus(result);
    final String body = result.body.trim();
    if (body.isEmpty) {
      // 空响应只有 restart 这类“服务端来不及回复”的调用才允许；
      // 其他端点上静默返回空配置会把“重定向到 /welcome / 代理拦截”伪装成成功。
      if (allowEmpty) return <String, dynamic>{};
      throw SunshineApiException(
        'Sunshine 返回了空响应（HTTP ' +
            result.statusCode.toString() +
            '），该端点本应返回 JSON',
        statusCode: result.statusCode,
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException catch (error) {
      throw SunshineApiException(
          'Sunshine 返回的内容不是 JSON（可能命中了网页而非 API）：' + _preview(body),
          statusCode: result.statusCode,
          error: error.message);
    }
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) {
      return decoded.map((Object? k, Object? v) => MapEntry(k.toString(), v));
    }
    return <String, dynamic>{};
  }

  void _throwForStatus(_HttpResult result) {
    final int code = result.statusCode;
    if (code == 401) {
      throw SunshineAuthException(
        '鉴权失败：用户名或密码错误',
        statusCode: code,
        error: _errorOf(result.body),
      );
    }
    if (code == 403) {
      throw SunshineAuthException(
        '来源地址不被允许访问 Web UI/API：请检查 sunshine.conf 的 origin_web_ui_allowed',
        statusCode: code,
        error: _errorOf(result.body),
      );
    }
    if (code >= 300 && code < 400) {
      // 未设置账号时服务端会重定向到 /welcome（真实实例返回 307，源码注释写成 302），
      // 不同版本/代理可能用 301/302/303/307/308，统一按“尚未初始化”处理。
      final String target = result.location ?? '';
      if (target.contains('/welcome')) {
        throw SunshineNotConfiguredException(
            'Sunshine 还没有设置账号（服务端重定向到 ' +
                target +
                '），请先在网页控制台创建用户名和密码');
      }
      throw SunshineApiException(
        'Sunshine 返回了意外的重定向（HTTP ' + code.toString() + '）',
        statusCode: code,
        error: target.isEmpty ? null : target,
      );
    }
    if (code >= 400) {
      // 直接把状态码翻译成“原因 + 下一步”，不要只丢一个裸状态码：
      // 精简分支对未注册路由回 444（响应体为空），用户看到
      // “Sunshine 返回错误（HTTP 444）”完全无从下手。
      throw SunshineApiException(
        _statusReasonFor(code),
        statusCode: code,
        error: _errorOf(result.body),
      );
    }
  }

  /// 把 4xx/5xx 翻译成可读的“原因 + 下一步”。
  ///
  /// 文案以 `Sunshine ` 开头，界面层可以直接原样展示，不需要再套
  /// “Sunshine 返回错误：”前缀。
  String _statusReasonFor(int code) {
    final String portal =
        '可以打开 ' + _normalizedBase + '/ 用网页门户手动完成这一步。';
    switch (code) {
      case 400:
        return 'Sunshine 拒绝了这次请求（HTTP 400：请求内容不符合服务端要求）。请刷新后重试；' +
            portal;
      case 404:
        return 'Sunshine 上没有这个接口（HTTP 404）。可能是版本差异，也可能被中间层拦掉了；' +
            portal;
      case 405:
        return 'Sunshine 不接受这种请求方式（HTTP 405），当前版本没有为这个功能注册对应的处理方法；' +
            portal;
      case 408:
        return 'Sunshine 处理这次请求超时（HTTP 408），请稍等几秒后重试；' + portal;
      case 413:
        return '提交给 Sunshine 的内容太大（HTTP 413），请减少内容后重试。';
      case 429:
        return '请求太频繁被 Sunshine 拒绝了（HTTP 429），请等几秒再试。';
      case 444:
        return '当前 Sunshine 版本没有注册这个接口（HTTP 444：服务端直接结束了连接），这是版本差异，不是账号或 PIN 错误；' +
            portal;
      case 500:
        return 'Sunshine 内部出错了（HTTP 500），请查看被控端的 Sunshine 日志后重试；' +
            portal;
      case 501:
        return '当前 Sunshine 版本不支持这个功能（HTTP 501），可能被精简过；' + portal;
      case 502:
      case 503:
      case 504:
        return 'Sunshine 暂时不可用（HTTP ' +
            code.toString() +
            '），请确认被控端服务和端口仍然正常后重试。';
      default:
        return 'Sunshine 返回了 HTTP ' +
            code.toString() +
            '，这次操作没有完成；' +
            portal;
    }
  }

  void _ensureStatus(Map<String, dynamic> json, String action) {
    final Object? status = json['status'];
    // 本机实测的 Sunshine 分支把 status 序列化成字符串（"true"/"false"），
    // 上游源码是 JSON bool；两种都要按“失败”处理。
    final bool failed = status == false ||
        (status is String && status.trim().toLowerCase() == 'false');
    if (failed) {
      throw SunshineApiException(
        action + '失败' + (json['error'] == null ? '' : '：' + json['error'].toString()),
        error: json['error']?.toString(),
      );
    }
  }

  static String? _errorOf(String body) {
    final String text = body.trim();
    if (text.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(text);
      if (decoded is Map) {
        final Object? error = decoded['error'];
        if (error != null) return error.toString();
      }
      return text;
    } on FormatException {
      return text;
    }
  }

  static String _preview(String text) =>
      text.length <= 120 ? text : text.substring(0, 120) + '...';
}

/// 一次 HTTP 往返的结果。
class _HttpResult {
  const _HttpResult(this.statusCode, this.body, {this.location});

  /// HTTP 状态码。
  final int statusCode;

  /// 已按 UTF-8 解码的响应体。
  final String body;

  /// 3xx 重定向的 `Location` 头（不是重定向时为 null）。
  final String? location;
}

/// 拼 HTTPS 基础地址；IPv6 字面量加方括号，避免 Invalid port。
String httpBaseUrl(String host, int port) {
  final String bare = host.startsWith('[') && host.endsWith(']')
      ? host.substring(1, host.length - 1)
      : host;
  return Uri(scheme: 'https', host: bare, port: port).toString();
}
