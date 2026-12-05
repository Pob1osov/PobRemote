import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// 串流画面的几何换算：画面矩形、指针映射、缩放与平移约束。
///
/// 这里全部是纯函数，不依赖 widget 树，方便单元测试与将来的
/// 「双指缩放画面 + 单指操作」手势层复用。

/// 画面按 [fit] 等比缩放后在 viewport 内的理想尺寸（未叠加缩放与平移）。
Size streamFittedSize(Size viewport, Size content,
    [BoxFit fit = BoxFit.contain]) {
  if (viewport.width <= 0 ||
      viewport.height <= 0 ||
      content.width <= 0 ||
      content.height <= 0) {
    return Size.zero;
  }
  switch (fit) {
    case BoxFit.fill:
      return viewport;
    case BoxFit.cover:
      final double cover =
          math.max(viewport.width / content.width, viewport.height / content.height);
      return Size(content.width * cover, content.height * cover);
    case BoxFit.contain:
    case BoxFit.scaleDown:
    case BoxFit.fitWidth:
    case BoxFit.fitHeight:
    case BoxFit.none:
      final double contain =
          math.min(viewport.width / content.width, viewport.height / content.height);
      return Size(content.width * contain, content.height * contain);
  }
}

/// 画面在 viewport 里的实际显示矩形（与 BoxFit 的 letterbox 结果一致）。
///
/// [content] 是帧的像素尺寸，[viewport] 是可显示区域（通常是整块控件）。
/// [scale] 是用户手势缩放倍数（1 表示等比铺满，>1 围绕中心放大），
/// [pan] 是放大后的平移偏移。
///
/// 返回矩形可能超出 [viewport]：放大后画面边缘允许被拖到控件外，
/// 调用方不需要自行裁剪；需要限制时用 [clampStreamPan]。
Rect streamImageRect(
  Size viewport,
  Size content, {
  BoxFit fit = BoxFit.contain,
  double scale = 1.0,
  Offset pan = Offset.zero,
}) {
  final Size base = streamFittedSize(viewport, content, fit);
  if (base.isEmpty) {
    return Rect.zero;
  }
  final double safeScale = scale.isFinite && scale > 0 ? scale : 1.0;
  final Size shown = Size(base.width * safeScale, base.height * safeScale);
  final Offset topLeft = Offset(
    (viewport.width - shown.width) / 2 + (pan.dx.isFinite ? pan.dx : 0),
    (viewport.height - shown.height) / 2 + (pan.dy.isFinite ? pan.dy : 0),
  );
  return topLeft & shown;
}

/// 把本地指针位置换算成被控端像素坐标。
///
/// 映射完全由 [imageRect]（画面矩形，含位置与大小）推导，不假设画面居中、
/// 也不假设画面铺满 viewport：
///   u = (local.dx - imageRect.left) / imageRect.width   -> [0, 1]
///   v = (local.dy - imageRect.top) / imageRect.height   -> [0, 1]
///   返回 (u * remotePixels.width, v * remotePixels.height)
///
/// 这与 moonlight-common-c 的 LiSendMousePositionEvent(x, y, refWidth, refHeight)
/// 语义一致：x/y 是 [0, refW] / [0, refH] 的绝对像素，中心即 (refW/2, refH/2)。
/// 落在画面外的点（黑边、缩放后露出的边缘）夹到最近的画面边界，
/// 避免指针跑到被控端坐标之外。
///
/// [imageRect] 为空（帧尺寸未知或正值尚未算出）时退化为「把 remotePixels
/// 等比放进 viewport」，保证不除以零；[remotePixels] 本身无效时返回 [Offset.zero]。
Offset mapPointerToRemote(
  Offset local,
  Size viewport,
  Rect imageRect,
  Size remotePixels,
) {
  if (remotePixels.width <= 0 || remotePixels.height <= 0) {
    return Offset.zero;
  }
  Rect rect = imageRect;
  if (rect.width <= 0 || rect.height <= 0) {
    rect = streamImageRect(viewport, remotePixels);
    if (rect.width <= 0 || rect.height <= 0) {
      return Offset.zero;
    }
  }
  final double u = ((local.dx - rect.left) / rect.width).clamp(0.0, 1.0);
  final double v = ((local.dy - rect.top) / rect.height).clamp(0.0, 1.0);
  return Offset(u * remotePixels.width, v * remotePixels.height);
}

/// 同 [mapPointerToRemote]，但用归一化比例（0..1）返回，便于调试日志与断言。
Offset mapPointerToRemoteUnit(
  Offset local,
  Size viewport,
  Rect imageRect,
  Size remotePixels,
) {
  final Offset remote = mapPointerToRemote(local, viewport, imageRect, remotePixels);
  if (remotePixels.width <= 0 || remotePixels.height <= 0) {
    return Offset.zero;
  }
  return Offset(remote.dx / remotePixels.width, remote.dy / remotePixels.height);
}

/// 判断本地坐标是否落在画面矩形内（黑边上的点击不应传给被控端）。
bool isInsideImageRect(Offset local, Rect imageRect) {
  if (imageRect.width <= 0 || imageRect.height <= 0) {
    return false;
  }
  return imageRect.contains(local);
}

/// 限制放大后的平移量：画面不能被拖离 viewport，露出空白。
Offset clampStreamPan(
  Offset pan,
  Size viewport,
  Size content, {
  BoxFit fit = BoxFit.contain,
  double scale = 1.0,
}) {
  final Rect base = streamImageRect(viewport, content, fit: fit);
  if (base.isEmpty) {
    return Offset.zero;
  }
  final double safeScale = scale.isFinite && scale > 0 ? scale : 1.0;
  final double limitX = math.max(0.0, (base.width * safeScale - viewport.width) / 2);
  final double limitY = math.max(0.0, (base.height * safeScale - viewport.height) / 2);
  final double dx = pan.dx.isFinite ? pan.dx : 0.0;
  final double dy = pan.dy.isFinite ? pan.dy : 0.0;
  return Offset(dx.clamp(-limitX, limitX), dy.clamp(-limitY, limitY));
}

/// 缩放倍数下限/上限：1 表示等比铺满，最大 4 倍便于看清小字。
const double kStreamMinScale = 1.0;
const double kStreamMaxScale = 4.0;

/// 手势缩放时的新倍数（已夹在 [[kStreamMinScale], [kStreamMaxScale]] 内）。
double nextStreamScale(
  double scale,
  double factor, {
  double min = kStreamMinScale,
  double max = kStreamMaxScale,
}) {
  final double current = scale.isFinite && scale > 0 ? scale : min;
  final double f = factor.isFinite && factor > 0 ? factor : 1.0;
  return (current * f).clamp(min, max);
}

/// 围绕某个本地焦点缩放：先按 [nextStreamScale] 算新倍数，再重算平移，
/// 让焦点下的被控端像素尽量保持不动（双指缩放与「旋转屏幕」共用）。
Offset scaleStreamPanAround({
  required Offset pan,
  required double scale,
  required double nextScale,
  required Offset focal,
  required Size viewport,
  required Size content,
  BoxFit fit = BoxFit.contain,
}) {
  if (nextScale <= 0 || scale <= 0) {
    return pan;
  }
  final double ratio = nextScale / scale;
  final Offset center = Offset(viewport.width / 2, viewport.height / 2);
  final Offset fromCenter = focal - center;
  final Offset nextPan = pan - fromCenter * (ratio - 1.0);
  return clampStreamPan(nextPan, viewport, content, fit: fit, scale: nextScale);
}
