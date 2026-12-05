import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 把宿主报告的原始延迟折算成 HUD 用的整数毫秒。
///
/// 宿主在尚无 RTT 样本时会给出负值（如 -1）；这不是延迟，不能直接显示，
/// 此时沿用上一有效值 [previous]。非数值与 NaN 同样视为暂无样本。
@visibleForTesting
int resolveCrossDeskLatency(Object? raw, int previous) {
  if (raw is! num || !raw.isFinite || raw < 0) return previous;
  return raw.round();
}

/// CrossDesk / MiniRTC 局域网直连会话。
///
/// 视频由原生 MediaCodec 直接解码到 Flutter 外部纹理；音频由原生 AudioTrack
/// 播放；指针、滚轮、键盘和 UTF-8 文本通过同一个 MethodChannel 发送。
class CrossDeskSession {
  CrossDeskSession._(this._channel);

  /// 仅用于测试：注入方法通道桩，不触碰真实的原生桥。
  @visibleForTesting
  CrossDeskSession.forTesting(MethodChannel channel) : this._(channel);

  /// 仅用于测试：模拟原生层推上来的事件（与 [connect] 注册的是同一个处理器）。
  @visibleForTesting
  Future<void> debugHandleMethod(MethodCall call) => _handleMethod(call);

  static const MethodChannel _method = MethodChannel('pobr/crossdesk');

  final MethodChannel _channel;
  final ValueNotifier<ui.Size?> _videoSize = ValueNotifier<ui.Size?>(null);
  final ValueNotifier<String> _status = ValueNotifier<String>('正在连接局域网主机…');
  final ValueNotifier<StreamStats> _stats = ValueNotifier<StreamStats>(
    const StreamStats(),
  );
  final ValueNotifier<bool> _audioEnabled = ValueNotifier<bool>(true);

  int? _textureId;
  bool _connected = false;
  bool _closed = false;
  bool _disposed = false;
  bool _sawVideo = false;

  ui.Size? get size => _videoSize.value;
  int? get textureId => _textureId;
  ValueListenable<ui.Size?> get videoSize => _videoSize;
  ValueListenable<String> get status => _status;
  ValueListenable<StreamStats> get stats => _stats;
  ValueListenable<bool> get audioEnabled => _audioEnabled;
  bool get isConnected => _connected;

  static Future<CrossDeskSession> connect({
    required String endpoint,
    required String password,
    bool audio = true,
  }) async {
    final CrossDeskSession session = CrossDeskSession._(_method);
    _method.setMethodCallHandler(session._handleMethod);
    try {
      final int? texture = await _method.invokeMethod<int>(
        'connect',
        <String, Object?>{
          'endpoint': endpoint,
          'password': password,
          'audio': audio,
        },
      );
      if (texture == null) {
        throw StateError('CrossDesk 没有返回视频纹理');
      }
      session._textureId = texture;
      return session;
    } catch (error) {
      session._status.value = _readableError(error);
      rethrow;
    }
  }

  Future<void> _handleMethod(MethodCall call) async {
    if (call.method != 'event') return;
    // 释放后到达的迟到事件直接丢弃，避免写入已销毁的通知器。
    if (_disposed) return;
    final Map<Object?, Object?> event =
        (call.arguments as Map<Object?, Object?>?) ??
        const <Object?, Object?>{};
    final String type = (event['type'] as String?) ?? '';
    switch (type) {
      case 'status':
        _status.value = (event['message'] as String?) ?? '正在建立安全连接…';
      case 'connected':
        _connected = true;
        if (!_sawVideo) _status.value = '已连接，等待画面…';
      case 'ended':
        _connected = false;
        _status.value = (event['message'] as String?) ?? '远端已断开连接';
      case 'videoSize':
        final int width = (event['width'] as num?)?.toInt() ?? 0;
        final int height = (event['height'] as num?)?.toInt() ?? 0;
        if (width > 0 && height > 0) {
          _sawVideo = true;
          _videoSize.value = ui.Size(width.toDouble(), height.toDouble());
          _status.value = '串流中 $width×$height';
        }
      case 'audio':
        _audioEnabled.value = (event['message'] as String?) != 'off';
      case 'stats':
        final int fps = (event['fps'] as num?)?.toInt() ?? 0;
        _stats.value = StreamStats(
          latencyMs: resolveCrossDeskLatency(
            event['latencyMs'],
            _stats.value.latencyMs,
          ),
          fps: fps,
          bitrateMbps: _stats.value.bitrateMbps,
          codec: _stats.value.codec,
        );
      case 'data':
        final Map<Object?, Object?> data =
            (event['data'] as Map<Object?, Object?>?) ??
            const <Object?, Object?>{};
        _consumeData(data);
    }
  }

