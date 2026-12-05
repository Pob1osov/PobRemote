import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:pobr_peer/pobr_peer.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// Windows 应用层的被控服务实现：包住 pobr_peer 的 [PeerServer]。
///
/// 启动失败（端口全占用、权限不足等）不抛出、不崩溃，只把错误留在
/// [PeerHostSnapshot.error] 里交给界面显示。
class LivePeerHost extends PeerHostController {
  LivePeerHost({String? root, this.port = PeerProtocol.defaultPort, this.enableBeacon = true})
      : _root = root ?? defaultSharedRoot();

  /// 默认共享根目录：当前用户主目录。
  static String defaultSharedRoot() {
    final String? profile = Platform.environment['USERPROFILE'];
    if (profile != null && profile.isNotEmpty) {
      return profile;
    }
    return Directory.current.path;
  }

  final int port;
  final bool enableBeacon;

  String _root;
  PeerServer? _server;
  Timer? _ticker;
  PeerHostSnapshot _snapshot = const PeerHostSnapshot(running: false);

  @override
  PeerHostSnapshot get snapshot => _snapshot;

  PeerServer? get server => _server;

  Future<void> start() async {
    if (_server != null || _snapshot.starting) {
      return;
    }
    _snapshot = const PeerHostSnapshot(running: false, starting: true);
    notifyListeners();
    try {
      final PeerServer server = PeerServer(
        root: _root,
        port: port,
        enableBeacon: enableBeacon,
      );
      final PeerServerInfo info = await server.start();
      _server = server;
      _snapshot = PeerHostSnapshot(
        running: true,
        port: info.port,
        token: info.token,
        root: info.root,
        clients: server.connectedClients,
        terminals: server.activeTerminals,
      );
      _ticker ??= Timer.periodic(const Duration(seconds: 2), (Timer _) => refresh());
    } on Object catch (error) {
      _snapshot = PeerHostSnapshot(
        running: false,
        error: '无法启动被控服务：' + error.toString(),
      );
    }
    notifyListeners();
  }

  @override
  void refresh() {
    final PeerServer? server = _server;
    if (server == null) {
      return;
    }
    _snapshot = PeerHostSnapshot(
      running: server.isRunning,
      port: _snapshot.port,
      token: server.accessCode ?? _snapshot.token,
      root: _snapshot.root,
      clients: server.connectedClients,
      terminals: server.activeTerminals,
      error: _snapshot.error,
    );
    notifyListeners();
  }

  @override
  Future<void> regenerateAccessCode() async {
    final PeerServer? server = _server;
    if (server == null) {
      return;
    }
    try {
      final String code = await server.regenerateAccessCode();
      _snapshot = PeerHostSnapshot(
        running: server.isRunning,
        port: _snapshot.port,
        token: code,
        root: _snapshot.root,
        clients: server.connectedClients,
        terminals: server.activeTerminals,
      );
    } on Object catch (error) {
      _snapshot = PeerHostSnapshot(
        running: _snapshot.running,
        port: _snapshot.port,
        token: _snapshot.token,
        root: _snapshot.root,
        clients: _snapshot.clients,
        terminals: _snapshot.terminals,
        error: '换码失败：' + error.toString(),
      );
    }
    notifyListeners();
  }

  @override
  Future<void> updateSharedRoot(String root) async {
    final PeerServer? server = _server;
    if (server == null) {
      return;
    }
    try {
      await server.updateRoot(root);
      _root = root;
      _snapshot = PeerHostSnapshot(
        running: server.isRunning,
        port: _snapshot.port,
        token: server.accessCode ?? _snapshot.token,
        root: root,
        clients: server.connectedClients,
        terminals: server.activeTerminals,
      );
    } on Object catch (error) {
      _snapshot = PeerHostSnapshot(
        running: _snapshot.running,
        port: _snapshot.port,
        token: _snapshot.token,
        root: _snapshot.root,
        clients: _snapshot.clients,
        terminals: _snapshot.terminals,
        error: '修改共享目录失败：' + error.toString(),
      );
    }
    notifyListeners();
  }

  @override
  Future<void> restart() async {
    await stop();
    await start();
  }

  Future<void> stop() async {
    _ticker?.cancel();
    _ticker = null;
    final PeerServer? server = _server;
    _server = null;
    if (server != null) {
      try {
        await server.stop();
      } on Object {
        // 退出阶段忽略停止错误，避免影响窗口关闭。
      }
    }
    _snapshot = const PeerHostSnapshot(running: false);
    notifyListeners();
  }
}

/// 把 [LivePeerHost] 挂到 widget 树上：initState 启动、dispose 停止。
class PeerHostScope extends StatefulWidget {
  const PeerHostScope({super.key, required this.child, this.controller});

  final Widget child;
  final LivePeerHost? controller;

  @override
  State<PeerHostScope> createState() => _PeerHostScopeState();
}

class _PeerHostScopeState extends State<PeerHostScope> {
  late final LivePeerHost _host = widget.controller ?? LivePeerHost();

  @override
  void initState() {
    super.initState();
    PeerHostRegistry.register(_host);
    unawaited(_host.start());
  }

  @override
  void dispose() {
    PeerHostRegistry.register(null);
    unawaited(_host.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
