/// UDP 广播发现：被控端定时发 [PeerBeacon]，主控端在局域网里被动收集。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'protocol.dart';

/// 被控端广播器。
class PeerBeaconBroadcaster {
  PeerBeaconBroadcaster({
    required this.beacon,
    this.port = PeerProtocol.beaconPort,
    this.interval = const Duration(seconds: 3),
  });

  final PeerBeacon beacon;
  final int port;
  final Duration interval;

  RawDatagramSocket? _socket;
  Timer? _timer;
  bool _running = false;

  bool get isRunning => _running;

  /// 开始广播；端口被占用时静默失败（不影响主服务）。
  Future<bool> start() async {
    if (_running) return true;
    try {
      final RawDatagramSocket socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      _socket = socket;
    } on SocketException {
      return false;
    }
    _running = true;
    _timer = Timer.periodic(interval, (Timer timer) => _broadcast());
    _broadcast();
    return true;
  }

  /// 停止广播。
  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
  }

  void _broadcast() {
    final RawDatagramSocket? socket = _socket;
    if (socket == null) return;
    final List<int> payload = utf8.encode(beacon.encode());
    try {
      socket.send(
        payload,
        InternetAddress('255.255.255.255'),
        port,
      );
    } on SocketException {
      // 网络切换时忽略。
    }
  }
}

/// 主控端的广播监听器。
class PeerBeaconListener {
  PeerBeaconListener({this.port = PeerProtocol.beaconPort});

  final int port;
  final StreamController<PeerBeacon> _controller =
      StreamController<PeerBeacon>.broadcast();

  RawDatagramSocket? _socket;
  bool _running = false;

  /// 收到的广播（自动去重由调用方按 IP 处理）。
  Stream<PeerBeacon> get beacons => _controller.stream;

  bool get isRunning => _running;

  /// 绑定端口开始监听；绑定失败返回 false。
  Future<bool> start() async {
    if (_running) return true;
    try {
      final RawDatagramSocket socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        port,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      _socket = socket;
      socket.listen((RawSocketEvent event) {
        if (event != RawSocketEvent.read) return;
        final Datagram? datagram = socket.receive();
        if (datagram == null) return;
        final String text;
        try {
          text = utf8.decode(datagram.data, allowMalformed: true);
        } on Object {
          return;
        }
        final PeerBeacon? beacon = PeerBeacon.tryParse(text);
        if (beacon != null) _controller.add(beacon);
      });
    } on SocketException {
      return false;
    }
    _running = true;
    return true;
  }

  /// 停止监听。
  Future<void> stop() async {
    _running = false;
    _socket?.close();
    _socket = null;
    if (!_controller.isClosed) await _controller.close();
  }
}
