import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// choices 的单个选项（value 在组件内唯一）。
class LensChoiceOption {
  const LensChoiceOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final String value;
  final String label;
  final String? icon;
}

/// choices / 选项胶囊（.lg-choices + .lg-choice）：
/// 视觉 44px 高、padding 0 17、gap 7，按下时描边点亮并浮出 15px 勾。
class LensChoices extends StatefulWidget {
  const LensChoices({
    super.key,
    required this.label,
    required this.options,
    this.value = const <String>{},
    this.onChange,
    this.disabled = false,
    this.tokens,
  });

  final String label;
  final List<LensChoiceOption> options;
  final Set<String> value;
  final ValueChanged<Set<String>>? onChange;
  final bool disabled;
  final LensKitTokens? tokens;

  @override
  State<LensChoices> createState() => _LensChoicesState();
}

class _LensChoicesState extends State<LensChoices> {
  late Set<String> _value = <String>{...widget.value};

  @override
  void didUpdateWidget(LensChoices oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(oldWidget.value, widget.value)) {
      _value = <String>{...widget.value};
    }
  }

  void _toggle(String value) {
    if (widget.disabled) {
      return;
    }
    setState(() {
      if (_value.contains(value)) {
        _value.remove(value);
      } else {
        _value.add(value);
      }
    });
    widget.onChange?.call(<String>{..._value});
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    return Opacity(
      opacity: widget.disabled ? 0.45 : 1,
      child: Semantics(
        container: true,
        label: widget.label,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final LensChoiceOption option in widget.options)
              _ChoicePill(
                tokens: t,
                option: option,
                selected: _value.contains(option.value),
                enabled: !widget.disabled,
                onTap: () => _toggle(option.value),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChoicePill extends StatefulWidget {
  const _ChoicePill({
    required this.tokens,
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final LensKitTokens tokens;
  final LensChoiceOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_ChoicePill> createState() => _ChoicePillState();
}

class _ChoicePillState extends State<_ChoicePill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = widget.tokens;
    final Color optical = LensKitTokens.opticalGreen;
    final Color ink = widget.selected ? t.choicePressedText : t.text;
    return FocusableActionDetector(
      enabled: widget.enabled,
      mouseCursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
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
        visible: _focused && widget.enabled,
        radius: LensKitTokens.radiusPill,
        child: Semantics(
          button: true,
          selected: widget.selected,
          label: widget.option.label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.enabled ? widget.onTap : null,
            child: LensGlass(
              tokens: t,
              radius: LensKitTokens.radiusPill,
              minHeight: 44,
              padding: const EdgeInsets.symmetric(horizontal: 17),
              tint: widget.selected
                  ? Color.alphaBlend(
                      optical.withValues(alpha: 0.2),
                      t.surfaceFallback,
                    )
                  : null,
              borderColor:
                  widget.selected ? optical.withValues(alpha: 0.78) : null,
              glow: widget.selected ? optical : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedOpacity(
                    duration: LensKitTokens.fast,
                    opacity: widget.selected ? 1 : 0,
                    child: SizedBox(
                      width: 15,
                      height: 15,
                      child: LensIcon(
                        widget.option.icon ?? LensGlyph.check,
                        size: 15,
                        color: widget.selected ? optical : ink,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    widget.option.label,
                    style: t.controlStyle.copyWith(
                      color: ink,
                      fontWeight:
                          widget.selected ? FontWeight.w600 : FontWeight.w400,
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
