import 'dart:async';

import '../services.dart';

/// PobR 对等服务（peer service）的默认端口，见 E:/POBR/docs/peer-api.md。
const int kMobilePeerDefaultPort = 47995;

/// 连接被控端对等服务所需的参数：主机、端口、6 位访问码。
class MobilePeerAuth {
  const MobilePeerAuth({
    required this.host,
    required this.token,
    this.port = kMobilePeerDefaultPort,
  });

  final String host;
  final int port;
  final String token;

  MobilePeerAuth copyWith({String? host, int? port, String? token}) {
    return MobilePeerAuth(
      host: host ?? this.host,
      port: port ?? this.port,
      token: token ?? this.token,
    );
  }

  String get endpoint => host + ':' + port.toString();

  bool get isComplete => host.trim().isNotEmpty && token.trim().isNotEmpty;
}

/// 统一错误分类，UI 只按 kind 选文案与是否重试。
enum MobilePeerErrorKind {
  auth,
  connection,
  notFound,
  conflict,
  unsupported,
  cancelled,
  protocol,
  unknown,
}

class MobilePeerException implements Exception {
  const MobilePeerException(this.kind, this.message, {this.cause});

  final MobilePeerErrorKind kind;
  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// 远端一个目录项。
class MobilePeerEntry {
  const MobilePeerEntry({
    required this.name,
    required this.path,
    required this.size,
    required this.directory,
    this.modified,
    this.symlink = false,
  });

  final String name;
  final String path;
  final int size;
  final bool directory;
  final DateTime? modified;
  final bool symlink;

  String get sizeLabel => directory ? '文件夹' : formatMobilePeerBytes(size);
}

/// 远端一次列目录结果。
class MobilePeerListing {
  const MobilePeerListing({
    required this.path,
    required this.parent,
    required this.entries,
  });

  final String path;
  final String? parent;
  final List<MobilePeerEntry> entries;
}

/// 远端共享根信息。
class MobilePeerHome {
  const MobilePeerHome({
    required this.rootName,
    required this.separator,
    required this.maxUploadBytes,
  });

  final String rootName;
  final String separator;
  final int maxUploadBytes;

  String get maxUploadLabel => formatMobilePeerBytes(maxUploadBytes);
}

/// 一个远端终端会话。
abstract class MobilePeerTerminal {
  /// 解码后的输出流，ANSI 转义序列原样保留。
  Stream<String> get output;

  /// 会话结束时给出子进程退出码。
  Future<int?> get closed;

  void write(String data);

  Future<void> close();
}

/// UI 依赖的薄适配器；真正的 PeerClient 实现在宿主 app 里注入。
abstract class MobilePeerGateway {
  Future<MobilePeerHome> home(MobilePeerAuth auth);

  Future<MobilePeerListing> list(MobilePeerAuth auth, {String path = ''});

  /// 下载到本地路径，返回实际写入的本地路径。
  Future<String> download(
    MobilePeerAuth auth, {
    required String remotePath,
    required String localPath,
    void Function(double fraction)? onProgress,
  });

  Future<void> upload(
    MobilePeerAuth auth, {
    required String localPath,
    required String remoteDir,
    String? remoteName,
    void Function(double fraction)? onProgress,
  });

  Future<MobilePeerTerminal> openTerminal(
    MobilePeerAuth auth, {
    int cols = 100,
    int rows = 30,
  });

  Future<void> close();
}

/// 宿主 app 注入的实现；不注入时退回 [UnavailablePeerGateway]。
typedef MobilePeerGatewayFactory = MobilePeerGateway Function(
  PobrDevice device,
);

MobilePeerGatewayFactory? mobilePeerGatewayFactory;

/// 本地目录（应用私有目录），上传从这里选文件、下载也写到这里。
typedef MobilePeerLocalDirectory = Future<String?> Function();

MobilePeerLocalDirectory? mobilePeerLocalDirectory;

/// 宿主是否注入了真实的 peer 通道（未注入时 UI 给出禁用与说明）。
bool mobilePeerChannelAvailable(MobilePeerGateway gateway) {
  return gateway is! UnavailablePeerGateway;
}

MobilePeerGateway mobilePeerGatewayFor(PobrDevice device) {
  final MobilePeerGatewayFactory? factory = mobilePeerGatewayFactory;
  if (factory == null) {
    return const UnavailablePeerGateway();
  }
  return factory(device);
}

/// 按设备保存访问码，避免每次进页面都重新输入。
class MobilePeerCredentialsStore {
  MobilePeerCredentialsStore._();

  static final Map<String, MobilePeerAuth> _byDevice =
      <String, MobilePeerAuth>{};

  static MobilePeerAuth? of(PobrDevice device) => _byDevice[device.id];

  static void save(PobrDevice device, MobilePeerAuth auth) {
    _byDevice[device.id] = auth;
  }

  static void forget(PobrDevice device) {
    _byDevice.remove(device.id);
  }

  static void clear() {
    _byDevice.clear();
  }
}

/// 没有注入实现时的占位网关：所有调用抛 [UnavailablePeerGateway.unavailable]。
class UnavailablePeerGateway implements MobilePeerGateway {
  const UnavailablePeerGateway();

  static const MobilePeerException unavailable = MobilePeerException(
    MobilePeerErrorKind.unsupported,
    '文件传输与终端需要在移动端主控 app 中接入 pobr_peer 通道',
  );

  @override
  Future<MobilePeerHome> home(MobilePeerAuth auth) => throw unavailable;

  @override
  Future<MobilePeerListing> list(MobilePeerAuth auth, {String path = ''}) =>
      throw unavailable;

  @override
  Future<String> download(
    MobilePeerAuth auth, {
    required String remotePath,
    required String localPath,
    void Function(double fraction)? onProgress,
  }) => throw unavailable;

  @override
  Future<void> upload(
    MobilePeerAuth auth, {
    required String localPath,
    required String remoteDir,
    String? remoteName,
    void Function(double fraction)? onProgress,
  }) => throw unavailable;

  @override
  Future<MobilePeerTerminal> openTerminal(
    MobilePeerAuth auth, {
    int cols = 100,
    int rows = 30,
  }) => throw unavailable;

  @override
  Future<void> close() async {}
}

/// 人类可读的字节数。
String formatMobilePeerBytes(int bytes) {
  if (bytes < 1024) {
    return bytes.toString() + ' B';
  }
  final double kb = bytes / 1024;
  if (kb < 1024) {
    return kb.toStringAsFixed(1) + ' KB';
  }
  final double mb = kb / 1024;
  if (mb < 1024) {
    return mb.toStringAsFixed(1) + ' MB';
  }
  final double gb = mb / 1024;
  return gb.toStringAsFixed(2) + ' GB';
}
