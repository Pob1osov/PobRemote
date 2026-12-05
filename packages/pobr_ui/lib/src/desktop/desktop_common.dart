import 'package:material_ui/material_ui.dart';

import '../hand_drawn_icons.dart';
import '../liquid_glass.dart';
import '../smooth_rrect.dart';
import '../theme.dart';
import 'desktop_icons.dart';

/// Windows 端（UU 结构）通用视觉件。
///
/// 目标：在现有 PobR 设计系统（SmoothPanel / LiquidGlass / PobrTheme）之上，
/// 复刻原版远控 Windows 版的「浅色、扁平卡片、细分隔线」结构。

/// 平台图标 / 「本机」标签使用的强调蓝（取自 UU 取证截图，仅用于平台标识）。
class PobrDesktopColors {
  PobrDesktopColors._();

  static const Color accent = Color(0xFF2F6BFF);
  static const Color accentSoftLight = Color(0xFFEAF1FF);
  static const Color accentSoftDark = Color(0xFF16233F);
  static const Color previewBackdrop = Color(0xFF4A4A4A);
  static const Color giftBlue = Color(0xFFB8DEFF);
}

/// 右侧内容区统一滚动容器（最大宽度 1080，两侧 28）。
class PobrDesktopBody extends StatelessWidget {
  const PobrDesktopBody({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(28, 18, 28, 36),
    this.maxWidth = 1080,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: padding,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}

/// 页首大标题（UU：28px 加粗，左对齐）。
class PobrDesktopTitle extends StatelessWidget {
  const PobrDesktopTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (eyebrow != null) ...<Widget>[
                Text(
                  eyebrow!,
                  style: context.type.labelSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: palette.faint,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                title,
                style: context.type.displaySmall!.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  letterSpacing: 0.2,
                  color: palette.text,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  style: context.type.bodyMedium!.copyWith(
                    height: 1.45,
                    color: palette.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[const SizedBox(width: 16), trailing!],
      ],
    );
  }
}

/// 桌面端卡片：lens flat 液态玻璃（背景模糊 + 高光描边 + 60% 平滑圆角）。
///
/// 几何（margin / padding / width / height / radius）与旧的不透明卡片完全一致，
/// 只换材质；需要不透明底色的特殊场景传 [glass] = false 回落为 [SmoothPanel]。
class PobrFlatCard extends StatelessWidget {
  const PobrFlatCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.radius = PobrLens.radiusChrome,
    this.color,
    this.borderColor,
    this.width,
    this.height,
    this.glass = true,
    this.glassOpacity,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final double? width;
  final double? height;

  /// false 时退回不透明扁平卡片（用于必须遮挡底层内容的场景）。
  final bool glass;

  /// 玻璃底色不透明度覆盖：弹层/菜单需要更高不透明度才能读清（默认沿用旧值）。
  final double? glassOpacity;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final bool dark = palette.isDark;
    final SmoothBorderRadius shape = smoothBorderRadius(radius);
    if (glass) {
      return LiquidGlass(
        margin: margin,
        padding: padding,
        width: width,
        height: height,
        borderRadius: shape,
        tint: color ?? (dark ? const Color(0xFF102224) : palette.glassTint),
        opacity: glassOpacity ??
            (color != null
                ? (dark ? 0.88 : 0.92)
                : (dark ? 0.80 : palette.glassOpacity)),
        blur: 18,
        saturation: 1.2,
        showShadow: !dark,
        child: child,
      );
    }
    final Color background = color ??
        (dark
            ? const Color(0xFF0F1D1E)
            : palette.glassTint.withValues(alpha: 0.92));
    return SmoothPanel(
      margin: margin,
      padding: padding,
      width: width,
      height: height,
      borderRadius: smoothBorderRadius(radius),
      color: background,
      borderColor: borderColor ??
          (dark
              ? palette.glassBorderTop.withValues(alpha: 0.5)
              : const Color(0xFFE8EDF0)),
      borderWidth: 1,
      shadows: dark
          ? const <BoxShadow>[]
          : <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF0E2322).withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
      child: child,
    );
  }
}

/// 卡片内的一行（左图标 + 标题 + 副标题 + 右侧控件），复刻 UU 设置行。
class PobrDesktopRow extends StatelessWidget {
  const PobrDesktopRow({
    super.key,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showDivider = false,
    this.padding = const EdgeInsets.fromLTRB(18, 14, 18, 14),
  });

  final String title;

  /// 需要在一行里混排标签/徽章时用自定义标题（给了就替代 [title] 文本）。
  final Widget? titleWidget;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final Widget row = Padding(
      padding: padding,
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[
            SizedBox(width: 30, height: 30, child: Center(child: leading)),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                titleWidget ??
                    Text(
                      title,
                      style: context.type.bodyLarge!.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: palette.text,
                      ),
                    ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: context.type.bodySmall!.copyWith(
                      height: 1.4,
                      color: palette.faint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
    final Widget content = onTap == null
        ? row
        : MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: row,
            ),
          );
    if (!showDivider) return content;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        content,
        Divider(
          height: 1,
          thickness: 1,
          indent: 62,
          endIndent: 18,
          color: palette.glassBorderTop.withValues(alpha: 0.75),
        ),
      ],
    );
  }
}

/// UU 蓝色平台图标方块（40x40）。
class PobrPlatformBadge extends StatelessWidget {
  const PobrPlatformBadge({
    super.key,
    this.glyph,
    this.child,
    this.size = 40,
    this.radius = 10,
  }) : assert(glyph != null || child != null);

  final PobrGlyph? glyph;
  final Widget? child;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PobrDesktopColors.accent,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Center(
          child: child ??
              HandDrawnIcon(
                glyph!,
                size: size * 0.52,
                color: const Color(0xFFFFFFFF),
                strokeWidth: 1.9,
              ),
        ),
      ),
    );
  }
}

