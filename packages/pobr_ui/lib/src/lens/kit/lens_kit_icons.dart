import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lens_kit_tokens.dart';

/// lens 的内联 SVG 图标在 Flutter 里的等价实现。
///
/// lens.html 用 `path d="..."` 描述图标（viewBox 24x24，stroke-width 1.65，
/// round cap/join）。Flutter 没有 SVG 路径解析器，这里把用到的每条路径
/// 逐点重写成 Path，坐标仍按 24x24 设计稿，绘制时整体缩放。
abstract final class LensGlyph {
  static const String check = 'check';
  static const String close = 'close';
  static const String plus = 'plus';
  static const String minus = 'minus';
  static const String more = 'more';
  static const String heart = 'heart';
  static const String wifi = 'wifi';
  static const String home = 'home';
  static const String layers = 'layers';
  static const String adjust = 'adjust';
  static const String reset = 'reset';
  static const String drag = 'drag';
  static const String search = 'search';
  static const String arrowRight = 'arrow-right';
  static const String sun = 'sun';
  static const String leaf = 'leaf';
  static const String crosshair = 'crosshair';
  static const String chartLine = 'chart-line';
  static const String chartBar = 'chart-bar';
  static const String chartRing = 'chart-ring';
  static const String table = 'table';
  static const String spark = 'spark';
  static const String pen = 'pen';
  static const String book = 'book';
  static const String cube = 'cube';
  static const String list = 'list';
  static const String volume = 'volume';
  static const String volumeOff = 'volume-off';

  static const List<String> all = <String>[
    check,
    close,
    plus,
    minus,
    more,
    heart,
    wifi,
    home,
    layers,
    adjust,
    reset,
    drag,
    search,
    arrowRight,
    sun,
    leaf,
    crosshair,
    chartLine,
    chartBar,
    chartRing,
    table,
    spark,
    pen,
    book,
    cube,
    list,
    volume,
    volumeOff,
  ];

