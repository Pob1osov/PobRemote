import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// stepper / 数值步进器（.lg-stepper：240px 内、44 高、38px 圆形按钮）。
class LensStepper extends StatefulWidget {
  const LensStepper({
    super.key,
    required this.label,
    this.min = 5,
    this.max = 60,
    this.step = 5,
    required this.value,
    this.unit = '',
    this.onChange,
    this.disabled = false,
    this.tokens,
  });

  final String label;
  final double min;
  final double max;
  final double step;
  final double value;
  final String unit;
  final ValueChanged<double>? onChange;
  final bool disabled;
  final LensKitTokens? tokens;

  @override
  State<LensStepper> createState() => _LensStepperState();
}

class _LensStepperState extends State<LensStepper> {
  late double _value = _clamp(widget.value);

  double _clamp(double raw) {
    final double lo = math.min(widget.min, widget.max);
    final double hi = math.max(widget.min, widget.max);
    return raw.clamp(lo, hi).toDouble();
  }

  bool get _canDecrease => _value > _clamp(widget.min) + 1e-9;
  bool get _canIncrease => _value < _clamp(widget.max) - 1e-9;

  String _format(double value) {
    if (widget.step >= 1) {
      return value.round().toString();
    }
    return value.toStringAsFixed(widget.step >= 0.1 ? 1 : 2);
  }

  void _bump(int direction) {
    if (widget.disabled) {
      return;
    }
    final double next = _clamp(_value + direction * widget.step);
    if ((next - _value).abs() < 1e-9) {
      return;
    }
    setState(() => _value = next);
    widget.onChange?.call(next);
  }

  @override
  void didUpdateWidget(LensStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = _clamp(widget.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final String valueText =
        '${_format(_value)}${widget.unit.isEmpty ? '' : ' ${widget.unit}'}';
    return Opacity(
      opacity: widget.disabled ? 0.45 : 1,
      child: Semantics(
        container: true,
        label: widget.label,
        value: valueText,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: LensGlass(
            tokens: t,
            radius: LensKitTokens.radiusPill,
            minHeight: 44,
            padding: const EdgeInsets.all(3),
            width: double.infinity,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                _StepButton(
                  icon: LensGlyph.minus,
                  label: '减少',
                  enabled: !widget.disabled && _canDecrease,
                  onTap: () => _bump(-1),
                ),
                Expanded(
                  child: Text(
                    valueText,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.controlStyle.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ),
                _StepButton(
                  icon: LensGlyph.plus,
                  label: '增加',
                  enabled: !widget.disabled && _canIncrease,
                  onTap: () => _bump(1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context);
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      child: MouseRegion(
        cursor:
            widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (PointerEnterEvent _) => setState(() => _hovered = true),
        onExit: (PointerExitEvent _) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? widget.onTap : null,
          child: AnimatedContainer(
            duration: LensKitTokens.fast,
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _hovered && widget.enabled
                  ? Colors.white.withValues(alpha: 0.19)
                  : Colors.transparent,
            ),
            child: Center(
              child: LensIcon(
                widget.icon,
                size: 18,
                color: widget.enabled
                    ? t.text
                    : t.text.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
