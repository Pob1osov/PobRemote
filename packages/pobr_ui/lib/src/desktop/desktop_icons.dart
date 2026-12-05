import 'package:material_ui/material_ui.dart';

import '../hand_drawn_icons.dart';

/// 桌面端图标：全部图形都已并入共享的 [PobrGlyph]。
///
/// 这里只剩一层薄封装，让桌面页面用统一的 `PobrUiIcon` 名字与更细的默认描边
/// （1.7，接近 UU 的线性图标），与 [HandDrawnIcon] 的 2.4 描边区分层级。
class PobrUiIcon extends StatelessWidget {
  const PobrUiIcon(
    this.glyph, {
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth = 1.7,
    this.filled = false,
  });

  final PobrGlyph glyph;
  final double size;
  final Color? color;
  final double strokeWidth;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return HandDrawnIcon(
      glyph,
      size: size,
      color: color,
      strokeWidth: strokeWidth,
      filled: filled,
    );
  }
}
