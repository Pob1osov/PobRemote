import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_tokens.dart';

/// 折线图上的一个数据点。
class LensLinePoint {
  const LensLinePoint({required this.label, required this.value});

  final String label;
  final double value;
}

/// 玻璃光导折线：面积 + 折线 + 悬停光点 + 日期轴 + 浏览滑杆。
class LensLineChart extends StatefulWidget {
  const LensLineChart({
    super.key,
    required this.label,
    required this.points,
    this.title,
    this.unit = '分钟',
    this.hint,
    this.onSelect,
    this.color,
    this.tokens,
  });

  final String label;
  final List<LensLinePoint> points;
  final String? title;
  final String unit;
  final String? hint;
  final ValueChanged<int>? onSelect;
  final Color? color;
  final LensKitTokens? tokens;

  @override
  State<LensLineChart> createState() => _LensLineChartState();
}

class _LensLineChartState extends State<LensLineChart> {
  int _active = 0;

  @override
  void initState() {
    super.initState();
    _active = widget.points.isEmpty ? -1 : 0;
  }

  void _pick(double dx, double width) {
    if (widget.points.length < 2 || width <= 64) {
      return;
    }
    final double span = width - 64;
    final int index =
        (((dx - 32) / span) * (widget.points.length - 1)).round().clamp(
              0,
              widget.points.length - 1,
            );
    if (index == _active) {
      return;
    }
    setState(() => _active = index);
    widget.onSelect?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final Color color = widget.color ?? LensKitTokens.chartLine;
    final LensLinePoint? active =
        _active >= 0 && _active < widget.points.length
            ? widget.points[_active]
            : null;
    return Semantics(
      container: true,
      label: widget.label,
      child: LensGlass(
        tokens: t,
        radius: 16,
        padding: const EdgeInsets.all(30),
        tint: t.brightness == Brightness.light
            ? Colors.white.withValues(alpha: 0.55)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (widget.title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 17),
                child: Text(
                  widget.title!,
                  style: t.bodyStyle.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            SizedBox(
              height: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  active == null
                      ? '暂无数据'
                      : '${active.label} / ${active.value.round()} ${widget.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyStyle.copyWith(
                    fontSize: 25,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.5,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 230,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return MouseRegion(
                    cursor: SystemMouseCursors.resizeLeftRight,
                    onHover: (PointerHoverEvent event) =>
                        _pick(event.localPosition.dx, constraints.maxWidth),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (TapDownDetails details) =>
                          _pick(details.localPosition.dx, constraints.maxWidth),
                      onHorizontalDragUpdate: (DragUpdateDetails details) =>
                          _pick(details.localPosition.dx, constraints.maxWidth),
                      child: CustomPaint(
                        size: Size(constraints.maxWidth, 230),
                        painter: _LinePainter(
                          points: widget.points,
                          active: _active,
                          color: color,
                          tokens: t,
                          unit: widget.unit,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (widget.points.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Text(widget.points.first.label,
                      style: t.captionStyle.copyWith(color: t.muted)),
                  const Spacer(),
                  Text(widget.points.last.label,
                      style: t.captionStyle.copyWith(color: t.muted)),
                ],
              ),
              const SizedBox(height: 10),
              _LineScrub(
                tokens: t,
                index: math.max(0, _active),
                count: widget.points.length,
                color: LensKitTokens.chartScrub,
                onChanged: (int index) {
                  setState(() => _active = index);
                  widget.onSelect?.call(index);
                },
              ),
            ],
            if (widget.hint != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  widget.hint!,
                  style: t.captionStyle.copyWith(color: t.muted, height: 1.75),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LineScrub extends StatelessWidget {
  const _LineScrub({
    required this.tokens,
    required this.index,
    required this.count,
    required this.color,
    required this.onChanged,
  });

  final LensKitTokens tokens;
  final int index;
  final int count;
  final Color color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final double fraction = count <= 1 ? 0 : index / (count - 1);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        void pick(double dx) {
          if (count <= 1 || width <= 0) {
            return;
          }
          onChanged((dx / width * (count - 1)).round().clamp(0, count - 1));
        }

        return MouseRegion(
          cursor: SystemMouseCursors.resizeLeftRight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (TapDownDetails details) => pick(details.localPosition.dx),
            onHorizontalDragUpdate: (DragUpdateDetails details) =>
                pick(details.localPosition.dx),
            child: SizedBox(
              height: 24,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: <Widget>[
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: tokens.glassBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Container(
                    height: 4,
                    width: width * fraction,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Positioned(
                    left: math.max(0, width * fraction - 8),
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tokens.surfaceSolid,
                        border: Border.all(color: color, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.points,
    required this.active,
    required this.color,
    required this.tokens,
    required this.unit,
  });

  final List<LensLinePoint> points;
  final int active;
  final Color color;
  final LensKitTokens tokens;
  final String unit;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint rules = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.12);
    for (int i = 1; i < 4; i++) {
      final double y = 20 + (204 - 20) * i / 4;
      canvas.drawLine(Offset(32, y), Offset(size.width - 32, y), rules);
    }
    if (points.isEmpty) {
      return;
    }
    final double max = math.max(
      60,
      (points.map((LensLinePoint p) => p.value).reduce(math.max) / 60).ceil() *
          60.0,
    );
    final double span = size.width - 64;
    double xAt(int index) => points.length == 1
        ? size.width / 2
        : 32 + span * index / (points.length - 1);
    double yAt(double value) => 204 - (value / max) * (230 - 52);
    final Path line = Path();
    for (int i = 0; i < points.length; i++) {
      final Offset point = Offset(xAt(i), yAt(points[i].value));
      if (i == 0) {
        line.moveTo(point.dx, point.dy);
      } else {
        line.lineTo(point.dx, point.dy);
      }
    }
    final Path area = Path.from(line)
      ..lineTo(xAt(points.length - 1), 204)
      ..lineTo(xAt(0), 204)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            LensKitTokens.chartArea.withValues(alpha: 0.42),
            LensKitTokens.chartArea.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTRB(0, 20, size.width, 204)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    if (active < 0 || active >= points.length) {
      return;
    }
    final Offset dot = Offset(xAt(active), yAt(points[active].value));
    _dashLine(canvas, Offset(dot.dx, math.min(204, dot.dy + 24)),
        const Offset(0, 0) + Offset(dot.dx, 204),
        Paint()
          ..strokeWidth = 1.4
          ..color = LensKitTokens.chartGuide);
    canvas.drawCircle(dot, 9, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawCircle(
      dot,
      6,
      Paint()..color = const Color(0xFFF7FFFB),
    );
    canvas.drawCircle(
      dot,
      6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
  }

  void _dashLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    const double dash = 4;
    const double gap = 5;
    final double total = (to - from).distance;
    if (total <= 0) {
      return;
    }
    final Offset unit = (to - from) / total;
    double offset = 0;
    while (offset < total) {
      final double end = math.min(offset + dash, total);
      canvas.drawLine(from + unit * offset, from + unit * end, paint);
      offset = end + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.active != active ||
        oldDelegate.color != color ||
        oldDelegate.tokens != tokens ||
        oldDelegate.unit != unit;
  }
}
