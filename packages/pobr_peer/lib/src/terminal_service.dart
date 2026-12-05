/// 被控端终端服务：把本地 shell 子进程桥接到 WebSocket。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'errors.dart';
import 'models.dart';
import 'protocol.dart';

/// 终端 WebSocket 协议帧类型（客户端与服务端共用）。
abstract final class TerminalFrame {
  static const String ready = 'ready';
  static const String output = 'output';
  static const String input = 'input';
  static const String resize = 'resize';
  static const String ping = 'ping';
  static const String pong = 'pong';
  static const String exit = 'exit';
  static const String error = 'error';
  static const String close = 'close';

  /// 输出流名。
  static const String stdout = 'stdout';
  static const String stderr = 'stderr';
}

/// 一个终端会话：shell 子进程 + WebSocket。
class TerminalSession {
  TerminalSession._({
    required this.id,
    required this.shell,
    required WebSocket socket,
    required Process process,
    required this.size,
  }) : _socket = socket,
       _process = process;

  /// 会话 id，方便日志定位。
  final String id;

  /// 使用的 shell。
  final PeerShell shell;

  /// 客户端请求的尺寸（本版只记录，不改变 shell 行为）。
  TerminalSize size;

  final WebSocket _socket;
  final Process _process;
  final Completer<int?> _closed = Completer<int?>();
  StreamSubscription<String>? _stdout;
  StreamSubscription<String>? _stderr;
  Timer? _heartbeat;
  Timer? _idle;
  DateTime _lastClientMessage = DateTime.now();
  bool _closing = false;
  int? _exitCode;

  /// shell 进程号。
  int get pid => _process.pid;

  /// 是否已经关闭。
  bool get isClosed => _closed.isCompleted;

  /// 进程退出码（关闭后可用）。
  int? get exitCode => _exitCode;

  /// 关闭时完成，值为退出码。
  Future<int?> get done => _closed.future;

  /// 把用户输入写进 shell stdin。
  void write(String data) {
    if (_closing || data.isEmpty) return;
    _lastClientMessage = DateTime.now();
    try {
      _process.stdin.add(utf8.encode(data));
    } on Object {
      // 进程已退出时写 stdin 会抛错，交给关闭流程处理。
    }
  }

  /// 记录新的尺寸；本版不真正改变 shell 的窗口大小。
  void resize(int cols, int rows) {
    if (cols <= 0 || rows <= 0) return;
    size = TerminalSize(cols: cols, rows: rows);
  }

  /// 主动关闭：先关 stdin 让 shell 自己退出，再兜底终止。
  Future<void> close({bool force = false}) async {
    if (_closing) return;
    _closing = true;
    _heartbeat?.cancel();
    _idle?.cancel();
    if (!force) {
      try {
        await _process.stdin.close();
      } on Object {
        // 忽略。
      }
    }
    final int? code = await _waitExit(
      force ? const Duration(milliseconds: 300) : const Duration(seconds: 3),
    );
    if (code == null) {
      await _killTree();
    }
    await _finish();
  }

  Future<int?> _waitExit(Duration timeout) async {
    try {
      return await _process.exitCode.timeout(timeout);
    } on TimeoutException {
      return null;
    }
  }

  Future<void> _killTree() async {
    try {
      _process.kill(ProcessSignal.sigkill);
    } on Object {
      // 忽略。
    }
    if (Platform.isWindows) {
      try {
        await Process.run(
          'taskkill',
          <String>['/PID', _process.pid.toString(), '/T', '/F'],
          runInShell: false,
        ).timeout(const Duration(seconds: 3));
      } on Object {
        // taskkill 不存在时就算了。
      }
    }
    await _waitExit(const Duration(seconds: 2));
  }

  void _startTimers({
    required Duration heartbeatInterval,
    required Duration idleTimeout,
  }) {
    if (heartbeatInterval > Duration.zero) {
      _heartbeat = Timer.periodic(heartbeatInterval, (Timer timer) {
        _send(<String, Object?>{'type': TerminalFrame.ping});
      });
    }
    if (idleTimeout > Duration.zero) {
      _idle = Timer.periodic(const Duration(seconds: 5), (Timer timer) {
        if (DateTime.now().difference(_lastClientMessage) > idleTimeout) {
          _sendError(PeerErrorCode.terminalTimeout, '终端空闲超时，已断开');
          unawaited(close());
        }
      });
    }
  }

  void _bindOutput() {
    const StreamTransformer<List<int>, String> decoder =
        Utf8Decoder(allowMalformed: true);
    _stdout = _process.stdout
        .transform(decoder)
        .listen((String data) => _sendOutput(TerminalFrame.stdout, data));
    _stderr = _process.stderr
        .transform(decoder)
        .listen((String data) => _sendOutput(TerminalFrame.stderr, data));
    unawaited(_process.exitCode.then((int code) async {
      _exitCode = code;
      if (!_closing) {
        await _finish();
      }
    }));
  }

  void _sendOutput(String stream, String data) {
    if (data.isEmpty) return;
    _send(<String, Object?>{
      'type': TerminalFrame.output,
      'stream': stream,
      'data': data,
    });
  }

  void _sendError(String code, String message) {
    _send(<String, Object?>{
      'type': TerminalFrame.error,
      'code': code,
      'message': message,
    });
  }

  void _send(Map<String, Object?> frame) {
    try {
      _socket.add(PeerProtocol.encodeJson(frame));
    } on Object {
      // socket 已关闭。
    }
  }

