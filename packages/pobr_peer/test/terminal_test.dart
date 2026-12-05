import 'dart:async';
import 'dart:io';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

Future<String> _expectOutput(
  Stream<String> stream,
  bool Function(String chunk) match, {
  Duration timeout = const Duration(seconds: 25),
}) async {
  final Completer<String> completer = Completer<String>();
  final StringBuffer seen = StringBuffer();
  final StreamSubscription<String> subscription = stream.listen((String chunk) {
    seen.write(chunk);
    if (!completer.isCompleted && match(chunk)) completer.complete(chunk);
  });
  try {
    return await completer.future.timeout(
      timeout,
      onTimeout: () => throw TimeoutException('等待输出超时，已收到：' + seen.toString()),
    );
  } finally {
    await subscription.cancel();
  }
}

Future<PeerTerminalInfo> _waitInfo(
  PeerTerminalSession session, {
  Duration timeout = const Duration(seconds: 25),
}) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (session.info == null) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('等待 ready 帧超时');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return session.info!;
}

Future<bool> _processAlive(int pid) async {
  final ProcessResult result = await Process.run(
    'tasklist',
    <String>['/FI', 'PID eq ' + pid.toString(), '/NH'],
  );
  return result.stdout.toString().contains(pid.toString());
}

void main() {
  group('终端（真 powershell.exe 子进程）', () {
    late Directory root;
    late PeerServer server;
    late TerminalClient client;
    final List<PeerTerminalSession> sessions = <PeerTerminalSession>[];

    setUp(() async {
      root = await Directory.systemTemp.createTemp('pobr-term-');
      server = PeerServer(
        root: root.path,
        port: 0,
        bindAddress: '127.0.0.1',
        accessCode: '112233',
      );
      final PeerServerInfo info = await server.start();
      client = TerminalClient(baseUri: info.baseUri, token: '112233');
    });

    tearDown(() async {
      for (final PeerTerminalSession session in sessions) {
        if (!session.isClosed) await session.close();
      }
      sessions.clear();
      await server.stop();
      await root.delete(recursive: true);
    });

    test('启动 powershell、写入命令并收到包含标记的输出', () async {
      final PeerTerminalSession session =
          await client.connect(shell: PeerShell.powerShell, cols: 120, rows: 30);
      sessions.add(session);
      final PeerTerminalInfo info = await _waitInfo(session);
      expect(info.shell, PeerShell.powerShell);
      expect(info.pid, greaterThan(0));
      expect(info.cols, 120);
      expect(info.rows, 30);
      expect(server.activeTerminals, 1);

      final Future<String> future = _expectOutput(
        session.output,
        (String chunk) => chunk.contains('pobr-ok-12346'),
      );
      session.writeLine(r'$x = 12345; Write-Output (' + "'pobr-ok-' + (" + r'$x + 1))');
      await future;
    });

    test('stderr 管道单独转发', () async {
      final PeerTerminalSession session = await client.connect();
      sessions.add(session);
      await _waitInfo(session);
      final Future<String> future = _expectOutput(
        session.stderr,
        (String chunk) => chunk.contains('pobr-stderr'),
      );
      session.writeLine("[Console]::Error.WriteLine('pobr-stderr')");
      await future;
    });

    test('resize 帧被服务端接受且不打断会话', () async {
      final PeerTerminalSession session = await client.connect();
      sessions.add(session);
      await _waitInfo(session);
      session.resize(100, 40);
      final Future<String> future = _expectOutput(
        session.output,
        (String chunk) => chunk.contains('pobr-resize-ok'),
      );
      session.writeLine("Write-Output 'pobr-resize-ok'");
      await future;
    });

    test('关闭终端后 shell 进程退出，activeTerminals 归零', () async {
      final PeerTerminalSession session = await client.connect();
      final PeerTerminalInfo info = await _waitInfo(session);
      expect(await _processAlive(info.pid), isTrue);

      final Future<int?> closed = session.closed;
      await session.close();
      final int? code = await closed.timeout(const Duration(seconds: 20));
      expect(code, anyOf(isNull, 0, 1));
      expect(session.isClosed, isTrue);

      bool alive = await _processAlive(info.pid);
      for (int i = 0; i < 20 && alive; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        alive = await _processAlive(info.pid);
      }
      expect(alive, isFalse);
      expect(server.activeTerminals, 0);
    });

    test('exit 命令让会话正常结束', () async {
      final PeerTerminalSession session = await client.connect();
      sessions.add(session);
      await _waitInfo(session);
      final Future<int?> closed = session.closed;
      session.writeLine('exit');
      final int? code = await closed.timeout(const Duration(seconds: 20));
      expect(code, 0);
    });

    test('cmd.exe 也能启动并执行命令', () async {
      final PeerTerminalSession session =
          await client.connect(shell: PeerShell.cmd, cols: 90, rows: 24);
      sessions.add(session);
      final PeerTerminalInfo info = await _waitInfo(session);
      expect(info.shell, PeerShell.cmd);
      final Future<String> future = _expectOutput(
        session.output,
        (String chunk) => chunk.contains('pobr-cmd-ok'),
      );
      session.writeLine('echo pobr-cmd-ok');
      await future;
    });

    test('缺少 token 的 WebSocket 连接被拒绝', () async {
      final Uri uri = Uri.parse('ws://127.0.0.1:' +
          server.info!.port.toString() +
          '/ws/terminal?cols=80&rows=24');
      await expectLater(WebSocket.connect(uri.toString()), throwsA(isA<WebSocketException>()));
    });
  });
}