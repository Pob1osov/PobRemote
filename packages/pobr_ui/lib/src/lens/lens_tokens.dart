import 'package:material_ui/material_ui.dart';

/// 从 lens v1.1.0 设计系统移植到 Flutter 的液态玻璃材质参数。
///
/// 数值出处：E:\\POBR\\_src\\design-systems\\design-systems-main\\lens\\lens.html
/// `tokens.materials`（材质预设）、`tokens.optics`（光学）、
/// `tokens.radius.lens` 以及 GlassRenderer 片元着色器里的常量。
///
/// 说明：Flutter 的 BackdropFilter 只能做整层图像处理，拿不到逐像素法线，
/// 因此着色器里的 Snell 折射在本移植里降级为
/// “矩阵缩放 + 高斯模糊 + 饱和度提升 + 厚度高光”，
/// 所有能一一对应的数值（倒角比例、厚度、高光系数、焦散、饱和度）都原样保留。
@immutable
class LensMaterial {
  const LensMaterial({
    required this.name,
    required this.refraction,
    required this.blur,
    required this.dispersion,
  });

  /// 清澈薄玻璃：`tokens.materials.clear = {refraction:.65, blur:.12, dispersion:.35}`。
  static const LensMaterial clear = LensMaterial(
    name: 'clear',
    refraction: 0.65,
    blur: 0.12,
    dispersion: 0.35,
  );

  /// 柔和磨砂：`tokens.materials.soft = {refraction:.38, blur:.64, dispersion:.12}`。
  static const LensMaterial soft = LensMaterial(
    name: 'soft',
    refraction: 0.38,
    blur: 0.64,
    dispersion: 0.12,
  );

  /// 厚玻璃（设计系统默认值，也是 Dock 透镜默认材质）：
  /// `tokens.materials.thick = {refraction:.90, blur:.24, dispersion:.65}`。
  static const LensMaterial thick = LensMaterial(
    name: 'thick',
    refraction: 0.90,
    blur: 0.24,
    dispersion: 0.65,
  );

  /// 预设名，便于日志与测试断言。
  final String name;

  /// 折射强度 0..1（`uRefraction`），同时决定镜片厚度。
  final double refraction;

  /// 雾化程度 0..1（`uBlur`），着色器里换算成雾化采样半径。
  final double blur;

  /// 色散 0..1（`uDispersion`），Flutter 端只用于边缘色偏的强度。
  final double dispersion;

  /// 镜片厚度（150px 设计尺寸下的像素值）：
  /// 着色器 `thickness = (18 + uRefraction*57) * uScale`。
  double get thicknessPixels => LensOptics.thicknessBase + refraction * LensOptics.thicknessPerRefraction;

  /// 雾化采样半径（像素）：着色器 `blur = uBlur * 10 * uScale`。
  double get sampleBlurPixels => blur * 10;

  @override
  bool operator ==(Object other) {
    return other is LensMaterial &&
        other.name == name &&
        other.refraction == refraction &&
        other.blur == blur &&
        other.dispersion == dispersion;
  }

  @override
  int get hashCode => Object.hash(name, refraction, blur, dispersion);
}

/// 着色器常量：全部来自 lens.html 的 GlassRenderer。
abstract final class LensOptics {
  /// 玻璃折射率，着色器 `refract(..., 1./1.45)`。
  static const double ior = 1.45;

  /// 倒角宽度占短边比例：`bevel = min(min(b.x,b.y)*.48, 19*uScale)`。
  static const double bevelFraction = 0.48;

  /// 倒角上限（150px 设计尺寸下的像素值）。
  static const double bevelCap = 19;

  /// 设计系统里透镜的边长，用于把“按设计尺寸写死”的常量等比换算到 Dock 透镜。
  static const double designLensExtent = 150;

  /// 镜片厚度基数与折射系数：`thickness = (18 + uRefraction*57)`。
  static const double thicknessBase = 18;
  static const double thicknessPerRefraction = 57;

  /// 饱和度提升：`c = mix(vec3(luma), c, 1.035)`。
  static const double saturation = 1.035;

  /// Dock 透镜的 BackdropFilter 模糊 sigma（像素）。
  ///
  /// 着色器雾化半径是 `uBlur * 10 = 2.4px`，CSS 兜底是 `blur(4 + 0.24*24 = 9.76px)`；
  /// 取 2.6 贴近着色器的观感，同时给 BackdropFilter 的 sigma 语义留 0.2 补偿。
  static const double backdropBlurSigma = 2.6;

  /// 近场放大倍数。设计系统 `tokens.optics.magnification = 1.8`
  /// 是给 150px 放大镜用的；Dock 透镜只有 72x58，取 1.35 避免图标被裁切。
  static const double magnification = 1.35;

  /// 设计系统放大镜的原始倍数，仅用于文档与对照。
  static const double designMagnification = 1.8;

