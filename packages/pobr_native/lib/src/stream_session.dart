import 'dart:async';
import 'dart:ffi';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

import 'stream_bindings.dart';

/// 一次串流会话：负责拉起原生库、把解码帧变成可上屏的 [ui.Image]，并转发输入事件。
///
/// 帧缓冲由原生库内部的 3 槽环形缓冲提供（零拷贝），[PobrStreamBindings.nextFrame]
/// 返回的指针在下一次轮询之前有效，所以这里立刻把它交给 decodeImageFromPixels 拷走。
class PobrStreamSession {
  PobrStreamSession({PobrStreamBindings? bindings})
      : _bindings = bindings ?? PobrStreamBindings.load();

  final PobrStreamBindings _bindings;

  Pointer<Void>? _handle;
  Pointer<PobrFrame>? _framePtr;
  Pointer<PobrStreamEvent>? _eventPtr;
  Timer? _pump;
  bool _busyDecoding = false;
  bool _running = false;

  /// 最近一帧画面（RGBA，已上屏可直接 RawImage 使用）。null 表示还没出首帧。
  final ValueNotifier<ui.Image?> image = ValueNotifier<ui.Image?>(null);

  /// 原生侧统计（解码帧数/丢帧/耗时/分辨率）。
  final ValueNotifier<PobrStreamStats?> stats = ValueNotifier<PobrStreamStats?>(null);

  /// 当前阶段名，例如 rtsp-handshake / video-start。
  final ValueNotifier<String?> stage = ValueNotifier<String?>(null);

  /// 最近一条原生日志。
  final ValueNotifier<String?> log = ValueNotifier<String?>(null);

  /// 连接被对端或原生库终止时的错误信息。
  final ValueNotifier<String?> terminated = ValueNotifier<String?>(null);

  /// 已显示帧计数与实时帧率估算。
  /// 自本次 start 以来已经上屏的帧数。
  int displayedFrames = 0;
  int _fpsWindowStartMs = 0;
  int _fpsWindowFrames = 0;

  /// 诊断用：每秒打印一次原生统计，方便用 adb logcat 定位解码进度。
  int _lastStatsLogMs = 0;

  /// 由原生回调刷新，UI 可读。
  final ValueNotifier<double> measuredFps = ValueNotifier<double>(0);

  bool get isRunning => _running;

  /// 启动串流。[rtspSessionUrl] 来自控制面 launch 的 sessionUrl0。
  int start({
    required String host,
    required String rtspSessionUrl,
    required int width,
    required int height,
    required int fps,
    int bitrateKbps = 20000,
    String? appVersion,
    String? gfeVersion,
    int serverCodecModeSupport = 0,
    int videoFormat = 0x0001,
    bool audioEnabled = false,
    required List<int> riKey,
    required List<int> riKeyIv,
  }) {
    assert(riKey.length == 16, 'riKey 必须是 16 字节');
    assert(riKeyIv.length == 16, 'riKeyIv 必须是 16 字节');
    if (_running) {
      return 0;
    }

    final handle = _bindings.create();
    if (handle == nullptr) {
      throw StateError('pobr_stream_create 返回空句柄');
    }
    _handle = handle;
    _framePtr = calloc<PobrFrame>();

    _eventPtr = calloc<PobrStreamEvent>();
    // 回调指针传 null：阶段/日志/断开都走原生事件队列，由 _drainEvents 轮询。
    // 用 NativeCallable.listener 会异步执行，那时 C 的栈上字符串早已失效。
    _bindings.setCallbacks(handle, nullptr, nullptr, nullptr, nullptr);

    final configPtr = calloc<PobrStreamConfig>();
    Pointer<Utf8> hostPtr = nullptr;
    Pointer<Utf8> appPtr = nullptr;
    Pointer<Utf8> gfePtr = nullptr;
    Pointer<Utf8> rtspPtr = nullptr;
    try {
      hostPtr = host.toNativeUtf8();
      appPtr = (appVersion ?? '').toNativeUtf8();
      gfePtr = (gfeVersion ?? '').toNativeUtf8();
      rtspPtr = rtspSessionUrl.toNativeUtf8();

      final config = configPtr.ref;
      config.host = hostPtr;
      config.appVersion = appPtr;
      config.gfeVersion = gfePtr;
      config.rtspSessionUrl = rtspPtr;
      config.serverCodecModeSupport = serverCodecModeSupport;
      config.width = width;
      config.height = height;
      config.fps = fps;
      config.bitrateKbps = bitrateKbps;
      config.videoFormat = videoFormat;
      config.audioEnabled = audioEnabled ? 1 : 0;
      for (var i = 0; i < 16; i++) {
        config.riKey[i] = riKey[i];
        config.riKeyIv[i] = riKeyIv[i];
      }

      final rc = _bindings.start(handle, configPtr);
      if (rc != 0) {
        final message = _readLastError(handle);
        _cleanup();
        throw StateError('启动串流失败：' + (message.isEmpty ? '错误码 ' + rc.toString() : message));
      }
    } finally {
      calloc.free(configPtr);
      if (hostPtr != nullptr) calloc.free(hostPtr);
      if (appPtr != nullptr) calloc.free(appPtr);
      if (gfePtr != nullptr) calloc.free(gfePtr);
      if (rtspPtr != nullptr) calloc.free(rtspPtr);
    }

    _running = true;
    displayedFrames = 0;
    _fpsWindowFrames = 0;
    _fpsWindowStartMs = DateTime.now().millisecondsSinceEpoch;
    _pump = Timer.periodic(const Duration(milliseconds: 5), (_) => _pollFrame());
    return 0;
  }

