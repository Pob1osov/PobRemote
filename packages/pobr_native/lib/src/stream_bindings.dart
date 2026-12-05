import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

/// 与 include/pobr_stream.h 中的 PobrStreamConfig 逐字段对应。
final class PobrStreamConfig extends Struct {
  external Pointer<Utf8> host;
  external Pointer<Utf8> appVersion;
  external Pointer<Utf8> gfeVersion;
  external Pointer<Utf8> rtspSessionUrl;

  @Int32()
  external int serverCodecModeSupport;

  @Int32()
  external int width;

  @Int32()
  external int height;

  @Int32()
  external int fps;

  @Int32()
  external int bitrateKbps;

  @Int32()
  external int videoFormat;

  @Int32()
  external int audioEnabled;

  @Array(16)
  external Array<Uint8> riKey;

  @Array(16)
  external Array<Uint8> riKeyIv;
}

/// 与 PobrFrame 对应。pixels 指向库内部的环形缓冲，只有在下一次 next_frame 之前有效。
final class PobrFrame extends Struct {
  external Pointer<Uint8> pixels;

  @Int32()
  external int width;

  @Int32()
  external int height;

  @Int32()
  external int stride;

  @Uint64()
  external int presentationTimeUs;

  @Uint32()
  external int sequence;
}

/// 与 PobrStreamStats 对应。
final class PobrStreamStats extends Struct {
  @Uint32()
  external int decodedFrames;

  @Uint32()
  external int droppedFrames;

  @Uint32()
  external int queuedFrames;

  @Double()
  external double lastDecodeMs;

  @Double()
  external double averageDecodeMs;

  @Int32()
  external int videoFormat;

  @Int32()
  external int streamWidth;

  @Int32()
  external int streamHeight;

  @Int32()
  external int connected;
}

/// 与 PobrStreamEvent 对应。type: 0=none 1=stage 2=log 3=terminated。
final class PobrStreamEvent extends Struct {
  @Int32()
  external int type;

  @Int32()
  external int level;

  @Int32()
  external int errorCode;

  @Array(320)
  external Array<Uint8> text;

  /// 把 text 定长数组解码成 Dart 字符串（遇到 0 截止）。
  String readText() {
    final codes = <int>[];
    for (var i = 0; i < 320; i++) {
      final c = text[i];
      if (c == 0) {
        break;
      }
      codes.add(c);
    }
    return String.fromCharCodes(codes);
  }
}

typedef PobrStageCbNative = Void Function(Pointer<Void> user, Pointer<Utf8> stage);
typedef PobrLogCbNative = Void Function(
    Pointer<Void> user, Int32 level, Pointer<Utf8> message);
typedef PobrTerminatedCbNative = Void Function(
    Pointer<Void> user, Int32 errorCode, Pointer<Utf8> message);

typedef _CreateNative = Pointer<Void> Function();
typedef _CreateDart = Pointer<Void> Function();
typedef _DestroyNative = Void Function(Pointer<Void> handle);
typedef _DestroyDart = void Function(Pointer<Void> handle);
typedef _SetCallbacksNative = Void Function(Pointer<Void> handle,
    Pointer<NativeFunction<PobrStageCbNative>> stage,
    Pointer<NativeFunction<PobrLogCbNative>> log,
    Pointer<NativeFunction<PobrTerminatedCbNative>> terminated,
    Pointer<Void> user);
typedef _SetCallbacksDart = void Function(Pointer<Void> handle,
    Pointer<NativeFunction<PobrStageCbNative>> stage,
    Pointer<NativeFunction<PobrLogCbNative>> log,
    Pointer<NativeFunction<PobrTerminatedCbNative>> terminated,
    Pointer<Void> user);
typedef _StartNative = Int32 Function(
    Pointer<Void> handle, Pointer<PobrStreamConfig> config);
typedef _StartDart = int Function(
    Pointer<Void> handle, Pointer<PobrStreamConfig> config);
typedef _StopNative = Void Function(Pointer<Void> handle);
typedef _StopDart = void Function(Pointer<Void> handle);
typedef _NextFrameNative = Int32 Function(
    Pointer<Void> handle, Pointer<PobrFrame> frame);
