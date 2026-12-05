import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'lens_tokens.dart';

/// 移植自 lens.html `class Spring`：固定子步长的半隐式欧拉阻尼弹簧。
///
/// 原实现 `step(subject, stiffness, damping)` 每帧把 dt 切成 1/180s 子步，
/// 这里保持同一积分方式与收敛阈值，保证吸附曲线和设计系统一致。
class LensSpring {
  LensSpring([this.value = 0]) : target = value;

  /// 当前值（位置：逻辑像素；压力/形变：无量纲）。
  double value;

  /// 目标值。
  double target;

  /// 速度，单位：值/秒。
  double velocity = 0;

  /// 推进 dt 秒，返回新值。
  double step(double dt, {required double stiffness, required double damping}) {
    double remaining = dt.clamp(0.0, LensMotion.maxStepSeconds).toDouble();
    var guard = 0;
    while (remaining > 0 && guard < 64) {
      final double h = math.min<double>(remaining, LensMotion.substepSeconds);
      velocity += ((target - value) * stiffness - velocity * damping) * h;
      value += velocity * h;
      remaining -= h;
      guard++;
    }
    if (velocity.abs() < LensMotion.settleVelocity &&
        (target - value).abs() < LensMotion.settleDistance) {
      value = target;
      velocity = 0;
    }
    return value;
  }

  /// 是否仍在运动（用于决定要不要继续申请帧）。
  bool get moving =>
      velocity.abs() > LensMotion.settleVelocity ||
      (target - value).abs() > LensMotion.settleDistance;

  /// 直接落到目标并清零速度。
  void snap([double? next]) {
    if (next != null) {
      value = next;
    }
    target = value;
    velocity = 0;
  }
}

/// 一帧透镜的可见状态：位置、果冻形变、压力。
@immutable
class LensPose {
  const LensPose({required this.along, this.strain = 0, this.pressure = 0});

  /// 透镜中心沿 Dock 轴的坐标（横向 Dock 是 x，纵向 Dock 是 y）。
  final double along;

  /// `jellyMatrix` 的沿轴拉伸原始值（未钳制）。
  final double strain;

  /// 按压力度 0..1.16。
  final double pressure;

  /// 沿轴缩放：`1 + clamp(stretch, -.20, .34)`。
  double get scaleAlong =>
      1 + strain.clamp(LensMotion.strainMin, LensMotion.strainMax).toDouble();

  /// 横向缩放取倒数，保持面积（液体不可压缩）。
  double get scaleAcross => 1 / scaleAlong;

  /// 抬起系数：`1 + pressure*amount*.035`。
  double get lift =>
      1 +
      pressure.clamp(0.0, LensMotion.maxPressure).toDouble() *
          LensMotion.elasticity *
          LensMotion.liftPerPressure;

  @override
  bool operator ==(Object other) {
    return other is LensPose &&
        other.along == along &&
        other.strain == strain &&
        other.pressure == pressure;
  }

  @override
  int get hashCode => Object.hash(along, strain, pressure);

  @override
  String toString() =>
      'LensPose(along: ${along.toStringAsFixed(2)}, '
      'strain: ${strain.toStringAsFixed(3)}, '
      'pressure: ${pressure.toStringAsFixed(3)})';
}

/// 移植自 lens.html `OpticalDragMotion`：位置 / 压力 / 形变三根弹簧一起驱动透镜。
class LensMotionModel {
  LensMotionModel({
    double along = 0,
    this.elasticity = LensMotion.elasticity,
  })  : _along = LensSpring(along),
        _press = LensSpring(0),
        _strain = LensSpring(0);

  /// `tokens.motion.elasticity`，0 表示完全不做果冻形变。
  final double elasticity;

  final LensSpring _along;
  final LensSpring _press;
  final LensSpring _strain;

  /// 是否处于按住状态（决定阻尼）。
  bool held = false;

  /// 系统是否开启“降低动效”。
  bool reduced = false;

  /// 拖动期间由“相邻帧位移 x 帧率”估算的瞬时速度，只喂给形变弹簧，
  /// 不写进位置弹簧（否则位置弹簧会带着这个速度积分，每帧冲出几十像素）。
  double _impulseSpeed = 0;

  double get along => _along.value;

  LensPose get pose =>
      LensPose(along: _along.value, strain: _strain.value, pressure: _press.value);

  bool get moving => _along.moving || _press.moving || _strain.moving;

  void targetAlong(double value) => _along.target = value;

  /// 指针拖动：透镜直接跟手（value = target = 位置），
  /// 用位移估算瞬时速度喂给形变弹簧，保留设计系统的“速度 → 拉伸”关系。
  ///
  /// 设计系统的自由拖拽允许位置弹簧滞后（`x.step(dt,260,22)`），
  /// 但 Dock 透镜必须跟手（滞后在 1000px/s 时可达 80px），
  /// 因此这里由弹簧驱动改为跟手驱动，松手后再交回 `stiffness/dampingFree`。
  void dragTo(double value, {double framesPerSecond = 60}) {
    _impulseSpeed = (value - _along.value).abs() * framesPerSecond;
    _along.value = value;
    _along.target = value;
    _along.velocity = 0;
  }

  /// 按住 / 松开：`press.target = 1 | 0`。
  void hold(bool value) {
    held = value;
    _press.target = value ? 1 : 0;
  }

  /// 立即落到某点（初始化、降低动效、布局突变时用）。
  void jumpTo(double value) {
    _along.snap(value);
    _press.snap(held ? 1 : 0);
    _strain.snap(0);
  }

  /// 推进一帧。
  void step(double dt) {
    final double amount = elasticity * (reduced ? LensMotion.reducedFactor : 1);
    final double damping = reduced
        ? LensMotion.dampingReduced
        : (held ? LensMotion.dampingHeld : LensMotion.dampingFree);
    _along.step(dt, stiffness: LensMotion.stiffness, damping: damping);
    _press.step(
      dt,
      stiffness: LensMotion.pressStiffness,
      damping: reduced ? LensMotion.pressDampingReduced : LensMotion.pressDamping,
    );

    final double speed = math.max(_along.velocity.abs(), _impulseSpeed);
    _impulseSpeed = 0;
    final double pressStrain =
        _press.value.clamp(0.0, LensMotion.maxPressure).toDouble() * LensMotion.pressStrain;
    _strain.target =
        (math.min(speed * LensMotion.strainPerVelocity, LensMotion.strainLimit) + pressStrain) * amount;
    _strain.step(
      dt,
      stiffness: LensMotion.strainStiffness,
      damping: reduced ? LensMotion.strainDampingReduced : LensMotion.strainDamping,
    );
  }

  /// 把透镜夹回可行范围（防止运镜越界被载体裁掉）。
  void clampAlong(double value) {
    _along.value = value;
    _along.velocity = 0;
  }
}
