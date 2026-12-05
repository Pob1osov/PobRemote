import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 移动端页面需要的细线图标。
///
/// UU 原版使用线性图标（列表右侧「>」、功能条、我的页列表、⋮ 菜单），
/// 而共享的 [PobrGlyph] 只有 gross 的手绘笔触（例如 more 是三个横点）。
/// 这些图标统一画在 24x24 坐标系里，保持同一线宽与圆头笔触。
enum MobileIconKind {
  chevronRight,
  chevronDown,
  moreVertical,
  fileTransfer,
  play,
  terminal,
  power,
  grid,
  download,
  upload,
  folder,
  mail,
  help,
  person,
  plus,
  gear,
  keyboard,
  screenShare,
  wakeOnLan,
  close,
  photo,
  restart,
}

/// 24x24 网格上的细线图标，跟随外部 [size] 缩放。
class MobileIcon extends StatelessWidget {
  const MobileIcon(
    this.kind, {
    super.key,
    this.size = 22,
    this.color,
    this.strokeWidth = 1.7,
  });

  final MobileIconKind kind;
  final double size;
  final Color? color;

  /// 以 24x24 为基准的线宽（会随 [size] 等比缩放）。
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final Color resolved =
        color ?? IconTheme.of(context).color ?? const Color(0xFF2C3B3A);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MobileIconPainter(
          kind: kind,
          color: resolved,
          strokeWidth: strokeWidth,
        ),
        size: Size(size, size),
      ),
    );
  }
}

class _MobileIconPainter extends CustomPainter {
  const _MobileIconPainter({
    required this.kind,
    required this.color,
    required this.strokeWidth,
  });

  final MobileIconKind kind;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(scale, scale);
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color
      ..strokeWidth = strokeWidth;
    final Paint fill = Paint()
      ..style = PaintingStyle.fill
      ..color = color;

