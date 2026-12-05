import 'package:material_ui/material_ui.dart';

/// 加号标记：两条圆头线，几何中心严格等于画布中心。
///
/// 旧实现用 HandDrawnIcon(PobrGlyph.plus)：符号路径画在 24 网格的
/// x 5.0..19.0 / y 5.1..18.9，且手绘 painter 还叠了 (0.34,-0.28) 的 ghost 偏移，
/// 视觉中心因此偏向左上。这里改为纯几何自绘，中心 = size/2，不依赖符号网格。
class LensPlusMark extends StatelessWidget {
  const LensPlusMark({
    super.key,
    this.size = 26,
    this.color = const Color(0xFFFFFFFF),
    this.strokeWidth = 2.8,
    this.armRatio = 0.323,
  });

  /// 正方形画布边长。
  final double size;

  /// 加号颜色。
  final Color color;

  /// 线宽（圆头）。
  final double strokeWidth;

  /// 单臂长度相对边长的比例：0.323 x 26 约 8.4px。
  final double armRatio;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: LensPlusPainter(
          color: color,
          strokeWidth: strokeWidth,
          arm: size * armRatio,
        ),
      ),
    );
  }
}

/// 画两条圆头线：水平线与垂直线都以画布中心为中点，上下左右严格对称。
class LensPlusPainter extends CustomPainter {
  const LensPlusPainter({
    required this.color,
    this.strokeWidth = 2.8,
    this.arm = 8.4,
  });

  final Color color;
  final double strokeWidth;

  /// 单臂长度（从中心到端点）。
  final double arm;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset center = size.center(Offset.zero);
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    canvas.drawLine(
      Offset(center.dx - arm, center.dy),
      Offset(center.dx + arm, center.dy),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - arm),
      Offset(center.dx, center.dy + arm),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant LensPlusPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.arm != arm;
  }
}
