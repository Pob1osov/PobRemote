import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_tokens.dart';

/// 弹性面板的按压反馈模式。
enum LensPanelMotion { none, press, tether }

/// 弹性面板：玻璃面 24 内边距 / 34 圆角，可带按压回弹。
class LensPanel extends StatefulWidget {
  const LensPanel({
    super.key,
    required this.label,
    this.child,
    this.children = const <Widget>[],
    this.motion = LensPanelMotion.press,
    this.padding = const EdgeInsets.all(24),
    this.minHeight,
    this.tokens,
  });

  final String label;
  final Widget? child;
  final List<Widget> children;
  final LensPanelMotion motion;
  final EdgeInsetsGeometry padding;
  final double? minHeight;
  final LensKitTokens? tokens;

  @override
  State<LensPanel> createState() => _LensPanelState();
}

class _LensPanelState extends State<LensPanel> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.motion == LensPanelMotion.none || _pressed == value) {
      return;
    }
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final List<Widget> stacked = <Widget>[
      if (widget.child != null) widget.child!,
      for (final Widget child in widget.children) child,
    ];
    final Widget content = stacked.length == 1
        ? stacked.single
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (int i = 0; i < stacked.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: LensKitTokens.spaceMd),
                stacked[i],
              ],
            ],
          );
    final double targetScale = widget.motion == LensPanelMotion.press
        ? (_pressed ? 0.985 : 1.0)
        : (_pressed ? 0.995 : 1.0);
    return Semantics(
      container: true,
      label: widget.label,
      child: MouseRegion(
        cursor: widget.motion == LensPanelMotion.none
            ? MouseCursor.defer
            : SystemMouseCursors.grab,
        child: Listener(
          onPointerDown: (_) => _setPressed(true),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: AnimatedScale(
            scale: targetScale,
            duration: LensKitTokens.feedback,
            curve: LensKitTokens.spring,
            child: LensGlass(
              tokens: t,
              radius: LensKitTokens.radiusPanel,
              padding: widget.padding,
              minHeight: widget.minHeight,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
