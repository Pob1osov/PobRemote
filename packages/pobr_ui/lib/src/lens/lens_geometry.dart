import 'package:material_ui/material_ui.dart';

import '../smooth_rrect.dart';

/// Dock 载体与透镜共用的圆角几何。
///
/// 设计系统 lens.html 的 `tokens.radius.panel = 34`（面板）与
/// `tokens.radius.lens = 60`（透镜）在 PobR 里收敛成同一件事：
/// Dock 是 76 高的胶囊条，透镜嵌在条内，两者必须共用同一套 60% 平滑圆角
/// （[kPobrSmoothing]），否则透镜边缘与载体外框的曲率对不上。
///
/// 注意 [smoothRRectPath] 会把半径夹到短边一半，并按可用边长收缩平滑因子；
/// 因此“半径相同”是必要条件，另外还要保证透镜的短边留足 2 倍半径，
/// 否则平滑项会被压成 0（退化成普通圆角药丸）。
abstract final class LensGeometry {
  /// 横向 Dock（移动端底部）的载体圆角：短边 76 的 42%。
  static const double dockRadiusHorizontal = 32;

  /// 纵向 Dock（Windows 左侧）的载体圆角。
  static const double dockRadiusVertical = 30;

  /// 平滑因子，与 [kPobrSmoothing] 一致（iOS 连续曲率 60%）。
  static const double smoothing = kPobrSmoothing;

  /// Dock 载体的圆角定义。
  static SmoothBorderRadius dockBorderRadius({required bool vertical}) {
    return smoothBorderRadius(
      vertical ? dockRadiusVertical : dockRadiusHorizontal,
      smoothing: smoothing,
    );
  }

  /// 透镜的圆角定义：与载体同一个半径、同一个平滑因子。
  static SmoothBorderRadius lensBorderRadius({required bool vertical}) {
    return dockBorderRadius(vertical: vertical);
  }

  /// Dock 载体的 60% 平滑圆角 Path。
  static Path dockPath(Rect rect, {required bool vertical}) {
    return smoothRRectPath(rect, dockBorderRadius(vertical: vertical));
  }

  /// 透镜的 60% 平滑圆角 Path（与 [dockPath] 同一套曲线）。
  static Path lensPath(Rect rect, {required bool vertical}) {
    return smoothRRectPath(rect, lensBorderRadius(vertical: vertical));
  }
}
