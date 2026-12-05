import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'theme.dart';

/// 手绘简笔画图标集合。全部由 CustomPainter 绘制，不依赖任何图标字体。
enum PobrGlyph {
  monitor,
  phone,
  plus,
  gear,
  back,
  more,
  power,
  keyboard,
  mouse,
  fullscreen,
  disconnect,

  // ---- 桌面端 UU 结构补充图形（原 PobrUiGlyph，已并入本枚举）----

  /// 四宫格（全部设备）。
  grid,

  /// 五角星（收藏）。
  star,

  /// 圆形 i（设备信息）。
  info,

  /// 向下箭头（分组折叠）。
  chevronDown,

  /// 向右箭头（进入下一级）。
  chevronRight,

  /// 环形刷新（刷新状态）。
  refresh,

  /// 双向箭头（文件传输）。
  transfer,

  /// 播放框（观看模式）。
  watch,

  /// 终端窗口。
  terminal,

  /// 端口映射。
  ports,

  /// 九宫格（更多）。
  apps,

  /// 礼物盒（空状态）。
  gift,

  /// 垃圾桶（移除收藏）。
  remove,

  /// 竖排三点（设备标题行的 ⋮ 菜单）。
  moreVertical,
}

class HandDrawnIcon extends StatelessWidget {
  const HandDrawnIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.strokeWidth = 2.4,
    this.opacity = 1,
    this.filled = false,
  });

  final PobrGlyph glyph;
  final double size;
  final Color? color;
  final double strokeWidth;
  final double opacity;

  /// 星标等图形是否实心填充。
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? PobrPalette.of(context).text;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PobrGlyphPainter(
          glyph: glyph,
          color: resolved,
          strokeWidth: strokeWidth,
          opacity: opacity,
          filled: filled,
        ),
      ),
    );
  }
}

class _PobrGlyphPainter extends CustomPainter {
  const _PobrGlyphPainter({
    required this.glyph,
    required this.color,
    required this.strokeWidth,
    required this.opacity,
    required this.filled,
  });

  final PobrGlyph glyph;
  final Color color;
  final double strokeWidth;
  final double opacity;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth / scale
      ..color = color.withValues(alpha: color.a * opacity);
    final ghost = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth * 0.7 / scale
      ..color = color.withValues(alpha: color.a * opacity * 0.24);

