import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 平滑圆角常量。0.6 即设计系统要求的“60% 平滑圆角”。
const double kPobrSmoothing = 0.6;

/// 描述一组连续圆角（squircle）参数。
@immutable
class SmoothBorderRadius {
  const SmoothBorderRadius(this.radius, {this.smoothing = kPobrSmoothing});

  final double radius;
  final double smoothing;

  SmoothBorderRadius copyWith({double? radius, double? smoothing}) {
    return SmoothBorderRadius(
      radius ?? this.radius,
      smoothing: smoothing ?? this.smoothing,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SmoothBorderRadius &&
        other.radius == radius &&
        other.smoothing == smoothing;
  }

  @override
  int get hashCode => Object.hash(radius, smoothing);
}

/// 生成平滑圆角参数，供所有卡片、按钮、Dock、弹窗与输入框复用。
SmoothBorderRadius smoothBorderRadius(double radius, {double smoothing = kPobrSmoothing}) {
  return SmoothBorderRadius(radius, smoothing: smoothing);
}

const SmoothBorderRadius pobrRadiusSm = SmoothBorderRadius(12);
const SmoothBorderRadius pobrRadiusMd = SmoothBorderRadius(18);
const SmoothBorderRadius pobrRadiusLg = SmoothBorderRadius(24);
const SmoothBorderRadius pobrRadiusXl = SmoothBorderRadius(32);

double _clampRadius(Rect rect, double radius) {
  final maxRadius = math.min(rect.width, rect.height) / 2;
  if (!radius.isFinite) return 0;
  return radius.clamp(0.0, math.max(0.0, maxRadius));
}

/// 构造类连续圆角矩形路径（iOS 风格 continuous corner）。
///
/// 算法与 Flutter 官方 RoundedPolygon 的 90° 圆角一致：每个角由
/// 两段侧翼三次贝塞尔 + 一段圆弧三次贝塞尔构成，smoothing=0.6。
Path smoothRRectPath(Rect rect, SmoothBorderRadius borderRadius) {
  final radius = _clampRadius(rect, borderRadius.radius);
  if (boundsInvalid(rect) || radius <= 0.01) {
    return Path()..addRect(rect);
  }
  final smoothing = borderRadius.smoothing.clamp(0.0, 1.0);
  // 每条边由两个角共享，因此单角最多可用半条边。
  final allowedCut = math.min(rect.width, rect.height) / 2;

  final tl = rect.topLeft;
  final tr = rect.topRight;
  final br = rect.bottomRight;
  final bl = rect.bottomLeft;

  final corners = <List<_Cubic>>[
    _cornerCubics(bl, tl, tr, radius, smoothing, allowedCut),
    _cornerCubics(tl, tr, br, radius, smoothing, allowedCut),
    _cornerCubics(tr, br, bl, radius, smoothing, allowedCut),
    _cornerCubics(br, bl, tl, radius, smoothing, allowedCut),
  ];

  final path = Path();
  final first = corners.first.first;
  path.moveTo(first.p0.dx, first.p0.dy);
  for (var i = 0; i < corners.length; i++) {
    final corner = corners[i];
    for (final cubic in corner) {
      path.cubicTo(
        cubic.p1.dx,
        cubic.p1.dy,
        cubic.p2.dx,
        cubic.p2.dy,
        cubic.p3.dx,
        cubic.p3.dy,
      );
    }
    final next = corners[(i + 1) % corners.length].first.p0;
    path.lineTo(next.dx, next.dy);
  }
  path.close();
  return path;
}

bool boundsInvalid(Rect rect) {
  return rect.width <= 0 || rect.height <= 0;
}

List<_Cubic> _cornerCubics(
  Offset prev,
  Offset corner,
  Offset next,
  double radius,
  double smoothing,
  double allowedCut,
) {
  final v1 = prev - corner;
  final v2 = next - corner;
  final len1 = v1.distance;
  final len2 = v2.distance;
  if (len1 < 1e-5 || len2 < 1e-5) {
    return <_Cubic>[_Cubic(corner, corner, corner, corner)];
  }
  final d1 = v1 / len1;
  final d2 = v2 / len2;
  final cosAngle = d1.dx * d2.dx + d1.dy * d2.dy;
  final sinAngle = (d1.dx * d2.dy - d1.dy * d2.dx).abs();
  if (sinAngle < 1e-3) {
    return <_Cubic>[_Cubic(corner, corner, corner, corner)];
  }

  final expectedRoundCut = radius * (cosAngle + 1) / sinAngle;
  final expectedCut = (1 + smoothing) * expectedRoundCut;
  final actualRoundCut = math.min(allowedCut, expectedRoundCut);
  final actualR = radius * actualRoundCut / expectedRoundCut;
  final actualSmoothing = _actualSmoothing(
    allowedCut,
    expectedRoundCut,
    expectedCut,
    smoothing,
  );

  final centerDistance = math.sqrt(actualR * actualR + actualRoundCut * actualRoundCut);
  final center = corner + _normalized(d1 + d2) * centerDistance;
  final circleIntersection0 = corner + d1 * actualRoundCut;
  final circleIntersection2 = corner + d2 * actualRoundCut;

  final flanking0 = _flankingCurve(
    actualRoundCut: actualRoundCut,
    actualSmoothing: actualSmoothing,
    corner: corner,
    sideStart: prev,
    circleIntersection: circleIntersection0,
    otherCircleIntersection: circleIntersection2,
    center: center,
    actualR: actualR,
  );
  final flanking2 = _flankingCurve(
    actualRoundCut: actualRoundCut,
    actualSmoothing: actualSmoothing,
    corner: corner,
    sideStart: next,
    circleIntersection: circleIntersection2,
    otherCircleIntersection: circleIntersection0,
    center: center,
    actualR: actualR,
  ).reversed;

  return <_Cubic>[
    flanking0,
    _circularArcCubic(center, flanking0.p3, flanking2.p0),
    flanking2,
  ];
}

double _actualSmoothing(
  double allowedCut,
  double expectedRoundCut,
  double expectedCut,
  double smoothing,
) {
  if (allowedCut > expectedCut) return smoothing;
  if (allowedCut > expectedRoundCut) {
    return smoothing * (allowedCut - expectedRoundCut) / (expectedCut - expectedRoundCut);
  }
  return 0;
}

_Cubic _flankingCurve({
  required double actualRoundCut,
  required double actualSmoothing,
  required Offset corner,
  required Offset sideStart,
  required Offset circleIntersection,
  required Offset otherCircleIntersection,
  required Offset center,
  required double actualR,
}) {
  final sideDirection = _normalized(sideStart - corner);
  final curveStart = corner + sideDirection * actualRoundCut * (1 + actualSmoothing);
  final midpoint = (circleIntersection + otherCircleIntersection) / 2;
  final p = Offset.lerp(circleIntersection, midpoint, actualSmoothing)!;
  final curveEnd = center + _normalized(p - center) * actualR;
  final circleTangent = _rotate90(curveEnd - center);
  final anchorEnd =
      _lineIntersection(sideStart, sideDirection, curveEnd, circleTangent) ?? curveEnd;
  final anchorStart = (curveStart + anchorEnd * 2) / 3;
  return _Cubic(curveStart, anchorStart, anchorEnd, curveEnd);
}

_Cubic _circularArcCubic(Offset center, Offset from, Offset to) {
  var a0 = math.atan2(from.dy - center.dy, from.dx - center.dx);
  var a1 = math.atan2(to.dy - center.dy, to.dx - center.dx);
  var delta = a1 - a0;
  while (delta <= -math.pi) {
    delta += 2 * math.pi;
  }
  while (delta > math.pi) {
    delta -= 2 * math.pi;
  }
  final radius = (from - center).distance;
  final k = 4 / 3 * math.tan(delta / 4);
  final tangent0 = Offset(-math.sin(a0), math.cos(a0));
  final tangent1 = Offset(-math.sin(a1), math.cos(a1));
  return _Cubic(
    from,
    from + tangent0 * (k * radius),
    to - tangent1 * (k * radius),
    to,
  );
}

Offset _normalized(Offset value) {
  final d = value.distance;
  if (d < 1e-6) return Offset.zero;
  return value / d;
}

Offset _rotate90(Offset value) => Offset(-value.dy, value.dx);

Offset? _lineIntersection(Offset p1, Offset d1, Offset p2, Offset d2) {
  final cross = d1.dx * d2.dy - d1.dy * d2.dx;
  if (cross.abs() < 1e-6) return null;
  final t = ((p2.dx - p1.dx) * d2.dy - (p2.dy - p1.dy) * d2.dx) / cross;
  return p1 + d1 * t;
}

class _Cubic {
  const _Cubic(this.p0, this.p1, this.p2, this.p3);

