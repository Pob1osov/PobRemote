/// 对端（被控端 peer）能力桥接层。
///
/// 说明：\`pobr_peer\` 包仍在实现中，协议尚未冻结，因此 Windows 界面先按本文件的
/// 抽象接口编写；等 \`pobr_peer\` 提供正式服务后，只需写一个适配器实现
/// [PeerBridge] 并在启动时 [PeerBridgeRegistry.register] 注册，无需改动界面。
///
/// 未接入时使用 [UnavailablePeerBridge]：页面会如实显示「对端服务未接入」，
/// 而不是假装成功。

import 'dart:async';

import 'package:flutter/foundation.dart';

/// 桥接层错误：界面收到后直接把 [message] 显示给用户。
class PeerBridgeException implements Exception {
  const PeerBridgeException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 远端目录项。
@immutable
class PeerRemoteEntry {
  const PeerRemoteEntry({
    required this.name,
    required this.path,
    this.isDirectory = false,
    this.size = 0,
    this.modified,
  });

  final String name;

  /// 远端绝对路径（Windows 形如 C:\Users\me\Desktop）。
  final String path;

  final bool isDirectory;
  final int size;
  final DateTime? modified;

  bool get isFile => !isDirectory;

  /// 人类可读的大小，例如 1.4 MB。
  String get sizeLabel {
    if (isDirectory) return '';
    const List<String> units = <String>['B', 'KB', 'MB', 'GB', 'TB'];
    double value = size.toDouble();
    int unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    final String text = unit == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
    return '$text ${units[unit]}';
  }
}

enum PeerTransferDirection { upload, download }

enum PeerTransferState { queued, running, completed, failed, cancelled }

/// 一个传输任务。进度/状态用 [ValueListenable] 推送，页面只监听，不轮询。
abstract class PeerTransferTask {
  String get id;
  PeerTransferDirection get direction;

  /// 本地路径。
  String get localPath;

  /// 远端路径。
  String get remotePath;

  /// 0..1，未知进度时为 null。
  ValueListenable<double?> get progress;

  ValueListenable<PeerTransferState> get state;

  /// 失败原因；成功为 null。
  ValueListenable<String?> get error;

  Future<void> cancel();
}

/// 远端终端会话。
abstract class PeerTerminalSession {
  /// 累积输出（含 ANSI 转义序列，由视图层按需渲染）。
  ValueListenable<String> get output;

  ValueListenable<bool> get connected;

  Future<void> write(String data);

  Future<void> close();
}

/// UPnP 可用性与外网地址。
@immutable
class PeerUpnpStatus {
  const PeerUpnpStatus({required this.available, this.externalIp = '', this.error});

  final bool available;
  final String externalIp;
  final String? error;
}

/// 端口映射条目。
@immutable
class PeerPortMapping {
  const PeerPortMapping({
    required this.protocol,
    required this.internalPort,
    required this.externalPort,
    this.description = '',
    this.leaseSeconds,
  });

  /// 'TCP' 或 'UDP'。
  final String protocol;

  final int internalPort;
  final int externalPort;
  final String description;

  /// 租约秒数；null 表示永久。
  final int? leaseSeconds;

  String get label => '$protocol $externalPort → $internalPort';

  PeerPortMapping copyWith({
    String? protocol,
    int? internalPort,
    int? externalPort,
    String? description,
    int? leaseSeconds,
  }) {
    return PeerPortMapping(
      protocol: protocol ?? this.protocol,
      internalPort: internalPort ?? this.internalPort,
      externalPort: externalPort ?? this.externalPort,
      description: description ?? this.description,
      leaseSeconds: leaseSeconds ?? this.leaseSeconds,
    );
  }
}

/// Windows 端对端能力桥。
abstract class PeerBridge {
  /// 是否已接入真实对端服务。
  bool get isAvailable;

  /// 对端标识，例如「本机 peer 服务」或「10.0.0.2:47990」。
  String get description;

  /// 列出远端目录；[path] 为空时列出逻辑盘符。
  Future<List<PeerRemoteEntry>> listDirectory(String path);

