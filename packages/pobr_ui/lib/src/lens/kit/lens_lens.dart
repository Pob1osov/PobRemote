import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// 自由透镜：150x150、48 圆角，可拖动，松手弹回中心。
class LensLens extends StatefulWidget {
  const LensLens({
    super.key,
    required this.label,
    this.caption = '自由透镜',
    this.tokens,
  });

  final String label;
  final String caption;
  final LensKitTokens? tokens;

  @override
  State<LensLens> createState() => _LensLensState();
}

class _LensLensState extends State<LensLens> with SingleTickerProviderStateMixin {
  Offset _offset = Offset.zero;
  bool _dragging = false;
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: LensKitTokens.feedback);
  Animation<Offset>? _returning;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final Animation<Offset>? running = _returning;
      if (running != null) {
        setState(() => _offset = running.value);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _springBack() {
    _dragging = false;
    _returning = Tween<Offset>(begin: _offset, end: Offset.zero).animate(
      CurvedAnimation(parent: _controller, curve: LensKitTokens.spring),
    );
    _controller.forward(from: 0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    return Center(
      child: Semantics(
        container: true,
        label: widget.label,
        slider: true,
        value: '50%',
        child: MouseRegion(
          cursor: _dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
          child: GestureDetector(
            onPanStart: (_) {
              _controller.stop();
              setState(() => _dragging = true);
            },
            onPanUpdate: (DragUpdateDetails details) {
              setState(() => _offset += details.delta);
            },
            onPanEnd: (_) => _springBack(),
            onPanCancel: _springBack,
            child: AnimatedScale(
              scale: _dragging ? 1.03 : 1,
              duration: LensKitTokens.fast,
              curve: LensKitTokens.spring,
              child: Transform.translate(
                offset: _offset,
                child: SizedBox(
                  width: 150,
                  height: 150,
                  child: LensGlass(
                    tokens: t,
                    radius: LensKitTokens.radiusLensComponent,
                    blurSigma: 16,
                    glow: t.accent.withValues(alpha: 0.22),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        LensIcon(LensGlyph.drag, size: 26, color: t.text),
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            widget.caption,
                            textAlign: TextAlign.center,
                            style: t.labelStyle.copyWith(fontWeight: FontWeight.w600),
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
      ),
    );
  }
}
