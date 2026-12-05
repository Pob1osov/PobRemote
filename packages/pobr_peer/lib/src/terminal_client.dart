/// 主控端终端客户端：WebSocket + JSON 帧。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'errors.dart';
import 'models.dart';
import 'protocol.dart';
import 'terminal_service.dart';

/// 终端建立后的元信息。
class PeerTerminalInfo {
  const PeerTerminalInfo({
    required this.shell,
    required this.pid,
    this.cwd,
    this.cols = 120,
    this.rows = 30,
  });

  factory PeerTerminalInfo.fromJson(Map<String, Object?> json) {
    return PeerTerminalInfo(
      shell: PeerShell.fromWireName(
        json['shell'] is String ? json['shell']! as String : null,
      ),
      pid: json['pid'] is num ? (json['pid']! as num).toInt() : 0,
      cwd: json['cwd'] is String ? json['cwd']! as String : null,
      cols: json['cols'] is num ? (json['cols']! as num).toInt() : 120,
      rows: json['rows'] is num ? (json['rows']! as num).toInt() : 30,
    );
  }

  final PeerShell shell;
  final int pid;
  final String? cwd;
  final int cols;
  final int rows;
}

/// 一个已经建立的终端会话。
///
/// [output] 把 stdout 和 stderr 合并成文本流；UI 用等宽字体 + AnsiParser 渲染。
/// 断线时 [closed] 以 null 结束，[closeReason] 给出可展示的提示。
class PeerTerminalSession {
  PeerTerminalSession._({
    required WebSocket socket,
    required this.shell,
    required this.size,
  }) : _socket = socket;

  /// 重连提示文案（本版不自动重连）。
  static const String reconnectHint = '终端连接已断开，请重新打开终端。';

  final PeerShell shell;

  /// 最近一次请求的尺寸。
  TerminalSize size;

  final WebSocket _socket;
  final StreamController<String> _output =
      StreamController<String>.broadcast();
  final StreamController<String> _stdout =
      StreamController<String>.broadcast();
  final StreamController<String> _stderr =
      StreamController<String>.broadcast();
  final StreamController<String> _errors =
      StreamController<String>.broadcast();
  final Completer<int?> _closed = Completer<int?>();
  Timer? _heartbeat;
  StreamSubscription<Object?>? _socketSubscription;
  PeerTerminalInfo? _info;
  String? _closeReason;
  bool _closing = false;

  /// 合并的 stdout+stderr 文本流。
  Stream<String> get output => _output.stream;

  /// 仅 stdout。
  Stream<String> get stdout => _stdout.stream;

  /// 仅 stderr（PowerShell 的错误流看起来混在输出里，仅供区分用）。
  Stream<String> get stderr => _stderr.stream;

  /// 服务端/连接错误消息。
  Stream<String> get errors => _errors.stream;

  /// 建立后的信息（收到 ready 帧后非 null）。
  PeerTerminalInfo? get info => _info;

  /// 是否已关闭。
  bool get isClosed => _closed.isCompleted;

  /// 关闭原因（可展示给用户）。
  String? get closeReason => _closeReason;

  /// 退出码；异常断线为 null。
  Future<int?> get closed => _closed.future;

  /// 写用户输入（字符串按 UTF-8 发送）。
  /// 写一整行：自动补 CRLF（命令行式 UI 直接用这个）。
  void writeLine(String line) =>
      write(line.endsWith('\n') ? line : line + '\r\n');

  void write(String data) {
    if (_closing || data.isEmpty) return;
    _send(<String, Object?>{'type': TerminalFrame.input, 'data': data});
  }

  /// 换行/回车都可以直接用 write。
  /// 更新尺寸（服务端本版忽略，但会记录）。
  void resize(int cols, int rows) {
    if (cols <= 0 || rows <= 0) return;
    size = TerminalSize(cols: cols, rows: rows);
    _send(<String, Object?>{
      'type': TerminalFrame.resize,
      'cols': cols,
      'rows': rows,
    });
  }

