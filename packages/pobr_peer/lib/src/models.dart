/// PobR 对等服务的公开数据模型（全部不可变，带 JSON 编解码）。
library;

import 'dart:async';
import 'dart:convert';

import 'errors.dart';

/// 被控端可提供的 shell。
enum PeerShell {
  /// Windows PowerShell 5.1（系统自带），默认。
  powerShell('powershell.exe', 'PowerShell'),

  /// PowerShell 7（如果机器上装了 pwsh.exe，编码最干净）。
  pwsh('pwsh.exe', 'PowerShell 7'),

  /// 传统 cmd.exe。
  cmd('cmd.exe', 'CMD');

  const PeerShell(this.executable, this.label);

  /// 可执行文件名（依赖 PATH）。
  final String executable;

  /// 显示名。
  final String label;

  /// 协议/查询参数里用的稳定名字。
  String get wireName {
    switch (this) {
      case PeerShell.powerShell:
        return 'powershell';
      case PeerShell.pwsh:
        return 'pwsh';
      case PeerShell.cmd:
        return 'cmd';
    }
  }

  /// 从协议字符串解析；未知值回落到 PowerShell。
  static PeerShell fromWireName(String? value) {
    switch (value?.toLowerCase()) {
      case 'pwsh':
      case 'powershell7':
        return PeerShell.pwsh;
      case 'cmd':
      case 'cmd.exe':
        return PeerShell.cmd;
      case 'powershell':
      case 'powershell.exe':
      default:
        return PeerShell.powerShell;
    }
  }
}

/// 文件/目录条目。path 永远是相对共享根目录、用 '/' 分隔的路径；根目录本身是空串。
class FileEntry {
  const FileEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.size,
    this.modified,
    this.isSymlink = false,
  });

  /// 从服务端 JSON 解析。
  factory FileEntry.fromJson(Map<String, Object?> json) {
    return FileEntry(
      name: _string(json, 'name'),
      path: _string(json, 'path'),
      isDirectory: _bool(json, 'isDirectory'),
      size: _int(json, 'size'),
      modified: _date(json, 'modified'),
      isSymlink: _bool(json, 'isSymlink', fallback: false),
    );
  }

  final String name;

  /// 相对共享根目录的 posix 风格路径，例如 docs/a.txt。
  final String path;
  final bool isDirectory;
  final int size;

  /// 最后修改时间（服务端本地时区换算成 UTC 传输）。
  final DateTime? modified;

  /// 是否是符号链接/联接点。
  final bool isSymlink;

  /// 小写扩展名（含点），目录或没有扩展名时为空串。
  String get extension {
    if (isDirectory) return '';
    final int dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    return name.substring(dot).toLowerCase();
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'path': path,
    'isDirectory': isDirectory,
    'size': size,
    'modified': modified?.toUtc().toIso8601String(),
    'isSymlink': isSymlink,
  };

  @override
  String toString() => 'FileEntry($path, dir=$isDirectory, size=$size)';
}

/// GET /api/fs/list 的响应。
class DirectoryListing {
  const DirectoryListing({
    required this.path,
    required this.absolutePath,
    required this.parent,
    required this.entries,
  });

  factory DirectoryListing.fromJson(Map<String, Object?> json) {
    final Object? rawEntries = json['entries'];
    if (rawEntries is! List) {
      throw PeerProtocolException('list 响应缺少 entries 数组');
    }
    return DirectoryListing(
      path: _string(json, 'path'),
      absolutePath: _string(json, 'absolutePath'),
      parent: _nullableString(json, 'parent'),
      entries: rawEntries
          .map((Object? item) => FileEntry.fromJson(_map(item, 'entries[]')))
          .toList(growable: false),
    );
  }

  /// 当前目录相对路径（根目录为空串）。
  final String path;

  /// 当前目录绝对路径（方便 UI 显示，不应直接回传做拼接）。
  final String absolutePath;

  /// 上级目录相对路径；已经在根目录时为 null。
  final String? parent;
  final List<FileEntry> entries;

