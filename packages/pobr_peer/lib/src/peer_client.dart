/// 主控端对等客户端：组合文件传输与终端。
library;

import 'dart:async';
import 'dart:typed_data';

import 'file_client.dart';
import 'models.dart';
import 'protocol.dart';
import 'terminal_client.dart';

/// 主控端入口。
///
/// 典型用法：
///   final PeerClient client = PeerClient(host: '192.168.1.10', port: 47995, token: '123456');
///   final PeerIdentity id = await client.ping();
///   await client.upload(remoteDir: 'downloads', localPath: r'C:\big.bin');
///
/// 所有方法在服务端返回错误时抛 PeerException 子类；401 抛 PeerAuthException。
class PeerClient {
  PeerClient({
    required String host,
    required int port,
    required String token,
    Duration connectTimeout = const Duration(seconds: 8),
    Future<String?> Function(String token)? tokenValidator,
  }) : _host = host,
       _port = port,
       _token = token {
    final Uri baseUri = peerBaseUri(host, port);
    _files = FileClient(
      baseUri: baseUri,
      token: token,
      connectTimeout: connectTimeout,
    );
    _terminal = TerminalClient(
      baseUri: baseUri,
      token: token,
      connectTimeout: connectTimeout,
    );
  }

  final String _host;
  final int _port;
  final String _token;
  late final FileClient _files;
  late final TerminalClient _terminal;
  PeerIdentity? _identity;

  /// 主机。
  String get host => _host;

  /// 端口。
  int get port => _port;

  /// 访问码/token。
  String get token => _token;

  /// 基础 URI。
  Uri get baseUri => peerBaseUri(_host, _port);

  /// 文件客户端（高级用法，例如自定义请求）。
  FileClient get files => _files;

  /// 终端客户端。
  TerminalClient get terminal => _terminal;

  /// 最近一次 ping 得到的身份；未 ping 时为 null。
  PeerIdentity? get identity => _identity;

  /// 是否已关闭。
  bool get isClosed => _files.isClosed;

  /// 健康检查，同时验证访问码。
  Future<PeerIdentity> ping() async {
    final FsInfo home = await _files.home();
    final PeerIdentity identity = PeerIdentity(
      app: PeerProtocol.appName,
      version: PeerProtocol.version,
      name: _host,
      os: 'unknown',
      port: _port,
      authRequired: true,
      rootName: home.rootName,
      shell: null,
    );
    _identity = identity;
    return identity;
  }

  /// 根目录信息。
  Future<FsInfo> fsHome() => _files.home();

  /// 列目录；[path] 是相对根的 posix 路径，'' 表示根。
  Future<DirectoryListing> list([String path = '']) => _files.list(path);

  /// 下载；进度回调可能很密集（默认每 100ms 一次或每 1% 一次由调用方决定）。
  Future<TransferResult> download({
    required String remotePath,
    required String localPath,
    void Function(TransferProgress progress)? onProgress,
    CancelToken? cancelToken,
    bool overwrite = false,
  }) {
    return _files.download(
      remotePath: remotePath,
      localPath: localPath,
      onProgress: onProgress,
      cancelToken: cancelToken,
      overwrite: overwrite,
    );
  }

  /// 读远端文件到内存（小文件）。
  Future<Uint8List> readFile(
    String remotePath, {
    int? maxBytes,
    CancelToken? cancelToken,
  }) {
    return _files.readFile(
      remotePath,
      maxBytes: maxBytes,
      cancelToken: cancelToken,
    );
  }

  /// 上传本地文件到远端目录。
  Future<TransferResult> upload({
    required String remoteDir,
    required String localPath,
    String? remoteName,
    void Function(TransferProgress progress)? onProgress,
    CancelToken? cancelToken,
    bool overwrite = true,
  }) {
    return _files.upload(
      remoteDir: remoteDir,
      localPath: localPath,
      remoteName: remoteName,
      onProgress: onProgress,
      cancelToken: cancelToken,
      overwrite: overwrite,
    );
  }

  /// 新建目录，返回新目录的相对路径。
  Future<String> mkdir({required String parent, required String name}) {
    return _files.mkdir(parent: parent, name: name);
  }

  /// 重命名/移动，返回新的相对路径。
  Future<String> rename(String path, String newName) {
    return _files.rename(path, newName);
  }

  /// 删除文件或目录。
  Future<void> delete(String path, {bool recursive = false}) {
    return _files.delete(path, recursive: recursive);
  }

  /// 取图片缩略图/原图字节。
  Future<Uint8List> thumb(String path) => _files.thumb(path);

  /// 打开终端会话。
  Future<PeerTerminalSession> openTerminal({
    PeerShell? shell,
    int cols = 120,
    int rows = 30,
  }) {
    return _terminal.connect(shell: shell, cols: cols, rows: rows);
  }

  /// 关闭底层连接。
  void close() {
    _files.close();
  }
}

/// 把被控端主机与端口拼成基础 URI。
///
/// IPv6 字面量必须加方括号（http://[2408:8256::1]:47995），直接字符串拼接会得到
/// http://2408:8256::1:47995，Uri.parse 抛 FormatException: Invalid port (at character 13)。
/// 交给 Uri 构造器，由 Dart 自己决定是否需要方括号。
Uri peerBaseUri(String host, int port) => Uri(scheme: 'http', host: host, port: port);
