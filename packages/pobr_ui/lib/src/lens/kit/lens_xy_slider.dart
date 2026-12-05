import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// 二维滤镜滑块的两种形态。
enum LensXyVariant { point, lens }

/// 二维滤镜滑块：218 高渐变垫子 + 可拖动玻璃滑块 + 双轴读数与轴向输入。
class LensXySlider extends StatefulWidget {
  const LensXySlider({
    super.key,
    required this.label,
    this.xLabel = '暖度',
    this.yLabel = '色调',
    this.min = -100,
    this.max = 100,
    this.step = 1,
    required this.value,
    this.variant = LensXyVariant.point,
    this.magnification = 1.8,
    this.disabled = false,
    this.instruction,
    this.onChange,
    this.onCommit,
    this.tokens,
  });

  final String label;
  final String xLabel;
  final String yLabel;
  final double min;
  final double max;
  final double step;
  final Offset value;
  final LensXyVariant variant;
  final double magnification;
  final bool disabled;
  final String? instruction;
  final ValueChanged<Offset>? onChange;
  final ValueChanged<Offset>? onCommit;
  final LensKitTokens? tokens;

  @override
  State<LensXySlider> createState() => _LensXySliderState();
}

class _LensXySliderState extends State<LensXySlider> {
  late double _x = widget.value.dx;
  late double _y = widget.value.dy;
  late final Offset _initial = widget.value;
  bool _dragging = false;

