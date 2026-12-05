import 'package:material_ui/material_ui.dart';

import '../hand_drawn_icons.dart';
import '../liquid_glass.dart';
import '../smooth_rrect.dart';
import '../theme.dart';
import 'desktop_icons.dart';
import 'desktop_sections.dart';

/// Windows 左侧栏：对齐原版远控的可折叠分组栏。
///
/// 结构（自上而下）：
/// 1. 品牌行：logo + 「PobR」
/// 2. 分组「我的设备」（可折叠）：当前设备行（本机名，选中高亮）+「全部设备」行
/// 3. 分组「收藏设备」：单独一行
/// 4. 底部「设置」行
///
/// 背景沿用现有液态玻璃（[LiquidGlass]），不使用 Android 端的悬浮 Dock。
class PobrDesktopSidebar extends StatefulWidget {
  const PobrDesktopSidebar({
    super.key,
    required this.section,
    required this.onSelected,
    required this.localDeviceName,
    this.width = 276,
    this.initiallyExpanded = true,
  });

  /// 当前选中的页面。
  final PobrDesktopSection section;

  /// 点击某个页面/分组的回调。
  final ValueChanged<PobrDesktopSection> onSelected;

  /// 当前设备名（本机名），显示在「我的设备」分组下。
  final String localDeviceName;

  /// 侧栏宽度；UU 参考宽约 302，这里取略窄的 276 给内容区更多空间。
  final double width;

  /// 「我的设备」分组初始是否展开。
  final bool initiallyExpanded;

  @override
  State<PobrDesktopSidebar> createState() => _PobrDesktopSidebarState();
}

class _PobrDesktopSidebarState extends State<PobrDesktopSidebar> {
  late bool _expanded = widget.initiallyExpanded;

  void _toggleExpanded() {
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final bool dark = palette.isDark;
    return LiquidGlass.flat(
      width: widget.width,
      height: double.infinity,
      borderRadius: smoothBorderRadius(0),
      tint: dark ? const Color(0xFF07181A) : const Color(0xFFFFFFFF),
      opacity: dark ? 0.46 : 0.62,
      blur: 18,
      saturation: 1.2,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _BrandRow(palette: palette),
            const SizedBox(height: 14),
            _GroupHeader(
              key: const ValueKey<String>('pobr-sidebar-group-my-devices'),
              label: PobrSidebarLabels.myDevices,
              expanded: _expanded,
              onTap: _toggleExpanded,
              palette: palette,
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _SidebarRow(
                          key: const ValueKey<String>('pobr-sidebar-devices'),
                          label: widget.localDeviceName,
                          lead: const _GlyphLead(PobrGlyph.monitor),
                          selected:
                              widget.section == PobrDesktopSection.devices,
                          indent: 18,
                          palette: palette,
                          onTap: () => widget
                              .onSelected(PobrDesktopSection.devices),
                        ),
                        _SidebarRow(
                          key: const ValueKey<String>('pobr-sidebar-all-devices'),
                          label: PobrSidebarLabels.allDevices,
                          lead: _UiGlyphLead(
                            PobrGlyph.grid,
                            color: PobrColors.primaryDeep,
                          ),
                          selected:
                              widget.section == PobrDesktopSection.allDevices,
                          indent: 18,
                          palette: palette,
                          onTap: () => widget
                              .onSelected(PobrDesktopSection.allDevices),
                        ),
                      ],
                    )
                  : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 6),
            _GroupHeader(
              key: const ValueKey<String>('pobr-sidebar-group-favorites'),
              label: PobrSidebarLabels.favorites,
              expanded: true,
              showChevron: false,
              iconOnly: false,
              onTap: () => widget.onSelected(PobrDesktopSection.favorites),
              palette: palette,
              selected: widget.section == PobrDesktopSection.favorites,
              lead: _UiGlyphLead(
                PobrGlyph.star,
                color: PobrColors.primaryDeep,
                filled: true,
              ),
            ),
            const Spacer(),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              color: palette.glassBorderTop.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 6),
            _SidebarRow(
              key: const ValueKey<String>('pobr-sidebar-settings'),
              label: PobrSidebarLabels.settings,
              lead: const _GlyphLead(PobrGlyph.gear, size: 17),
              selected: widget.section == PobrDesktopSection.settings,
              indent: 6,
              palette: palette,
              onTap: () => widget.onSelected(PobrDesktopSection.settings),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

/// 顶部品牌行：logo 方块 + 产品名。
class _BrandRow extends StatelessWidget {
  const _BrandRow({required this.palette});

  final PobrPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Row(
        children: <Widget>[
          SmoothPanel(
            width: 26,
            height: 26,
            borderRadius: smoothBorderRadius(8),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[PobrColors.primaryLight, PobrColors.primaryDeep],
            ),
            borderColor: PobrColors.primaryDeep.withValues(alpha: 0.35),
            borderWidth: 1,
            innerHighlight: true,
            child: Center(
              child: Text(
                'P',
                style: context.type.labelLarge!.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            PobrSidebarLabels.brand,
            style: context.type.titleMedium!.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: 0.2,
              color: palette.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// 分组行：小图标 + 分组名 + 折叠箭头。
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    super.key,
    required this.label,
    required this.expanded,
    required this.onTap,
    required this.palette,
    this.showChevron = true,
    this.iconOnly = true,
    this.selected = false,
    this.lead,
  });

  final String label;
  final bool expanded;
  final VoidCallback onTap;
  final PobrPalette palette;
  final bool showChevron;
  final bool iconOnly;
  final bool selected;
  final Widget? lead;

  @override
  Widget build(BuildContext context) {
    return _HoverSurface(
      onTap: onTap,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      borderRadius: smoothBorderRadius(9),
      selected: selected,
      palette: palette,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 20,
            height: 20,
            child: Center(
              child: lead ??
                  HandDrawnIcon(
                    PobrGlyph.monitor,
                    size: 17,
                    color: palette.text.withValues(alpha: 0.62),
                    strokeWidth: 2.1,
                  ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.25,
                color: palette.text.withValues(alpha: 0.9),
              ),
            ),
          ),
          if (showChevron)
            AnimatedRotation(
              turns: expanded ? 0 : -0.25,
              duration: const Duration(milliseconds: 160),
              child: PobrUiIcon(
                PobrGlyph.chevronDown,
                size: 16,
                color: palette.text.withValues(alpha: 0.45),
              ),
            ),
        ],
      ),
    );
  }
}