  /// 纯描边路径。
  static Path strokePath(String name) {
    final Path p = Path();
    switch (name) {
      case check:
        p.moveTo(5, 12);
        p.lineTo(9, 16);
        p.lineTo(19, 6);
      case close:
        p.moveTo(7, 7);
        p.lineTo(17, 17);
        p.moveTo(17, 7);
        p.lineTo(7, 17);
      case plus:
        p.moveTo(12, 5);
        p.lineTo(12, 19);
        p.moveTo(5, 12);
        p.lineTo(19, 12);
      case minus:
        p.moveTo(5, 12);
        p.lineTo(19, 12);
      case heart:
        p.moveTo(12, 20);
        p.cubicTo(9, 17.2, 3.8, 13.6, 3.8, 9.3);
        p.cubicTo(3.8, 6.3, 6.1, 4, 8.9, 4);
        p.cubicTo(10.4, 4, 11.5, 4.7, 12, 5.6);
        p.cubicTo(12.5, 4.7, 13.6, 4, 15.1, 4);
        p.cubicTo(17.9, 4, 20.2, 6.3, 20.2, 9.3);
        p.cubicTo(20.2, 13.6, 15, 17.2, 12, 20);
        p.close();
      case wifi:
        p.moveTo(3, 9);
        p.cubicTo(8, 4.2, 16, 4.2, 21, 9);
        p.moveTo(6.1, 12.2);
        p.cubicTo(9.4, 9.2, 14.6, 9.2, 17.9, 12.2);
        p.moveTo(9.2, 15.3);
        p.cubicTo(10.9, 13.9, 13.1, 13.9, 14.8, 15.3);
      case home:
        p.moveTo(4, 11);
        p.lineTo(12, 4);
        p.lineTo(20, 11);
        p.lineTo(20, 20);
        p.lineTo(4, 20);
        p.close();
        p.moveTo(9.5, 20);
        p.lineTo(9.5, 14);
        p.lineTo(14.5, 14);
        p.lineTo(14.5, 20);
      case layers:
        p.moveTo(12, 3);
        p.lineTo(3, 8);
        p.lineTo(12, 13);
        p.lineTo(21, 8);
        p.close();
        p.moveTo(3, 12.5);
        p.lineTo(12, 17.5);
        p.lineTo(21, 12.5);
        p.moveTo(3, 17);
        p.lineTo(12, 22);
        p.lineTo(21, 17);
      case adjust:
        p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8));
        p.moveTo(12, 4);
        p.lineTo(12, 9);
        p.moveTo(12, 15);
        p.lineTo(12, 20);
        p.moveTo(4, 12);
        p.lineTo(9, 12);
        p.moveTo(15, 12);
        p.lineTo(20, 12);
      case reset:
        p.addArc(
          Rect.fromCircle(center: const Offset(12, 12), radius: 8),
          -math.pi * 0.35,
          math.pi * 1.7,
        );
        p.moveTo(19.4, 4.6);
        p.lineTo(19.4, 9.4);
        p.lineTo(14.6, 9.4);
      case search:
        p.addOval(Rect.fromCircle(center: const Offset(10.5, 10.5), radius: 6.5));
        p.moveTo(15.5, 15.5);
        p.lineTo(20.5, 20.5);
      case arrowRight:
        p.moveTo(5, 12);
        p.lineTo(19, 12);
        p.moveTo(13, 6);
        p.lineTo(19, 12);
        p.lineTo(13, 18);
      case sun:
        p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 4.2));
        for (int i = 0; i < 8; i++) {
          final double a = i * math.pi / 4;
          final Offset d = Offset(math.cos(a), math.sin(a));
          p.moveTo(12 + d.dx * 7, 12 + d.dy * 7);
          p.lineTo(12 + d.dx * 9.4, 12 + d.dy * 9.4);
        }
      case leaf:
        p.moveTo(5, 19);
        p.cubicTo(5, 9.5, 11.5, 4, 20, 4);
        p.cubicTo(20, 13, 14.5, 19, 5, 19);
        p.close();
        p.moveTo(5, 19);
        p.lineTo(13, 11);
      case crosshair:
        p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 7.6));
        p.moveTo(12, 2.4);
        p.lineTo(12, 6);
        p.moveTo(12, 18);
        p.lineTo(12, 21.6);
        p.moveTo(2.4, 12);
        p.lineTo(6, 12);
        p.moveTo(18, 12);
        p.lineTo(21.6, 12);
      case chartLine:
        p.moveTo(3, 17);
        p.lineTo(8.5, 11);
        p.lineTo(13.5, 14.5);
        p.lineTo(21, 5);
        p.moveTo(3, 21);
        p.lineTo(21, 21);
      case chartBar:
        p.moveTo(4.5, 20);
        p.lineTo(4.5, 12);
        p.lineTo(8, 12);
        p.lineTo(8, 20);
        p.close();
        p.moveTo(10.2, 20);
        p.lineTo(10.2, 7);
        p.lineTo(13.7, 7);
        p.lineTo(13.7, 20);
        p.close();
        p.moveTo(16, 20);
        p.lineTo(16, 3.5);
        p.lineTo(19.5, 3.5);
        p.lineTo(19.5, 20);
        p.close();
      case chartRing:
        p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8.2));
        p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 4));
        p.moveTo(12, 3.8);
        p.lineTo(12, 8);
      case table:
        p.addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(3, 4, 21, 20),
            const Radius.circular(2.4),
          ),
        );
        p.moveTo(3, 9.6);
        p.lineTo(21, 9.6);
        p.moveTo(3, 14.6);
        p.lineTo(21, 14.6);
        p.moveTo(9.5, 9.6);
        p.lineTo(9.5, 20);
      case spark:
        p.moveTo(12, 3);
        p.lineTo(13.8, 10.2);
        p.lineTo(21, 12);
        p.lineTo(13.8, 13.8);
        p.lineTo(12, 21);
        p.lineTo(10.2, 13.8);
        p.lineTo(3, 12);
        p.lineTo(10.2, 10.2);
        p.close();
      case pen:
        p.moveTo(4, 16);
        p.lineTo(15, 5);
        p.lineTo(19, 9);
        p.lineTo(8, 20);
        p.lineTo(3, 21);
        p.close();
        p.moveTo(12, 8);
        p.lineTo(16, 12);
      case book:
        p.moveTo(12, 6);
        p.lineTo(12, 20);
        p.moveTo(3, 4);
        p.cubicTo(7, 3, 10, 4, 12, 6);
        p.cubicTo(14, 4, 17, 3, 21, 4);
        p.lineTo(21, 18);
        p.cubicTo(17, 17, 14, 18, 12, 20);
        p.cubicTo(10, 18, 7, 17, 3, 18);
        p.close();
      case cube:
        p.moveTo(12, 3);
        p.lineTo(21, 8);
        p.lineTo(21, 17);
        p.lineTo(12, 22);
        p.lineTo(3, 17);
        p.lineTo(3, 8);
        p.close();
        p.moveTo(3, 8);
        p.lineTo(12, 13);
        p.lineTo(21, 8);
        p.moveTo(12, 13);
        p.lineTo(12, 22);
      case list:
        p.moveTo(8, 6);
        p.lineTo(20, 6);
        p.moveTo(8, 12);
        p.lineTo(20, 12);
        p.moveTo(8, 18);
        p.lineTo(20, 18);
      case volume:
        p.moveTo(4, 9.5);
        p.lineTo(8, 9.5);
        p.lineTo(13, 5);
        p.lineTo(13, 19);
        p.lineTo(8, 14.5);
        p.lineTo(4, 14.5);
        p.close();
        p.moveTo(16, 9);
        p.cubicTo(18, 10.5, 18, 13.5, 16, 15);
        p.moveTo(18.5, 6.5);
        p.cubicTo(22, 9, 22, 15, 18.5, 17.5);
      case volumeOff:
        p.moveTo(4, 9.5);
        p.lineTo(8, 9.5);
        p.lineTo(13, 5);
        p.lineTo(13, 19);
        p.lineTo(8, 14.5);
        p.lineTo(4, 14.5);
        p.close();
        p.moveTo(16, 9);
        p.lineTo(21, 15);
        p.moveTo(21, 9);
        p.lineTo(16, 15);
      default:
        p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8));
    }
    return p;
  }

  /// 描边路径 + 实心点的图标（.lg-icon 会在原路径里混用圆点）。
  static bool hasDots(String name) => name == more || name == drag || name == list;

  static List<Offset> dots(String name) {
    switch (name) {
      case more:
        return const <Offset>[Offset(5, 12), Offset(12, 12), Offset(19, 12)];
      case drag:
        return const <Offset>[
          Offset(9, 6),
          Offset(9, 12),
          Offset(9, 18),
          Offset(15, 6),
          Offset(15, 12),
          Offset(15, 18),
        ];
      case list:
        return const <Offset>[Offset(4.2, 6), Offset(4.2, 12), Offset(4.2, 18)];
      default:
        return const <Offset>[];
    }
  }
}

