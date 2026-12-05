import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// toggle-tile / 连接开关（.lg-toggle-tile：min-height 82、padding 16 20、圆角 22）。
class LensToggleTile extends StatefulWidget {
  const LensToggleTile({
    super.key,
    required this.label,
    this.icon = LensGlyph.wifi,
    required this.checked,
    this.onChange,
    this.onLabel = '已连接',
    this.offLabel = '未连接',
    this.disabled = false,
    this.tokens,
  });

  final String label;
  final String icon;
  final bool checked;
  final ValueChanged<bool>? onChange;
  final String onLabel;
  final String offLabel;
  final bool disabled;
  final LensKitTokens? tokens;

  @override
  State<LensToggleTile> createState() => _LensToggleTileState();
}

class _LensToggleTileState extends State<LensToggleTile> {
  bool _localChecked = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _localChecked = widget.checked;
  }

  @override
  void didUpdateWidget(LensToggleTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checked != widget.checked) {
      _localChecked = widget.checked;
    }
  }

  bool get _enabled => !widget.disabled;

  void _toggle() {
    if (!_enabled) {
      return;
    }
    setState(() => _localChecked = !_localChecked);
    widget.onChange?.call(_localChecked);
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final Color ink = _localChecked ? t.pressedInk : t.text;
    return Opacity(
      opacity: _enabled ? 1 : 0.45,
      child: Semantics(
        container: true,
        enabled: _enabled,
        toggled: _localChecked,
        label: widget.label,
        child: FocusableActionDetector(
          enabled: _enabled,
          mouseCursor:
              _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (ActivateIntent intent) {
                _toggle();
                return null;
              },
            ),
          },
          onShowFocusHighlight: (bool value) =>
              setState(() => _focused = value),
          child: LensFocusRing(
            visible: _focused && _enabled,
            radius: LensKitTokens.radiusTile,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _enabled ? _toggle : null,
              child: AnimatedScale(
                scale: _localChecked ? 1 : 0.995,
                duration: LensKitTokens.fast,
                child: LensGlass(
                  tokens: t,
                  radius: LensKitTokens.radiusTile,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  minHeight: 82,
                  glow: _localChecked ? LensKitTokens.opticalGreen : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      LensOpticalIcon(widget.icon, size: 28, color: ink),
                      const SizedBox(width: 13),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              widget.label,
                              style: t.controlStyle.copyWith(
                                color: ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _localChecked ? widget.onLabel : widget.offLabel,
                              style: t.captionStyle.copyWith(
                                color: ink.withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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