  void _consumeData(Map<Object?, Object?> data) {
    final Map<Object?, Object?>? video =
        data['video'] as Map<Object?, Object?>?;
    if (video != null) {
      final num inbound = (video['inbound'] as num?) ?? 0;
      _stats.value = StreamStats(
        latencyMs: resolveCrossDeskLatency(data['rtt'], _stats.value.latencyMs),
        fps: _stats.value.fps,
        bitrateMbps: inbound > 0 ? inbound / 1000000 : 0,
        codec: (data['decoder'] as String?) ?? _stats.value.codec,
      );
    }
  }

  Future<void> pointer(double x, double y) => _channel.invokeMethod<void>(
    'pointer',
    <String, Object?>{'x': x, 'y': y, 'flag': 0, 'wheel': 0},
  );

  Future<void> button(int button, bool pressed) => _channel.invokeMethod<void>(
    'button',
    <String, Object?>{'button': button, 'pressed': pressed},
  );

  Future<void> scroll(int clicks) => _channel.invokeMethod<void>(
    'scroll',
    <String, Object?>{'direction': clicks},
  );

  Future<void> key(int code, bool down) => _channel.invokeMethod<void>(
    'key',
    <String, Object?>{'code': code, 'down': down},
  );

  Future<void> chord(int code, int modifiers) =>
      _channel.invokeMethod<void>('chord', <String, Object?>{
        'code': code,
        'modifiers': <int>[
          if (modifiers & 0x01 != 0) 1,
          if (modifiers & 0x02 != 0) 2,
          if (modifiers & 0x04 != 0) 4,
          if (modifiers & 0x08 != 0) 8,
        ],
      });

  Future<void> text(String value, {int deletions = 0}) =>
      _channel.invokeMethod<void>('text', <String, Object?>{
        'text': value,
        'deletions': deletions,
      });

  Future<void> mute(bool value) {
    // 先乐观同步，原生层的 audio 事件随后会再确认一次；
    // 这样即使回推事件丢失，界面上的静音状态也不会与实际脱节。
    _audioEnabled.value = !value;
    return _channel.invokeMethod<void>('mute', <String, Object?>{
      'value': value,
    });
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _method.setMethodCallHandler(null);
    try {
      await _channel.invokeMethod<void>('disconnect');
    } catch (_) {
      // 原生会话可能已经被远端销毁，断开仍然视为成功。
    }
    _connected = false;
    // dispose() 不会等待这里的 await；通知器已释放时不能再写。
    if (!_disposed) _videoSize.value = null;
  }

  void dispose() {
    unawaited(close());
    _disposed = true;
    _videoSize.dispose();
    _status.dispose();
    _stats.dispose();
    _audioEnabled.dispose();
  }

  static String _readableError(Object error) {
    if (error is MissingPluginException) {
      return '当前 APK 没有 CrossDesk 原生库（需 arm64）';
    }
    if (error is PlatformException) {
      return error.message ?? error.code;
    }
    return error.toString();
  }
}

/// 把 CrossDesk 会话适配成 UI 的帧源。
class CrossDeskFrameSource implements PobrFrameSource {
  CrossDeskFrameSource(this.session);

  final CrossDeskSession session;

  @override
  ValueListenable<ui.Image?> get frame => _emptyFrame;

  static final ValueNotifier<ui.Image?> _emptyFrame = ValueNotifier<ui.Image?>(
    null,
  );

  @override
  ValueListenable<StreamStats> get liveStats => session.stats;

  @override
  ValueListenable<String> get status => session.status;

  @override
  int? get textureId => session.textureId;

  @override
  ValueListenable<ui.Size?>? get videoSize => session.videoSize;
}

/// 把 UI 的输入转发到 CrossDesk 原生会话。
class CrossDeskInputSink extends PobrInputSink {
  CrossDeskInputSink(this.session);

  final CrossDeskSession session;

  @override
  void pointerMove(
    double x,
    double y, {
    required double referenceWidth,
    required double referenceHeight,
  }) {
    if (referenceWidth <= 0 || referenceHeight <= 0) return;
    unawaited(session.pointer(x / referenceWidth, y / referenceHeight));
  }

  @override
  void pointerButton(int button, bool pressed) {
    unawaited(session.button(button, pressed));
  }

  @override
  void scroll(int clicks) {
    if (clicks == 0) return;
    unawaited(session.scroll(clicks));
  }

  @override
  void key(int keyCode, bool pressed, int modifiers) {
    if (modifiers != 0) {
      if (pressed) unawaited(session.chord(keyCode, modifiers));
      return;
    }
    unawaited(session.key(keyCode, pressed));
  }

  @override
  void text(String value) {
    if (value.isEmpty) return;
    unawaited(session.text(value));
  }
}
