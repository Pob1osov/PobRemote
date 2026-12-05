/// 被控端对等服务：HTTP 文件接口 + WebSocket 终端 + 端口搜索。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'beacon.dart';
import 'errors.dart';
import 'file_service.dart';
import 'http_support.dart';
import 'models.dart';
import 'path_guard.dart';
import 'protocol.dart';
import 'terminal_service.dart';

/// token 校验扩展点：返回客户端名表示通过，返回 null 表示拒绝。
///
/// 默认实现只比对 6 位访问码；接线层可注入这里复用 sunshine_state.json 中
/// 已配对客户端的 token（例如 {'moonlight-client-1': 'abc123def'}）。
typedef PeerTokenValidator = Future<String?> Function(String token);

/// 被控端（Windows）对等服务。
class PeerServer {
  PeerServer({
    required String root,
    int port = PeerProtocol.defaultPort,
    String? accessCode,
    PeerShell shell = PeerShell.powerShell,
    this.bindAddress = '0.0.0.0',
    this.maxUploadBytes = PeerProtocol.defaultMaxUploadBytes,
    bool enableBeacon = false,
    PeerTokenValidator? tokenValidator,
    Duration heartbeatInterval = PeerProtocol.defaultHeartbeatInterval,
    Duration terminalIdleTimeout = PeerProtocol.defaultTerminalIdleTimeout,
  }) : _root = root,
       _requestedPort = port,
       _accessCode = accessCode,
       _defaultShell = shell,
       _enableBeacon = enableBeacon,
       _tokenValidator = tokenValidator,
       _heartbeatInterval = heartbeatInterval,
       _terminalIdleTimeout = terminalIdleTimeout;

  final String _root;
  final int _requestedPort;
  String? _accessCode;
  final PeerShell _defaultShell;
  final bool _enableBeacon;
  final PeerTokenValidator? _tokenValidator;
  final Duration _heartbeatInterval;
  final Duration _terminalIdleTimeout;

  /// 监听地址；0.0.0.0 接受局域网连接，127.0.0.1 只接受本机。
  final String bindAddress;

  /// 单次上传上限。
  final int maxUploadBytes;

  HttpServer? _http;
  PathGuard? _guard;
  FileService? _fileService;
  TerminalService? _terminalService;
  PeerBeaconBroadcaster? _beacon;
  PeerServerInfo? _info;
  bool _running = false;
  int _activeRequests = 0;
  final StreamController<String> _accessCodeController =
      StreamController<String>.broadcast();

  /// 当前是否在运行。
  bool get isRunning => _running;

  /// 运行信息（端口、token、根目录）；未启动时 null。
  PeerServerInfo? get info => _info;

  /// 当前 6 位访问码；未启动时 null。
  String? get accessCode => _accessCode;

  /// 文件根目录的绝对路径。
  String get root => _guard?.root ?? _normalizeRoot(_root);

  /// 当前处理中的 HTTP 请求数 + 终端会话数。
  int get connectedClients =>
      _activeRequests + (_terminalService?.activeSessions ?? 0);

  /// 活跃终端数。
  int get activeTerminals => _terminalService?.activeSessions ?? 0;

  /// 访问码变化通知（UI 直接监听刷新显示）。
  Stream<String> get onAccessCodeChanged => _accessCodeController.stream;

  /// 文件服务实例（供 UI 复用，例如预览）。
  FileService? get files => _fileService;