  final Offset p0;
  final Offset p1;
  final Offset p2;
  final Offset p3;

  _Cubic get reversed => _Cubic(p3, p2, p1, p0);
}

/// 按平滑圆角裁剪子树。
class SmoothRRect extends StatelessWidget {
  const SmoothRRect({
    super.key,
    required this.borderRadius,
    required this.child,
    this.clipBehavior = Clip.antiAlias,
  });

  final SmoothBorderRadius borderRadius;
  final Widget child;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: SmoothRRectClipper(borderRadius: borderRadius),
      clipBehavior: clipBehavior,
      child: child,
    );
  }
}

/// 平滑圆角裁剪器。
class SmoothRRectClipper extends CustomClipper<Path> {
  const SmoothRRectClipper({required this.borderRadius});

  final SmoothBorderRadius borderRadius;

  @override
  Path getClip(Size size) {
    return smoothRRectPath(Offset.zero & size, borderRadius);
  }

  @override
  bool shouldReclip(SmoothRRectClipper oldClipper) {
    return oldClipper.borderRadius != borderRadius;
  }
}

/// 平滑圆角面板：渐变/纯色填充、渐变描边、柔和阴影与内高光。
class SmoothPanel extends StatelessWidget {
  const SmoothPanel({
    super.key,
    required this.child,
    this.borderRadius = pobrRadiusLg,
    this.color,
    this.gradient,
    this.borderColor,
    this.borderGradient,
    this.borderWidth = 1,
    this.shadows = const <BoxShadow>[],
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.width,
    this.height,
    this.innerHighlight = false,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final SmoothBorderRadius borderRadius;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final Gradient? borderGradient;
  final double borderWidth;
  final List<BoxShadow> shadows;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double? width;
  final double? height;
  final bool innerHighlight;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    Widget panel = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _SmoothPanelPainter(
              borderRadius: borderRadius,
              color: color,
              gradient: gradient,
              borderColor: borderColor,
              borderGradient: borderGradient,
              borderWidth: borderWidth,
              shadows: shadows,
              innerHighlight: innerHighlight,
            ),
          ),
        ),
        ClipPath(
          clipper: SmoothRRectClipper(borderRadius: borderRadius),
          clipBehavior: clipBehavior,
          child: Padding(padding: padding, child: child),
        ),
      ],
    );
    if (width != null || height != null) {
      panel = SizedBox(width: width, height: height, child: panel);
    }
    if (margin != EdgeInsets.zero) {
      panel = Padding(padding: margin, child: panel);
    }
    return panel;
  }
}