  /// 主动结束串流（幂等）。
  void stop() {
    final handle = _handle;
    if (handle == null) {
      return;
    }
    _pump?.cancel();
    _pump = null;
    if (_running) {
      _bindings.stop(handle);
    }
    _running = false;
    _cleanup();
  }

  void dispose() {
    stop();
    image.dispose();
    stats.dispose();
    stage.dispose();
    log.dispose();
    terminated.dispose();
    measuredFps.dispose();
  }

  void _cleanup() {
    final handle = _handle;
    _handle = null;
    final framePtr = _framePtr;
    _framePtr = null;
    if (framePtr != null) {
      calloc.free(framePtr);
    }
    if (handle != null) {
      _bindings.destroy(handle);
    }
    final eventPtr = _eventPtr;
    _eventPtr = null;
    if (eventPtr != null) {
      calloc.free(eventPtr);
    }
  }

  String _readLastError(Pointer<Void> handle) {
    final ptr = _bindings.lastError(handle);
    if (ptr == nullptr) {
      return '';
    }
    try {
      return ptr.toDartString();
    } catch (_) {
      return '';
    }
  }

  void _pollFrame() {
    final handle = _handle;
    final framePtr = _framePtr;
    if (handle == null || framePtr == null) {
      return;
    }
    _drainEvents(handle);
    if (_busyDecoding) {
      return;
    }

    final int rc;
    try {
      rc = _bindings.nextFrame(handle, framePtr);
    } catch (e) {
      log.value = '读取帧失败：' + e.toString();
      return;
    }
    if (rc <= 0) {
      if (rc < 0) {
        terminated.value = '串流已中断：' + _readLastError(handle);
        stop();
      }
      _refreshStats(handle);
      return;
    }

    final frame = framePtr.ref;
    final width = frame.width;
    final height = frame.height;
    final stride = frame.stride;
    if (width <= 0 || height <= 0 || stride <= 0 || frame.pixels == nullptr) {
      return;
    }

    // 视图指向原生环形缓冲；ImmutableBuffer 会立刻拷贝，因此这里再调一次前必须已经拷完。
    final bytes = frame.pixels.asTypedList(stride * height);
    _busyDecoding = true;
    ui.decodeImageFromPixels(
      bytes,
      width,
      height,
      ui.PixelFormat.rgba8888,
      (ui.Image decoded) {
        _busyDecoding = false;
        if (displayedFrames == 0) {
          debugPrint('[pobr] first ui.Image ${decoded.width}x${decoded.height} stride=$stride');
        }
        final old = image.value;
        image.value = decoded;
        old?.dispose();
        displayedFrames++;
        _fpsWindowFrames++;
        final now = DateTime.now().millisecondsSinceEpoch;
        final elapsed = now - _fpsWindowStartMs;
        if (elapsed >= 1000) {
          measuredFps.value = _fpsWindowFrames * 1000.0 / elapsed;
          _fpsWindowStartMs = now;
          _fpsWindowFrames = 0;
        }
      },
      rowBytes: stride,
    );
    _refreshStats(handle);
  }