    if (_isDeskGlyph(glyph)) {
      _paintDeskGlyph(canvas, paint, ghost);
    } else {
      for (final path in _glyphPaths(glyph)) {
        canvas.drawPath(path.shift(const Offset(0.34, -0.28)), ghost);
        canvas.drawPath(path, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PobrGlyphPainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.opacity != opacity ||
        oldDelegate.filled != filled;
  }

  /// 桌面端补充图形不走 [_glyphPaths] 的路径列表，而是直接按图形命令绘制。
  static bool _isDeskGlyph(PobrGlyph glyph) {
    switch (glyph) {
      case PobrGlyph.grid:
      case PobrGlyph.star:
      case PobrGlyph.info:
      case PobrGlyph.chevronDown:
      case PobrGlyph.chevronRight:
      case PobrGlyph.refresh:
      case PobrGlyph.transfer:
      case PobrGlyph.watch:
      case PobrGlyph.terminal:
      case PobrGlyph.ports:
      case PobrGlyph.apps:
      case PobrGlyph.gift:
      case PobrGlyph.remove:
      case PobrGlyph.moreVertical:
        return true;
      default:
        return false;
    }
  }

  void _paintDeskGlyph(Canvas canvas, Paint stroke, Paint ghost) {
    final fill = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final ghostFill = Paint()
      ..color = ghost.color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.save();
    canvas.translate(0.34, -0.28);
    _drawDeskGlyph(canvas, ghost, ghostFill);
    canvas.restore();
    _drawDeskGlyph(canvas, stroke, fill);
  }

  void _drawDeskGlyph(Canvas canvas, Paint stroke, Paint fill) {
    switch (glyph) {
      case PobrGlyph.grid:
        for (final Rect block in _gridBlocks) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(block, const Radius.circular(2.1)),
            stroke,
          );
        }
      case PobrGlyph.star:
        final Path star = _starShape(
          center: const Offset(12, 12.6),
          outer: 8.6,
          inner: 3.9,
        );
        canvas.drawPath(star, filled ? fill : stroke);
      case PobrGlyph.info:
        canvas.drawCircle(const Offset(12, 12), 8.4, stroke);
        canvas.drawCircle(const Offset(12, 8.4), 0.95, fill);
        canvas.drawLine(const Offset(12, 11.2), const Offset(12, 16), stroke);
      case PobrGlyph.chevronDown:
        canvas.drawPath(
          Path()
            ..moveTo(7, 9.6)
            ..lineTo(12, 14.8)
            ..lineTo(17, 9.6),
          stroke,
        );
      case PobrGlyph.chevronRight:
        canvas.drawPath(
          Path()
            ..moveTo(9.6, 7)
            ..lineTo(14.8, 12)
            ..lineTo(9.6, 17),
          stroke,
        );
      case PobrGlyph.refresh:
        canvas.drawArc(
          const Rect.fromLTWH(3.8, 3.8, 16.4, 16.4),
          -math.pi * 0.35,
          math.pi * 1.7,
          false,
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(13.4, 2.6)
            ..lineTo(17.4, 4.4)
            ..lineTo(14.6, 7.2),
          stroke,
        );
      case PobrGlyph.transfer:
        canvas.drawPath(
          Path()
            ..moveTo(4, 9)
            ..lineTo(17.4, 9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(14.2, 5.6)
            ..lineTo(17.6, 9)
            ..lineTo(14.2, 12.4),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(20, 15)
            ..lineTo(6.6, 15),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9.8, 11.6)
            ..lineTo(6.4, 15)
            ..lineTo(9.8, 18.4),
          stroke,
        );
      case PobrGlyph.watch:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3, 5.2, 18, 13.6),
            const Radius.circular(3),
          ),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(10.4, 9.2)
            ..lineTo(15, 12)
            ..lineTo(10.4, 14.8)
            ..close(),
          stroke,
        );
      case PobrGlyph.terminal:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3, 4.6, 18, 14.8),
            const Radius.circular(3),
          ),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(6.8, 9.8)
            ..lineTo(9.8, 12.2)
            ..lineTo(6.8, 14.6),
          stroke,
        );
        canvas.drawLine(const Offset(11.8, 15.2), const Offset(16.6, 15.2), stroke);
      case PobrGlyph.ports:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(2.8, 7.4, 7.2, 9.2),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(14, 7.4, 7.2, 9.2),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(10.4, 12), const Offset(13.6, 12), stroke);
      case PobrGlyph.apps:
        for (final Offset dot in _appDots) {
          canvas.drawCircle(dot, 1.55, fill);
        }
      case PobrGlyph.gift:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.6, 6.6, 16.8, 4),
            const Radius.circular(1.4),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5, 10.6, 14, 9.4),
            const Radius.circular(1.8),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(12, 6.6), const Offset(12, 20), stroke);
        canvas.drawPath(
          _starShape(center: const Offset(12, 15.2), outer: 3.6, inner: 1.6),
          fill,
        );
      case PobrGlyph.remove:
        canvas.drawLine(const Offset(4.6, 7.4), const Offset(19.4, 7.4), stroke);
        canvas.drawLine(const Offset(9.4, 5.2), const Offset(14.6, 5.2), stroke);
        canvas.drawPath(
          Path()
            ..moveTo(6.6, 7.4)
            ..lineTo(7.6, 19.4)
            ..lineTo(16.4, 19.4)
            ..lineTo(17.4, 7.4),
          stroke,
        );
        canvas.drawLine(const Offset(10.4, 10.6), const Offset(10.6, 16.4), stroke);
        canvas.drawLine(const Offset(13.6, 10.6), const Offset(13.4, 16.4), stroke);
      case PobrGlyph.moreVertical:
        for (final double y in const <double>[6.4, 12, 17.6]) {
          canvas.drawCircle(Offset(12, y), 1.5, fill);
        }
      default:
        break;
    }
  }

  static const List<Rect> _gridBlocks = <Rect>[
    Rect.fromLTWH(3.6, 3.6, 7.4, 7.4),
    Rect.fromLTWH(13, 3.6, 7.4, 7.4),
    Rect.fromLTWH(3.6, 13, 7.4, 7.4),
    Rect.fromLTWH(13, 13, 7.4, 7.4),
  ];

  static const List<Offset> _appDots = <Offset>[
    Offset(6.6, 6.6),
    Offset(12, 6.6),
    Offset(17.4, 6.6),
    Offset(6.6, 12),
    Offset(12, 12),
    Offset(17.4, 12),
    Offset(6.6, 17.4),
    Offset(12, 17.4),
    Offset(17.4, 17.4),
  ];

  static Path _starShape({
    required Offset center,
    required double outer,
    required double inner,
  }) {
    final Path path = Path();
    for (int index = 0; index < 10; index++) {
      final double radius = index.isEven ? outer : inner;
      final double angle = -math.pi / 2 + index * math.pi / 5;
      final double x = center.dx + math.cos(angle) * radius;
      final double y = center.dy + math.sin(angle) * radius;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }
}

