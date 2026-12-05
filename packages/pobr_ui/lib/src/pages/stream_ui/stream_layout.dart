import 'package:material_ui/material_ui.dart';

/// 键盘浮层占屏幕底部的比例：2/3。
///
/// 原版远控实测（E:\POBR\_e2e\uu_rc\18_keyboard.png）：1600x720 下画面等比压到
/// y 0..222（约 31%），键盘浮层占 y 222..720。本实现按用户要求固定为「上方 1/3
/// 显示被控端屏幕、下方 2/3 是键盘」。
const double kStreamKeyboardRegionFactor = 2 / 3;

/// 画面区至少保留的高度比例，避免超矮窗口把画面压成一条缝。
const double kStreamSurfaceMinFactor = 1 / 3;

/// 键盘浮层至少占用的高度（逻辑像素），窗口太矮时不再压缩画面。
const double kStreamKeyboardMinHeight = 220;

/// 右侧工具轨宽度（原版：x 1490..1600，宽 110）。
const double kStreamToolRailWidth = 110;

/// 左侧性能 HUD 宽度。
///
/// 原版 x 0..150；本实现加宽到 184，因为 HUD 既要放 5 个汉字的中文标签，
/// 又要放 8 个字符的等宽计时/码率（详见 report.md 的偏差表）。
const double kStreamHudWidth = 184;

/// 小屏横屏按比例收窄 HUD：2244×1080 真机上避免占掉 16% 画面。
double streamHudWidthFor(double viewportWidth) {
  return (viewportWidth * 0.12).clamp(124.0, kStreamHudWidth);
}

/// 工具轨按屏宽收窄；1600 画布仍取 110，真机 1122 逻辑宽度约 73。
double streamToolRailWidthFor(double viewportWidth) {
  return (viewportWidth * 0.069).clamp(72.0, kStreamToolRailWidth);
}

/// 抽屉右侧需要露出的工具轨宽度加 12px 间隙。
double streamDrawerRightGapFor(double viewportWidth) {
  return streamToolRailWidthFor(viewportWidth) + 12;
}

/// 抽屉与屏幕右缘之间留出的距离（原版：抽屉右边缘 x≈1437，工具轨露在外面）。
const double kStreamDrawerRightGap = kStreamToolRailWidth + 12;

/// 吞吐徽标与屏幕右缘的距离：让开工具轨（110）再留 12。
const double kStreamStatsBadgeRightGap = kStreamToolRailWidth + 12;

/// 吞吐徽标与屏幕下缘的距离（原版在右侧偏中，本实现放右下角）。
const double kStreamStatsBadgeBottomGap = 28;

/// 抽屉宽度：屏宽的 32%（原版：519 / 1600 ≈ 32.4%），并夹在可读区间里。
double streamDrawerWidth(double viewportWidth) {
  return (viewportWidth * 0.32).clamp(320.0, 880.0);
}

/// 键盘浮层占用屏幕底部的高度：屏高的 2/3，但不小于 [kStreamKeyboardMinHeight]，
/// 也不超过「屏高 − 屏高 × 1/3」。
double streamKeyboardRegionHeight(double viewportHeight) {
  if (viewportHeight <= 0) return 0;
  final double wanted = viewportHeight * kStreamKeyboardRegionFactor;
  final double ceiling = viewportHeight * (1 - kStreamSurfaceMinFactor);
  final double floor = kStreamKeyboardMinHeight;
  if (ceiling <= floor) return wanted.clamp(0.0, viewportHeight);
  return wanted.clamp(floor, ceiling);
}

/// 画面区（视频画面 + 指针输入区）的高度。
///
/// 键盘浮层打开时画面等比压缩到上方 1/3，而不是被浮层覆盖。
double streamSurfaceHeight(
  double viewportHeight, {
  required bool keyboardOpen,
}) {
  if (!keyboardOpen) {
    return viewportHeight;
  }
  final double h = viewportHeight - streamKeyboardRegionHeight(viewportHeight);
  return h < 1 ? 1 : h;
}

/// 画面区尺寸（宽度不变，只压高度）。
Size streamSurfaceViewport(Size viewport, {required bool keyboardOpen}) {
  return Size(
    viewport.width,
    streamSurfaceHeight(viewport.height, keyboardOpen: keyboardOpen),
  );
}
