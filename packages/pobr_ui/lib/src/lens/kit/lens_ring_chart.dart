import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_kit_tokens.dart';

/// 环图的一段。
class LensRingSegment {
  const LensRingSegment({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

/// 彩色玻璃环图：环形分段 + 中心总计 + 图例按钮。
class LensRingChart extends StatefulWidget {
  const LensRingChart({
    super.key,
    required this.label,
    required this.segments,
    this.title,
    this.unit = '分钟',
    this.hint,
    this.selected,
    this.onSelect,
    this.tokens,
  });

  final String label;
  final List<LensRingSegment> segments;
  final String? title;
  final String unit;
  final String? hint;
  final int? selected;
  final ValueChanged<int>? onSelect;
  final LensKitTokens? tokens;

  @override
  State<LensRingChart> createState() => _LensRingChartState();
}

class _LensRingChartState extends State<LensRingChart> {
  int _index = -1;
  int _hover = -1;

  @override
  void initState() {
    super.initState();
    _index = widget.selected ?? -1;
  }

  double get _total => widget.segments
      .fold<double>(0, (double sum, LensRingSegment s) => sum + s.value);

  void _select(int index) {
    setState(() => _index = _index == index ? -1 : index);
    widget.onSelect?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final int lit = _hover >= 0 ? _hover : _index;
    return Semantics(
      container: true,
      label: widget.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (widget.title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                widget.title!,
                style: t.bodyStyle.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (
                          BuildContext context,
                          BoxConstraints constraints,
                        ) {
                          final Size box = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onHover: (PointerHoverEvent event) {
                              final int hit = _hit(event.localPosition, box);
                              if (hit != _hover) {
                                setState(() => _hover = hit);
                              }
                            },
                            onExit: (_) => setState(() => _hover = -1),
                            child: GestureDetector(
                              onTapDown: (TapDownDetails details) {
                                final int hit = _hit(details.localPosition, box);
                                if (hit >= 0) {
                                  _select(hit);
                                }
                              },
                              child: CustomPaint(
                                painter: _RingPainter(
                                  segments: widget.segments,
                                  total: _total,
                                  lit: lit,
                                  tokens: t,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    IgnorePointer(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            _total.round().toString(),
                            style: t.bodyStyle.copyWith(
                              fontSize: 34,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.85,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                              shadows: <Shadow>[
                                Shadow(
                                  color: t.highlight,
                                  blurRadius: 2,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            widget.unit,
                            style: t.captionStyle.copyWith(color: t.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < widget.segments.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3.5),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hover = i),
                onExit: (_) => setState(() => _hover = -1),
                child: GestureDetector(
                  onTap: () => _select(i),
                  child: AnimatedContainer(
                    duration: LensKitTokens.fast,
                    curve: LensKitTokens.settle,
                    constraints: const BoxConstraints(minHeight: 42),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: i == _index
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[
                                Colors.white.withValues(alpha: 0.5),
                                widget.segments[i].color.withValues(alpha: 0.25),
                                Colors.white.withValues(alpha: 0.14),
                              ],
                            )
                          : null,
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.segments[i].color,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            widget.segments[i].label,
                            style: t.controlStyle.copyWith(color: t.text),
                          ),
                        ),
                        Text(
                          _total <= 0
                              ? '0%'
                              : '${(widget.segments[i].value / _total * 100).round()}%',
                          style: t.captionStyle.copyWith(
                            color: t.muted,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 58,
                          child: Text(
                            widget.segments[i].value.round().toString(),
                            textAlign: TextAlign.right,
                            style: t.captionStyle.copyWith(
                              color: t.text,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (widget.hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                widget.hint!,
                style: t.captionStyle.copyWith(color: t.muted, height: 1.7),
              ),
            ),
        ],
      ),
    );
  }

  int _hit(Offset local, Size box) {
    if (widget.segments.isEmpty || _total <= 0 || box.width <= 0) {
      return -1;
    }
    final double side = math.min(box.width, box.height);
    final double scale = side / 240;
    final Offset v = local - Offset(box.width / 2, box.height / 2);
    final double distance = v.distance;
    if (distance < 65 * scale || distance > 98 * scale) {
      return -1;
    }
    double angle = math.atan2(v.dy, v.dx) + math.pi / 2;
    if (angle < 0) {
      angle += math.pi * 2;
    }
    double cursor = 0;
    for (int i = 0; i < widget.segments.length; i++) {
      cursor += widget.segments[i].value / _total * math.pi * 2;
      if (angle <= cursor) {
        return i;
      }
    }
    return widget.segments.length - 1;
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.segments,
    required this.total,
    required this.lit,
    required this.tokens,
  });

  final List<LensRingSegment> segments;
  final double total;
  final int lit;
  final LensKitTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    if (segments.isEmpty || total <= 0) {
      return;
    }
    final double side = math.min(size.width, size.height);
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double scale = side / 240;
    final Rect rect = Rect.fromCircle(center: center, radius: 81.5 * scale);
    double start = -math.pi / 2;
    for (int i = 0; i < segments.length; i++) {
      final double sweep = segments[i].value / total * math.pi * 2;
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 25 * scale
        ..color = segments[i].color.withValues(
          alpha: lit < 0 || lit == i ? 1 : 0.55,
        );
      if (lit == i) {
        canvas.drawArc(
          rect,
          start,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 29 * scale
            ..color = segments[i].color.withValues(alpha: 0.28),
        );
      }
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.total != total ||
        oldDelegate.lit != lit ||
        oldDelegate.tokens != tokens;
  }
}
