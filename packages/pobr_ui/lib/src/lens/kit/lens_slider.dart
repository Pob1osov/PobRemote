import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'lens_kit_tokens.dart';

/// slider / 光学滑杆（.lg-slider：标题 + 数值，42px 交互带，
/// 6px 轨道白→灰渐变，24px 玻璃拇指）。
class LensSlider extends StatefulWidget {
  const LensSlider({
    super.key,
    required this.label,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    required this.value,
    this.onChange,
    this.disabled = false,
    this.unit = '',
    this.tokens,
  });

  final String label;
  final double min;
  final double max;
  final double step;
  final double value;
  final ValueChanged<double>? onChange;
  final bool disabled;
  final String unit;
  final LensKitTokens? tokens;

  @override
  State<LensSlider> createState() => _LensSliderState();
}

class _LensSliderState extends State<LensSlider> {
  late double _value = _clamp(widget.value);

  double get _span {
    final double span = widget.max - widget.min;
    return span <= 0 ? 1 : span;
  }

  double _clamp(double raw) {
    final double lo = math.min(widget.min, widget.max);
    final double hi = math.max(widget.min, widget.max);
    return raw.clamp(lo, hi).toDouble();
  }

  double _quantize(double raw) {
    final double clamped = _clamp(raw);
    if (widget.step <= 0) {
      return clamped;
    }
    final double steps = ((clamped - widget.min) / widget.step).roundToDouble();
    return _clamp(widget.min + steps * widget.step);
  }

  double get _fraction => ((_value - widget.min) / _span).clamp(0.0, 1.0);

  String _format(double value) {
    if (widget.step >= 1) {
      return value.round().toString();
    }
    return value.toStringAsFixed(widget.step >= 0.1 ? 1 : 2);
  }

  String get _valueText => widget.unit.isEmpty
      ? _format(_value)
      : '${_format(_value)} ${widget.unit}';

  void _setValue(double next) {
    if (widget.disabled) {
      return;
    }
    final double quantized = _quantize(next);
    if ((quantized - _value).abs() < 1e-9) {
      return;
    }
    setState(() => _value = quantized);
    widget.onChange?.call(quantized);
  }

  void _setFromDx(double dx, double width) {
    const double thumb = 24;
    final double usable = math.max(1, width - thumb);
    final double clampedDx = (dx - thumb / 2).clamp(0.0, usable);
    _setValue(widget.min + (clampedDx / usable) * _span);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _setValue(_value + widget.step);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _setValue(_value - widget.step);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.home) {
      _setValue(widget.min);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.end) {
      _setValue(widget.max);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void didUpdateWidget(LensSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = _clamp(widget.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    return Opacity(
      opacity: widget.disabled ? 0.45 : 1,
      child: Semantics(
        slider: true,
        label: widget.label,
        value: _valueText,
        increasedValue: _format(_quantize(_value + widget.step)),
        decreasedValue: _format(_quantize(_value - widget.step)),
        onIncrease: () => _setValue(_value + widget.step),
        onDecrease: () => _setValue(_value - widget.step),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.label,
                    style: t.controlStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 20),
                Text(
                  _valueText,
                  style: t.controlStyle.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Focus(
              onKeyEvent: _onKey,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double width = constraints.maxWidth;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: widget.disabled
                        ? null
                        : (TapDownDetails d) =>
                            _setFromDx(d.localPosition.dx, width),
                    onHorizontalDragStart: widget.disabled
                        ? null
                        : (DragStartDetails d) =>
                            _setFromDx(d.localPosition.dx, width),
                    onHorizontalDragUpdate: widget.disabled
                        ? null
                        : (DragUpdateDetails d) =>
                            _setFromDx(d.localPosition.dx, width),
                    child: SizedBox(
                      height: 42,
                      child: CustomPaint(
                        painter: _SliderPainter(
                          tokens: t,
                          fraction: _fraction,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter({required this.tokens, required this.fraction});

  final LensKitTokens tokens;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final double centerY = size.height / 2;
    final Rect track = Rect.fromLTWH(
      0,
      centerY - 3,
      size.width,
      6,
    );
    final RRect trackRRect =
        RRect.fromRectAndRadius(track, const Radius.circular(6));
    canvas.drawRRect(
      trackRRect,
      Paint()..color = tokens.brightness == Brightness.dark
          ? const Color(0x33526F88)
          : const Color(0x33526F88),
    );
    final double split = (size.width * fraction).clamp(0.0, size.width);
    if (split > 0.5) {
      final Path fill = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(0, track.top, split, track.height),
            const Radius.circular(6),
          ),
        );
      canvas.drawPath(
        fill,
        Paint()
          ..shader = const LinearGradient(
            colors: <Color>[Color(0xCCFFFFFF), Color(0x99FFFFFF)],
          ).createShader(track),
      );
    }
    // inset 0 1px 0 #fff9 的高光边缘
    canvas.drawRRect(
      trackRRect.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = tokens.highlight.withValues(alpha: 0.5),
    );

    final double cx = 12 + (size.width - 24) * fraction;
    final Offset center = Offset(cx, centerY);
    canvas.drawCircle(
      center,
      _thumbRadius,
      Paint()..color = tokens.surfaceSolid,
    );
    canvas.drawCircle(
      center,
      _thumbRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = tokens.highlight.withValues(alpha: 0.75),
    );
    canvas.drawCircle(
      center,
      _thumbRadius - 3,
      Paint()..color = tokens.text.withValues(alpha: 0.08),
    );
    canvas.drawCircle(
      center,
      _thumbRadius + 6,
      Paint()
        ..color = tokens.accent.withValues(alpha: 0.08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  static const double _thumbRadius = 12;

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.tokens != tokens;
}
