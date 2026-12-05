import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// button / 玻璃按钮。对应 .lg-button（min-height 44px、padding 0 22、全圆角）。
enum LensButtonVariant { plain, success }

class LensButton extends StatefulWidget {
  const LensButton({
    super.key,
    required this.label,
    this.onPress,
    this.icon,
    this.variant = LensButtonVariant.plain,
    this.disabled = false,
    this.expand = false,
    this.tokens,
  });

  final String label;
  final VoidCallback? onPress;
  final String? icon;
  final LensButtonVariant variant;
  final bool disabled;
  final bool expand;
  final LensKitTokens? tokens;

  @override
  State<LensButton> createState() => _LensButtonState();
}

class _LensButtonState extends State<LensButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  bool get _enabled => !widget.disabled && widget.onPress != null;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final Color ink =
        widget.variant == LensButtonVariant.success ? t.success : t.text;
    final Widget content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (widget.icon != null) ...<Widget>[
          LensIcon(widget.icon!, size: 18, color: ink),
          const SizedBox(width: LensKitTokens.spaceSm),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.controlStyle.copyWith(
              color: ink,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );

    return LensFocusRing(
      visible: _focused && _enabled,
      radius: LensKitTokens.radiusPill,
      child: AnimatedScale(
        scale: _pressed && _enabled ? 0.97 : 1,
        duration: LensKitTokens.fast,
        curve: LensKitTokens.spring,
        child: Opacity(
          opacity: _enabled ? 1 : 0.45,
          child: Semantics(
            button: true,
            enabled: _enabled,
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
                    widget.onPress?.call();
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
                onTap: _enabled ? widget.onPress : null,
                onTapDown: _enabled
                    ? (TapDownDetails _) => setState(() => _pressed = true)
                    : null,
                onTapUp: _enabled
                    ? (TapUpDetails _) => setState(() => _pressed = false)
                    : null,
                onTapCancel: _enabled
                    ? () => setState(() => _pressed = false)
                    : null,
                child: LensGlass(
                  tokens: t,
                  radius: LensKitTokens.radiusPill,
                  minHeight: 44,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 8,
                  ),
                  width: widget.expand ? double.infinity : null,
                  tint: _hovered && _enabled
                      ? Color.alphaBlend(
                          Colors.white.withValues(alpha: 0.25),
                          t.surfaceFallback,
                        )
                      : null,
                  glow: widget.variant == LensButtonVariant.success
                      ? LensKitTokens.opticalGreen
                      : null,
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
