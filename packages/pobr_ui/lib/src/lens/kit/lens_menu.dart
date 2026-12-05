import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_button.dart';
import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// 操作菜单的一个条目。
class LensMenuOption {
  const LensMenuOption({
    required this.value,
    required this.label,
    this.icon,
    this.disabled = false,
  });

  final String value;
  final String label;
  final String? icon;
  final bool disabled;
}

/// 操作菜单：触发按钮带 more 图标，浮层在下方 9px，最小宽 210，内边距 7，圆角 20。
class LensMenu extends StatefulWidget {
  const LensMenu({
    super.key,
    required this.label,
    required this.options,
    this.onAction,
    this.disabled = false,
    this.tokens,
  });

  final String label;
  final List<LensMenuOption> options;
  final ValueChanged<String>? onAction;
  final bool disabled;
  final LensKitTokens? tokens;

  @override
  State<LensMenu> createState() => _LensMenuState();
}

class _LensMenuState extends State<LensMenu> {
  final List<FocusNode> _nodes = <FocusNode>[];
  final FocusNode _triggerNode = FocusNode(debugLabel: 'lens-menu-trigger');
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  bool _open = false;
  int _focused = 0;

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < widget.options.length; i++) {
      _nodes.add(FocusNode(debugLabel: 'lens-menu-item-$i'));
    }
  }

  @override
  void dispose() {
    _triggerNode.dispose();
    for (final FocusNode node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _toggle() {
    if (widget.disabled) {
      return;
    }
    setState(() => _open = !_open);
    if (_open) {
      _portal.show();
      _moveFocus(0, open: true);
    } else {
      _portal.hide();
    }
  }

  void _close({bool returnFocus = true}) {
    if (!_open) {
      return;
    }
    setState(() => _open = false);
    _portal.hide();
    if (returnFocus) {
      _triggerNode.requestFocus();
    }
  }

  void _moveFocus(int delta, {bool open = false}) {
    if (widget.options.isEmpty) {
      return;
    }
    int next = _focused + delta;
    if (next < 0) {
      next = widget.options.length - 1;
    }
    if (next >= widget.options.length) {
      next = 0;
    }
    setState(() {
      _focused = next;
      _open = true;
    });
    _nodes[next].requestFocus();
  }

  void _select(LensMenuOption option) {
    if (option.disabled) {
      return;
    }
    _close();
    widget.onAction?.call(option.value);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final LogicalKeyboardKey key = event.logicalKey;
    if (_open && key == LogicalKeyboardKey.escape) {
      _close();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveFocus(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveFocus(-1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final Widget trigger = Focus(
      focusNode: _triggerNode,
      onKeyEvent: _onKey,
      child: LensButton(
        label: widget.label,
        icon: LensGlyph.more,
        disabled: widget.disabled,
        onPress: _toggle,
        tokens: t,
      ),
    );
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (BuildContext context) {
        return Positioned.fill(
          child: CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 9),
            child: Align(
              alignment: Alignment.topLeft,
              child: TapRegion(
                onTapOutside: (_) => _close(),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 210),
                  child: LensGlass(
                    tokens: t,
                    radius: LensKitTokens.radiusPopover,
                    padding: const EdgeInsets.all(7),
                    blurSigma: 18,
                    shadows: t.surfaceShadow,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (int i = 0; i < widget.options.length; i++)
                          _MenuRow(
                            option: widget.options[i],
                            tokens: t,
                            focusNode: _nodes[i],
                            focused: _focused == i,
                            onSelect: _select,
                            onKey: _onKey,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: CompositedTransformTarget(link: _link, child: trigger),
    );
  }
}

class _MenuRow extends StatefulWidget {
  const _MenuRow({
    required this.option,
    required this.tokens,
    required this.focusNode,
    required this.focused,
    required this.onSelect,
    required this.onKey,
  });

  final LensMenuOption option;
  final LensKitTokens tokens;
  final FocusNode focusNode;
  final bool focused;
  final ValueChanged<LensMenuOption> onSelect;
  final KeyEventResult Function(FocusNode, KeyEvent) onKey;

  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = widget.tokens;
    final bool disabled = widget.option.disabled;
    final bool lit = widget.focused || _hover;
    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: (FocusNode node, KeyEvent event) {
        final KeyEventResult result = widget.onKey(node, event);
        if (result == KeyEventResult.handled) {
          return result;
        }
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.space)) {
          widget.onSelect(widget.option);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: () => widget.onSelect(widget.option),
          child: Opacity(
            opacity: disabled ? 0.45 : 1,
            child: AnimatedContainer(
              duration: LensKitTokens.fast,
              curve: LensKitTokens.settle,
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: lit ? t.menuHover : Colors.transparent,
                borderRadius: BorderRadius.circular(LensKitTokens.radiusMenuItem),
              ),
              child: Row(
                children: <Widget>[
                  if (widget.option.icon != null) ...<Widget>[
                    LensIcon(widget.option.icon!, size: 20, color: t.text),
                    const SizedBox(width: 11),
                  ],
                  Text(widget.option.label, style: t.labelStyle.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
