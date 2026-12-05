import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_tokens.dart';

/// tabs 的单个分段（content 为该分段的面板内容）。
class LensTabOption {
  const LensTabOption({
    required this.value,
    required this.label,
    this.content,
    this.disabled = false,
  });

  final String value;
  final String label;
  final Widget? content;
  final bool disabled;
}

/// tabs / 分段标签（.lg-segment-bar + .lg-segment-indicator + .lg-tab-panel）。
class LensTabs extends StatefulWidget {
  const LensTabs({
    super.key,
    required this.label,
    required this.options,
    this.value,
    this.onChange,
    this.disabled = false,
    this.panelMinHeight = 104,
    this.tokens,
  });

  final String label;
  final List<LensTabOption> options;
  final String? value;
  final ValueChanged<String>? onChange;
  final bool disabled;
  final double panelMinHeight;
  final LensKitTokens? tokens;

  @override
  State<LensTabs> createState() => _LensTabsState();
}

class _LensTabsState extends State<LensTabs> {
  String? _value;

  @override
  void initState() {
    super.initState();
    _value = widget.value;
  }

  @override
  void didUpdateWidget(LensTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value;
    }
  }

  String get _selectedValue {
    final String? current = _value;
    if (current != null &&
        widget.options.any(
          (LensTabOption o) => o.value == current && !o.disabled,
        )) {
      return current;
    }
    final Iterable<LensTabOption> enabled =
        widget.options.where((LensTabOption o) => !o.disabled);
    return enabled.isEmpty ? '' : enabled.first.value;
  }

  void _select(LensTabOption option) {
    if (widget.disabled || option.disabled) {
      return;
    }
    setState(() => _value = option.value);
    widget.onChange?.call(option.value);
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final int index = widget.options.indexWhere(
      (LensTabOption o) => o.value == _selectedValue,
    );
    final LensTabOption? active =
        index >= 0 && index < widget.options.length
            ? widget.options[index]
            : null;

    return Opacity(
      opacity: widget.disabled ? 0.45 : 1,
      child: Semantics(
        container: true,
        label: widget.label,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double width = constraints.maxWidth;
                final double inner = width - 8;
                final double optionWidth = widget.options.isEmpty
                    ? inner
                    : inner / widget.options.length;
                final double left = 4 + (index < 0 ? 0 : index * optionWidth);
                return SizedBox(
                  height: 52,
                  child: LensGlass(
                    tokens: t,
                    radius: LensKitTokens.radiusPill,
                    tint: _segmentTrackTint(t),
                    child: Stack(
                      children: <Widget>[
                        AnimatedPositioned(
                          duration: LensKitTokens.indicator,
                          curve: LensKitTokens.settle,
                          left: left,
                          top: 4,
                          width: optionWidth,
                          height: 44,
                          child: LensGlass(
                            tokens: t,
                            radius: LensKitTokens.radiusPill,
                            tint: _segmentIndicatorTint(t),
                            glow: LensKitTokens.opticalLight,
                            child: const SizedBox.expand(),
                          ),
                        ),
                        Row(
                          children: <Widget>[
                            for (final LensTabOption option in widget.options)
                              SizedBox(
                                width: optionWidth,
                                height: 52,
                                child: _SegmentOption(
                                  tokens: t,
                                  option: option,
                                  selected: option.value == _selectedValue,
                                  enabled: !widget.disabled,
                                  onTap: () => _select(option),
                                  fontSize: 13,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 22, 4, 4),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.panelMinHeight),
                child: active?.content ??
                    Text(
                      active == null ? '' : '分段内容 · ${active.label}',
                      style: t.controlStyle.copyWith(height: 1.8),
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _segmentTrackTint(LensKitTokens t) => t.brightness == Brightness.dark
    ? const Color(0x3352697D)
    : const Color(0x1452697D);

Color _segmentIndicatorTint(LensKitTokens t) => t.brightness == Brightness.dark
    ? const Color(0x4DFFFFFF)
    : const Color(0xB3FFFFFF);

class _SegmentOption extends StatefulWidget {
  const _SegmentOption({
    required this.tokens,
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.fontSize,
  });

  final LensKitTokens tokens;
  final LensTabOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final double fontSize;

  @override
  State<_SegmentOption> createState() => _SegmentOptionState();
}

class _SegmentOptionState extends State<_SegmentOption> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = widget.tokens;
    return FocusableActionDetector(
      enabled: widget.enabled && !widget.option.disabled,
      mouseCursor: widget.option.disabled
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (ActivateIntent intent) {
            widget.onTap();
            return null;
          },
        ),
      },
      onShowFocusHighlight: (bool value) => setState(() => _focused = value),
      child: LensFocusRing(
        visible: _focused,
        radius: LensKitTokens.radiusPill,
        child: Semantics(
          button: true,
          selected: widget.selected,
          label: widget.option.label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.option.disabled ? null : widget.onTap,
            child: Center(
              child: Opacity(
                opacity: widget.option.disabled
                    ? 0.45
                    : (widget.selected ? 1 : 0.7),
                child: Text(
                  widget.option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.controlStyle.copyWith(
                    fontSize: widget.fontSize,
                    fontWeight: widget.selected
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: t.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