  /// 主动发心跳。
  void ping() {
    _send(<String, Object?>{
      'type': TerminalFrame.ping,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// 关闭会话。
  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    _send(<String, Object?>{'type': TerminalFrame.close});
    await _shutdown(null, '客户端主动关闭');
  }

  void _send(Map<String, Object?> frame) {
    try {
      _socket.add(jsonEncode(frame));
    } on Object {
      // socket 已关闭。
    }
  }

  void _handle(String text) {
    if (_closing || isClosed) return;
    Map<String, Object?> frame;
    try {
      final Object? decoded = jsonDecode(text);
      if (decoded is! Map) return;
      frame = decoded.map<String, Object?>(
        (Object? key, Object? value) => MapEntry<String, Object?>(key.toString(), value),
      );
    } on FormatException {
      return;
    }
    final String type = (frame['type'] as String?) ?? '';
    switch (type) {
      case TerminalFrame.ready:
        _info = PeerTerminalInfo.fromJson(frame);
        break;
      case TerminalFrame.output:
        final Object? data = frame['data'];
        if (data is String && data.isNotEmpty) {
          if (!_output.isClosed) _output.add(data);
          if (frame['stream'] == TerminalFrame.stderr) {
            if (!_stderr.isClosed) _stderr.add(data);
          } else if (!_stdout.isClosed) {
            _stdout.add(data);
          }
        }
        break;
      case TerminalFrame.error:
        final Object? message = frame['message'];
        final String text =
            message is String && message.isNotEmpty ? message : '终端错误';
        if (!_errors.isClosed) _errors.add(text);
        break;
      case TerminalFrame.exit:
        final Object? code = frame['code'];
        unawaited(
          _shutdown(
            code is num ? code.toInt() : null,
            'shell 已退出',
          ),
        );
        break;
      case TerminalFrame.pong:
      case TerminalFrame.ping:
      case TerminalFrame.resize:
        break;
      default:
        break;
    }
  }

  Future<void> _shutdown(int? exitCode, String reason) async {
    _closing = true;
    _heartbeat?.cancel();
    _heartbeat = null;
    final StreamSubscription<Object?>? subscription = _socketSubscription;
    _socketSubscription = null;
    if (subscription != null) {
      try {
        await subscription.cancel();
      } on Object {
        // 已取消。
      }
    }
    if (!isClosed) {
      _closeReason = reason;
      _closed.complete(exitCode);
    }
    try {
      await _socket.close(WebSocketStatus.normalClosure);
    } on Object {
      // 已关闭。
    }
    await _output.close();
    await _stdout.close();
    await _stderr.close();
    await _errors.close();
  }

  /// 由 TerminalClient 调用：绑定 socket 事件。
  void _bind() {
    _socketSubscription = _socket.listen(
      (Object? data) {
        if (data is String) _handle(data);
      },
      onError: (Object error, StackTrace stack) {
        if (!_errors.isClosed) {
          _errors.add('终端连接错误：' + error.toString());
        }
      },
      onDone: () {
        unawaited(_shutdown(null, reconnectHint));
      },
      cancelOnError: false,
    );
    _heartbeat = Timer.periodic(PeerProtocol.defaultHeartbeatInterval, (
      Timer timer,
    ) {
      if (_closing || isClosed) return;
      ping();
    });
  }
}

/// 终端客户端。
class TerminalClient {
  TerminalClient({
    required Uri baseUri,
    required String token,
    this.connectTimeout = const Duration(seconds: 8),
  }) : _baseUri = baseUri,
       _token = token;

  final Uri _baseUri;
  final String _token;
  final Duration connectTimeout;

  /// 建立终端会话。
  Future<PeerTerminalSession> connect({
    PeerShell? shell,
    int cols = 120,
    int rows = 30,
  }) async {
    final PeerShell useShell = shell ?? PeerShell.powerShell;
    final Uri uri = (_baseUri.scheme == 'https' || _baseUri.scheme == 'wss')
        ? _baseUri.replace(
            scheme: 'wss',
            path: _baseUri.path + PeerProtocol.terminalPath,
            queryParameters: <String, String>{
              'shell': useShell.wireName,
              'cols': cols.toString(),
              'rows': rows.toString(),
              'token': _token,
            },
          )
        : _baseUri.replace(
            scheme: 'ws',
            path: _baseUri.path + PeerProtocol.terminalPath,
            queryParameters: <String, String>{
              'shell': useShell.wireName,
              'cols': cols.toString(),
              'rows': rows.toString(),
              'token': _token,
            },
          );
    final WebSocket socket;
    try {
      socket = await WebSocket.connect(
        uri.toString(),
        headers: <String, Object>{PeerProtocol.tokenHeader: _token},
      ).timeout(connectTimeout);
    } on TimeoutException catch (error) {
      throw PeerConnectionException('连接终端超时', cause: error);
    } on WebSocketException catch (error) {
      throw PeerConnectionException(
        '连接终端失败：' + error.message,
        cause: error,
      );
    } on SocketException catch (error) {
      throw PeerConnectionException(
        '连接终端失败：' + error.message,
        cause: error,
      );
    }
    final PeerTerminalSession session = PeerTerminalSession._(
      socket: socket,
      shell: useShell,
      size: TerminalSize(cols: cols, rows: rows),
    );
    session._bind();
    return session;
  }
}
