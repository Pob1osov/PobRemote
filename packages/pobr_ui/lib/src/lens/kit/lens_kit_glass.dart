import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../smooth_rrect.dart';
import 'lens_kit_tokens.dart';

/// 玻璃材质底座：BackdropFilter(blur + saturate) + 高光描边 + 60% 平滑圆角。
///
/// WebGL 版的 Snell 折射（.lg-surface 的 refraction / dispersion）在 Flutter
/// 里无法逐像素复刻，这里按已落地的先例降级为：
/// 1. 背景高斯模糊 + 饱和度提升（等价 backdrop-filter: blur() saturate()）；
/// 2. 顶/左内高光描边（inset 0 1px 0 #fff9 / inset 1px 0 0 #fff3）；
/// 3. 可选的光学色辉光（对应 .lg-optic-beam 的视觉印象）。
///
/// 只读复用 `../../smooth_rrect.dart` 的 [smoothRRectPath]，平滑度固定 60%。
/// （kit 目录比 lens 深一层，所以相对路径是 ../../smooth_rrect.dart。）
class LensGlass extends StatelessWidget {
  const LensGlass({
    super.key,
    required this.child,
    this.tokens,
    this.radius = LensKitTokens.radiusChrome,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.blurSigma = 12,
    this.saturation = 1.3,
    this.tint,
    this.glow,
    this.shadows,
    this.borderColor,
    this.borderWidth = 1.2,
    this.minHeight,
    this.width,
    this.height,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final LensKitTokens? tokens;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double blurSigma;
  final double saturation;
  final Color? tint;
  final Color? glow;
  final List<BoxShadow>? shadows;
  final Color? borderColor;
  final double borderWidth;
  final double? minHeight;
  final double? width;
  final double? height;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: tokens);
    final SmoothBorderRadius br =
        smoothBorderRadius(radius, smoothing: LensKitTokens.smoothing);

    Widget content = Padding(padding: padding, child: child);
    content = CustomPaint(
      painter: _LensFillPainter(tokens: t, borderRadius: br, tint: tint, glow: glow),
      foregroundPainter: _LensBorderPainter(
        tokens: t,
        borderRadius: br,
        borderColor: borderColor,
        borderWidth: borderWidth,
      ),
      child: content,
    );
    content = ClipPath(
      clipper: SmoothRRectClipper(borderRadius: br),
      clipBehavior: clipBehavior,
      child: BackdropFilter(
        filter: _glassFilter(saturation, blurSigma),
        child: content,
      ),
    );

    if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }
    if (minHeight != null) {
      content = ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight!),
        child: content,
      );
    }
    content = Padding(padding: margin, child: content);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(math.min(radius, 999)),
        boxShadow: shadows ?? t.surfaceShadow,
      ),
      child: content,
    );
  }
}

ui.ImageFilter _glassFilter(double saturation, double sigma) {
  if (saturation <= 0.001 || (saturation - 1.0).abs() < 0.001) {
    return ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
  }
  return ui.ImageFilter.compose(
    outer: _saturationFilter(saturation),
    inner: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
  );
}

/// CSS saturate() 的等价矩阵（0.213/0.715/0.072 Rec.709 权重）。
ui.ColorFilter _saturationFilter(double s) {
  const double lr = 0.2126;
  const double lg = 0.7152;
  const double lb = 0.0722;
  final double sr = (1 - s) * lr;
  final double sg = (1 - s) * lg;
  final double sb = (1 - s) * lb;
  return ui.ColorFilter.matrix(<double>[
    sr + s, sg, sb, 0, 0, //
    sr, sg + s, sb, 0, 0, //
    sr, sg, sb + s, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);
}

class _LensFillPainter extends CustomPainter {
  const _LensFillPainter({
    required this.tokens,
    required this.borderRadius,
    this.tint,
    this.glow,
  });

  final LensKitTokens tokens;
  final SmoothBorderRadius borderRadius;
  final Color? tint;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Path path = smoothRRectPath(rect, borderRadius);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(rect, Paint()..color = tint ?? tokens.surfaceFallback);
    final Rect sheenRect = rect.inflate(size.width * 0.1);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            tokens.surfaceSolid.withValues(alpha: 0.62),
            tokens.surfaceFallback.withValues(alpha: 0.12),
          ],
        ).createShader(sheenRect),
    );
    final Color? glowColor = glow;
    if (glowColor != null) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.72, -0.9),
            radius: 1.25,
            colors: <Color>[
              glowColor.withValues(alpha: 0.24),
              glowColor.withValues(alpha: 0.0),
            ],
          ).createShader(rect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LensFillPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.tint != tint ||
      oldDelegate.glow != glow ||
      oldDelegate.borderRadius != borderRadius;
}