  /// 固定高光方向（屏幕坐标，x 向右、y 向下，已归一化）。
  ///
  /// 着色器里光随指针移动：`light = normalize(pointer - center + (-80,150)*scale)`。
  /// Dock 透镜没有指针，取该偏移绕 180° 的左上光，等价于 normalize(-80,-150)。
  static const Offset lightDirection = Offset(-0.470588, -0.882353);

  /// 高光角度（度，0°=右，顺时针）：atan2(-0.8824, -0.4706) = 241.9°。
  static const double lightAngleDegrees = 241.9;

  /// 定向高光指数：`directional = pow(max(dot(n,light),0), 7)`。
  static const double specularPower = 7;

  /// 菲涅尔：`fresnel = .04 + .96*pow(1-normal.z, 5)`。
  static const double fresnelBase = 0.04;
  static const double fresnelScale = 0.96;
  static const double fresnelPower = 5;

  /// 轮廓高光：`outline*(.018 + directional*.35 + opposite*.15) + fresnel*.035`。
  static const double rimBase = 0.018;
  static const double rimDirectional = 0.35;
  static const double rimOpposite = 0.15;
  static const double rimFresnel = 0.035;

  /// 焦散：`exp(-((d+3)/(1.65))^2) * opposite * .038`，出现在背光的内缘。
  static const double causticAlpha = 0.038;

  /// 材质着色：`c = mix(c, tint, uTint + uBlur*.12 + uDark*.10)`。
  static const double tintFromBlur = 0.12;
  static const double tintFromDark = 0.10;

  /// 镜片厚度系数：`thickness *= 1 + uPressure*.13 + uEnergy*.12`。
  static const double thicknessPressureGain = 0.13;
  static const double thicknessEnergyGain = 0.12;
}

/// 弹性与果冻形变参数：来自 lens.html `tokens.motion` 与 `OpticalDragMotion`。
abstract final class LensMotion {
  /// `tokens.motion.elasticity = .70`。
  static const double elasticity = 0.70;

  /// 位置弹簧：`x.step(dt, 260, damping)`。
  static const double stiffness = 260;

  /// 按住时阻尼 22、松手后 17、降低动效时 34。
  static const double dampingHeld = 22;
  static const double dampingFree = 17;
  static const double dampingReduced = 34;

  /// 压力弹簧：`press.step(dt, 310, 18)`。
  static const double pressStiffness = 310;
  static const double pressDamping = 18;
  static const double pressDampingReduced = 32;

  /// 形变弹簧：`stretch.step(dt, 230, 15)`。
  static const double strainStiffness = 230;
  static const double strainDamping = 15;
  static const double strainDampingReduced = 30;

  /// `stretch.target = min(speed/2400, .25) * amount`。
  static const double strainPerVelocity = 1 / 2400;
  static const double strainLimit = 0.25;

  /// `jellyMatrix`：沿轴 `1 + clamp(stretch, -.20, .34)`，横向取倒数保持面积。
  static const double strainMin = -0.20;
  static const double strainMax = 0.34;

  /// `lift = 1 + pressure*amount*.035`。
  static const double liftPerPressure = 0.035;

  /// 按压时额外的沿轴液体拉伸（设计系统的 press 只抬升 3.5%，
  /// 这里补 5.5% 横向拉伸，满足“按下时的液体形变”）。
  static const double pressStrain = 0.055;

  /// 弹簧积分：dt 上限 0.08s、子步长 1/180s、收敛阈值。
  static const double maxStepSeconds = 0.08;
  static const double substepSeconds = 1 / 180;
  static const double settleVelocity = 0.025;
  static const double settleDistance = 0.005;

  /// 压力上限：`pressure = clamp(press.value, 0, 1.16)`。
  static const double maxPressure = 1.16;

  /// 降低动效时强度衰减：`amount = intensity * (reduced ? .65 : 1)`。
  static const double reducedFactor = 0.65;

  /// 图标按下的缩放：设计系统里没有单独的“按压”参数，按
  /// OpticalDragMotion 的压力-体积关系取 0.90（±2% 仍在“液体被挤扁”的观感内）。
  static const double pressScale = 0.90;

  /// 选中态的稳定缩放：轻微放大 6%，与选中底盘的内发光一起构成“浮起”感。
  static const double selectedScale = 1.06;

  /// 按压缩放弹簧：k = 640、c = 27（ζ≈0.53）。
  ///
  /// 拖拽透镜仍用 [stiffness] 260 / [dampingHeld] 22；
  /// 那套在点击这种 0.1 量级的位移上要约 550ms 才收敛，做点击反馈太迟钝，
  /// 这里按 k=640 让 60ms 内走完大半、松手在 140ms 左右过冲、260ms 收干净。
  static const double pressScaleStiffness = 640;
  static const double pressScaleDamping = 27;
}
