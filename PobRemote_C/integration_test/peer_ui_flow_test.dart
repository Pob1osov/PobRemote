import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_peer/pobr_peer.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// A5：被控服务的界面级实测。
///
/// 在本进程里起真实 [PeerServer]，然后在 App 里走一遍
/// 连接 → 列目录 → 上传 → 下载 → 终端命令 → 端口映射（无网关如实显示）。
/// 关键步骤写 [log]，结束时落盘到 E:/POBR/_e2e/ui_v110/peer_ui_flow.log。
const String _logPath = 'E:/POBR/_e2e/ui_v110/peer_ui_flow.log';
const String _shotDir = 'E:/POBR/_e2e/ui_v110/';

final List<String> _log = <String>[];
final GlobalKey _shotKey = GlobalKey();

void _logLine(String message) {
  final String line = DateTime.now().toIso8601String() + ' ' + message;
  _log.add(line);
  debugPrint('[peer-ui] ' + message);
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition,
  String what,
  Duration timeout,
) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 120));
    if (condition()) {
      _logLine('[ok] ' + what);
      return;
    }
  }
  _logLine('[FAIL] 等待超时：' + what + '；界面文案=' + _visibleTexts().join(' | '));
  throw StateError('等待超时：' + what);
}

bool _textExists(String needle) => find.textContaining(needle).evaluate().isNotEmpty;

/// 收集当前界面上的文本，超时时写进日志。
List<String> _visibleTexts() {
  final List<String> texts = <String>[];
  for (final Element element in find.byType(Text).evaluate()) {
    final String? data = (element.widget as Text).data;
    if (data != null && data.trim().isNotEmpty && !texts.contains(data)) {
      texts.add(data.trim());
    }
  }
  return texts.take(16).toList();
}

