// 对端服务（pobr_peer）同机端到端自测：文件传输 / 终端 / UPnP。
//
// 用法（不参与 flutter test，因为文件名不以 _test.dart 结尾）：
//   E:\\POBR\\flutter\\bin\\cache\\dart-sdk\\bin\\dart.exe run test/peer_selftest.dart
// 工作目录必须是 E:\\POBR\\PobRemote_C。
import 'dart:async';
import 'dart:io';

import 'package:pobr_peer/pobr_peer.dart';

int _failures = 0;

void ok(String label, [String detail = '']) {
  stdout.writeln('[ok] ' + label + (detail.isEmpty ? '' : '  ' + detail));
}

void fail(String label, Object error) {
  _failures++;
  stdout.writeln('[FAIL] ' + label + '  ' + error.toString());
}

Future<void> main() async {
  final Directory work = await Directory.systemTemp.createTemp('pobr_peer_selftest');
  final Directory root = Directory(work.path + '/root')..createSync(recursive: true);
  final PeerServer server = PeerServer(root: root.path, port: PeerProtocol.defaultPort, enableBeacon: false);
  PeerServerInfo info;
  try {
    info = await server.start();
    ok('PeerServer 启动', 'host=' + info.host + ' port=' + info.port.toString() + ' token=' + info.token + ' root=' + info.root);
  } on Object catch (e) {
    fail('PeerServer 启动', e);
    stdout.writeln('summary failures=' + _failures.toString());
    exit(1);
  }

  final PeerClient client = PeerClient(host: '127.0.0.1', port: info.port, token: info.token);
  try {
    final PeerIdentity id = await client.ping();
    ok('ping 身份校验', 'app=' + id.app + ' version=' + id.version + ' os=' + id.os);
  } on Object catch (e) {
    fail('ping 身份校验', e);
  }

  // 1) 上传 → 列表 → 下载 → 删除
  try {
    final File local = File(work.path + '/hello.txt');
    local.writeAsStringSync('pobr-peer-selftest ' + DateTime.now().toIso8601String());
    final TransferResult up = await client.upload(remoteDir: '', localPath: local.path, remoteName: 'hello.txt');
    ok('upload', up.path + ' ' + up.bytes.toString() + 'B ' + up.elapsed.inMilliseconds.toString() + 'ms');
    final DirectoryListing listing = await client.list('');
    final bool found = listing.entries.any((FileEntry e) => e.path == 'hello.txt' && !e.isDirectory);
    if (found) {
      ok('list 命中上传文件', 'entries=' + listing.entries.length.toString());
    } else {
      fail('list 命中上传文件', 'entries=' + listing.entries.map((FileEntry e) => e.path).join(','));
    }
    final File back = File(work.path + '/hello.back.txt');
    final TransferResult down = await client.download(remotePath: 'hello.txt', localPath: back.path, overwrite: true);
    final String text = back.readAsStringSync();
    if (text.startsWith('pobr-peer-selftest')) {
      ok('download 内容一致', down.bytes.toString() + 'B -> ' + back.path);
    } else {
      fail('download 内容一致', text);
    }
    await client.delete('hello.txt');
    final DirectoryListing after = await client.list('');
    if (after.entries.any((FileEntry e) => e.path == 'hello.txt')) {
      fail('delete', 'hello.txt 仍然存在');
    } else {
      ok('delete 已移除', 'entries=' + after.entries.length.toString());
    }
  } on Object catch (e) {
    fail('文件传输链路', e);
  }

  // 2) 终端：echo pobr-ok
  PeerTerminalSession? session;
  try {
    session = await client.openTerminal();
    final StringBuffer buffer = StringBuffer();
    final StreamSubscription<String> sub = session.output.listen(buffer.write);
    session.writeLine('echo pobr-ok');
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 25));
    while (DateTime.now().isBefore(deadline) && !buffer.toString().contains('pobr-ok')) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    final String output = buffer.toString();
    await sub.cancel();
    if (output.contains('pobr-ok')) {
      ok('terminal echo', '输出包含 pobr-ok（' + output.length.toString() + ' 字符）');
    } else {
      fail('terminal echo', '输出里没有 pobr-ok：' + output.replaceAll('\r', ' ').replaceAll('\n', ' '));
    }
  } on Object catch (e) {
    fail('terminal echo', e);
  } finally {
    await session?.close();
  }

  // 3) UPnP
  final UpnpClient upnp = UpnpClient();
  try {
    final UpnpGatewayInfo? gateway = await upnp.discover(timeout: const Duration(seconds: 4));
    if (gateway == null) {
      ok('UPnP discover', '没有发现 IGD（路由器未开启 UPnP 或不支持）');
    } else {
      ok('UPnP discover', 'friendlyName=' + (gateway.friendlyName ?? '') + ' localAddress=' + (gateway.localAddress ?? ''));
      final String ip = await upnp.getExternalIp();
      ok('UPnP 外部 IP', ip);
    }
  } on UpnpException catch (e) {
    ok('UPnP（如实报告）', e.toString());
  } on Object catch (e) {
    fail('UPnP', e);
  } finally {
    upnp.close();
  }

  client.close();
  await server.stop();
  try {
    work.deleteSync(recursive: true);
  } on Object catch (_) {}
  stdout.writeln('summary failures=' + _failures.toString());
  exit(_failures == 0 ? 0 : 1);
}