class _SmoothPanelPainter extends CustomPainter {
  const _SmoothPanelPainter({
    required this.borderRadius,
    required this.color,
    required this.gradient,
    required this.borderColor,
    required this.borderGradient,
    required this.borderWidth,
    required this.shadows,
    required this.innerHighlight,
  });

  final SmoothBorderRadius borderRadius;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final Gradient? borderGradient;
  final double borderWidth;
  final List<BoxShadow> shadows;
  final bool innerHighlight;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (rect.isEmpty) return;

    for (final shadow in shadows) {
      final shadowPaint = Paint()
        ..color = shadow.color
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          math.max(0.1, shadow.blurRadius / 2),
        );
      final shadowRect = rect.shift(shadow.offset).inflate(shadow.spreadRadius);
      canvas.drawPath(smoothRRectPath(shadowRect, borderRadius), shadowPaint);
    }

    final fillRect = borderWidth > 0 ? rect.deflate(borderWidth / 2) : rect;
    final fillPath = smoothRRectPath(fillRect, borderRadius);

    if (gradient != null) {
      final paint = Paint()..shader = gradient!.createShader(fillRect);
      canvas.drawPath(fillPath, paint);
    } else if (color != null) {
      canvas.drawPath(fillPath, Paint()..color = color!);
    }

    if (borderWidth > 0 && (borderColor != null || borderGradient != null)) {
      final borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..strokeJoin = StrokeJoin.round;
      if (borderGradient != null) {
        borderPaint.shader = borderGradient!.createShader(rect);
      } else {
        borderPaint.color = borderColor!;
      }
      canvas.drawPath(fillPath, borderPaint);
    }

    if (innerHighlight) {
      final highlightRect = rect.deflate(1.4);
      final highlightPath = smoothRRectPath(highlightRect, borderRadius);
      final highlightPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            const Color(0xFFFFFFFF).withValues(alpha: 0.55),
            const Color(0xFFFFFFFF).withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.62],
        ).createShader(highlightRect);
      canvas.drawPath(highlightPath, highlightPaint);
    }
  }

  @override
  bool shouldRepaint(_SmoothPanelPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.color != color ||
        oldDelegate.gradient != gradient ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.borderGradient != borderGradient ||
        oldDelegate.borderWidth != borderWidth ||
        oldDelegate.shadows != shadows ||
        oldDelegate.innerHighlight != innerHighlight;
  }
}