  Future<void> _finish() async {
    _heartbeat?.cancel();
    _idle?.cancel();
    await _stdout?.cancel();
    await _stderr?.cancel();
    if (!_closing) _closing = true;
    if (!isClosed) {
      _send(<String, Object?>{
        'type': TerminalFrame.exit,
        'code': _exitCode,
      });
      _closed.complete(_exitCode);
    }
    try {
      await _socket.close(WebSocketStatus.normalClosure);
    } on Object {
      // 已关闭。
    }
  }
}

/// 终端服务：创建/跟踪 shell 会话。
class TerminalService {
  TerminalService({
    this.defaultShell = PeerShell.powerShell,
    this.heartbeatInterval = PeerProtocol.defaultHeartbeatInterval,
    this.idleTimeout = PeerProtocol.defaultTerminalIdleTimeout,
    this.maxSessions = 8,
  });

  /// 默认 shell。
  final PeerShell defaultShell;

  /// 服务端主动 ping 的间隔。
  final Duration heartbeatInterval;

  /// 客户端多久没有任何消息就断开。
  final Duration idleTimeout;

  /// 同时最多几个终端。
  final int maxSessions;

  final Set<TerminalSession> _sessions = <TerminalSession>{};

  /// 当前活跃会话数。
  int get activeSessions => _sessions.length;

  /// 把一个已升级的 WebSocket 变成终端。
  ///
  /// 调用前必须完成鉴权。
  Future<TerminalSession> attach(
    WebSocket socket, {
    PeerShell? shell,
    TerminalSize? size,
  }) async {
    if (_sessions.length >= maxSessions) {
      try {
        await socket.close(
          WebSocketStatus.policyViolation,
          '终端数量已达上限',
        );
      } on Object {
        // 忽略。
      }
      throw TerminalException(
        PeerErrorCode.unavailable,
        '终端数量已达上限 ' + maxSessions.toString(),
      );
    }
    final PeerShell useShell = shell ?? defaultShell;
    final TerminalSize useSize = size ?? const TerminalSize();
    final Process process = await _startProcess(useShell);
    final TerminalSession session = TerminalSession._(
      id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      shell: useShell,
      socket: socket,
      process: process,
      size: useSize,
    );
    _sessions.add(session);
    unawaited(session.done.whenComplete(() => _sessions.remove(session)));
    socket.listen(
      (Object? data) => _handleFrame(session, data),
      onError: (Object error, StackTrace stack) {
        unawaited(session.close(force: true));
      },
      onDone: () {
        unawaited(session.close(force: true));
      },
      cancelOnError: true,
    );
    session._bindOutput();
    session._startTimers(
      heartbeatInterval: heartbeatInterval,
      idleTimeout: idleTimeout,
    );
    // PowerShell 5.1 走管道时不是 UTF-8；只切代码页，不改 Console 编码，
    // 否则回显里的中文会乱码（见 _e2e/peer 的编码探针记录）。
    if (useShell != PeerShell.cmd) {
      session.write('chcp 65001' + _newline);
    }
    final String? cwd = _currentDirectory();
    session._send(<String, Object?>{
      'type': TerminalFrame.ready,
      'shell': useShell.wireName,
      'pid': process.pid,
      'cols': useSize.cols,
      'rows': useSize.rows,
      'cwd': cwd,
    });
    return session;
  }

  /// 关闭所有会话（服务停止时调用）。
  Future<void> closeAll({bool force = true}) async {
    final List<TerminalSession> sessions = _sessions.toList();
    _sessions.clear();
    await Future.wait(
      sessions.map((TerminalSession s) => s.close(force: force)),
    );
  }

  void _handleFrame(TerminalSession session, Object? data) {
    if (data is! String) return;
    Map<String, Object?> frame;
    try {
      frame = PeerProtocol.decodeJsonObject(data, label: 'terminal frame');
    } on PeerException {
      return;
    }
    final String type = (frame['type'] as String?) ?? '';
    switch (type) {
      case TerminalFrame.input:
        final Object? payload = frame['data'];
        if (payload is String) session.write(payload);
        break;
      case TerminalFrame.resize:
        final Object? cols = frame['cols'];
        final Object? rows = frame['rows'];
        if (cols is num && rows is num) {
          session.resize(cols.toInt(), rows.toInt());
        }
        break;
      case TerminalFrame.ping:
        session._send(<String, Object?>{
          'type': TerminalFrame.pong,
          'ts': frame['ts'],
        });
        break;
      case TerminalFrame.close:
        unawaited(session.close());
        break;
      default:
        break;
    }
  }

  Future<Process> _startProcess(PeerShell shell) async {
    try {
      if (Platform.isWindows) {
        switch (shell) {
          case PeerShell.powerShell:
            return await Process.start(
              'powershell.exe',
              <String>['-NoLogo', '-NoProfile'],
              runInShell: false,
            );
          case PeerShell.pwsh:
            return await Process.start(
              'pwsh.exe',
              <String>['-NoLogo', '-NoProfile'],
              runInShell: false,
            );
          case PeerShell.cmd:
            return await Process.start(
              'cmd.exe',
              <String>['/Q'],
              runInShell: false,
            );
        }
      }
      return await Process.start(
        '/bin/sh',
        <String>['-i'],
        runInShell: false,
      );
    } on ProcessException catch (error) {
      throw TerminalException(
        PeerErrorCode.terminalStartFailed,
        '启动 ' + shell.executable + ' 失败：' + error.message,
        cause: error,
      );
    }
  }

  static String get _newline => Platform.isWindows ? '\r\n' : '\n';

  static String? _currentDirectory() {
    final String? value =
        Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    return value;
  }
}