/// 单色描边图标：尺寸默认 20（.lg-icon），描边 1.65。
class LensIcon extends StatelessWidget {
  const LensIcon(
    this.name, {
    super.key,
    this.size = LensKitTokens.iconSize,
    this.color,
    this.strokeWidth = LensKitTokens.iconStroke,
  });

  final String name;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: LensGlyphPainter(
          name: name,
          color: color ?? t.text,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

/// .lg-optical-icon：白色浮雕偏移 1px + 本色描边叠一遍，营造玻璃凸字。
class LensOpticalIcon extends StatelessWidget {
  const LensOpticalIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.strokeWidth = LensKitTokens.iconStroke,
  });

  final String name;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context);
    final Color face = color ?? t.text;
    final Color relief = t.highlight.withValues(alpha: 0.62);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            top: 1,
            child: CustomPaint(
              size: Size.square(size),
              painter: LensGlyphPainter(
                name: name,
                color: relief,
                strokeWidth: 2.3,
              ),
            ),
          ),
          CustomPaint(
            size: Size.square(size),
            painter: LensGlyphPainter(
              name: name,
              color: face,
              strokeWidth: strokeWidth,
            ),
          ),
        ],
      ),
    );
  }
}

/// 按 24x24 设计稿绘制。[name] 命中 LensGlyph 常量；未知名称画圆环。
class LensGlyphPainter extends CustomPainter {
  const LensGlyphPainter({
    required this.name,
    required this.color,
    this.strokeWidth = LensKitTokens.iconStroke,
  });

  final String name;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale, scale);
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(LensGlyph.strokePath(name), stroke);
    if (LensGlyph.hasDots(name)) {
      final Paint dot = Paint()..color = color;
      for (final Offset o in LensGlyph.dots(name)) {
        canvas.drawCircle(o, strokeWidth * 0.78, dot);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LensGlyphPainter oldDelegate) =>
      oldDelegate.name != name ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}