  Future<void> createDirectory(String path);

  Future<void> deleteEntry(PeerRemoteEntry entry);

  PeerTransferTask download({required String remotePath, required String localPath});

  PeerTransferTask upload({required String localPath, required String remotePath});

  Future<PeerTerminalSession> openTerminal();

  Future<PeerUpnpStatus> upnpStatus();

  Future<List<PeerPortMapping>> listPortMappings();

  Future<PeerPortMapping> addPortMapping({
    required String protocol,
    required int internalPort,
    required int externalPort,
    required String description,
    int? leaseSeconds,
  });

  Future<void> removePortMapping(PeerPortMapping mapping);

  Future<void> dispose();
}

/// 对端服务未接入时的占位实现：每个方法都给出明确的中文错误。
class UnavailablePeerBridge implements PeerBridge {
  const UnavailablePeerBridge();

  static const String _message = '对端服务（pobr_peer）尚未接入，请先在被控端启动 PobR 并完成配对。';

  @override
  bool get isAvailable => false;

  @override
  String get description => '对端服务未接入';

  @override
  Future<List<PeerRemoteEntry>> listDirectory(String path) async {
    throw const PeerBridgeException(_message);
  }

  @override
  Future<void> createDirectory(String path) async {
    throw const PeerBridgeException(_message);
  }

  @override
  Future<void> deleteEntry(PeerRemoteEntry entry) async {
    throw const PeerBridgeException(_message);
  }

  @override
  PeerTransferTask download({required String remotePath, required String localPath}) {
    return _FailedTransferTask(direction: PeerTransferDirection.download, localPath: localPath, remotePath: remotePath, message: _message);
  }

  @override
  PeerTransferTask upload({required String localPath, required String remotePath}) {
    return _FailedTransferTask(direction: PeerTransferDirection.upload, localPath: localPath, remotePath: remotePath, message: _message);
  }

  @override
  Future<PeerTerminalSession> openTerminal() async {
    throw const PeerBridgeException(_message);
  }

  @override
  Future<PeerUpnpStatus> upnpStatus() async => const PeerUpnpStatus(available: false, error: _message);

  @override
  Future<List<PeerPortMapping>> listPortMappings() async => const <PeerPortMapping>[];

  @override
  Future<PeerPortMapping> addPortMapping({
    required String protocol,
    required int internalPort,
    required int externalPort,
    required String description,
    int? leaseSeconds,
  }) async {
    throw const PeerBridgeException(_message);
  }

  @override
  Future<void> removePortMapping(PeerPortMapping mapping) async {
    throw const PeerBridgeException(_message);
  }

  @override
  Future<void> dispose() async {}
}

/// 未接入时仍然返回一个「立即失败」的任务，页面因此可以正常渲染状态。
class _FailedTransferTask implements PeerTransferTask {
  _FailedTransferTask({
    required this.direction,
    required this.localPath,
    required this.remotePath,
    required String message,
  })  : progress = ValueNotifier<double?>(null),
        state = ValueNotifier<PeerTransferState>(PeerTransferState.failed),
        error = ValueNotifier<String?>(message) {
    id = 'unavailable-${DateTime.now().microsecondsSinceEpoch}';
  }

  @override
  late final String id;

  @override
  final PeerTransferDirection direction;

  @override
  final String localPath;

  @override
  final String remotePath;

  @override
  final ValueNotifier<double?> progress;

  @override
  final ValueNotifier<PeerTransferState> state;

  @override
  final ValueNotifier<String?> error;

  @override
  Future<void> cancel() async {}
}

/// 让真实实现对端服务在启动时注册进来。
class PeerBridgeRegistry {
  PeerBridgeRegistry._();

  static PeerBridge _current = const UnavailablePeerBridge();

  /// 当前桥接实现。
  static PeerBridge get instance => _current;

  static void register(PeerBridge bridge) {
    _current = bridge;
  }

  /// 测试或断开连接时恢复占位实现。
  static void reset() {
    _current = const UnavailablePeerBridge();
  }
}
