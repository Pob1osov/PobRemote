import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;

/// 一台被控端设备。
class PobrDevice {
  const PobrDevice({
    required this.id,
    required this.name,
    required this.host,
    this.port = 47989,
    this.online = false,
    this.password = '',
    this.transport = 'sunshine',
  });

  final String id;
  final String name;
  final String host;
  final int port;
  final bool online;

  /// CrossDesk 局域网直连的六位密码；Sunshine 设备为空。
  final String password;

  /// `sunshine` 或 `crossdesk`。
  final String transport;

  bool get isCrossDesk => transport == 'crossdesk';

  String get endpoint => '$host:$port';

  PobrDevice copyWith({
    String? name,
    String? host,
    int? port,
    bool? online,
    String? password,
    String? transport,
  }) {
    return PobrDevice(
      id: id,
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      online: online ?? this.online,
      password: password ?? this.password,
      transport: transport ?? this.transport,
    );
  }
}

/// 配对句柄：由服务创建，UI 只负责展示 PIN 和取消。
abstract class PairHandle {
  /// 被控端需要输入的 4 位 PIN。
  String get pin;

  /// 配对成功时返回新设备；取消后此 Future 不再完成。
  Future<PobrDevice> get completed;

  /// 取消本次配对（幂等）。live 实现需通知被控端放弃配对。
  Future<void> cancel();
}

/// 一次串流启动结果。
class StreamLaunch {
  const StreamLaunch({
    required this.sessionId,
    required this.width,
    required this.height,
    required this.fps,
  });

  final String sessionId;
  final int width;
  final int height;
  final int fps;
}

/// 串流统计。
class StreamStats {
  const StreamStats({
    this.latencyMs = 0,
    this.fps = 0,
    this.bitrateMbps = 0,
    this.codec = '',
  });

  final int latencyMs;
  final int fps;
  final double bitrateMbps;
  final String codec;
}

/// Windows 被控端（Sunshine）状态。
class ControlledStatus {
  const ControlledStatus({
    required this.sunshineRunning,
    required this.port,
    required this.pairedClients,
    this.version = '',
  });

  final bool sunshineRunning;
  final int port;
  final int pairedClients;
  final String version;
}

/// 被控端（Sunshine）状态可能在应用启动后被外部拉起或停止，
/// 页面需要重新探测时通过这个总线通知，避免各页面各写一套定时器。
class ControlledStatusBus {
  ControlledStatusBus._();

  /// 每次自增表示「本机被控端状态可能变了，请重新读取」。
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void bump() {
    revision.value = revision.value + 1;
  }
}

/// UI 依赖的全部外部能力。lead 用 LiveServices 实现后通过 PobrScope 注入。
abstract class PobrServices {
  Future<PairHandle> beginPairing(String host, int port);

  Future<StreamLaunch> connect(
    String host,
    int port, {
    required int appId,
    String password = '',
    String transport = 'sunshine',
  });

  Future<void> disconnect();

  Future<List<PobrDevice>> loadDevices();

  Future<void> saveDevices(List<PobrDevice> devices);

  Future<StreamStats> stats();

  /// 仅 Windows 桌面端使用；移动端可以不实现。
  Future<ControlledStatus> loadControlledStatus() async {
    return const ControlledStatus(
      sunshineRunning: false,
      port: 47989,
      pairedClients: 0,
    );
  }

  /// 真实画面帧源；返回 null 表示当前实现不提供画面（Demo、未连接）。
  PobrFrameSource? get frameSource => null;

  /// 输入转发通道；返回 null 表示不转发输入。
  PobrInputSink? get inputSink => null;
}

/// 串流画面帧源：由原生解码层实现，UI 只订阅最新一帧。
abstract class PobrFrameSource {
  /// 最新解码出的一帧 RGBA 图像；null 表示还没有首帧。
  ValueListenable<ui.Image?> get frame;

  /// 实时统计（帧率、丢帧、延迟），由原生层每秒刷新。
  ValueListenable<StreamStats> get liveStats;

  /// 原生解码器最近一条状态/错误提示，用于界面提示。
  ValueListenable<String> get status;

  /// Android 走原生 Surface 直出时的 Flutter 纹理 id；null 表示用 [frame] 的 RGBA 图像。
  int? get textureId => null;

  /// Surface 直出时的远端画面尺寸；null 表示依赖 [frame] 的像素尺寸。
  ValueListenable<ui.Size?>? get videoSize => null;
}

/// 远控音频能力（CrossDesk/MiniRTC 支持；Sunshine 路径暂不实现）。
abstract interface class PobrAudioControl {
  bool get muted;
  Future<void> setMuted(bool value);
}