  Map<String, Object?> toJson() => <String, Object?>{
    'path': path,
    'absolutePath': absolutePath,
    'parent': parent,
    'entries': entries.map((FileEntry e) => e.toJson()).toList(growable: false),
  };
}

/// GET /api/fs/home 的响应：共享根目录信息。
class FsInfo {
  const FsInfo({
    required this.root,
    required this.rootName,
    required this.separator,
    required this.maxUploadBytes,
  });

  factory FsInfo.fromJson(Map<String, Object?> json) => FsInfo(
    root: _string(json, 'root'),
    rootName: _string(json, 'rootName'),
    separator: _string(json, 'separator'),
    maxUploadBytes: _int(json, 'maxUploadBytes'),
  );

  /// 共享根目录的绝对路径。
  final String root;

  /// 根目录最后一级名字，用于 UI 标题。
  final String rootName;

  /// 服务端路径分隔符（Windows 为反斜杠）。
  final String separator;

  /// 单次上传上限（字节）。
  final int maxUploadBytes;

  Map<String, Object?> toJson() => <String, Object?>{
    'root': root,
    'rootName': rootName,
    'separator': separator,
    'maxUploadBytes': maxUploadBytes,
  };
}

/// GET /api/ping 的响应（无需 token，用于发现和连通性检查）。
class PeerIdentity {
  const PeerIdentity({
    required this.app,
    required this.version,
    required this.name,
    required this.os,
    required this.port,
    required this.authRequired,
    this.rootName,
    this.startedAt,
    this.shell,
  });

  factory PeerIdentity.fromJson(Map<String, Object?> json) => PeerIdentity(
    app: _string(json, 'app'),
    version: _string(json, 'version'),
    name: _string(json, 'name'),
    os: _string(json, 'os'),
    port: _int(json, 'port'),
    authRequired: _bool(json, 'authRequired'),
    rootName: _nullableString(json, 'rootName'),
    startedAt: _date(json, 'startedAt'),
    shell: _nullableString(json, 'shell'),
  );

  final String app;
  final String version;

  /// 机器名，方便主控端显示“连到哪台电脑”。
  final String name;
  final String os;
  final int port;
  final bool authRequired;
  final String? rootName;
  final DateTime? startedAt;

  /// 被控端当前默认 shell 的 wireName。
  final String? shell;

  Map<String, Object?> toJson() => <String, Object?>{
    'app': app,
    'version': version,
    'name': name,
    'os': os,
    'port': port,
    'authRequired': authRequired,
    'rootName': rootName,
    'startedAt': startedAt?.toUtc().toIso8601String(),
    'shell': shell,
  };
}

/// 传输方向。
enum TransferDirection { download, upload }

/// 传输进度（下载/上传都会回调）。
class TransferProgress {
  const TransferProgress({
    required this.path,
    required this.transferred,
    required this.total,
    required this.direction,
  });

  /// 远端路径（相对根目录）。
  final String path;

  /// 已传输字节。
  final int transferred;

  /// 总字节；服务端没给 Content-Length 时为 null。
  final int? total;
  final TransferDirection direction;

  /// 0..1；总大小未知时返回 null。
  double? get fraction {
    final int? totalBytes = total;
    if (totalBytes == null || totalBytes <= 0) return null;
    final double value = transferred / totalBytes;
    if (value < 0) return 0;
    if (value > 1) return 1;
    return value;
  }

  @override
  String toString() =>
      'TransferProgress(' + direction.name + ', ' + transferred.toString() + ')';
}

/// 一次传输完成后的结果。
class TransferResult {
  const TransferResult({
    required this.path,
    required this.bytes,
    required this.elapsed,
    this.localPath,
    this.overwritten = false,
  });

  /// 远端相对路径。
  final String path;

  /// 传输字节数。
  final int bytes;

  /// 耗时。
  final Duration elapsed;

  /// 下载时的本地文件路径。
  final String? localPath;

  /// 是否覆盖了已有文件。
  final bool overwritten;

  @override
  String toString() =>
      'TransferResult($path, $bytes bytes, ' +
      elapsed.inMilliseconds.toString() +
      ' ms)';
}

