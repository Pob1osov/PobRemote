// PobR 对等服务的本机启动器（联调用）。
//
// 用法：
//   dart run tool/serve.dart [--root <目录>] [--port 47995] [--code 246810]
//
// 固定访问码时 MuMu 里的 PobR 直接填 10.0.2.2 / 47995 / 246810 即可，
// 不用再从 Windows 设置页截图里辨认随机码。
import 'dart:io';

import 'package:pobr_peer/pobr_peer.dart';

Future<void> main(List<String> args) async {
  String root = Directory.current.path;
  int port = PeerProtocol.defaultPort;
  String code = '246810';
  for (var i = 0; i < args.length; i++) {
    final flag = args[i];
    final hasNext = i + 1 < args.length;
    if (flag == '--root' && hasNext) {
      root = args[++i];
    } else if (flag == '--port' && hasNext) {
      port = int.tryParse(args[++i]) ?? port;
    } else if (flag == '--code' && hasNext) {
      code = args[++i];
    }
  }

  final server = PeerServer(
    root: root,
    port: port,
    accessCode: code,
    bindAddress: '0.0.0.0',
  );
  final info = await server.start();
  stdout.writeln('peer-ready');
  stdout.writeln('host=' + info.host + ' port=' + info.port.toString());
  stdout.writeln('code=' + info.token);
  stdout.writeln('root=' + info.root);
  await stdout.flush();
  await ProcessSignal.sigint.watch().first;
  await server.stop();
}