class _LensBorderPainter extends CustomPainter {
  const _LensBorderPainter({
    required this.tokens,
    required this.borderRadius,
    this.borderColor,
    this.borderWidth = 1.2,
  });

  final LensKitTokens tokens;
  final SmoothBorderRadius borderRadius;
  final Color? borderColor;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Path path = smoothRRectPath(rect, borderRadius);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..color = borderColor ?? tokens.glassBorder,
    );

    // inset 0 1px 0 #fff9：上缘白色高光。
    final Path topPath = Path()
      ..moveTo(size.width * 0.08, borderWidth * 0.6)
      ..lineTo(size.width * 0.92, borderWidth * 0.6);
    canvas.drawPath(
      topPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = borderWidth
        ..shader = LinearGradient(
          colors: <Color>[
            tokens.highlight.withValues(alpha: 0.0),
            tokens.highlight,
            tokens.highlight.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, size.width, borderWidth * 2)),
    );

    // inset 1px 0 0 #fff3：左缘弱高光。
    final double r = math.min(borderRadius.radius, size.shortestSide / 2);
    final Path leftPath = Path()
      ..moveTo(borderWidth * 0.9, size.height * 0.16 + r * 0.2)
      ..lineTo(borderWidth * 0.9, size.height * 0.84 - r * 0.2);
    canvas.drawPath(
      leftPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = borderWidth
        ..color = tokens.highlight.withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(_LensBorderPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.borderWidth != borderWidth ||
      oldDelegate.borderRadius != borderRadius;
}

/// .lg-optic-rim / .lg-optic-beam：沿边框的一束旋转高光（conic 的近景降级）。
class LensOpticRim extends StatelessWidget {
  const LensOpticRim({
    super.key,
    this.color = LensKitTokens.opticalGreen,
    this.radius = LensKitTokens.radiusPill,
    this.strokeWidth = 2,
    this.intensity = 1,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _OpticRimPainter(
            color: color,
            radius: radius,
            strokeWidth: strokeWidth,
            intensity: intensity,
          ),
        ),
      ),
    );
  }
}

class _OpticRimPainter extends CustomPainter {
  const _OpticRimPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
    required this.intensity,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = (Offset.zero & size).deflate(strokeWidth / 2);
    if (rect.isEmpty) {
      return;
    }
    final Path path = smoothRRectPath(
      rect,
      smoothBorderRadius(radius, smoothing: LensKitTokens.smoothing),
    );
    final Rect shaderRect = rect.inflate(rect.longestSide * 0.2);
    canvas.save();
    canvas.translate(shaderRect.center.dx, shaderRect.center.dy);
    canvas.rotate(-0.55);
    canvas.translate(-shaderRect.center.dx, -shaderRect.center.dy);
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(
        colors: <Color>[
          color.withValues(alpha: 0),
          color.withValues(alpha: 0),
          color.withValues(alpha: 0.55 * intensity),
          Colors.white.withValues(alpha: 0.9 * intensity),
          color.withValues(alpha: 0),
        ],
        stops: const <double>[0.0, 0.64, 0.8, 0.855, 0.9],
      ).createShader(shaderRect);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OpticRimPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.intensity != intensity;
}

/// focus-visible 的 3px 焦点环，向外偏移 4px（对应 CSS outline-offset: 4px）。
class LensFocusRing extends StatelessWidget {
  const LensFocusRing({
    super.key,
    required this.visible,
    required this.child,
    this.radius = LensKitTokens.radiusPill,
    this.color,
  });

  final bool visible;
  final Widget child;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return child;
    }
    final LensKitTokens t = LensKitTokens.of(context);
    return CustomPaint(
      foregroundPainter: _FocusRingPainter(
        color: color ?? t.focus,
        radius: radius,
      ),
      child: child,
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  const _FocusRingPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = (Offset.zero & size).inflate(4);
    final Path path = smoothRRectPath(
      rect,
      smoothBorderRadius(radius + 4, smoothing: LensKitTokens.smoothing),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_FocusRingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