  /// 启动服务；端口被占用时自动 +1，最多尝试 [PeerProtocol.maxPortAttempts] 次。
  Future<PeerServerInfo> start() async {
    if (_running && _info != null) return _info!;
    final PathGuard guard = PathGuard(root: _root);
    await guard.validate();
    final String? overrideCode = _accessCode;
    final String code = overrideCode != null && PeerProtocol.isAccessCode(overrideCode)
        ? overrideCode
        : PeerProtocol.generateAccessCode();
    _guard = guard;
    _accessCode = code;
    _fileService = FileService(guard: guard, maxUploadBytes: maxUploadBytes);
    _terminalService = TerminalService(
      defaultShell: _defaultShell,
      heartbeatInterval: _heartbeatInterval,
      idleTimeout: _terminalIdleTimeout,
    );

    HttpServer? server;
    int attempts = 0;
    SocketException? lastError;
    for (int i = 0; i < PeerProtocol.maxPortAttempts; i++) {
      final int candidate = _requestedPort + i;
      if (candidate > 65535) break;
      try {
        server = await HttpServer.bind(bindAddress, candidate);
        attempts = i;
        break;
      } on SocketException catch (error) {
        lastError = error;
      }
    }
    if (server == null) {
      throw PeerConnectionException(
        '端口 ' + _requestedPort.toString() + ' 起连续 ' +
            PeerProtocol.maxPortAttempts.toString() + ' 个端口都被占用',
        cause: lastError,
      );
    }
    server.autoCompress = false;
    _http = server;
    _running = true;
    final DateTime startedAt = DateTime.now();
    final PeerServerInfo info = PeerServerInfo(
      host: server.address.address,
      port: server.port,
      token: code,
      root: guard.root,
      startedAt: startedAt,
      shell: _defaultShell,
      portSearchAttempts: attempts,
    );
    _info = info;
    server.listen(
      _handleRequest,
      onError: (Object error, StackTrace stack) {
        // 单个连接错误不停止服务。
      },
      cancelOnError: false,
    );
    if (_enableBeacon) {
      _beacon = PeerBeaconBroadcaster(
        beacon: PeerBeacon(
          name: Platform.localHostname,
          port: server.port,
          version: PeerProtocol.version,
          rootName: guard.rootName,
          tokenRequired: true,
        ),
      );
      await _beacon!.start();
    }
    return info;
  }

  /// 重新生成访问码并广播通知。
  Future<String> regenerateAccessCode() async {
    final String code = PeerProtocol.generateAccessCode();
    _accessCode = code;
    final PeerServerInfo? current = _info;
    if (current != null) {
      _info = PeerServerInfo(
        host: current.host,
        port: current.port,
        token: code,
        root: current.root,
        startedAt: current.startedAt,
        shell: current.shell,
        portSearchAttempts: current.portSearchAttempts,
      );
    }
    if (!_accessCodeController.isClosed) _accessCodeController.add(code);
    return code;
  }

  /// 切换根目录（服务运行中也可用）。
  Future<void> updateRoot(String newRoot) async {
    final PathGuard guard = PathGuard(root: newRoot);
    await guard.validate();
    _guard = guard;
    _fileService = FileService(guard: guard, maxUploadBytes: maxUploadBytes);
    final PeerServerInfo? current = _info;
    if (current != null) {
      _info = PeerServerInfo(
        host: current.host,
        port: current.port,
        token: current.token,
        root: guard.root,
        startedAt: current.startedAt,
        shell: current.shell,
        portSearchAttempts: current.portSearchAttempts,
      );
    }
  }

