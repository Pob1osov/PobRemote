import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';

/// 透镜卡片列表中的一张卡片。
class LensCardItem {
  const LensCardItem({
    required this.id,
    required this.label,
    this.description = '',
    this.title,
    this.icon,
    this.children = const <Widget>[],
  });

  final String id;
  final String label;
  final String description;
  final String? title;
  final String? icon;
  final List<Widget> children;
}

/// 透镜卡片列表：横向滚动 16:9 玻璃卡片，圆角 34，导航按钮在右下。
class LensCardList extends StatefulWidget {
  const LensCardList({
    super.key,
    required this.label,
    required this.items,
    this.previousLabel = '上一组',
    this.nextLabel = '下一组',
    this.emptyLabel = '暂无卡片',
    this.autoScroll = false,
    this.tokens,
  });

  final String label;
  final List<LensCardItem> items;
  final String previousLabel;
  final String nextLabel;
  final String emptyLabel;
  final bool autoScroll;
  final LensKitTokens? tokens;

  @override
  State<LensCardList> createState() => _LensCardListState();
}

class _LensCardListState extends State<LensCardList> {
  final ScrollController _controller = ScrollController();
  Timer? _timer;
  double _cardExtent = 432;
  double _maxScroll = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncBounds);
    _startAutoScroll();
  }

  @override
  void didUpdateWidget(covariant LensCardList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autoScroll != widget.autoScroll) {
      _stopAutoScroll();
      _startAutoScroll();
    }
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _controller.dispose();
    super.dispose();
  }

  void _syncBounds() {
    if (!_controller.hasClients) {
      return;
    }
    final double next = _controller.position.maxScrollExtent;
    if (next != _maxScroll) {
      setState(() => _maxScroll = next);
    }
  }

  void _startAutoScroll() {
    if (!widget.autoScroll || widget.items.length < 2) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_controller.hasClients) {
        return;
      }
      final double next = _controller.offset + _cardExtent + LensKitTokens.spaceLg;
      _controller.animateTo(
        next > _maxScroll ? 0 : next,
        duration: LensKitTokens.normal,
        curve: LensKitTokens.settle,
      );
    });
  }

  void _stopAutoScroll() {
    _timer?.cancel();
    _timer = null;
  }

  void _page(int direction) {
    if (!_controller.hasClients) {
      return;
    }
    final double target = (_controller.offset +
            direction * (_cardExtent + LensKitTokens.spaceLg))
        .clamp(0.0, _maxScroll);
    _controller.animateTo(
      target,
      duration: LensKitTokens.normal,
      curve: LensKitTokens.settle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        _cardExtent = math.min(432.0, math.max(160.0, constraints.maxWidth - 48));
        final double cardHeight = _cardExtent * 9 / 16;
        return Semantics(
          container: true,
          label: widget.label,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                  child: LensGlass(
                    tokens: t,
                    radius: LensKitTokens.radiusPanel,
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      widget.emptyLabel,
                      textAlign: TextAlign.center,
                      style: t.controlStyle.copyWith(color: t.muted),
                    ),
                  ),
                )
              else
                SingleChildScrollView(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (int i = 0; i < widget.items.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: LensKitTokens.spaceLg),
                        SizedBox(
                          width: _cardExtent,
                          height: cardHeight,
                          child: _LensCard(
                            item: widget.items[i],
                            tokens: t,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 2, 24, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    _CardNavButton(
                      label: widget.previousLabel,
                      icon: LensGlyph.search,
                      tokens: t,
                      onPress: _maxScroll <= 0 ? null : () => _page(-1),
                    ),
                    const SizedBox(width: 8),
                    _CardNavButton(
                      label: widget.nextLabel,
                      icon: LensGlyph.arrowRight,
                      tokens: t,
                      onPress: _maxScroll <= 0 ? null : () => _page(1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LensCard extends StatefulWidget {
  const _LensCard({required this.item, required this.tokens});

  final LensCardItem item;
  final LensKitTokens tokens;

  @override
  State<_LensCard> createState() => _LensCardState();
}

class _LensCardState extends State<_LensCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = widget.tokens;
    final LensCardItem item = widget.item;
    final String title = item.title ?? item.label;
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: LensGlass(
        tokens: t,
        radius: LensKitTokens.radiusCard,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        glow: _hover ? LensKitTokens.opticalGold.withValues(alpha: 0.18) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                children: <Widget>[
                  if (item.icon != null) ...<Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: LensIcon(item.icon!, size: 20, color: t.accent),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyStyle.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                            letterSpacing: -0.36,
                          ),
                        ),
                        if (item.description.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              item.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.captionStyle.copyWith(
                                color: t.muted,
                                height: 1.4,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (item.children.isNotEmpty) ...<Widget>[
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (int i = 0; i < item.children.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: 8),
                    item.children[i],
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CardNavButton extends StatefulWidget {
  const _CardNavButton({
    required this.label,
    required this.icon,
    required this.tokens,
    required this.onPress,
  });

  final String label;
  final String icon;
  final LensKitTokens tokens;
  final VoidCallback? onPress;

  @override
  State<_CardNavButton> createState() => _CardNavButtonState();
}

class _CardNavButtonState extends State<_CardNavButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = widget.tokens;
    final bool enabled = widget.onPress != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onPress,
          child: LensGlass(
            tokens: t,
            radius: LensKitTokens.radiusPill,
            minHeight: 36,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            tint: _hover && enabled
                ? t.accent.withValues(alpha: 0.06)
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                LensIcon(widget.icon, size: 15, color: t.text),
                const SizedBox(width: 7),
                Text(
                  widget.label,
                  style: t.captionStyle.copyWith(
                    color: t.text,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