/// 一级行（当前设备 / 全部设备 / 收藏 / 设置）。
class _SidebarRow extends StatelessWidget {
  const _SidebarRow({
    super.key,
    required this.label,
    required this.lead,
    required this.selected,
    required this.indent,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final Widget lead;
  final bool selected;
  final double indent;
  final PobrPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _HoverSurface(
      onTap: onTap,
      margin: EdgeInsets.symmetric(horizontal: indent / 2),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      borderRadius: smoothBorderRadius(9),
      selected: selected,
      palette: palette,
      showSelectionBar: true,
      child: Row(
        children: <Widget>[
          SizedBox(width: 22, height: 22, child: Center(child: lead)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.labelLarge!.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                height: 1.25,
                color: palette.text.withValues(alpha: selected ? 1 : 0.86),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 统一处理悬停 + 选中底 + 左侧竖条。
class _HoverSurface extends StatefulWidget {
  const _HoverSurface({
    required this.onTap,
    required this.margin,
    required this.padding,
    required this.borderRadius,
    required this.selected,
    required this.palette,
    required this.child,
    this.showSelectionBar = false,
  });

  final VoidCallback onTap;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final SmoothBorderRadius borderRadius;
  final bool selected;
  final PobrPalette palette;
  final Widget child;
  final bool showSelectionBar;

  @override
  State<_HoverSurface> createState() => _HoverSurfaceState();
}

class _HoverSurfaceState extends State<_HoverSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = widget.palette;
    final double highlight = palette.isDark ? 0.10 : 0.055;
    // 选中态用品牌青玻璃底（映射表：active 用 accent 底），未选中仅悬停微亮。
    final Color background = widget.selected
        ? (palette.isDark
            ? PobrColors.primary.withValues(alpha: 0.22)
            : PobrColors.primary.withValues(alpha: 0.14))
        : _hovered
            ? palette.text.withValues(alpha: highlight * 0.7)
            : const Color(0x00000000);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: widget.margin,
          child: Stack(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(
                    widget.borderRadius.radius,
                  ),
                ),
                padding: widget.padding,
                child: widget.child,
              ),
              if (widget.selected && widget.showSelectionBar)
                Positioned(
                  left: 0,
                  top: 9,
                  bottom: 9,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: palette.isDark
                          ? PobrColors.primaryLight
                          : PobrColors.primaryDeep,
                      borderRadius: BorderRadius.circular(3),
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

/// HandDrawnIcon 的统一尺寸/颜色包装。
class _GlyphLead extends StatelessWidget {
  const _GlyphLead(this.glyph, {this.size = 18});

  final PobrGlyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return HandDrawnIcon(
      glyph,
      size: size,
      color: palette.text.withValues(alpha: 0.55),
      strokeWidth: 2.1,
    );
  }
}

/// PobrUiIcon 的统一尺寸包装。
class _UiGlyphLead extends StatelessWidget {
  const _UiGlyphLead(this.glyph, {required this.color, this.filled = false});

  final PobrGlyph glyph;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return PobrUiIcon(glyph, size: 18, color: color, filled: filled);
  }
}