/// 「本机」浅蓝标签。
class PobrLocalTag extends StatelessWidget {
  const PobrLocalTag({super.key, this.label = '本机'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.isDark
            ? PobrDesktopColors.accentSoftDark
            : PobrDesktopColors.accentSoftLight,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: context.type.labelSmall!.copyWith(
          fontWeight: FontWeight.w600,
          height: 1.3,
          color: PobrDesktopColors.accent,
        ),
      ),
    );
  }
}

/// 小圆形信息按钮（ⓘ）。
class PobrInfoButton extends StatelessWidget {
  const PobrInfoButton({super.key, required this.onTap, this.size = 22});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: PobrUiIcon(
            PobrGlyph.info,
            size: size,
            color: palette.text.withValues(alpha: 0.42),
          ),
        ),
      ),
    );
  }
}

/// 虚线圆角卡片（UU「快速启动」空态）。
class PobrDashedCard extends StatelessWidget {
  const PobrDashedCard({
    super.key,
    required this.child,
    this.height = 148,
    this.radius = 10,
    this.onTap,
    this.dash = 5,
    this.gap = 5,
  });

  final Widget child;
  final double height;
  final double radius;
  final VoidCallback? onTap;
  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final Color border = palette.isDark
        ? palette.text.withValues(alpha: 0.22)
        : const Color(0xFFC9D3D6);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _DashedBorderPainter(
              color: border,
              radius: radius,
              dash: dash,
              gap: gap,
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double radius;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final Path path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ),
      );
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double end = (distance + dash).clamp(0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.dash != dash ||
        oldDelegate.gap != gap;
  }
}

/// 一个菜单项。
class PobrMenuItem {
  const PobrMenuItem({
    required this.label,
    required this.onSelected,
    this.glyph,
    this.uiGlyph,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onSelected;
  final PobrGlyph? glyph;
  final PobrGlyph? uiGlyph;
  final bool destructive;
}

/// 轻量弹出菜单（不依赖 PopupMenuButton：material_ui 未导出它）。
///
/// [topRight] 为 true 时贴右上角（设备标题 ⋮ 使用），否则居中（功能条「更多」使用）。
Future<void> showPobrMenu(
  BuildContext context, {
  required List<PobrMenuItem> items,
  bool topRight = true,
  String? title,
}) async {
  final PobrMenuItem? picked = await showDialog<PobrMenuItem>(
    context: context,
    barrierColor: const Color(0x14000000),
    builder: (BuildContext dialogContext) {
      final PobrPalette palette = PobrPalette.of(dialogContext);
      final Widget card = PobrFlatCard(
        width: 240,
        radius: 12,
        // 菜单是覆盖层：底色必须比页面卡片更实，否则底下文字会透出来。
        glassOpacity: palette.isDark ? 0.94 : 0.97,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: Text(
                  title,
                  style: context.type.labelSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: palette.faint,
                  ),
                ),
              ),
            for (final PobrMenuItem item in items)
              _MenuRow(item: item, palette: palette),
          ],
        ),
      );
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(dialogContext).pop(),
            ),
          ),
          if (topRight)
            Positioned(
              top: 64,
              right: 32,
              child: card,
            )
          else
            Center(child: card),
        ],
      );
    },
  );
  if (picked != null) picked.onSelected();
}

class _MenuRow extends StatefulWidget {
  const _MenuRow({required this.item, required this.palette});

  final PobrMenuItem item;
  final PobrPalette palette;

  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = widget.palette;
    final Color foreground =
        widget.item.destructive ? palette.danger : palette.text;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(widget.item),
        child: Container(
          color: _hovered
              ? palette.text.withValues(alpha: palette.isDark ? 0.08 : 0.045)
              : const Color(0x00000000),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              if (widget.item.uiGlyph != null)
                PobrUiIcon(
                  widget.item.uiGlyph!,
                  size: 16,
                  color: foreground.withValues(alpha: 0.7),
                )
              else if (widget.item.glyph != null)
                HandDrawnIcon(
                  widget.item.glyph!,
                  size: 16,
                  color: foreground.withValues(alpha: 0.7),
                )
              else
                const SizedBox(width: 16),
              const SizedBox(width: 12),
              Text(
                widget.item.label,
                style: context.type.bodyMedium!.copyWith(
                  height: 1.3,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 功能条单个格子（图标在上、文字在下）。
class PobrFeatureTile extends StatefulWidget {
  const PobrFeatureTile({
    super.key,
    required this.label,
    required this.child,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final Widget child;
  final VoidCallback onTap;
  final bool enabled;

  @override
  State<PobrFeatureTile> createState() => _PobrFeatureTileState();
}

class _PobrFeatureTileState extends State<PobrFeatureTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final double opacity = widget.enabled ? 1 : 0.45;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          color: _hovered
              ? palette.text.withValues(alpha: palette.isDark ? 0.06 : 0.035)
              : const Color(0x00000000),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Opacity(opacity: opacity, child: widget.child),
              const SizedBox(height: 7),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySmall!.copyWith(
                  height: 1.3,
                  color: palette.text.withValues(alpha: 0.78 * opacity),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 竖向细分隔线。
class PobrFeatureDivider extends StatelessWidget {
  const PobrFeatureDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      color: palette.glassBorderTop.withValues(alpha: 0.9),
    );
  }
}

/// 把 DateTime 格式化为 UU 预览卡的 2026.08.27 / 09:08:05。
String pobrFormatDate(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.year}.${two(time.month)}.${two(time.day)}';
}

String pobrFormatClock(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
}
