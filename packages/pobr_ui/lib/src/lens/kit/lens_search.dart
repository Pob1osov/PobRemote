import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// 折射搜索框：胶囊 48 高，左侧搜索图标，输入即回调，有内容时出现清除按钮。
class LensSearch extends StatefulWidget {
  const LensSearch({
    super.key,
    required this.label,
    this.placeholder = '搜索',
    this.onChange,
    this.initialValue = '',
    this.disabled = false,
    this.tokens,
  });

  final String label;
  final String placeholder;
  final ValueChanged<String>? onChange;
  final String initialValue;
  final bool disabled;
  final LensKitTokens? tokens;

  @override
  State<LensSearch> createState() => _LensSearchState();
}

class _LensSearchState extends State<LensSearch> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialValue);
  final FocusNode _focusNode = FocusNode(debugLabel: 'lens-search');

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChange?.call('');
    setState(() {});
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    return Semantics(
      label: widget.label,
      textField: true,
      child: Opacity(
        opacity: widget.disabled ? 0.45 : 1,
        child: LensGlass(
          tokens: t,
          radius: LensKitTokens.radiusPill,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 19),
          child: Row(
            children: <Widget>[
              LensIcon(LensGlyph.search, size: 18, color: t.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    readOnly: widget.disabled,
                    maxLines: 1,
                    style: t.controlStyle.copyWith(color: t.text),
                    cursorColor: t.accent,
                    decoration: InputDecoration.collapsed(
                      hintText: widget.placeholder,
                      hintStyle: t.controlStyle.copyWith(
                        color: t.muted.withValues(alpha: 0.75),
                      ),
                    ),
                    onChanged: (String value) {
                      widget.onChange?.call(value);
                      setState(() {});
                    },
                  ),
                ),
              ),
              if (_controller.text.isNotEmpty)
                GestureDetector(
                  onTap: _clear,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: t.menuHover,
                      ),
                      child: LensIcon(LensGlyph.close, size: 14, color: t.muted),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