/// 终端尺寸（列 x 行）。本版服务端接受但忽略 resize，协议字段保留。
class TerminalSize {
  const TerminalSize({this.cols = 120, this.rows = 30})
    : assert(cols > 0),
      assert(rows > 0);

  factory TerminalSize.fromJson(Map<String, Object?> json) => TerminalSize(
    cols: _int(json, 'cols'),
    rows: _int(json, 'rows'),
  );

  final int cols;
  final int rows;

  Map<String, Object?> toJson() => <String, Object?>{
    'cols': cols,
    'rows': rows,
  };

  @override
  String toString() => cols.toString() + 'x' + rows.toString();
}

/// UPnP 端口映射条目（GetGenericPortMappingEntry 或 AddPortMapping 的结果）。
class UpnpPortMapping {
  const UpnpPortMapping({
    required this.externalPort,
    required this.internalPort,
    required this.protocol,
    required this.internalClient,
    required this.description,
    this.enabled = true,
    this.leaseSeconds = 0,
    this.remoteHost = '',
  });

  final int externalPort;
  final int internalPort;

  /// 'TCP' / 'UDP'（大写）。
  final String protocol;

  /// 内网目标 IP。
  final String internalClient;
  final String description;
  final bool enabled;

  /// 租期秒数，0 = 永久。
  final int leaseSeconds;
  final String remoteHost;

  Map<String, Object?> toJson() => <String, Object?>{
    'externalPort': externalPort,
    'internalPort': internalPort,
    'protocol': protocol,
    'internalClient': internalClient,
    'description': description,
    'enabled': enabled,
    'leaseSeconds': leaseSeconds,
    'remoteHost': remoteHost,
  };

  @override
  String toString() =>
      'UpnpPortMapping($protocol $externalPort -> $internalClient:$internalPort)';
}

/// 发现到的 IGD 网关信息。
class UpnpGatewayInfo {
  const UpnpGatewayInfo({
    required this.descriptionUrl,
    required this.controlUrl,
    required this.serviceType,
    this.friendlyName,
    this.modelName,
    this.manufacturer,
    this.localAddress,
    this.externalIp,
  });

  final Uri descriptionUrl;
  final Uri controlUrl;

  /// 例如 urn:schemas-upnp-org:service:WANIPConnection:1。
  final String serviceType;
  final String? friendlyName;
  final String? modelName;
  final String? manufacturer;

  /// 本机在网关所在网段的 IPv4（用于 AddPortMapping 的 NewInternalClient）。
  final String? localAddress;

  /// 查询到的外部 IP（可能为 null，表示尚未查询）。
  final String? externalIp;

  Map<String, Object?> toJson() => <String, Object?>{
    'descriptionUrl': descriptionUrl.toString(),
    'controlUrl': controlUrl.toString(),
    'serviceType': serviceType,
    'friendlyName': friendlyName,
    'modelName': modelName,
    'manufacturer': manufacturer,
    'localAddress': localAddress,
    'externalIp': externalIp,
  };

  @override
  String toString() =>
      'UpnpGatewayInfo(' + (friendlyName ?? modelName ?? 'IGD') + ')';
}

/// 被控端 PeerServer.start() 的返回值；UI 用它显示“访问码 + 端口 + 地址”。
class PeerServerInfo {
  const PeerServerInfo({
    required this.host,
    required this.port,
    required this.token,
    required this.root,
    required this.startedAt,
    required this.shell,
    required this.portSearchAttempts,
  });

  /// 绑定地址（默认 0.0.0.0）。
  final String host;

  /// 实际监听端口（默认 47995；被占用时自动 +1）。
  final int port;

  /// 当前 6 位访问码，客户端放在 X-Pobr-Token 头里。
  final String token;
  final String root;
  final DateTime startedAt;
  final PeerShell shell;

  /// 为了拿到这个端口尝试了几次（1 表示默认端口可用）。
  final int portSearchAttempts;