List<Path> _glyphPaths(PobrGlyph glyph) {
  switch (glyph) {
    case PobrGlyph.monitor:
      return <Path>[_monitorPath(), _monitorStandPath()];
    case PobrGlyph.phone:
      return <Path>[_phonePath(), _phoneDetailsPath()];
    case PobrGlyph.plus:
      return <Path>[_plusPath()];
    case PobrGlyph.gear:
      return <Path>[_gearPath()];
    case PobrGlyph.back:
      return <Path>[_backPath()];
    case PobrGlyph.more:
      return <Path>[_morePath()];
    case PobrGlyph.power:
      return <Path>[_powerPath()];
    case PobrGlyph.keyboard:
      return <Path>[_keyboardPath(), _keyboardKeysPath()];
    case PobrGlyph.mouse:
      return <Path>[_mousePath(), _mouseDetailsPath()];
    case PobrGlyph.fullscreen:
      return <Path>[_fullscreenPath()];
    case PobrGlyph.disconnect:
      return <Path>[_disconnectPath()];
    default:
      // 桌面端补充图形由 _drawDeskGlyph 直接绘制，不产生路径列表。
      return const <Path>[];
  }
}

Path _monitorPath() {
  return Path()
    ..moveTo(4.4, 5.4)
    ..cubicTo(8.9, 4.86, 15.3, 4.9, 19.6, 5.34)
    ..cubicTo(20.5, 5.48, 20.74, 6.3, 20.7, 7.3)
    ..cubicTo(20.7, 10.2, 20.66, 13.8, 20.4, 15.8)
    ..cubicTo(20.3, 16.6, 19.5, 16.92, 18.4, 16.96)
    ..cubicTo(14.0, 17.2, 9.4, 17.16, 4.9, 16.9)
    ..cubicTo(3.8, 16.8, 3.16, 16.1, 3.1, 15.1)
    ..cubicTo(3.0, 12.0, 3.1, 8.4, 3.26, 6.5)
    ..cubicTo(3.36, 5.6, 3.7, 5.42, 4.4, 5.4)
    ..close();
}

Path _monitorStandPath() {
  return Path()
    ..moveTo(12.06, 17.05)
    ..cubicTo(12.0, 18.0, 11.96, 19.2, 11.92, 20.2)
    ..moveTo(8.6, 20.42)
    ..cubicTo(10.4, 20.3, 13.6, 20.3, 15.7, 20.44);
}

