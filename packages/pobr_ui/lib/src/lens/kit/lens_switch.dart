import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// switch / 滑动开关。72x42 轨道 + 30px 拇指（.lg-switch）。
class LensSwitch extends StatefulWidget {
  const LensSwitch({
    super.key,
    required this.label,
    required this.checked,
    required this.onChange,
    this.disabled = false,
    this.showLabel = true,
    this.tokens,
  });

  final String label;
  final bool checked;
  final ValueChanged<bool> onChange;
  final bool disabled;
  final bool showLabel;
  final LensKitTokens? tokens;

  @override
  State<LensSwitch> createState() => _LensSwitchState();
}

class _LensSwitchState extends State<LensSwitch> {
  bool _localChecked = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _localChecked = widget.checked;
  }

  @override
  void didUpdateWidget(LensSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checked != widget.checked) {
      _localChecked = widget.checked;
    }
  }

  bool get _checked => _localChecked;
  bool get _enabled => !widget.disabled;

  void _toggle() {
    if (!_enabled) {
      return;
    }
    setState(() => _localChecked = !_localChecked);
    widget.onChange(_localChecked);
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final Color trackColor = _checked
        ? const Color(0xFF3B9A70)
        : (t.brightness == Brightness.dark
            ? const Color(0x668FA9BE)
            : const Color(0x606C8090));
    final Widget track = Semantics(
      container: true,
      enabled: _enabled,
      toggled: _checked,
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
        onShowFocusHighlight: (bool value) => setState(() => _focused = value),
        child: LensFocusRing(
          visible: _focused && _enabled,
          radius: LensKitTokens.radiusPill,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _enabled ? _toggle : null,
            child: SizedBox(
              width: 72,
              height: 42,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: AnimatedContainer(
                      duration: LensKitTokens.normal,
                      curve: LensKitTokens.spring,
                      decoration: BoxDecoration(
                        color: trackColor,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: t.shadowColor.withValues(alpha: 0.18),
                            offset: const Offset(0, 2),
                            blurRadius: 6,
                            spreadRadius: -2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: LensKitTokens.normal,
                    curve: LensKitTokens.spring,
                    left: _checked ? 36 : 6,
                    top: 6,
                    width: 30,
                    height: 30,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        shape: BoxShape.circle,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: t.shadowColor.withValues(alpha: 0.28),
                            offset: const Offset(0, 1),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                      child: Center(
                        child: AnimatedOpacity(
                          duration: LensKitTokens.fast,
                          opacity: _checked ? 1 : 0,
                          child: const LensIcon(
                            LensGlyph.check,
                            size: 16,
                            color: Color(0xFF286747),
                            strokeWidth: 2.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!widget.showLabel) {
      return Opacity(opacity: _enabled ? 1 : 0.45, child: track);
    }
    return Opacity(
      opacity: _enabled ? 1 : 0.45,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: Text(
              widget.label,
              style: t.controlStyle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          track,
        ],
      ),
    );
  }
}