  @override
  void didUpdateWidget(covariant LensXySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _x = widget.value.dx;
      _y = widget.value.dy;
    }
  }

  double _snap(double raw) {
    final double step = widget.step <= 0 ? 1 : widget.step;
    final double snapped =
        (raw / step).round() * step;
    final double bounded = snapped.clamp(widget.min, widget.max);
    return step >= 1 ? bounded.roundToDouble() : bounded;
  }

  double get _nx =>
      widget.max == widget.min ? 0.5 : (_x - widget.min) / (widget.max - widget.min);

  double get _ny =>
      widget.max == widget.min ? 0.5 : (_y - widget.min) / (widget.max - widget.min);

  void _apply(double x, double y, {bool commit = false}) {
    if (widget.disabled) {
      return;
    }
    final double nx = _snap(x);
    final double ny = _snap(y);
    if (nx == _x && ny == _y && !commit) {
      return;
    }
    setState(() {
      _x = nx;
      _y = ny;
    });
    widget.onChange?.call(Offset(nx, ny));
    if (commit) {
      widget.onCommit?.call(Offset(nx, ny));
    }
  }

  void _fromLocal(Offset local, Size size) {
    final double spanX = math.max(1, size.width - 80);
    final double spanY = math.max(1, size.height - 80);
    final double nx = ((local.dx - 40) / spanX).clamp(0.0, 1.0);
    final double ny = 1 - ((local.dy - 40) / spanY).clamp(0.0, 1.0);
    _apply(widget.min + nx * (widget.max - widget.min),
        widget.min + ny * (widget.max - widget.min));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || widget.disabled) {
      return KeyEventResult.ignored;
    }
    final double step =
        event.logicalKey == LogicalKeyboardKey.shiftLeft ||
                HardwareKeyboard.instance.isShiftPressed
            ? widget.step * 10
            : widget.step;
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      _apply(_x - step, _y, commit: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _apply(_x + step, _y, commit: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _apply(_x, _y + step, commit: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _apply(_x, _y - step, commit: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _apply(_initial.dx, _initial.dy, commit: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      _apply(widget.max, widget.max, commit: true);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String _readout(String name, double value) {
    final String signed = value > 0 ? '+${value.round()}' : '${value.round()}';
    return '$name $signed';
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    return Semantics(
      container: true,
      label: widget.label,
      value: '${_readout(widget.xLabel, _x)} · ${_readout(widget.yLabel, _y)}',
      child: Opacity(
        opacity: widget.disabled ? 0.5 : 1,
        child: Focus(
          onKeyEvent: _onKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  const double padHeight = 218;
                  final double width = constraints.maxWidth;
                  final double thumbExtent =
                      widget.variant == LensXyVariant.lens ? 74 : 28;
                  final double tx = 40 + (width - 80) * _nx;
                  final double ty = 40 + (padHeight - 80) * (1 - _ny);
                  return MouseRegion(
                    cursor: widget.disabled
                        ? SystemMouseCursors.basic
                        : SystemMouseCursors.precise,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (TapDownDetails details) {
                        _fromLocal(details.localPosition,
                            Size(width, padHeight));
                        widget.onCommit?.call(Offset(_x, _y));
                      },
                      onPanStart: (_) => setState(() => _dragging = true),
                      onPanUpdate: (DragUpdateDetails details) =>
                          _fromLocal(details.localPosition,
                              Size(width, padHeight)),
                      onPanEnd: (_) {
                        setState(() => _dragging = false);
                        widget.onCommit?.call(Offset(_x, _y));
                      },
                      onPanCancel: () => setState(() => _dragging = false),
                      child: SizedBox(
                        height: padHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            const Positioned.fill(
                              child: ClipRRect(
                                borderRadius: BorderRadius.all(
                                    Radius.circular(24)),
                                child: CustomPaint(painter: _XyPadPainter()),
                              ),
                            ),
                            Positioned(
                              left: tx - thumbExtent / 2,
                              top: ty - thumbExtent / 2,
                              child: _XyThumb(
                                tokens: t,
                                variant: widget.variant,
                                active: _dragging,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                '${_readout(widget.xLabel, _x)} · ${_readout(widget.yLabel, _y)}',
                textAlign: TextAlign.center,
                style: t.captionStyle.copyWith(
                  color: t.text,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _AxisField(
                      label: widget.xLabel,
                      value: _x.roundToDouble(),
                      fraction: _nx,
                      tokens: t,
                      enabled: !widget.disabled,
                      onChanged: (double fraction) => _apply(
                        widget.min + fraction * (widget.max - widget.min),
                        _y,
                      ),
                      onCommit: () => widget.onCommit?.call(Offset(_x, _y)),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: _AxisField(
                      label: widget.yLabel,
                      value: _y.roundToDouble(),
                      fraction: _ny,
                      tokens: t,
                      enabled: !widget.disabled,
                      onChanged: (double fraction) => _apply(
                        _x,
                        widget.min + fraction * (widget.max - widget.min),
                      ),
                      onCommit: () => widget.onCommit?.call(Offset(_x, _y)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.instruction != null && widget.instruction!.isNotEmpty)
                Text(
                  widget.instruction!,
                  style: t.captionStyle.copyWith(color: t.muted, height: 1.6),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _XyThumb extends StatelessWidget {
  const _XyThumb({
    required this.tokens,
    required this.variant,
    required this.active,
  });

  final LensKitTokens tokens;
  final LensXyVariant variant;
  final bool active;

  @override
  Widget build(BuildContext context) {
    if (variant == LensXyVariant.lens) {
      return AnimatedScale(
        scale: active ? 1.06 : 1,
        duration: LensKitTokens.fast,
        curve: LensKitTokens.spring,
        child: SizedBox(
          width: 74,
          height: 74,
          child: LensGlass(
            tokens: tokens,
            radius: LensKitTokens.radiusPill,
            borderColor: tokens.highlight,
            glow: tokens.accent.withValues(alpha: 0.25),
            child: const Center(
              child: LensIcon(
                LensGlyph.crosshair,
                size: 25,
                color: Color(0xFF25495A),
              ),
            ),
          ),
        ),
      );
    }
    return AnimatedScale(
      scale: active ? 1.12 : 1,
      duration: LensKitTokens.fast,
      curve: LensKitTokens.spring,
      child: Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xE8F4F8FC),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Color(0x40122E4C),
              blurRadius: 9,
              offset: Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: const LensIcon(LensGlyph.crosshair, size: 18, color: Color(0xFF25495A)),
      ),
    );
  }
}

class _AxisField extends StatelessWidget {
  const _AxisField({
    required this.label,
    required this.value,
    required this.fraction,
    required this.tokens,
    required this.enabled,
    required this.onChanged,
    required this.onCommit,
  });

  final String label;
  final double value;
  final double fraction;
  final LensKitTokens tokens;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final VoidCallback onCommit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          '$label ${value > 0 ? '+' : ''}${value.round()}',
          style: tokens.captionStyle.copyWith(
            color: tokens.muted,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (TapDownDetails details) {
                if (!enabled || width <= 0) {
                  return;
                }
                onChanged((details.localPosition.dx / width).clamp(0.0, 1.0));
                onCommit();
              },
              onHorizontalDragUpdate: (DragUpdateDetails details) {
                if (!enabled || width <= 0) {
                  return;
                }
                onChanged((details.localPosition.dx / width).clamp(0.0, 1.0));
              },
              onHorizontalDragEnd: (_) => onCommit(),
              child: SizedBox(
                height: 32,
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
                        color: tokens.accent.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Positioned(
                      left: (width * fraction) - 7,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.surfaceSolid,
                          border: Border.all(
                            color: tokens.accent.withValues(alpha: 0.7),
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _XyPadPainter extends CustomPainter {
  const _XyPadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[Color(0xFF86ACCF), Color(0xFFE7B17C)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[Color(0x00986A97), Color(0x90986A97)],
        ).createShader(rect),
    );
    final Paint grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x50FFFFFF);
    for (int i = 1; i < 8; i++) {
      final double x = size.width * i / 8;
      canvas.drawLine(Offset(x, 40), Offset(x, size.height - 40), grid);
    }
    for (int i = 1; i < 8; i++) {
      final double y = 40 + (size.height - 80) * i / 8;
      canvas.drawLine(Offset(40, y), Offset(size.width - 40, y), grid);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(40, 40, size.width - 40, size.height - 40),
        const Radius.circular(1),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x50FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _XyPadPainter oldDelegate) => false;
}
