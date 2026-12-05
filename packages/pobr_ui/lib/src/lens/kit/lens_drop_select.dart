import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// 凹槽吸附选项。
class LensDropOption {
  const LensDropOption({required this.value, required this.label, this.icon});

  final String value;
  final String label;
  final String? icon;
}

/// 凹槽吸附选择的两种形态。
enum LensDropSelectVariant { lens, capsule }

/// 凹槽吸附选择：拖动玻璃透镜吸附到最近凹槽；方向键可切换。
class LensDropSelect extends StatefulWidget {
  const LensDropSelect({
    super.key,
    required this.label,
    required this.options,
    this.value,
    this.variant = LensDropSelectVariant.lens,
    this.selectionColor,
    this.disabled = false,
    this.dragLabel = '拖动透镜选择',
    this.onChange,
    this.tokens,
  }) : assert(options.length >= 2 && options.length <= 6, '最多 6 个凹槽');

  final String label;
  final List<LensDropOption> options;
  final String? value;
  final LensDropSelectVariant variant;
  final Color? selectionColor;
  final bool disabled;
  final String dragLabel;
  final ValueChanged<String>? onChange;
  final LensKitTokens? tokens;

  @override
  State<LensDropSelect> createState() => _LensDropSelectState();
}

class _LensDropSelectState extends State<LensDropSelect> {
  late int _index = _initialIndex();
  bool _dragging = false;
  double? _dragX;

  int _initialIndex() {
    if (widget.value == null) {
      return 0;
    }
    final int found =
        widget.options.indexWhere((LensDropOption o) => o.value == widget.value);
    return found < 0 ? 0 : found;
  }