  /// 停止服务并清理终端子进程。
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    _beacon?.stop();
    _beacon = null;
    await _terminalService?.closeAll(force: true);
    _terminalService = null;
    final HttpServer? server = _http;
    _http = null;
    if (server != null) {
      try {
        await server.close(force: true);
      } on Object {
        // 已关闭。
      }
    }
    _info = null;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    _activeRequests++;
    final String path = request.uri.path;
    try {
      if (request.method == 'OPTIONS') {
        _writeCors(request.response);
        request.response.statusCode = HttpStatus.noContent;
        await drainRequest(request);
        await request.response.close();
        return;
      }
      _writeCors(request.response);
      if (path == '/api/ping' || path == '/api/info') {
        await _handlePing(request);
        return;
      }
      if (path == PeerProtocol.terminalPath) {
        await _handleTerminal(request);
        return;
      }
      if (path == '/api/auth') {
        await _handleAuth(request);
        return;
      }
      if (!path.startsWith('/api/')) {
        throw PeerNotFoundException('没有这个接口：' + path);
      }
      await _authorize(request);
      await _dispatch(request, path);
    } on PeerException catch (error) {
      await _safeWriteError(request.response, error);
      await drainRequest(request);
    } on SocketException catch (error) {
      await _safeWriteError(
        request.response,
        PeerException(
          PeerErrorCode.internal,
          '网络错误：' + error.message,
          statusCode: 500,
        ),
      );
    } on Object catch (error, stack) {
      stderr.writeln('pobr_peer 未处理异常: ' + error.toString() + '\n' + stack.toString());
      await _safeWriteError(
        request.response,
        PeerException(
          PeerErrorCode.internal,
          '服务内部错误：' + error.toString(),
          statusCode: 500,
        ),
      );
    } finally {
      _activeRequests--;
    }
  }

  void _writeCors(HttpResponse response) {
    response.headers.set('Access-Control-Allow-Origin', '*');
    response.headers.set(
      'Access-Control-Allow-Headers',
      'Content-Type, ' + PeerProtocol.tokenHeader + ', Authorization, ' +
          PeerProtocol.filenameHeader,
    );
    response.headers.set(
      'Access-Control-Allow-Methods',
      'GET, POST, DELETE, OPTIONS',
    );
    response.headers.set(
      'Access-Control-Expose-Headers',
      PeerProtocol.serverHeader,
    );
  }

  Future<void> _safeWriteError(HttpResponse response, PeerException error) async {
    try {
      await writeError(response, error);
    } on Object {
      // 响应可能已经开始，无法再写错误。
    }
  }

  Future<void> _handlePing(HttpRequest request) async {
    final PeerServerInfo? info = _info;
    if (info == null) {
      throw PeerException(
        PeerErrorCode.unavailable,
        '服务尚未启动',
        statusCode: 503,
      );
    }
    await writeJson(request.response, HttpStatus.ok, <String, Object?>{
      'ok': true,
      'app': PeerProtocol.appName,
      'version': PeerProtocol.version,
      'name': Platform.localHostname,
      'os': Platform.operatingSystem,
      'port': info.port,
      'authRequired': true,
      'rootName': _guard?.rootName,
      'startedAt': info.startedAt.toUtc().toIso8601String(),
      'shell': _defaultShell.wireName,
      'api': <String>[
        'GET /api/fs/home',
        'GET /api/fs/list?path=',
        'GET /api/fs/download?path=',
        'POST /api/fs/upload?path=',
        'DELETE /api/fs?path=',
        'GET /api/fs/thumb?path=',
        'POST /api/fs/mkdir?path=&name=',
        'POST /api/fs/rename?path=&name=',
        PeerProtocol.terminalPath,
      ],
    });
  }

  Future<void> _handleAuth(HttpRequest request) async {
    if (request.method != 'POST') {
      await drainRequest(request);
      throw PeerException(
        PeerErrorCode.methodNotAllowed,
        '请用 POST',
        statusCode: HttpStatus.methodNotAllowed,
      );
    }
    final Map<String, Object?> body = await readJsonBody(request);
    final Object? raw = body['code'] ?? body['token'];
    final String? candidate = raw is String
        ? PeerProtocol.normalizeAccessCode(raw)
        : null;
    final String? client = candidate == null
        ? null
        : await _checkToken(candidate);
    if (client == null) {
      throw PeerAuthException('访问码不正确');
    }
    await writeJson(request.response, HttpStatus.ok, <String, Object?>{
      'ok': true,
      'token': _accessCode,
      'client': client,
      'app': PeerProtocol.appName,
      'version': PeerProtocol.version,
    });
  }

  Future<void> _dispatch(HttpRequest request, String path) async {
    final FileService? files = _fileService;
    if (files == null) {
      throw PeerException(
        PeerErrorCode.unavailable,
        '文件服务未就绪',
        statusCode: 503,
      );
    }
    switch (path) {
      case '/api/fs/home':
        _requireMethod(request, <String>['GET']);
        await writeJson(
          request.response,
          HttpStatus.ok,
          <String, Object?>{'ok': true, ...(await files.describe()).toJson()},
        );
        return;
      case '/api/fs/list':
        _requireMethod(request, <String>['GET']);
        final String target = optionalQueryParam(request, 'path') ?? '';
        final DirectoryListing listing = await files.list(target);
        await writeJson(request.response, HttpStatus.ok, <String, Object?>{
          'ok': true,
          ...listing.toJson(),
        });
        return;
      case '/api/fs/download':
        _requireMethod(request, <String>['GET']);
        await _handleDownload(request, files);
        return;
      case '/api/fs/thumb':
        _requireMethod(request, <String>['GET']);
        await _handleThumb(request, files);
        return;
      case '/api/fs/upload':
        _requireMethod(request, <String>['POST', 'PUT']);
        await _handleUpload(request, files);
        return;
      case '/api/fs':
        _requireMethod(request, <String>['DELETE']);
        await _handleDelete(request, files);
        return;
      case '/api/fs/mkdir':
        _requireMethod(request, <String>['POST']);
        await _handleMkdir(request, files);
        return;
      case '/api/fs/rename':
        _requireMethod(request, <String>['POST']);
        await _handleRename(request, files);
        return;
      default:
        await drainRequest(request);
        throw PeerNotFoundException('没有这个接口：' + path);
    }
  }

  void _requireMethod(HttpRequest request, List<String> allowed) {
    if (allowed.contains(request.method)) return;
    throw PeerException(
      PeerErrorCode.methodNotAllowed,
      '不支持 ' + request.method,
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  Future<void> _handleDownload(HttpRequest request, FileService files) async {
    final String target = optionalQueryParam(request, 'path') ?? '';
    final DownloadTarget download = await files.downloadTarget(target);
    final File file = download.file;
    final HttpResponse response = request.response;
    response.statusCode = HttpStatus.ok;
    response.headers.contentType = ContentType.parse(
      PeerProtocol.contentTypeFor(download.name),
    );
    response.headers.set(
      'Content-Disposition',
      "attachment; filename*=UTF-8''" + Uri.encodeComponent(download.name),
    );
    response.headers.set(PeerProtocol.serverHeader, PeerProtocol.serverIdentity);
    response.headers.set('Cache-Control', 'no-store');
    response.contentLength = await file.length();
    await response.addStream(file.openRead());
    await response.close();
  }

  Future<void> _handleThumb(HttpRequest request, FileService files) async {
    final String target = optionalQueryParam(request, 'path') ?? '';
    final Uint8List bytes = await files.thumbnail(target);
    final String name = target.split('/').last;
    final HttpResponse response = request.response;
    response.statusCode = HttpStatus.ok;
    response.headers.contentType = ContentType.parse(
      PeerProtocol.contentTypeFor(name),
    );
    response.headers.set(PeerProtocol.serverHeader, PeerProtocol.serverIdentity);
    response.headers.set('Cache-Control', 'no-store');
    response.contentLength = bytes.length;
    response.add(bytes);
    await response.close();
  }

  Future<void> _handleUpload(HttpRequest request, FileService files) async {
    final String directory = optionalQueryParam(request, 'path') ?? '';
    final bool overwrite = boolParam(request, 'overwrite', fallback: true);
    final int declared = request.contentLength;
    if (declared > maxUploadBytes) {
      await drainRequest(request);
      throw PeerPayloadTooLargeException(
        '上传超过上限 ' + maxUploadBytes.toString() + ' 字节',
      );
    }
    final String contentType = request.headers.contentType?.toString() ?? '';
    String? boundary;
    if (contentType.toLowerCase().startsWith('multipart/form-data')) {
      boundary = request.headers.contentType?.parameters['boundary'];
      if (boundary == null || boundary.isEmpty) {
        await drainRequest(request);
        throw PeerBadRequestException('multipart 缺少 boundary');
      }
    }
    String? filename;
    if (boundary == null) {
      final String? header = optionalQueryParam(request, 'filename') ??
          _headerValue(request, PeerProtocol.filenameHeader);
      if (header != null && header.isNotEmpty) {
        filename = Uri.decodeComponent(header);
      }
    }
    final TransferResult result = await files.upload(
      directory: directory,
      filename: filename,
      body: request,
      multipartBoundary: boundary,
      overwrite: overwrite,
      contentType: contentType,
    );
    await writeJson(request.response, HttpStatus.ok, <String, Object?>{
      'ok': true,
      'path': result.path,
      'bytes': result.bytes,
      'elapsedMs': result.elapsed.inMilliseconds,
      if (result.localPath != null) 'localPath': result.localPath,
      'overwritten': result.overwritten,
    });
  }

  Future<void> _handleDelete(HttpRequest request, FileService files) async {
    final String target = queryParam(request, 'path');
    final bool recursive = boolParam(request, 'recursive');
    await files.delete(target, recursive: recursive);
    await writeJson(request.response, HttpStatus.ok, <String, Object?>{
      'ok': true,
      'path': target,
    });
  }

  Future<void> _handleMkdir(HttpRequest request, FileService files) async {
    await drainRequest(request);
    final String parent = optionalQueryParam(request, 'path') ?? '';
    final String name = queryParam(request, 'name');
    final String created = await files.mkdir(parent, name);
    await writeJson(request.response, HttpStatus.ok, <String, Object?>{
      'ok': true,
      'path': created,
    });
  }

  Future<void> _handleRename(HttpRequest request, FileService files) async {
    await drainRequest(request);
    final String target = queryParam(request, 'path');
    final String name = queryParam(request, 'name');
    final String renamed = await files.rename(target, name);
    await writeJson(request.response, HttpStatus.ok, <String, Object?>{
      'ok': true,
      'path': renamed,
    });
  }

  Future<void> _handleTerminal(HttpRequest request) async {
    if (request.uri.path != PeerProtocol.terminalPath) {
      throw PeerNotFoundException('没有这个 WebSocket 接口');
    }
    await _authorize(request);
    final TerminalService? terminals = _terminalService;
    if (terminals == null) {
      throw PeerException(
        PeerErrorCode.unavailable,
        '终端服务未就绪',
        statusCode: 503,
      );
    }
    final PeerShell? shell = PeerShell.fromWireName(
      optionalQueryParam(request, 'shell'),
    );
    final int cols = intParam(request, 'cols') ?? 120;
    final int rows = intParam(request, 'rows') ?? 30;
    final WebSocket socket;
    try {
      socket = await WebSocketTransformer.upgrade(request);
    } on Object catch (error) {
      throw PeerConnectionException(
        'WebSocket 升级失败：' + error.toString(),
        cause: error,
      );
    }
    await terminals.attach(
      socket,
      shell: shell,
      size: TerminalSize(cols: cols, rows: rows),
    );
  }

  /// 鉴权：访问码 / 扩展校验器；失败抛 401。
  Future<void> _authorize(HttpRequest request) async {
    final String? token = PeerProtocol.extractToken(
      requestHeaders(request),
      uri: request.uri,
    );
    if (token == null || token.isEmpty) {
      throw PeerAuthException(
        '缺少访问码：请在请求头 X-Pobr-Token 中带上被控端显示的 6 位访问码',
        PeerErrorCode.authRequired,
      );
    }
    final String? client = await _checkToken(token);
    if (client == null) {
      throw PeerAuthException('访问码不正确');
    }
  }

  Future<String?> _checkToken(String token) async {
    final PeerTokenValidator? validator = _tokenValidator;
    if (validator != null) {
      final String? client = await validator(token);
      if (client != null) return client;
    }
    final String? expected = _accessCode;
    if (expected == null) return null;
    final String normalized = PeerProtocol.normalizeAccessCode(token) ?? token;
    if (PeerProtocol.constantTimeEquals(normalized, expected)) {
      return 'access-code';
    }
    return null;
  }

  String? _headerValue(HttpRequest request, String name) {
    final List<String>? values = request.headers[name];
    if (values != null && values.isNotEmpty) return values.first;
    // 头名大小写不敏感，逐项比对。
    String? found;
    request.headers.forEach((String key, List<String> value) {
      if (key.toLowerCase() == name.toLowerCase() && value.isNotEmpty) {
        found = value.first;
      }
    });
    return found;
  }

  String _normalizeRoot(String root) => PathGuard.normalizePath(root);
}
