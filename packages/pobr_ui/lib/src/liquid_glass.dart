import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'smooth_rrect.dart';
import 'theme.dart';

/// 液态玻璃容器（lens flat 版）。
///
/// 结构自下而上：
/// 1. lens .lg-surface 投影：`0 12px 24px -12px`（外加一道极近的接触阴影）；
/// 2. 背景模糊 + 饱和度微调（BackdropFilter，裁剪到 60% 平滑圆角）；
/// 3. 玻璃底色（主题 tint * opacity）+ 斜向高光 + 左上柔光；
/// 4. 1px 渐变描边 + 顶部内高光 + 左侧内高光（对应 lens 的
///    `inset 0 1px 0 #fff9` / `inset 1px 0 0 #fff3`）。
///
/// 所有圆角都走 [SmoothBorderRadius]（默认 [kPobrSmoothing] = 0.6）。
/// 本组件只画装饰，不改变子树的布局与尺寸：padding 只作用于内容，
/// width/height 只是把子树固定尺寸，margin 包在最外层。
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = pobrRadiusLg,
    this.tint,
    this.blur = 22,
    this.opacity,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.width,
    this.height,
    this.showShadow = true,
    this.saturation = 1.3,
    this.rim = true,
    this.sheen = true,
  }) : flat = false;

  /// 轻量变体：列表项、工具条等高频场景使用，模糊更小、默认没有外阴影。
  const LiquidGlass.flat({
    super.key,
    required this.child,
    this.borderRadius = pobrRadiusMd,
    this.tint,
    this.blur = 14,
    this.opacity = 0.26,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.width,
    this.height,
    this.showShadow = false,
    this.saturation = 1.2,
    this.rim = true,
    this.sheen = true,
  }) : flat = true;

  /// lens 面板表面：桌面端卡片、侧栏、弹层。34px 平滑圆角 + 18 模糊 +
  /// lens .lg-surface 投影，是 [LiquidGlass] 的“标准表面”预设。
  const LiquidGlass.lens({
    super.key,
    required this.child,
    this.borderRadius = PobrLens.panel,
    this.tint,
    this.blur = 18,
    this.opacity,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.width,
    this.height,
    this.showShadow = true,
    this.saturation = 1.22,
    this.rim = true,
    this.sheen = true,
  }) : flat = false;

  final Widget child;
  final SmoothBorderRadius borderRadius;
  final Color? tint;
  final double blur;

  /// 为空时使用主题推荐的玻璃不透明度。
  final double? opacity;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double? width;
  final double? height;
  final bool showShadow;
  final double saturation;

  /// 是否绘制 1px 描边与内高光（关掉只剩模糊与底色）。
  final bool rim;

  /// 是否绘制玻璃斜向高光与左上柔光。
  final bool sheen;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    final glassTint = tint ?? palette.glassTint;
    final glassOpacity = opacity ?? palette.glassOpacity;
    final highlightTop = palette.isDark
        ? const Color(0xFFFFFFFF).withValues(alpha: 0.34)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.74);

    Widget panel = Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        if (showShadow)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _LensShadowPainter(
                  borderRadius: borderRadius,
                  color: palette.glassShadow,
                  isDark: palette.isDark,
                  tight: !flat,
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: ClipPath(
            clipper: SmoothRRectClipper(borderRadius: borderRadius),
            child: ColorFiltered(
              colorFilter: _saturationFilter(saturation),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ColoredBox(color: glassTint.withValues(alpha: glassOpacity)),
                    if (sheen) ...<Widget>[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: <Color>[
                              const Color(0xFFFFFFFF).withValues(
                                alpha: palette.isDark ? 0.10 : 0.22,
                              ),
                              const Color(0x00FFFFFF).withValues(
                                alpha: palette.isDark ? 0.02 : 0.05,
                              ),
                            ],
                            stops: const <double>[0.0, 0.62],
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(-0.55, -1.05),
                            radius: 1.3,
                            colors: <Color>[
                              const Color(0xFFFFFFFF).withValues(
                                alpha: palette.isDark ? 0.10 : 0.20,
                              ),
                              const Color(0x00000000),
                            ],
                            stops: const <double>[0.0, 0.72],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (rim)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _LensRimPainter(
                  borderRadius: borderRadius,
                  outlineTop: highlightTop,
                  outlineBottom: palette.glassBorderBottom,
                  topInset: palette.isDark
                      ? const Color(0x8CFFFFFF)
                      : PobrLens.highlightTop,
                  sideInset: PobrLens.highlightSide,
                ),
              ),
            ),
          ),
        Padding(padding: padding, child: child),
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

ui.ColorFilter _saturationFilter(double value) {
  const lumR = 0.2126;
  const lumG = 0.7152;
  const lumB = 0.0722;
  final s = value;
  final sr = (1 - s) * lumR;
  final sg = (1 - s) * lumG;
  final sb = (1 - s) * lumB;
  return ui.ColorFilter.matrix(<double>[
    sr + s, sg, sb, 0, 0,
    sr, sg + s, sb, 0, 0,
    sr, sg, sb + s, 0, 0,
    0, 0, 0, 1, 0,
  ]);
}

/// 对应 lens `--lg-surface-shadow` 的外投影：0 12px 24px -12px。
class _LensShadowPainter extends CustomPainter {
  const _LensShadowPainter({
    required this.borderRadius,
    required this.color,
    required this.isDark,
    required this.tight,
  });

  final SmoothBorderRadius borderRadius;
  final Color color;
  final bool isDark;
  final bool tight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    // spread -12：矩形先内缩 12；小尺寸时按短边收敛，避免 Path 反向。
    final spread = math.min(12.0, math.max(0.0, math.min(size.width, size.height) / 2 - 1));
    final castRect = rect.deflate(spread).shift(const Offset(0, 12));
    canvas.drawPath(
      smoothRRectPath(castRect, borderRadius),
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    if (!tight) return;
    // 近处接触阴影，让玻璃“贴”在背景上（lens 里由第二层 box-shadow 承担）。
    final contactRect = rect.deflate(1).shift(const Offset(0, 2));
    canvas.drawPath(
      smoothRRectPath(contactRect, borderRadius),
      Paint()
        ..color = color.withValues(alpha: color.a * (isDark ? 0.5 : 0.38))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
  }

  @override
  bool shouldRepaint(_LensShadowPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.color != color ||
        oldDelegate.isDark != isDark ||
        oldDelegate.tight != tight;
  }
}

/// 1px 渐变描边 + 顶部内高光 + 左侧内高光。
class _LensRimPainter extends CustomPainter {
  const _LensRimPainter({
    required this.borderRadius,
    required this.outlineTop,
    required this.outlineBottom,
    required this.topInset,
    required this.sideInset,
  });

  final SmoothBorderRadius borderRadius;
  final Color outlineTop;
  final Color outlineBottom;
  final Color topInset;
  final Color sideInset;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final outlineRect = rect.deflate(0.5);
    final outlinePath = smoothRRectPath(outlineRect, borderRadius);
    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[outlineTop, outlineBottom],
        stops: const <double>[0.0, 1.0],
      ).createShader(outlineRect);
    canvas.drawPath(outlinePath, outlinePaint);

    // inset 0 1px 0 #fff9：只在上半圈可见。
    final insetPath = smoothRRectPath(rect.deflate(1.2), borderRadius);
    final insetPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round
      ..color = topInset;
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width, math.min(size.height * 0.45, size.height)),
    );
    canvas.drawPath(insetPath, insetPaint);
    canvas.restore();

    // inset 1px 0 0 #fff3：只在左侧可见。
    final sidePath = smoothRRectPath(rect.deflate(2.2), borderRadius);
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, math.min(size.width * 0.3, 56), size.height),
    );
    canvas.drawPath(
      sidePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round
        ..color = sideInset,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LensRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.outlineTop != outlineTop ||
        oldDelegate.outlineBottom != outlineBottom ||
        oldDelegate.topInset != topInset ||
        oldDelegate.sideInset != sideInset;
  }
}