  @override
  void didUpdateWidget(covariant LensDropSelect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && widget.value != null) {
      final int found = widget.options
          .indexWhere((LensDropOption o) => o.value == widget.value);
      if (found >= 0 && found != _index) {
        setState(() => _index = found);
      }
    }
  }

  Color get _selection => widget.selectionColor ?? LensKitTokens.opticalGreen;

  void _select(int index) {
    if (widget.disabled || index == _index || index < 0) {
      return;
    }
    setState(() => _index = index);
    widget.onChange?.call(widget.options[index].value);
  }

  void _nudge(int delta) {
    _select((_index + delta).clamp(0, widget.options.length - 1));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || widget.disabled) {
      return KeyEventResult.ignored;
    }
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight) {
      _nudge(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _nudge(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _select(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      _select(widget.options.length - 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final bool capsule = widget.variant == LensDropSelectVariant.capsule;
    final double fieldHeight = capsule ? 108 : 164;
    return Semantics(
      container: true,
      label: widget.label,
      value: widget.options[_index].label,
      child: Opacity(
        opacity: widget.disabled ? 0.45 : 1,
        child: Focus(
          onKeyEvent: _onKey,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              final int count = widget.options.length;
              final double cell = width / count;
              final double selectorExtent = capsule ? 56 : 66;
              final double selectorWidth = capsule ? 108 : 66;
              final double selectorY = 44;
              final double? dragCenter = _dragX;
              return MouseRegion(
                cursor: widget.disabled
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.grab,
                child: Listener(
                  onPointerDown: (PointerDownEvent event) {
                    if (widget.disabled) {
                      return;
                    }
                    setState(() {
                      _dragging = true;
                      _dragX = event.localPosition.dx.clamp(0.0, width);
                    });
                  },
                  onPointerMove: (PointerMoveEvent event) {
                    if (!_dragging) {
                      return;
                    }
                    setState(() => _dragX =
                        event.localPosition.dx.clamp(0.0, width));
                  },
                  onPointerUp: (PointerUpEvent event) {
                    if (!_dragging) {
                      return;
                    }
                    final double x = event.localPosition.dx;
                    final int next = cell <= 0
                        ? 0
                        : (x / cell).floor().clamp(0, widget.options.length - 1);
                    setState(() {
                      _dragging = false;
                      _dragX = null;
                    });
                    _select(next);
                  },
                  onPointerCancel: (_) => setState(() {
                    _dragging = false;
                    _dragX = null;
                  }),
                  child: SizedBox(
                    height: fieldHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          top: selectorY,
                          left: 0,
                          right: 0,
                          child: Row(
                            children: <Widget>[
                              for (int i = 0; i < count; i++)
                                Expanded(
                                  child: _DropWell(
                                    option: widget.options[i],
                                    tokens: t,
                                    capsule: capsule,
                                    selected: _dragging
                                        ? _nearest(dragCenter, cell) == i
                                        : i == _index,
                                    selection: _selection,
                                    onTap: () => _select(i),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_dragging && dragCenter != null)
                          Positioned(
                            left: dragCenter - selectorWidth / 2,
                            top: selectorY,
                            width: selectorWidth,
                            height: selectorExtent,
                            child: IgnorePointer(
                              child: _DropSelector(
                                tokens: t,
                                selection: _selection,
                                icon: widget.options[_nearest(dragCenter, cell)]
                                    .icon,
                                capsule: capsule,
                              ),
                            ),
                          )
                        else
                          AnimatedPositioned(
                            duration: LensKitTokens.indicator,
                            curve: LensKitTokens.settle,
                            left: cell * (_index + 0.5) - selectorWidth / 2,
                            top: selectorY,
                            width: selectorWidth,
                            height: selectorExtent,
                            child: IgnorePointer(
                              child: _DropSelector(
                                tokens: t,
                                selection: _selection,
                                icon: widget.options[_index].icon,
                                capsule: capsule,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  int _nearest(double? x, double cell) {
    if (x == null || cell <= 0) {
      return _index;
    }
    return (x / cell).floor().clamp(0, widget.options.length - 1);
  }
}

class _DropWell extends StatelessWidget {
  const _DropWell({
    required this.option,
    required this.tokens,
    required this.capsule,
    required this.selected,
    required this.selection,
    required this.onTap,
  });

  final LensDropOption option;
  final LensKitTokens tokens;
  final bool capsule;
  final bool selected;
  final Color selection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color ink = selected ? tokens.selectedInk(selection) : tokens.wellIcon;
    final Widget well = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: LensKitTokens.fast,
          curve: LensKitTokens.settle,
          width: capsule ? 108 : 66,
          height: capsule ? 56 : 66,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: capsule ? BoxShape.rectangle : BoxShape.circle,
            borderRadius:
                capsule ? BorderRadius.circular(LensKitTokens.radiusPill) : null,
            color: selected
                ? selection.withValues(alpha: 0.16)
                : tokens.surfaceSolid.withValues(alpha: 0.12),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: tokens.wellShadowTop,
                blurRadius: 9,
                offset: const Offset(0, 5),
              ),
              BoxShadow(
                color: tokens.wellInnerHighlight,
                blurRadius: 2,
                offset: const Offset(0, -2),
              ),
              if (selected)
                BoxShadow(
                  color: selection.withValues(alpha: 0.35),
                  blurRadius: 12,
                  spreadRadius: -5,
                  offset: const Offset(0, 5),
                ),
            ],
            border: Border.all(
              color: selected ? tokens.highlight : tokens.glassBorder,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LensIcon(
                option.icon ?? LensGlyph.adjust,
                size: capsule ? 19 : 27,
                color: ink,
              ),
              if (capsule) ...<Widget>[
                const SizedBox(width: 8),
                Text(
                  option.label,
                  style: tokens.captionStyle.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (capsule) {
      return Center(child: well);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        well,
        const SizedBox(height: 14),
        SizedBox(
          height: 22,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedOpacity(
                duration: LensKitTokens.fast,
                opacity: selected ? 1 : 0,
                child: LensIcon(LensGlyph.check, size: 13, color: ink),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.captionStyle.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DropSelector extends StatelessWidget {
  const _DropSelector({
    required this.tokens,
    required this.selection,
    required this.icon,
    required this.capsule,
  });

  final LensKitTokens tokens;
  final Color selection;
  final String? icon;
  final bool capsule;

  @override
  Widget build(BuildContext context) {
    return LensGlass(
      tokens: tokens,
      radius: capsule ? LensKitTokens.radiusPill : LensKitTokens.radiusPill,
      blurSigma: 7,
      glow: selection.withValues(alpha: 0.45),
      borderColor: tokens.highlight,
      padding: EdgeInsets.zero,
      child: Center(
        child: LensIcon(
          icon ?? LensGlyph.check,
          size: capsule ? 19 : 27,
          color: tokens.selectedInk(selection),
        ),
      ),
    );
  }
}