typedef _NextFrameDart = int Function(
    Pointer<Void> handle, Pointer<PobrFrame> frame);
typedef _GetStatsNative = Int32 Function(
    Pointer<Void> handle, Pointer<PobrStreamStats> stats);
typedef _GetStatsDart = int Function(
    Pointer<Void> handle, Pointer<PobrStreamStats> stats);
typedef _LastErrorNative = Pointer<Utf8> Function(Pointer<Void> handle);
typedef _LastErrorDart = Pointer<Utf8> Function(Pointer<Void> handle);
typedef _MouseMoveNative = Int32 Function(
    Pointer<Void> handle, Int32 dx, Int32 dy);
typedef _MouseMoveDart = int Function(Pointer<Void> handle, int dx, int dy);
typedef _MousePosNative = Int32 Function(Pointer<Void> handle, Int32 x, Int32 y,
    Int32 referenceWidth, Int32 referenceHeight);
typedef _MousePosDart = int Function(
    Pointer<Void> handle, int x, int y, int refW, int refH);
typedef _MouseButtonNative = Int32 Function(
    Pointer<Void> handle, Int32 button, Int32 pressed);
typedef _MouseButtonDart = int Function(
    Pointer<Void> handle, int button, int pressed);
typedef _KeyNative = Int32 Function(
    Pointer<Void> handle, Int32 keyCode, Int32 pressed, Int32 modifiers);
typedef _KeyDart = int Function(
    Pointer<Void> handle, int keyCode, int pressed, int modifiers);
typedef _TextNative = Int32 Function(Pointer<Void> handle, Pointer<Utf8> utf8);
typedef _TextDart = int Function(Pointer<Void> handle, Pointer<Utf8> utf8);
typedef _PollEventNative = Int32 Function(
    Pointer<Void> handle, Pointer<PobrStreamEvent> out);
typedef _PollEventDart = int Function(
    Pointer<Void> handle, Pointer<PobrStreamEvent> out);
typedef _ScrollNative = Int32 Function(Pointer<Void> handle, Int32 clicks);
typedef _ScrollDart = int Function(Pointer<Void> handle, int clicks);
typedef _TouchNative = Int32 Function(Pointer<Void> handle, Int32 eventType, Int32 pointerId,
    Float x, Float y, Float pressure, Float contactAreaMajor, Float contactAreaMinor, Int32 rotation);
typedef _TouchDart = int Function(Pointer<Void> handle, int eventType, int pointerId,
    double x, double y, double pressure, double contactAreaMajor, double contactAreaMinor, int rotation);
typedef _FeatureFlagsNative = Int32 Function(Pointer<Void> handle);
typedef _FeatureFlagsDart = int Function(Pointer<Void> handle);

/// 加载后的原生函数表。
class PobrStreamBindings {
  PobrStreamBindings._(DynamicLibrary lib)
      : create = lib.lookupFunction<_CreateNative, _CreateDart>(
            'pobr_stream_create'),
        destroy = lib.lookupFunction<_DestroyNative, _DestroyDart>(
            'pobr_stream_destroy'),
        setCallbacks =
            lib.lookupFunction<_SetCallbacksNative, _SetCallbacksDart>(
                'pobr_stream_set_callbacks'),
        start = lib.lookupFunction<_StartNative, _StartDart>(
            'pobr_stream_start'),
        stop = lib.lookupFunction<_StopNative, _StopDart>('pobr_stream_stop'),
        nextFrame = lib.lookupFunction<_NextFrameNative, _NextFrameDart>(
            'pobr_stream_next_frame'),
        getStats = lib.lookupFunction<_GetStatsNative, _GetStatsDart>(
            'pobr_stream_get_stats'),
        lastError = lib.lookupFunction<_LastErrorNative, _LastErrorDart>(
            'pobr_stream_last_error'),
        pollEvent = lib.lookupFunction<_PollEventNative, _PollEventDart>(
            'pobr_stream_poll_event'),
        sendMouseMove =
            lib.lookupFunction<_MouseMoveNative, _MouseMoveDart>(
                'pobr_stream_send_mouse_move'),
        sendMousePosition =
            lib.lookupFunction<_MousePosNative, _MousePosDart>(
                'pobr_stream_send_mouse_position'),
        sendMouseButton =
            lib.lookupFunction<_MouseButtonNative, _MouseButtonDart>(
                'pobr_stream_send_mouse_button'),
        sendKey = lib.lookupFunction<_KeyNative, _KeyDart>(
            'pobr_stream_send_key'),
        sendText = lib.lookupFunction<_TextNative, _TextDart>(
            'pobr_stream_send_text'),
        sendScroll = lib.lookupFunction<_ScrollNative, _ScrollDart>(
            'pobr_stream_send_scroll'),
        sendTouch = lib.lookupFunction<_TouchNative, _TouchDart>(
            'pobr_stream_send_touch'),
        hostFeatureFlags =
            lib.lookupFunction<_FeatureFlagsNative, _FeatureFlagsDart>(
                'pobr_stream_host_feature_flags');

