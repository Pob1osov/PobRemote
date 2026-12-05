import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_tokens.dart';

/// 柱状图的一根柱子。
class LensBarItem {
  const LensBarItem({
    required this.label,
    required this.value,
    this.color = LensKitTokens.opticalGreen,
  });

  final String label;
  final double value;
  final Color color;
}

/// 液体柱状图：行式布局，44 标签 / 弹性轨道 / 78 数值，条形 38 高。
class LensBarChart extends StatefulWidget {
  const LensBarChart({
    super.key,
    required this.label,
    required this.items,
    this.title,
    this.unit = '分钟',
    this.hint,
    this.onSelect,
    this.tokens,
  });

  final String label;
  final List<LensBarItem> items;
  final String? title;
  final String unit;
  final String? hint;
  final ValueChanged<int>? onSelect;
  final LensKitTokens? tokens;

  @override
  State<LensBarChart> createState() => _LensBarChartState();
}

class _LensBarChartState extends State<LensBarChart> {
  int _hover = -1;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final double max = widget.items.isEmpty
        ? 1
        : math.max(1, widget.items.map((LensBarItem i) => i.value).reduce(math.max));
    return Semantics(
      container: true,
      label: widget.label,
      child: LensGlass(
        tokens: t,
        radius: 16,
        padding: const EdgeInsets.fromLTRB(30, 30, 30, 16),
        tint: t.brightness == Brightness.light
            ? Colors.white.withValues(alpha: 0.55)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (widget.title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  widget.title!,
                  style: t.bodyStyle.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 24),
            for (int i = 0; i < widget.items.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => setState(() => _hover = i),
                  onExit: (_) => setState(() => _hover = -1),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onSelect?.call(i),
                    child: SizedBox(
                      height: 48,
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 44,
                            child: Text(
                              widget.items[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.captionStyle.copyWith(color: t.text),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Container(
                              height: _hover == i ? 38 : 34,
                              decoration: BoxDecoration(
                                color: t.glassBorder.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 3,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: LayoutBuilder(
                                  builder: (BuildContext context,
                                      BoxConstraints constraints) {
                                    final double fraction =
                                        (widget.items[i].value / max)
                                            .clamp(0.0, 1.0);
                                    return Align(
                                      alignment: Alignment.centerLeft,
                                      child: TweenAnimationBuilder<double>(
                                        tween:
                                            Tween<double>(begin: 0, end: fraction),
                                        duration: LensKitTokens.barFill,
                                        curve: LensKitTokens.settle,
                                        builder: (BuildContext context,
                                            double value, Widget? child) {
                                          return FractionallySizedBox(
                                            widthFactor: value == 0
                                                ? 0.01
                                                : value,
                                            child: child,
                                          );
                                        },
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: <Color>[
                                                Colors.white.withValues(alpha: 0.55),
                                                Colors.white.withValues(alpha: 0.0),
                                                Colors.white.withValues(alpha: 0.27),
                                                widget.items[i].color,
                                              ],
                                              stops: const <double>[
                                                0,
                                                0.4,
                                                0.87,
                                                1,
                                              ],
                                            ),
                                            boxShadow: <BoxShadow>[
                                              BoxShadow(
                                                color: widget.items[i].color
                                                    .withValues(alpha: 0.35),
                                                blurRadius: 10,
                                                spreadRadius: -5,
                                                offset: const Offset(0, 5),
                                              ),
                                            ],
                                          ),
                                          child: Align(
                                            alignment: Alignment.topLeft,
                                            child: FractionallySizedBox(
                                              widthFactor: 0.6,
                                              child: Container(
                                                margin: const EdgeInsets.only(
                                                    left: 7, top: 4),
                                                height: 3,
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.5),
                                                  borderRadius:
                                                      BorderRadius.circular(999),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 78,
                            child: Text(
                              '${widget.items[i].value.round()} ${widget.unit}',
                              textAlign: TextAlign.right,
                              style: t.captionStyle.copyWith(
                                color: t.text,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (widget.hint != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  widget.hint!,
                  style: t.captionStyle.copyWith(color: t.muted, height: 1.7),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