  /// 本机访问用的 URL；跨机访问时把 host 换成被控端局域网 IP。
  Uri get baseUri => Uri(
    scheme: 'http',
    host: host == '0.0.0.0' || host.isEmpty || host == '::' ? '127.0.0.1' : host,
    port: port,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'host': host,
    'port': port,
    'token': token,
    'root': root,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'shell': shell.wireName,
    'portSearchAttempts': portSearchAttempts,
  };
}

/// UDP 广播发现包（POBR_PEER_V1 + JSON），详见 README 的“发现”一节。
class PeerBeacon {
  const PeerBeacon({
    required this.name,
    required this.port,
    this.version = '0.0.110',
    this.rootName,
    this.tokenRequired = true,
  });

  /// 解析一行广播文本；不是 PobR 包时返回 null。
  static PeerBeacon? tryParse(String text) {
    const String magic = 'POBR_PEER_V1 ';
    final String trimmed = text.trim();
    if (!trimmed.startsWith(magic)) return null;
    try {
      final Object? decoded = jsonDecode(trimmed.substring(magic.length));
      final Map<String, Object?> json = _map(decoded, 'beacon');
      return PeerBeacon(
        name: _string(json, 'name'),
        port: _int(json, 'port'),
        version: _string(json, 'version'),
        rootName: _nullableString(json, 'rootName'),
        tokenRequired: _bool(json, 'tokenRequired', fallback: true),
      );
    } on Object {
      return null;
    }
  }

  final String name;
  final int port;
  final String version;
  final String? rootName;
  final bool tokenRequired;

  /// 编码成一行（不含换行）。
  String encode() {
    return 'POBR_PEER_V1 ' +
        jsonEncode(<String, Object?>{
          'name': name,
          'port': port,
          'version': version,
          'rootName': rootName,
          'tokenRequired': tokenRequired,
        });
  }

  @override
  String toString() => 'PeerBeacon($name:$port)';
}

/// 传输取消令牌。下载/上传都可以通过它中途取消。
class CancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = <void Function()>[];
  final Completer<void> _cancelledCompleter = Completer<void>();

  bool get isCancelled => _cancelled;

  /// 取消时完成的 Future，便于 Future.any 式的取消等待。
  Future<void> get whenCancelled => _cancelledCompleter.future;

  /// 注册取消回调；返回取消订阅函数。
  void Function() onCancel(void Function() listener) {
    if (_cancelled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  /// 标记取消；重复调用无害。
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    if (!_cancelledCompleter.isCompleted) _cancelledCompleter.complete();
    final List<void Function()> listeners =
        List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final void Function() listener in listeners) {
      try {
        listener();
      } on Object {
        // 取消回调自己抛错不应该影响取消流程。
      }
    }
  }

  /// 已取消则抛 TransferCancelledException。
  void throwIfCancelled() {
    if (_cancelled) throw TransferCancelledException();
  }
}

// ---------------------------------------------------------------------------
// JSON 解析辅助（服务端/客户端共用，保证错误信息一致）
// ---------------------------------------------------------------------------

Map<String, Object?> _map(Object? value, String label) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return value.map<String, Object?>(
      (Object? key, Object? v) => MapEntry<String, Object?>(key.toString(), v),
    );
  }
  throw PeerProtocolException(label + ' 不是 JSON 对象');
}

String _string(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value is String) return value;
  throw PeerProtocolException('缺少字符串字段 ' + key);
}

String? _nullableString(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value == null) return null;
  if (value is String) return value;
  throw PeerProtocolException('字段 ' + key + ' 不是字符串');
}

int _int(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw PeerProtocolException('缺少数字字段 ' + key);
}

bool _bool(Map<String, Object?> json, String key, {bool? fallback}) {
  final Object? value = json[key];
  if (value is bool) return value;
  if (fallback != null) return fallback;
  throw PeerProtocolException('缺少布尔字段 ' + key);
}

DateTime? _date(Map<String, Object?> json, String key) {
  final String? raw = _nullableString(json, key);
  if (raw == null) return null;
  return DateTime.tryParse(raw)?.toLocal();
}
