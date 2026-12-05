import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pobr_native/pobr_native.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 编码格式：H.264（原生层默认）。
const int videoFormatH264 = 0x0001;

/// 编码格式：H.265 / HEVC 8bit。
const int videoFormatHevc = 0x0100;

/// 编码格式：H.265 / HEVC 10bit。
const int videoFormatHevcMain10 = 0x0200;

/// 编码格式：AV1 8bit。
const int videoFormatAv1 = 0x0400;

/// 编码格式：AV1 10bit。
const int videoFormatAv1Main10 = 0x0800;

/// 把原生层的 videoFormat 翻译成界面显示的编码名。
String codecNameFor(int videoFormat) {
  switch (videoFormat) {
    case videoFormatHevc:
    case videoFormatHevcMain10:
      return 'HEVC';
    case videoFormatAv1:
    case videoFormatAv1Main10:
      return 'AV1';
    default:
      return 'H264';
  }
}

/// 把原生解码统计换算成 UI 的 StreamStats。
///
/// 原生层不上报码率，bitrateMbps 先固定 0；延迟用最近一帧解码耗时近似。
StreamStats streamStatsFromSession(PobrStreamSession session) {
  final PobrStreamStats? stats = session.stats.value;
  final double fps = session.measuredFps.value;
  return StreamStats(
    latencyMs: stats == null ? 0 : stats.lastDecodeMs.round(),
    fps: (fps.isFinite && fps > 0) ? fps.round() : 0,
    codec: codecNameFor(stats?.videoFormat ?? videoFormatH264),
  );
}

/// 把 PobrStreamSession 的画面/统计/状态适配成 UI 的 PobrFrameSource。
class LiveFrameSource implements PobrFrameSource {
  /// 绑定一个已经 start 过的原生会话。
  LiveFrameSource(this.session) {
    session.image.addListener(_refreshStatus);
    session.stats.addListener(_refreshStats);
    session.measuredFps.addListener(_refreshStats);
    session.stage.addListener(_refreshStatus);
    session.log.addListener(_refreshStatus);
    session.terminated.addListener(_refreshStatus);
    _refreshStatus();
    _refreshStats(force: true);
  }

  /// 原生串流会话。
  final PobrStreamSession session;

  final ValueNotifier<String> _status = ValueNotifier<String>('正在建立串流通道…');
  final ValueNotifier<StreamStats> _liveStats = ValueNotifier<StreamStats>(
    const StreamStats(),
  );
  DateTime _lastStatsPush = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  ValueListenable<ui.Image?> get frame => session.image;

  /// 原生层目前统一交 RGBA 帧（Windows FFmpeg / Android AMediaCodec 都在 C 里转 RGBA），
  /// 由 StreamPage 用 RawImage 上屏，所以这里不提供外部纹理。
  @override
  int? get textureId => null;

  @override
  ValueListenable<ui.Size?>? get videoSize => null;

  @override
  ValueListenable<StreamStats> get liveStats => _liveStats;

  @override
  ValueListenable<String> get status => _status;

  /// 解除对原生通知器的监听；断开连接后调用，通知器本身不销毁，
  /// 以免 UI 在 dispose 阶段再 removeListener 时断言失败。
  void detach() {
    session.image.removeListener(_refreshStatus);
    session.stats.removeListener(_refreshStats);
    session.measuredFps.removeListener(_refreshStats);
    session.stage.removeListener(_refreshStatus);
    session.log.removeListener(_refreshStatus);
    session.terminated.removeListener(_refreshStatus);
  }

  void _refreshStatus() {
    final String next = _describeStatus();
    if (_status.value != next) _status.value = next;
  }

  void _refreshStats({bool force = false}) {
    final DateTime now = DateTime.now();
    if (!force &&
        now.difference(_lastStatsPush) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastStatsPush = now;
    final StreamStats next = streamStatsFromSession(session);
    final StreamStats current = _liveStats.value;
    if (next.fps == current.fps &&
        next.latencyMs == current.latencyMs &&
        next.codec == current.codec &&
        next.bitrateMbps == current.bitrateMbps) {
      return;
    }
    _liveStats.value = next;
  }

  String _describeStatus() {
    final PobrStreamStats? stats = session.stats.value;
    return describeStreamStatus(
      terminated: session.terminated.value,
      stage: session.stage.value,
      log: session.log.value,
      hasFrame: session.image.value != null,
      frameWidth: stats?.streamWidth ?? 0,
      frameHeight: stats?.streamHeight ?? 0,
    );
  }
}

/// 把原生串流会话的若干状态位合成一句给用户看的状态文案。
///
/// [terminated] 非空表示会话已被原生层终止；[stage]/[log] 是原生层上报的阶段与日志；
/// [hasFrame] 表示已经收到过画面。无画面时返回“等待画面”而不是抛异常，
/// 这样界面在“控制面已连上、码流还没来”或“码流被断开”时都能显示可读文案。
String describeStreamStatus({
  String? terminated,
  String? stage,
  String? log,
  bool hasFrame = false,
  int frameWidth = 0,
  int frameHeight = 0,
}) {
  final String? reason = terminated?.trim();
  if (reason != null && reason.isNotEmpty) return '串流已断开：$reason';
  if (hasFrame) {
    if (frameWidth > 0 && frameHeight > 0)
      return '串流中 $frameWidth×$frameHeight';
    return '串流中';
  }
  final String? readStage = stage?.trim();
  final bool stageSaysWaiting =
      readStage != null &&
      readStage.isNotEmpty &&
      !readStage.toLowerCase().contains('connected');
  if (stageSaysWaiting) return readStage;
  final String? readLog = log?.trim();
  if (readLog != null && readLog.isNotEmpty) return readLog;
  return '已连接，正在等待画面…';
}

/// 把 UI 的输入事件转发到原生串流层。
class LiveInputSink implements PobrInputSink {
  /// 绑定一个原生串流会话。
  LiveInputSink(this.session);

  /// 原生串流会话。
  final PobrStreamSession session;

  @override
  void pointerMove(
    double x,
    double y, {
    required double referenceWidth,
    required double referenceHeight,
  }) {
    if (referenceWidth <= 0 || referenceHeight <= 0) return;
    session.sendMousePosition(
      x.round(),
      y.round(),
      referenceWidth.round(),
      referenceHeight.round(),
    );
  }

  @override
  void pointerButton(int button, bool pressed) {
    session.sendMouseButton(button, pressed);
  }

  @override
  void scroll(int clicks) {
    if (clicks == 0) return;
    session.sendScroll(clicks);
  }

  @override
  void key(int keyCode, bool pressed, int modifiers) {
    session.sendKey(keyCode, pressed, modifiers: modifiers);
  }

  @override
  void text(String value) {
    if (value.isEmpty) return;
    session.sendText(value);
  }

  @override
  bool touch(int eventType, int pointerId, double x, double y, {double pressure = 1.0}) {
    final int result = session.sendTouch(
      eventType: eventType,
      pointerId: pointerId,
      x: x,
      y: y,
      pressure: pressure,
    );
    return result == 0;
  }

  @override
  bool get supportsMultiTouch => session.hostFeatureFlags & 0x01 != 0;
}