Future<void> _capture(String name) async {
  final RenderRepaintBoundary boundary =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  final File file = File(_shotDir + name);
  file.writeAsBytesSync(data!.buffer.asUint8List());
  _logLine('[shot] ' + file.path + ' (' + file.lengthSync().toString() + ' B)');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory serverRoot;
  late Directory uploadDir;
  late Directory downloadDir;
  late PeerServer server;
  late int port;
  late String token;

  setUpAll(() async {
    serverRoot = await Directory.systemTemp.createTemp('pobr_ui_peer_root_');
    uploadDir = await Directory.systemTemp.createTemp('pobr_ui_peer_up_');
    downloadDir = await Directory.systemTemp.createTemp('pobr_ui_peer_down_');
    server = PeerServer(
      root: serverRoot.path,
      port: PeerProtocol.defaultPort,
      enableBeacon: false,
    );
    final PeerServerInfo info = await server.start();
    port = info.port;
    token = info.token;
    _logLine('[ok] PeerServer 启动 host=' + info.host + ' port=' + port.toString() +
        ' token=' + token + ' root=' + info.root);
  });

  tearDownAll(() async {
    try {
      await server.stop();
      _logLine('[ok] PeerServer 已停止');
    } on Object catch (error) {
      _logLine('[warn] 停止 PeerServer 出错：' + error.toString());
    }
    File(_logPath)
      ..createSync(recursive: true)
      ..writeAsStringSync(_log.join('\n') + '\n');
    debugPrint('[peer-ui] 日志已写入 ' + _logPath);
  });

  testWidgets('被控服务界面级实测：上传/下载/终端/端口映射', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(key: _shotKey, child: const PobrDesktopApp()),
    );
    await tester.pump(const Duration(milliseconds: 800));

    // 1. 我的设备页 → 文件传输页
    expect(find.text('文件传输'), findsWidgets);
    await tester.tap(find.text('文件传输').first);
    await tester.pump(const Duration(milliseconds: 700));
    _logLine('[ok] 进入文件传输页');

    // 2. 填连接参数并连接
    await tester.enterText(
      find.byKey(const ValueKey<String>('peer-host')),
      '127.0.0.1',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('peer-port')),
      port.toString(),
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('peer-token')),
      token,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('连接'));
    await _pumpUntil(
      tester,
      () => _textExists('已连接'),
      '连接被控端（校验访问码）',
      const Duration(seconds: 20),
    );

    // 3. 列目录：根目录此时为空
    await _pumpUntil(
      tester,
      () => _textExists('这个目录是空的') || _textExists('文件夹'),
      '列出被控端根目录',
      const Duration(seconds: 20),
    );

    // 4. 上传一个本地小文件
    final File localFile = File(uploadDir.path + Platform.pathSeparator + 'pobr_ui_upload.txt');
    final String payload = 'pobr ui flow upload ' + 'x' * 512;
    localFile.writeAsStringSync(payload);
    _logLine('[ok] 本地待发文件 ' + localFile.path + ' (' + localFile.lengthSync().toString() + ' B)');
    await tester.enterText(
      find.byKey(const ValueKey<String>('transfer-local-path')),
      localFile.path,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('发送到被控端'));
    await _pumpUntil(
      tester,
      () => _textExists('已发送'),
      '上传文件到被控端',
      const Duration(seconds: 30),
    );
    final File uploaded = File(serverRoot.path + Platform.pathSeparator + 'pobr_ui_upload.txt');
    expect(uploaded.existsSync(), isTrue, reason: '共享根目录里应出现上传的文件');
    expect(uploaded.lengthSync(), localFile.lengthSync());
    _logLine('[ok] 共享根目录已出现 pobr_ui_upload.txt (' + uploaded.lengthSync().toString() + ' B)');

    // 5. 目录列表里能看到它
    await _pumpUntil(
      tester,
      () => find.text('pobr_ui_upload.txt').evaluate().isNotEmpty,
      '目录列表出现刚上传的文件',
      const Duration(seconds: 20),
    );

    // 6. 下载回本机并比对字节数
    await tester.enterText(
      find.byKey(const ValueKey<String>('transfer-save-path')),
      downloadDir.path,
    );
    await tester.pump(const Duration(milliseconds: 200));
    final Finder fileRow = find.text('pobr_ui_upload.txt').first;
    await tester.ensureVisible(fileRow);
    await tester.pump(const Duration(milliseconds: 400));
    final File downloaded = File(
      downloadDir.path + Platform.pathSeparator + 'pobr_ui_upload.txt',
    );
    if (downloaded.existsSync()) {
      downloaded.deleteSync();
    }
    await tester.tap(fileRow);
    // 直接轮询磁盘：拿到文件且字节数一致才算下载成功（UI 文案另记一笔）
    await _pumpUntil(
      tester,
      () => downloaded.existsSync() && downloaded.lengthSync() == uploaded.lengthSync(),
      '下载目录出现 pobr_ui_upload.txt 且字节数一致',
      const Duration(seconds: 30),
    );
    if (_textExists('已下载')) {
      _logLine('[ok] 文件传输页显示「已下载」');
    }
    expect(downloaded.existsSync(), isTrue, reason: '下载目录里应出现同名文件');
    expect(downloaded.lengthSync(), uploaded.lengthSync());
    expect(downloaded.readAsStringSync(), payload);
    _logLine('[ok] 下载回本机并比对内容一致 (' + downloaded.lengthSync().toString() + ' B)');
    await _capture('peer_ui_transfer.png');

    // 7. 终端页：连上后自动开会话，发一条命令看真实输出
    await tester.tap(find.byKey(const ValueKey<String>('pobr-back-button')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('终端').first);
    await tester.pump(const Duration(milliseconds: 700));
    await _pumpUntil(
      tester,
      () => _textExists('会话进行中'),
      '终端会话建立（已连接时自动打开）',
      const Duration(seconds: 30),
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('terminal-command')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
      find.byKey(const ValueKey<String>('terminal-command')),
      'echo pobr-ui-ok',
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.ensureVisible(find.text('发送'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('发送'));
    bool hasOutput() {
      for (final Element element in find.byType(SelectableText).evaluate()) {
        final String? data = (element.widget as SelectableText).data;
        if (data != null && data.contains('pobr-ui-ok')) {
          return true;
        }
      }
      return false;
    }

    await _pumpUntil(
      tester,
      hasOutput,
      '终端输出出现 pobr-ui-ok',
      const Duration(seconds: 40),
    );
    await _capture('peer_ui_terminal.png');

    // 8. 端口映射页：如实显示没有 UPnP 网关
    await tester.tap(find.byKey(const ValueKey<String>('pobr-back-button')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('端口映射').first);
    await tester.pump(const Duration(milliseconds: 700));
    await _pumpUntil(
      tester,
      () => _textExists('不支持或未开启 UPnP') || _textExists('无 UPnP 网关'),
      '端口映射页如实报告无 UPnP 网关',
      const Duration(seconds: 30),
    );
    _logLine('[ok] 端口映射页显示：无 UPnP 网关（真实失败文案，未崩溃）');
    await _capture('peer_ui_port_mapping.png');

    PeerConnectionController.shared.disconnect();
    _logLine('[ok] 全部步骤通过');
  });
}