/// 输入事件转发：把主控端界面上的指针/键盘事件送到被控端。
abstract class PobrInputSink {
  /// 绝对定位移动，坐标以被控端画面尺寸为参考。
  void pointerMove(
    double x,
    double y, {
    required double referenceWidth,
    required double referenceHeight,
  });

  /// 鼠标按键：1=左键 2=中键 3=右键。
  void pointerButton(int button, bool pressed);

  /// 滚轮，正数向下滚动。
  void scroll(int clicks);

  /// 键盘事件，keyCode 使用 Windows 虚拟键码。
  void key(int keyCode, bool pressed, int modifiers);

  /// 文本输入（输入法上屏）。
  void text(String value);

  /// 多点触控（平板触控模式）。eventType 用 kStreamTouch* 常量，x/y 为 0..1 归一化坐标。
  /// 返回 false 表示当前传输链路不支持多点触控，调用方应回退到单点指针。
  bool touch(int eventType, int pointerId, double x, double y, {double pressure = 1.0}) => false;

  /// 被控端是否声明支持笔 / 多点触控（Sunshine featureFlags bit 0x01）。
  bool get supportsMultiTouch => false;
}

/// 内存演示实现：不依赖任何原生能力即可完整跑通 UI 流程。
class DemoServices implements PobrServices {
  DemoServices({List<PobrDevice>? devices})
    : _devices = devices ?? _seedDevices();

  /// 演示实现没有真实画面与输入通道。
  @override
  PobrFrameSource? get frameSource => null;

  @override
  PobrInputSink? get inputSink => null;

  final List<PobrDevice> _devices;
  final math.Random _random = math.Random();

  static List<PobrDevice> _seedDevices() {
    return <PobrDevice>[
      const PobrDevice(
        id: 'living-room',
        name: '客厅主机',
        host: '192.168.1.20',
        port: 47989,
        online: true,
      ),
      const PobrDevice(
        id: 'study',
        name: '书房主机',
        host: '192.168.1.31',
        port: 47989,
      ),
    ];
  }

  @override
  Future<PairHandle> beginPairing(String host, int port) async {
    return _DemoPairHandle(
      host: host,
      port: port,
      pin: (_random.nextInt(9000) + 1000).toString(),
    );
  }

  @override
  Future<StreamLaunch> connect(
    String host,
    int port, {
    required int appId,
    String password = '',
    String transport = 'sunshine',
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    return StreamLaunch(
      sessionId: 'demo-$host-$appId',
      width: 1920,
      height: 1080,
      fps: 60,
    );
  }

  @override
  Future<void> disconnect() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  @override
  Future<List<PobrDevice>> loadDevices() async {
    return List<PobrDevice>.unmodifiable(_devices);
  }

  @override
  Future<void> saveDevices(List<PobrDevice> devices) async {
    _devices
      ..clear()
      ..addAll(devices);
  }

  @override
  Future<StreamStats> stats() async {
    return StreamStats(
      latencyMs: 10 + _random.nextInt(8),
      fps: 60,
      bitrateMbps: 22 + _random.nextInt(10).toDouble(),
      codec: 'HEVC',
    );
  }

  @override
  Future<ControlledStatus> loadControlledStatus() async {
    return const ControlledStatus(
      sunshineRunning: true,
      port: 47989,
      pairedClients: 2,
      version: 'Sunshine 0.23',
    );
  }
}

class _DemoPairHandle implements PairHandle {
  _DemoPairHandle({required this.host, required this.port, required this.pin}) {
    _timer = Timer(const Duration(seconds: 6), _complete);
  }

  final String host;
  final int port;
  @override
  final String pin;

  final Completer<PobrDevice> _completer = Completer<PobrDevice>();
  late final Timer _timer;
  bool _cancelled = false;

  void _complete() {
    if (_cancelled || _completer.isCompleted) return;
    final suffix = host.split('.').last;
    _completer.complete(
      PobrDevice(
        id: 'paired-$host',
        name: '被控端 $suffix',
        host: host,
        port: port,
        online: true,
      ),
    );
  }

  @override
  Future<PobrDevice> get completed => _completer.future;

  @override
  Future<void> cancel() async {
    _cancelled = true;
    _timer.cancel();
  }
}

/// 多点触控事件类型（与 moonlight-common-c 的 LI_TOUCH_EVENT_* 一致）。
const int kStreamTouchHover = 0x00;
const int kStreamTouchDown = 0x01;
const int kStreamTouchUp = 0x02;
const int kStreamTouchMove = 0x03;
const int kStreamTouchCancel = 0x04;
const int kStreamTouchButtonOnly = 0x05;
const int kStreamTouchHoverLeave = 0x06;
const int kStreamTouchCancelAll = 0x07;
