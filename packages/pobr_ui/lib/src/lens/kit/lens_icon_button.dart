import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// icon-button / 图标按钮。48x48 圆形，pressed 时点亮光学色（.lg-icon-button）。
class LensIconButton extends StatefulWidget {
  const LensIconButton({
    super.key,
    required this.label,
    this.icon = LensGlyph.heart,
    this.pressed,
    this.onChange,
    this.onPress,
    this.disabled = false,
    this.tokens,
  });

  final String label;
  final String icon;

  /// null 表示纯动作按钮；非 null 时按切换按钮渲染（aria-pressed）。
  final bool? pressed;
  final ValueChanged<bool>? onChange;
  final VoidCallback? onPress;
  final bool disabled;
  final LensKitTokens? tokens;

  @override
  State<LensIconButton> createState() => _LensIconButtonState();
}

class _LensIconButtonState extends State<LensIconButton> {
  bool _localPressed = false;
  bool _hovered = false;
  bool _focused = false;

  bool get _enabled =>
      !widget.disabled && (widget.onPress != null || widget.onChange != null);

  bool get _pressed => widget.pressed ?? _localPressed;

  void _activate() {
    if (!_enabled) {
      return;
    }
    if (widget.pressed != null || widget.onChange != null) {
      final bool next = !_pressed;
      setState(() => _localPressed = next);
      widget.onChange?.call(next);
    }
    widget.onPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final Color ink = _pressed ? t.pressedInk : t.text;
    return LensFocusRing(
      visible: _focused && _enabled,
      radius: 48,
      child: Opacity(
        opacity: _enabled ? 1 : 0.45,
        child: Semantics(
          button: true,
          enabled: _enabled,
          toggled: widget.pressed == null && widget.onChange == null
              ? null
              : _pressed,
          label: widget.label,
          child: FocusableActionDetector(
            enabled: _enabled,
            mouseCursor: _enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            shortcuts: const <ShortcutActivator, Intent>{
              SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
              SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            },
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (ActivateIntent intent) {
                  _activate();
                  return null;
                },
              ),
            },
            onShowFocusHighlight: (bool value) =>
                setState(() => _focused = value),
            onShowHoverHighlight: (bool value) =>
                setState(() => _hovered = value),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _enabled ? _activate : null,
              child: LensGlass(
                tokens: t,
                radius: LensKitTokens.radiusPill,
                width: 48,
                height: 48,
                glow: _pressed
                    ? LensKitTokens.opticalGreen
                    : (_hovered ? LensKitTokens.opticalLight : null),
                child: Stack(
                  children: <Widget>[
                    Center(
                      child: LensOpticalIcon(
                        widget.icon,
                        size: 23,
                        color: ink,
                      ),
                    ),
                    if (_pressed)
                      const LensOpticRim(
                        color: LensKitTokens.opticalGreen,
                        radius: LensKitTokens.radiusPill,
                        intensity: 0.9,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
