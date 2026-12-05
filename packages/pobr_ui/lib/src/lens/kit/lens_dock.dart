import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// dock 的单个导航项。
class LensDockOption {
  const LensDockOption({
    required this.value,
    required this.label,
    required this.icon,
    this.disabled = false,
  });

  final String value;
  final String label;
  final String icon;
  final bool disabled;
}

/// dock / 浮动导航（.lg-dock .lg-segment-bar：圆角 27、选项 62 高、
/// 指示器 62 高圆角 23、图标 + 11px 文字）。
class LensDock extends StatefulWidget {
  const LensDock({
    super.key,
    required this.label,
    required this.options,
    this.value,
    this.onChange,
    this.disabled = false,
    this.tokens,
  });

  final String label;
  final List<LensDockOption> options;
  final String? value;
  final ValueChanged<String>? onChange;
  final bool disabled;
  final LensKitTokens? tokens;

  @override
  State<LensDock> createState() => _LensDockState();
}

class _LensDockState extends State<LensDock> {
  String? _value;

  @override
  void initState() {
    super.initState();
    _value = widget.value;
  }

  @override
  void didUpdateWidget(LensDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value;
    }
  }

  String get _selectedValue {
    final String? current = _value;
    if (current != null &&
        widget.options.any(
          (LensDockOption o) => o.value == current && !o.disabled,
        )) {
      return current;
    }
    final Iterable<LensDockOption> enabled =
        widget.options.where((LensDockOption o) => !o.disabled);
    return enabled.isEmpty ? '' : enabled.first.value;
  }

  void _select(LensDockOption option) {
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
      (LensDockOption o) => o.value == _selectedValue,
    );
    return Opacity(
      opacity: widget.disabled ? 0.45 : 1,
      child: Semantics(
        container: true,
        label: widget.label,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            final double inner = width - 8;
            final double optionWidth = widget.options.isEmpty
                ? inner
                : inner / widget.options.length;
            final double left = 4 + (index < 0 ? 0 : index * optionWidth);
            return SizedBox(
              height: 70,
              child: LensGlass(
                tokens: t,
                radius: LensKitTokens.radiusDock,
                tint: t.brightness == Brightness.dark
                    ? const Color(0x3352697D)
                    : const Color(0x1452697D),
                child: Stack(
                  children: <Widget>[
                    AnimatedPositioned(
                      duration: LensKitTokens.indicator,
                      curve: LensKitTokens.settle,
                      left: left,
                      top: 4,
                      width: optionWidth,
                      height: 62,
                      child: LensGlass(
                        tokens: t,
                        radius: LensKitTokens.radiusDockIndicator,
                        tint: t.brightness == Brightness.dark
                            ? const Color(0x4DFFFFFF)
                            : const Color(0xB3FFFFFF),
                        glow: LensKitTokens.opticalLight,
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        for (final LensDockOption option in widget.options)
                          SizedBox(
                            width: optionWidth,
                            height: 70,
                            child: _DockOption(
                              tokens: t,
                              option: option,
                              selected: option.value == _selectedValue,
                              enabled: !widget.disabled,
                              onTap: () => _select(option),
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
      ),
    );
  }
}

class _DockOption extends StatefulWidget {
  const _DockOption({
    required this.tokens,
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final LensKitTokens tokens;
  final LensDockOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_DockOption> createState() => _DockOptionState();
}

class _DockOptionState extends State<_DockOption> {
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
        radius: LensKitTokens.radiusDockIndicator,
        child: Semantics(
          button: true,
          selected: widget.selected,
          label: widget.option.label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.option.disabled ? null : widget.onTap,
            child: Opacity(
              opacity: widget.option.disabled
                  ? 0.45
                  : (widget.selected ? 1 : 0.7),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  LensOpticalIcon(
                    widget.option.icon,
                    size: 22,
                    color: widget.selected
                        ? t.text
                        : t.text.withValues(alpha: 0.88),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.captionStyle.copyWith(
                      fontSize: 11,
                      color: t.text,
                      fontWeight: widget.selected
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