Path _phonePath() {
  return Path()
    ..moveTo(9.4, 3.6)
    ..cubicTo(11.2, 3.2, 13.2, 3.2, 14.8, 3.5)
    ..cubicTo(15.4, 3.6, 15.6, 4.3, 15.6, 5.1)
    ..cubicTo(15.7, 9.5, 15.6, 15.3, 15.2, 19.4)
    ..cubicTo(15.1, 20.2, 14.6, 20.6, 13.8, 20.7)
    ..cubicTo(12.1, 20.9, 10.4, 20.9, 9.5, 20.6)
    ..cubicTo(8.7, 20.4, 8.5, 19.8, 8.5, 19.0)
    ..cubicTo(8.3, 14.2, 8.5, 8.4, 8.9, 4.6)
    ..cubicTo(9.0, 3.9, 9.1, 3.7, 9.4, 3.6)
    ..close();
}

Path _phoneDetailsPath() {
  return Path()
    ..moveTo(10.5, 5.7)
    ..cubicTo(11.4, 5.66, 12.4, 5.7, 13.4, 5.78)
    ..moveTo(12.05, 17.7)
    ..cubicTo(12.4, 17.7, 12.4, 18.3, 12.05, 18.3)
    ..cubicTo(11.7, 18.3, 11.7, 17.7, 12.05, 17.7)
    ..close();
}

Path _plusPath() {
  return Path()
    ..moveTo(12.15, 5.1)
    ..cubicTo(11.8, 9.4, 11.75, 14.2, 12.05, 18.9)
    ..moveTo(5.0, 11.8)
    ..cubicTo(9.0, 12.15, 14.8, 12.1, 19.0, 11.85);
}

Path _gearPath() {
  final path = Path()
    ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 5.85))
    ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 2.25));
  const center = Offset(12, 12);
  for (var i = 0; i < 8; i++) {
    final angle = i * math.pi / 4 + 0.03;
    final inner = 6.55;
    final outer = 8.25 + (i.isEven ? 0.18 : -0.12);
    final direction = Offset(math.cos(angle), math.sin(angle));
    final start = center + direction * inner;
    final end = center + direction * outer;
    path
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);
  }
  return path;
}

Path _backPath() {
  return Path()
    ..moveTo(14.9, 5.2)
    ..cubicTo(13.1, 6.9, 10.4, 9.3, 7.3, 11.9)
    ..cubicTo(10.2, 14.6, 12.9, 16.9, 14.8, 18.7);
}

Path _morePath() {
  final path = Path();
  for (final point in <Offset>[
    const Offset(5.4, 12.0),
    const Offset(12.0, 12.1),
    const Offset(18.5, 11.9),
  ]) {
    path
      ..moveTo(point.dx, point.dy)
      ..lineTo(point.dx + 0.02, point.dy);
  }
  return path;
}

Path _powerPath() {
  final rect = Rect.fromCircle(center: const Offset(12, 13.1), radius: 7.25);
  return Path()
    ..addArc(rect, -math.pi / 2 + 0.62, math.pi * 2 - 1.24)
    ..moveTo(12.1, 3.4)
    ..cubicTo(12.0, 6.0, 12.0, 8.8, 11.98, 11.2);
}

Path _keyboardPath() {
  return Path()
    ..moveTo(4.2, 7.4)
    ..cubicTo(8.2, 6.94, 15.6, 6.98, 19.7, 7.36)
    ..cubicTo(20.4, 7.44, 20.7, 8.1, 20.7, 8.9)
    ..cubicTo(20.7, 11.3, 20.6, 14.1, 20.3, 15.9)
    ..cubicTo(20.2, 16.6, 19.6, 16.9, 18.7, 16.94)
    ..cubicTo(14.0, 17.2, 9.3, 17.16, 5.0, 16.9)
    ..cubicTo(4.1, 16.8, 3.6, 16.2, 3.54, 15.3)
    ..cubicTo(3.44, 12.6, 3.6, 9.6, 3.8, 8.2)
    ..cubicTo(3.9, 7.62, 4.0, 7.46, 4.2, 7.4)
    ..close();
}

