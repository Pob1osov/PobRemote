import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// 玻璃通知：标题 + 描述 + 右上角关闭按钮（36x36 圆形，圆角 26，内边距 22/52/22/24）。
class LensNotification extends StatefulWidget {
  const LensNotification({
    super.key,
    required this.title,
    this.description = '',
    this.onDismiss,
    this.dismissLabel = '关闭通知',
    this.tokens,
  });

  final String title;
  final String description;
  final VoidCallback? onDismiss;
  final String dismissLabel;
  final LensKitTokens? tokens;

  @override
  State<LensNotification> createState() => _LensNotificationState();
}

class _LensNotificationState extends State<LensNotification> {
  bool _visible = true;
  bool _hoverClose = false;

  void _dismiss() {
    if (!_visible) {
      return;
    }
    setState(() => _visible = false);
    widget.onDismiss?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) {
      return const SizedBox.shrink();
    }
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    return Stack(
      children: <Widget>[
        LensGlass(
          tokens: t,
          radius: LensKitTokens.radiusNotification,
          padding: const EdgeInsets.fromLTRB(24, 22, 52, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                widget.title,
                style: t.bodyStyle.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              if (widget.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    widget.description,
                    style: t.controlStyle.copyWith(color: t.muted, height: 1.6),
                  ),
                ),
            ],
          ),
        ),
        Positioned(
          top: 9,
          right: 9,
          child: Semantics(
            button: true,
            label: widget.dismissLabel,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hoverClose = true),
              onExit: (_) => setState(() => _hoverClose = false),
              child: GestureDetector(
                onTap: _dismiss,
                child: AnimatedContainer(
                  duration: LensKitTokens.fast,
                  curve: LensKitTokens.settle,
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _hoverClose ? t.menuHover : Colors.transparent,
                  ),
                  child: LensIcon(LensGlyph.close, size: 16, color: t.muted),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