  void _refreshStats(Pointer<Void> handle) {
    final framePtr = _framePtr;
    if (framePtr == null) {
      return;
    }
    final statsPtr = calloc<PobrStreamStats>();
    try {
      final rc = _bindings.getStats(handle, statsPtr);
      if (rc == 0) {
        final snapshot = statsPtr.ref;
        stats.value = snapshot;
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - _lastStatsLogMs >= 1000) {
          _lastStatsLogMs = now;
          debugPrint('[pobr] stats decoded=${snapshot.decodedFrames} '
              'dropped=${snapshot.droppedFrames} queued=${snapshot.queuedFrames} '
              'lastMs=${snapshot.lastDecodeMs.toStringAsFixed(1)} '
              'avgMs=${snapshot.averageDecodeMs.toStringAsFixed(1)} '
              'displayed=$displayedFrames fps=${measuredFps.value.toStringAsFixed(1)} '
              'res=${snapshot.streamWidth}x${snapshot.streamHeight} '
              'connected=${snapshot.connected}');
        }
      }
    } finally {
      calloc.free(statsPtr);
    }
  }

  /// 取出原生队列里所有待处理事件（阶段、日志、断开）。
  void _drainEvents(Pointer<Void> handle) {
    final eventPtr = _eventPtr;
    if (eventPtr == null) {
      return;
    }
    // 一次最多取 64 条，避免日志洪水阻塞帧轮询。
    for (var i = 0; i < 64; i++) {
      final int rc;
      try {
        rc = _bindings.pollEvent(handle, eventPtr);
      } catch (e) {
        return;
      }
      if (rc != 1) {
        return;
      }
      final ev = eventPtr.ref;
      final text = ev.readText();
      switch (ev.type) {
        case 1: // 阶段
          stage.value = text.isEmpty ? '首帧即将显示' : text;
          break;
        case 2: // 日志
          log.value = text;
          break;
        case 3: // 断开
          terminated.value = text.isEmpty
              ? '错误码 ' + ev.errorCode.toString()
              : text;
          break;
        default:
          break;
      }
    }
  }

  // ---- 输入转发 ----

  /// 相对鼠标位移（Moonlight 会按客户端 DPI 做加速）。
  void sendMouseMove(int dx, int dy) {
    final handle = _handle;
    if (handle == null) return;
    _bindings.sendMouseMove(handle, dx, dy);
  }

  /// 绝对鼠标位置，坐标为 [0,1] 归一化后映射到 referenceWidth × referenceHeight。
  void sendMousePosition(int x, int y, int referenceWidth, int referenceHeight) {
    final handle = _handle;
    if (handle == null) return;
    _bindings.sendMousePosition(handle, x, y, referenceWidth, referenceHeight);
  }

  /// button: 1=左 2=中 3=右。
  void sendMouseButton(int button, bool pressed) {
    final handle = _handle;
    if (handle == null) return;
    _bindings.sendMouseButton(handle, button, pressed ? 1 : 0);
  }

  void sendKey(int keyCode, bool pressed, {int modifiers = 0}) {
    final handle = _handle;
    if (handle == null) return;
    _bindings.sendKey(handle, keyCode, pressed ? 1 : 0, modifiers);
  }

  void sendText(String text) {
    final handle = _handle;
    if (handle == null) return;
    final ptr = text.toNativeUtf8();
    try {
      _bindings.sendText(handle, ptr);
    } finally {
      calloc.free(ptr);
    }
  }

  void sendScroll(int clicks) {
    final handle = _handle;
    if (handle == null) return;
    _bindings.sendScroll(handle, clicks);
  }

  /// 多点触控事件。eventType 用 LI_TOUCH_EVENT_*；x/y 为 0..1 归一化坐标。
  /// 返回 0 成功，负值失败（被控端不支持时为 -5501）。
  int sendTouch({required int eventType, required int pointerId, required double x, required double y,
      double pressure = 1.0, double contactAreaMajor = 0, double contactAreaMinor = 0, int rotation = 0xFFFF}) {
    final handle = _handle;
    if (handle == null) return -1;
    return _bindings.sendTouch(handle, eventType, pointerId, x, y, pressure,
        contactAreaMajor, contactAreaMinor, rotation);
  }

  /// 被控端能力位；bit 0x01 = 支持笔与多点触控。
  int get hostFeatureFlags {
    final handle = _handle;
    if (handle == null) return 0;
    return _bindings.hostFeatureFlags(handle);
  }
}