Path _keyboardKeysPath() {
  final path = Path();
  for (final y in <double>[10.2, 12.5]) {
    for (var x = 6.4; x < 18.0; x += 2.55) {
      path
        ..moveTo(x, y)
        ..lineTo(x + 0.7, y + 0.02);
    }
  }
  path
    ..moveTo(9.4, 14.8)
    ..cubicTo(11.0, 14.72, 13.2, 14.74, 14.7, 14.84);
  return path;
}

Path _mousePath() {
  return Path()
    ..moveTo(9.3, 3.9)
    ..cubicTo(10.8, 3.5, 13.4, 3.5, 14.8, 3.9)
    ..cubicTo(15.5, 4.1, 15.7, 4.8, 15.7, 5.6)
    ..cubicTo(15.8, 10.0, 15.6, 15.8, 15.2, 18.9)
    ..cubicTo(15.1, 19.7, 14.4, 20.15, 13.5, 20.2)
    ..cubicTo(11.9, 20.3, 10.6, 20.3, 9.7, 20.1)
    ..cubicTo(8.8, 19.9, 8.4, 19.3, 8.4, 18.5)
    ..cubicTo(8.3, 14.1, 8.6, 8.1, 8.9, 4.9)
    ..cubicTo(9.0, 4.3, 9.0, 4.0, 9.3, 3.9)
    ..close();
}

Path _mouseDetailsPath() {
  return Path()
    ..moveTo(12.15, 3.8)
    ..cubicTo(12.1, 5.6, 12.1, 7.4, 12.05, 9.2)
    ..moveTo(10.2, 9.35)
    ..cubicTo(11.2, 9.3, 12.8, 9.3, 13.9, 9.38);
}

Path _fullscreenPath() {
  return Path()
    ..moveTo(4.2, 9.2)
    ..cubicTo(4.1, 7.6, 4.1, 5.6, 4.15, 4.4)
    ..cubicTo(5.8, 4.3, 7.6, 4.3, 9.0, 4.32)
    ..moveTo(15.2, 4.32)
    ..cubicTo(16.9, 4.3, 18.8, 4.3, 19.9, 4.4)
    ..cubicTo(20.0, 5.9, 20.0, 7.7, 19.92, 9.1)
    ..moveTo(19.9, 15.1)
    ..cubicTo(19.96, 16.8, 19.92, 18.6, 19.8, 19.8)
    ..cubicTo(18.2, 19.9, 16.4, 19.9, 15.0, 19.84)
    ..moveTo(9.0, 19.84)
    ..cubicTo(7.4, 19.9, 5.4, 19.9, 4.2, 19.8)
    ..cubicTo(4.1, 18.3, 4.1, 16.5, 4.18, 15.1);
}

Path _disconnectPath() {
  return Path()
    ..moveTo(8.0, 9.2)
    ..cubicTo(10.6, 8.94, 13.7, 8.96, 16.2, 9.1)
    ..cubicTo(16.7, 9.14, 16.84, 9.7, 16.84, 10.4)
    ..cubicTo(16.8, 12.4, 16.7, 14.4, 16.4, 15.6)
    ..cubicTo(16.3, 16.0, 15.8, 16.2, 15.1, 16.22)
    ..cubicTo(12.9, 16.3, 10.2, 16.3, 8.9, 16.2)
    ..cubicTo(8.3, 16.16, 8.0, 15.8, 8.0, 15.2)
    ..cubicTo(7.8, 13.2, 7.8, 11.2, 7.6, 10.3)
    ..cubicTo(7.54, 9.7, 7.6, 9.3, 8.0, 9.2)
    ..close()
    ..moveTo(10.2, 9.1)
    ..cubicTo(10.1, 7.6, 10.1, 6.2, 10.15, 5.3)
    ..moveTo(14.35, 9.1)
    ..cubicTo(14.4, 7.7, 14.4, 6.4, 14.35, 5.4)
    ..moveTo(12.0, 16.25)
    ..cubicTo(12.05, 17.6, 12.05, 19.2, 12.05, 20.5)
    ..moveTo(5.1, 19.4)
    ..cubicTo(9.4, 14.8, 14.6, 9.4, 19.0, 4.6);
}
