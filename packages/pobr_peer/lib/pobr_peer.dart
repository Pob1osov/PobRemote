/// PobR 对等服务（Peer Service）。
///
/// 被控端在本地起一个 HTTP + WebSocket 服务（默认端口 47995），主控端通过它
/// 做三件事：文件传输、终端、UPnP 端口映射。本包只使用 Dart SDK，运行时零第三方依赖。
///
/// 用法见 README.md 与 docs/peer-api.md。
library;

export 'src/ansi.dart';
export 'src/beacon.dart';
export 'src/digest.dart';
export 'src/errors.dart';
export 'src/file_client.dart';
export 'src/file_service.dart';
export 'src/models.dart';
export 'src/path_guard.dart';
export 'src/peer_client.dart';
export 'src/peer_server.dart';
export 'src/protocol.dart';
export 'src/terminal_client.dart';
export 'src/terminal_service.dart';
export 'src/upnp.dart';
