import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 控制端显示方向：进入远控时按被控端分辨率自动选横屏/竖屏，
/// 用户也可以「旋转屏幕」手动指定，并在同一进程内记住。
enum StreamOrientationMode {
  /// 按被控端宽高比自动决定。
  auto,

  /// 强制横屏（宽 > 高）。
  landscape,

  /// 强制竖屏（高 > 宽）。
  portrait,
}

extension StreamOrientationModeLabel on StreamOrientationMode {
  bool get isLandscape => this == StreamOrientationMode.landscape;
  bool get isPortrait => this == StreamOrientationMode.portrait;

  /// 控制页按钮/日志用文案。
  String get label {
    switch (this) {
      case StreamOrientationMode.auto:
        return '自动';
      case StreamOrientationMode.landscape:
        return '横屏';
      case StreamOrientationMode.portrait:
        return '竖屏';
    }
  }
}

/// 方向决策的依据：用户在本会话内点过「旋转屏幕」，或按宽高比推导，或兜底。
enum StreamOrientationSource {
  /// 控制页「旋转屏幕」设置（G12：同一被控端同一会话内优先级最高）。
  sessionPreference,

  /// 被控端宽高比推导（G11）。
  aspectRatio,

  /// 分辨率未知时的兜底。
  fallback,
}

/// 一次方向决策的结果，附带依据与远程像素尺寸，便于日志和界面提示。
@immutable
class StreamOrientationDecision {
  const StreamOrientationDecision({
    required this.mode,
    required this.remotePixels,
    required this.aspectRatio,
    required this.source,
  });

  final StreamOrientationMode mode;
  final Size remotePixels;
  final double aspectRatio;
  final StreamOrientationSource source;

  bool get landscape => mode == StreamOrientationMode.landscape;
  bool get portrait => mode == StreamOrientationMode.portrait;

  /// '横屏' / '竖屏'
  String get label => mode.label;

  /// 给控制层显示的短句，例如「横屏（按 16:9 自动选择）」。
  String get description {
    switch (source) {
      case StreamOrientationSource.sessionPreference:
        return '$label（沿用本会话的旋转设置）';
      case StreamOrientationSource.aspectRatio:
        final double ratio = aspectRatio.isFinite ? aspectRatio : 0;
        final String ratioLabel = ratio >= 1
            ? '${_trim(ratio)}:1'
            : '1:${_trim(ratio > 0 ? 1 / ratio : 0)}';
        return '$label（按被控端 $ratioLabel 自动选择）';
      case StreamOrientationSource.fallback:
        return '$label（被控端分辨率未知，按竖屏兜底）';
    }
  }

  StreamOrientationDecision copyWith({
    StreamOrientationMode? mode,
    Size? remotePixels,
    double? aspectRatio,
    StreamOrientationSource? source,
  }) {
    return StreamOrientationDecision(
      mode: mode ?? this.mode,
      remotePixels: remotePixels ?? this.remotePixels,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      source: source ?? this.source,
    );
  }

  @override
  String toString() =>
      'StreamOrientationDecision($label, source: ${source.name}, aspect: $aspectRatio)';
}

String _trim(double value) {
  final String text = value.toStringAsFixed(2);
  return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
}

/// 宽高比判据：>= [landscapeThreshold] 视为横屏。
const double kLandscapeAspectThreshold = 1.0;

/// 按被控端分辨率与「旋转屏幕」设置决定方向。
///
/// 优先级（G12 > G11）：
///   1. [preference] 为 landscape/portrait 时直接采用（同一被控端同一会话内
///      用户点过「旋转屏幕」，重连时不再按比例重算）；
///   2. 否则按 [remotePixels] 的宽高比大于等于 1 选横屏，否则竖屏；
///   3. 分辨率无效（宽或高 <= 0，或含 NaN）时兜底竖屏。
StreamOrientationDecision decideStreamOrientation({
  required Size remotePixels,
  StreamOrientationMode? preference,
  double landscapeThreshold = kLandscapeAspectThreshold,
}) {
  final double width = remotePixels.width;
  final double height = remotePixels.height;
  final bool usable = width.isFinite &&
      height.isFinite &&
      width > 0 &&
      height > 0;
  final double aspect = usable ? width / height : 0;

  if (preference == StreamOrientationMode.landscape ||
      preference == StreamOrientationMode.portrait) {
    final StreamOrientationMode forced = preference!;
    return StreamOrientationDecision(
      mode: forced,
      remotePixels: remotePixels,
      aspectRatio: aspect,
      source: StreamOrientationSource.sessionPreference,
    );
  }
  if (!usable) {
    return StreamOrientationDecision(
      mode: StreamOrientationMode.portrait,
      remotePixels: remotePixels,
      aspectRatio: 0,
      source: StreamOrientationSource.fallback,
    );
  }
  final bool landscape = aspect >= landscapeThreshold;
  return StreamOrientationDecision(
    mode: landscape ? StreamOrientationMode.landscape : StreamOrientationMode.portrait,
    remotePixels: remotePixels,
    aspectRatio: aspect,
    source: StreamOrientationSource.aspectRatio,
  );
}

/// 「旋转屏幕」按钮：在横屏与竖屏之间切换，并保留决策依据为手动设置。
StreamOrientationDecision toggleStreamOrientation(StreamOrientationDecision current) {
  final bool nextLandscape = !current.landscape;
  return current.copyWith(
    mode: nextLandscape
        ? StreamOrientationMode.landscape
        : StreamOrientationMode.portrait,
    source: StreamOrientationSource.sessionPreference,
  );
}

/// 同一进程内、按被控端记住「旋转屏幕」设置。
///
/// G12 只要求「单次会话内（进程不重启/不杀后台）」优先跟随该设置，
/// 因此这里不落盘；进程重启后重新按宽高比推导。
/// 键使用 PobrDevice.id，同一被控端重连时读取同一个设置。
class StreamOrientationStore {
  StreamOrientationStore();

  /// 应用内共享实例。
  static final StreamOrientationStore instance = StreamOrientationStore();

  final Map<String, StreamOrientationMode> _byDevice = <String, StreamOrientationMode>{};

  bool get isEmpty => _byDevice.isEmpty;

  int get length => _byDevice.length;

  Iterable<String> get deviceIds => _byDevice.keys;

  /// 返回该被控端已保存的设置；未设置过或设置为 auto 时返回 null。
  StreamOrientationMode? settingFor(String deviceId) {
    final StreamOrientationMode? mode = _byDevice[deviceId];
    if (mode == null || mode == StreamOrientationMode.auto) {
      return null;
    }
    return mode;
  }

  /// 保存设置；传 auto 等于清除（回到按宽高比自动）。
  void setFor(String deviceId, StreamOrientationMode mode) {
    final String key = deviceId.trim();
    if (key.isEmpty) {
      return;
    }
    if (mode == StreamOrientationMode.auto) {
      _byDevice.remove(key);
      return;
    }
    _byDevice[key] = mode;
  }

  /// 清除单个被控端（传 null 清除全部）的设置。
  void clear({String? deviceId}) {
    if (deviceId == null) {
      _byDevice.clear();
      return;
    }
    _byDevice.remove(deviceId.trim());
  }

  /// 单元测试用：清空全部记录。
  @visibleForTesting
  void resetForTest() => _byDevice.clear();

  @override
  String toString() => 'StreamOrientationStore($_byDevice)';
}