    switch (kind) {
      case MobileIconKind.chevronRight:
        canvas.drawPath(
          Path()
            ..moveTo(9.4, 4.9)
            ..lineTo(16.1, 12)
            ..lineTo(9.4, 19.1),
          stroke,
        );
      case MobileIconKind.chevronDown:
        canvas.drawPath(
          Path()
            ..moveTo(4.9, 9.4)
            ..lineTo(12, 16.1)
            ..lineTo(19.1, 9.4),
          stroke,
        );
      case MobileIconKind.moreVertical:
        for (final double y in <double>[4.9, 12, 19.1]) {
          canvas.drawCircle(Offset(12, y), 1.45, fill);
        }
      case MobileIconKind.close:
        canvas.drawPath(
          Path()
            ..moveTo(6.2, 6.2)
            ..lineTo(17.8, 17.8),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(17.8, 6.2)
            ..lineTo(6.2, 17.8),
          stroke,
        );
      case MobileIconKind.plus:
        canvas.drawPath(
          Path()
            ..moveTo(12, 5.2)
            ..lineTo(12, 18.8),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(5.2, 12)
            ..lineTo(18.8, 12),
          stroke,
        );
      case MobileIconKind.fileTransfer:
        canvas.drawPath(
          Path()
            ..moveTo(12, 3.9)
            ..lineTo(12, 14.2),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(8.4, 10.8)
            ..lineTo(12, 14.4)
            ..lineTo(15.6, 10.8),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4.6, 14.6)
            ..lineTo(4.6, 18.3)
            ..quadraticBezierTo(4.6, 20.1, 6.4, 20.1)
            ..lineTo(17.6, 20.1)
            ..quadraticBezierTo(19.4, 20.1, 19.4, 18.3)
            ..lineTo(19.4, 14.6),
          stroke,
        );
      case MobileIconKind.play:
        canvas.drawCircle(const Offset(12, 12), 7.7, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(10.3, 8.2)
            ..lineTo(16.2, 12)
            ..lineTo(10.3, 15.8)
            ..close(),
          stroke,
        );
      case MobileIconKind.terminal:
        canvas.drawRRect(
          RRect.fromLTRBR(3.4, 5.1, 20.6, 18.9, const Radius.circular(2.6)),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(7.2, 10.1)
            ..lineTo(9.9, 12.6)
            ..lineTo(7.2, 15.1),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(12.4, 15.1)
            ..lineTo(16.7, 15.1),
          stroke,
        );
      case MobileIconKind.power:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 13.1), radius: 7.3),
          -math.pi / 2 + 0.68,
          math.pi * 2 - 1.36,
          false,
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(12, 3.6)
            ..lineTo(12, 10.9),
          stroke,
        );
      case MobileIconKind.grid:
        for (final Offset topLeft in const <Offset>[
          Offset(4.2, 4.2),
          Offset(13.6, 4.2),
          Offset(4.2, 13.6),
          Offset(13.6, 13.6),
        ]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(topLeft.dx, topLeft.dy, 6.2, 6.2),
              const Radius.circular(1.9),
            ),
            stroke,
          );
        }
      case MobileIconKind.download:
        canvas.drawPath(
          Path()
            ..moveTo(12, 3.9)
            ..lineTo(12, 13.9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(8.4, 10.4)
            ..lineTo(12, 14)
            ..lineTo(15.6, 10.4),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4.8, 15.8)
            ..lineTo(4.8, 18.5)
            ..quadraticBezierTo(4.8, 20.2, 6.5, 20.2)
            ..lineTo(17.5, 20.2)
            ..quadraticBezierTo(19.2, 20.2, 19.2, 18.5)
            ..lineTo(19.2, 15.8),
          stroke,
        );
      case MobileIconKind.upload:
        canvas.drawPath(
          Path()
            ..moveTo(12, 20.1)
            ..lineTo(12, 7.9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(8.4, 11.4)
            ..lineTo(12, 7.8)
            ..lineTo(15.6, 11.4),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4.8, 8.6)
            ..lineTo(4.8, 5.6)
            ..quadraticBezierTo(4.8, 3.9, 6.5, 3.9)
            ..lineTo(17.5, 3.9)
            ..quadraticBezierTo(19.2, 3.9, 19.2, 5.6)
            ..lineTo(19.2, 8.6),
          stroke,
        );
      case MobileIconKind.folder:
        canvas.drawPath(
          Path()
            ..moveTo(3.6, 7.7)
            ..quadraticBezierTo(3.6, 6.2, 5.1, 6.2)
            ..lineTo(9.2, 6.2)
            ..lineTo(11.2, 8.5)
            ..lineTo(18.9, 8.5)
            ..quadraticBezierTo(20.4, 8.5, 20.4, 10.0)
            ..lineTo(20.4, 17.3)
            ..quadraticBezierTo(20.4, 18.8, 18.9, 18.8)
            ..lineTo(5.1, 18.8)
            ..quadraticBezierTo(3.6, 18.8, 3.6, 17.3)
            ..close(),
          stroke,
        );
      case MobileIconKind.mail:
        canvas.drawRRect(
          RRect.fromLTRBR(3.4, 5.7, 20.6, 18.3, const Radius.circular(2.6)),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4.7, 7.3)
            ..lineTo(12, 13.0)
            ..lineTo(19.3, 7.3),
          stroke,
        );
      case MobileIconKind.help:
        canvas.drawCircle(const Offset(12, 12), 8.2, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(9.1, 9.3)
            ..quadraticBezierTo(9.5, 6.7, 12.1, 6.7)
            ..quadraticBezierTo(14.6, 6.7, 14.6, 9.2)
            ..quadraticBezierTo(14.6, 11.1, 12.3, 11.7)
            ..lineTo(12.3, 13.7),
          stroke,
        );
        canvas.drawCircle(const Offset(12.3, 16.7), 1.15, fill);
      case MobileIconKind.person:
        canvas.drawCircle(const Offset(12, 8.7), 3.35, fill);
        canvas.drawPath(
          Path()
            ..moveTo(4.9, 19.9)
            ..quadraticBezierTo(5.2, 14.5, 12, 14.5)
            ..quadraticBezierTo(18.8, 14.5, 19.1, 19.9)
            ..close(),
          fill,
        );
      case MobileIconKind.gear:
        // 齿轮＝外圈 + 8 根连到外圈的齿 + 内圈，比只有放射线更像齿轮（放射线会读成太阳）。
        canvas.drawCircle(const Offset(12, 12), 5.9, stroke);
        for (int i = 0; i < 8; i += 1) {
          final double angle = i * math.pi / 4;
          canvas.drawLine(
            Offset(12 + math.cos(angle) * 5.9, 12 + math.sin(angle) * 5.9),
            Offset(12 + math.cos(angle) * 8.3, 12 + math.sin(angle) * 8.3),
            stroke,
          );
        }
        canvas.drawCircle(const Offset(12, 12), 2.5, stroke);
      case MobileIconKind.keyboard:
        canvas.drawRRect(
          RRect.fromLTRBR(2.9, 6.2, 21.1, 17.4, const Radius.circular(2.4)),
          stroke,
        );
        for (final Offset dot in const <Offset>[
          Offset(6.2, 9.6),
          Offset(9.3, 9.6),
          Offset(12.4, 9.6),
          Offset(15.5, 9.6),
          Offset(18.4, 9.6),
          Offset(6.2, 12.6),
          Offset(9.3, 12.6),
          Offset(12.4, 12.6),
          Offset(15.5, 12.6),
          Offset(18.4, 12.6),
        ]) {
          canvas.drawCircle(dot, 0.85, fill);
        }
        canvas.drawLine(
          const Offset(8.6, 15.1),
          const Offset(15.4, 15.1),
          stroke,
        );
      case MobileIconKind.screenShare:
        canvas.drawRRect(
          RRect.fromLTRBR(3.2, 4.9, 20.8, 16.4, const Radius.circular(2.3)),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9.4, 19.6)
            ..lineTo(14.6, 19.6),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(12, 16.4)
            ..lineTo(12, 19.6),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(12, 13.5)
            ..lineTo(12, 8.2),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9.3, 10.8)
            ..lineTo(12, 8.1)
            ..lineTo(14.7, 10.8),
          stroke,
        );
      case MobileIconKind.photo:
        // 相框 + 太阳 + 山线：文件传输页「发送照片 & 视频」入口。
        canvas.drawRRect(
          RRect.fromLTRBR(3.6, 5.2, 20.4, 18.8, const Radius.circular(2.6)),
          stroke,
        );
        canvas.drawCircle(const Offset(8.9, 9.9), 1.55, fill);
        canvas.drawPath(
          Path()
            ..moveTo(4.9, 17.0)
            ..lineTo(9.8, 12.1)
            ..lineTo(13.0, 15.3)
            ..lineTo(15.2, 13.1)
            ..lineTo(19.1, 17.0),
          stroke,
        );
      case MobileIconKind.restart:
        // 圆形箭头：更多工具页「重启」入口。
        const double endAngle = math.pi * 0.32 + math.pi * 1.55;
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 12), radius: 7.2),
          math.pi * 0.32,
          math.pi * 1.55,
          false,
          stroke,
        );
        final double tipX = 12 + math.cos(endAngle) * 7.2;
        final double tipY = 12 + math.sin(endAngle) * 7.2;
        final double tanX = math.cos(endAngle + math.pi / 2);
        final double tanY = math.sin(endAngle + math.pi / 2);
        canvas.drawPath(
          Path()
            ..moveTo(
              tipX - tanX * 3.6 - tanY * 2.2,
              tipY - tanY * 3.6 + tanX * 2.2,
            )
            ..lineTo(tipX, tipY)
            ..lineTo(
              tipX - tanX * 3.6 + tanY * 2.2,
              tipY - tanY * 3.6 - tanX * 2.2,
            ),
          stroke,
        );
      case MobileIconKind.wakeOnLan:
        canvas.drawRRect(
          RRect.fromLTRBR(3.2, 5.0, 20.8, 16.8, const Radius.circular(2.3)),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9.2, 19.9)
            ..lineTo(14.8, 19.9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(12, 16.8)
            ..lineTo(12, 19.9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(13.1, 7.6)
            ..lineTo(9.3, 12.1)
            ..lineTo(11.7, 12.1)
            ..lineTo(10.9, 14.6)
            ..lineTo(14.7, 10.1)
            ..lineTo(12.3, 10.1)
            ..close(),
          fill,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MobileIconPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
