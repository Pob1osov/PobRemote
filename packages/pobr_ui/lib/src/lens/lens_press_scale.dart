import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_tokens.dart';

/// 图标按压的弹性缩放：按下缩到 [LensMotion.pressScale]，松手弹回 [baseScale]。
///
/// 选中项的稳定态由调用方通过 [baseScale] 传 1.06，因此“选中放大”和
/// “按压缩小”共用同一条弹簧曲线，不会出现两个动画互相打架的抖动。
///
/// 实现要点：
/// * 用无界 [AnimationController] + [SpringSimulation]，曲线与
///   lens.html 的阻尼弹簧同源（这里取 k=640 / c=27，点击反馈比拖拽弹簧更快）；
/// * [ScaleTransition] 只改绘制矩阵，不触发布局，命中区域始终是原始大小，
///   所以连点不会因为按钮缩小而点到外面；
/// * 每次按下/松手都从“当前值 + 当前速度”重新起弹，重复点击是连续的；
/// * [dispose] 释放 controller，避免 Ticker 泄漏。
class LensPressScale extends StatefulWidget {
  const LensPressScale({
    super.key,
    required this.child,
    this.baseScale = 1,
    this.pressedScale = LensMotion.pressScale,
    this.onTap,
  });

  /// 未按下时的稳定缩放（选中项传 [LensMotion.selectedScale]）。
  final double baseScale;

  /// 按下时的缩放。
  final double pressedScale;

  /// 点击回调；在松手时触发一次。
  final VoidCallback? onTap;

  final Widget child;

  @override
  State<LensPressScale> createState() => LensPressScaleState();
}

class LensPressScaleState extends State<LensPressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController.unbounded(vsync: this, value: widget.baseScale);

  bool _pressed = false;

  /// 当前缩放值，供测试断言动画帧。
  double get scale => _controller.value;

  /// 是否处于按住状态。
  bool get isPressed => _pressed;

  @override
  void didUpdateWidget(covariant LensPressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pressed) {
      return;
    }
    if (widget.baseScale != oldWidget.baseScale) {
      _springTo(widget.baseScale);
    }
  }

  void _springTo(double target, {double velocity = 0}) {
    if (!mounted) {
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        const SpringDescription(
          mass: 1,
          stiffness: LensMotion.pressScaleStiffness,
          damping: LensMotion.pressScaleDamping,
        ),
        _controller.value,
        target,
        velocity,
      ),
    );
  }

  void _handleTapDown(TapDownDetails details) {
    _pressed = true;
    _springTo(widget.pressedScale);
  }

  void _handleTapUp(TapUpDetails details) {
    _pressed = false;
    _springTo(widget.baseScale);
    widget.onTap?.call();
  }

  void _handleTapCancel() {
    if (!_pressed) {
      return;
    }
    _pressed = false;
    _springTo(widget.baseScale);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      child: ScaleTransition(
        scale: _controller,
        alignment: Alignment.center,
        child: widget.child,
      ),
    );
  }
}