  final _CreateDart create;
  final _DestroyDart destroy;
  final _SetCallbacksDart setCallbacks;
  final _StartDart start;
  final _StopDart stop;
  final _NextFrameDart nextFrame;
  final _GetStatsDart getStats;
  final _LastErrorDart lastError;
  final _PollEventDart pollEvent;
  final _MouseMoveDart sendMouseMove;
  final _MousePosDart sendMousePosition;
  final _MouseButtonDart sendMouseButton;
  final _KeyDart sendKey;
  final _TextDart sendText;
  final _ScrollDart sendScroll;
  final _TouchDart sendTouch;
  final _FeatureFlagsDart hostFeatureFlags;

  static PobrStreamBindings? _instance;
  static bool? _available;

  /// 当前平台是否有可加载的原生串流库（不抛异常，只探测一次）。
  ///
  /// Windows 需要 pobr_stream.dll 在 exe 目录；Android 的 libpobr_stream.so
  /// 由 APK 的 jniLibs 按 ABI 打包，动态链接器直接按名字加载。
  static bool get available {
    final cached = _available;
    if (cached != null) {
      return cached;
    }
    if (!Platform.isWindows && !Platform.isAndroid) {
      _available = false;
      return false;
    }
    try {
      load();
      _available = true;
    } catch (_) {
      _available = false;
    }
    return _available!;
  }

  /// 打开原生串流库：Windows 是 pobr_stream.dll，Android 是 libpobr_stream.so。
  static PobrStreamBindings load({String? libraryPath}) {
    final cached = _instance;
    if (cached != null) {
      return cached;
    }

    if (!Platform.isWindows && !Platform.isAndroid) {
      throw UnsupportedError(
          'PobR 原生串流库目前只提供 Windows (x64) 与 Android 版本。');
    }

    final DynamicLibrary lib;
    if (libraryPath != null) {
      lib = DynamicLibrary.open(libraryPath);
    } else if (Platform.isAndroid) {
      // APK 里的 jniLibs/<abi>/libpobr_stream.so 由链接器按名字查找。
      lib = DynamicLibrary.open('libpobr_stream.so');
    } else {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final candidates = <String>[
        p.join(exeDir, 'pobr_stream.dll'),
        p.join(Directory.current.path, 'pobr_stream.dll'),
      ];
      DynamicLibrary? opened;
      Object? lastError;
      for (final candidate in candidates) {
        if (!File(candidate).existsSync()) {
          continue;
        }
        try {
          opened = DynamicLibrary.open(candidate);
          break;
        } catch (e) {
          lastError = e;
        }
      }
      if (opened == null) {
        throw StateError(
            '找不到 pobr_stream.dll（已查找：' + candidates.join('、') + '）'
            + (lastError == null ? '' : '，最后一次错误：' + lastError.toString()));
      }
      lib = opened;
    }

    final instance = PobrStreamBindings._(lib);
    _instance = instance;
    return instance;
  }
}
