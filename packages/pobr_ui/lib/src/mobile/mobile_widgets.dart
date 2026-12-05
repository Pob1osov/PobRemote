import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../smooth_rrect.dart';
import '../theme.dart';
import 'mobile_icons.dart';
import 'mobile_surfaces.dart';

/// 页面顶部的大标题行（左侧标题 + 右侧胶囊/按钮），对应 UU 的「可控设备 / 全部设备」。
class MobileHeadlineRow extends StatelessWidget {
  const MobileHeadlineRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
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
            children: <Widget>[
              Text(
                title,
                style: context.type.displaySmall!.copyWith(
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: palette.text,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  style: context.type.bodySmall!.copyWith(
                    height: 1.3,
                    color: palette.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// 右上角的浅灰胶囊按钮（全部设备 / 本机信息等）。
class MobilePill extends StatelessWidget {
  const MobilePill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.height = 34,
  });

  final String label;
  final VoidCallback onTap;
  final MobileIconKind? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final MobileSurfaces surfaces = MobileSurfaces.of(context);
    final Color foreground = surfaces.pillForeground;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: surfaces.pillBackground,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                MobileIcon(
                  icon!,
                  size: 16,
                  color: foreground,
                  strokeWidth: 1.6,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: context.type.bodyMedium!.copyWith(
                  height: 1.0,
                  fontWeight: FontWeight.w500,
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

/// 分组标题：「在线设备 1」+ 折叠箭头，整行可点。
class MobileGroupHeader extends StatelessWidget {
  const MobileGroupHeader({
    super.key,
    required this.label,
    required this.count,
    required this.expanded,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MobileSurfaces surfaces = MobileSurfaces.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: <Widget>[
              Text(
                label,
                style: context.type.bodyMedium!.copyWith(
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: surfaces.groupTitle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$count',
                style: context.type.bodyMedium!.copyWith(
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: surfaces.groupTitle,
                ),
              ),
              const SizedBox(width: 4),
              MobileIcon(
                expanded
                    ? MobileIconKind.chevronDown
                    : MobileIconKind.chevronRight,
                size: 13,
                color: surfaces.chevron,
                strokeWidth: 1.8,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 白卡容器：PobR 的平滑圆角 + 几乎不透明的卡面，视觉上等同 UU 的白色卡片。
class MobileCard extends StatelessWidget {
  const MobileCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.radius = MobileSurfaces.cardRadius,
    this.onTap,
    this.color,
    this.clip = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final MobileSurfaces surfaces = MobileSurfaces.of(context);
    final bool isDark = PobrPalette.of(context).isDark;
    final Widget card = SmoothPanel(
      borderRadius: smoothBorderRadius(radius),
      color: color ?? surfaces.card.withValues(alpha: isDark ? 0.94 : 0.97),
      borderColor: surfaces.cardBorder,
      shadows: isDark ? const <BoxShadow>[] : MobileSurfaces.cardShadows,
      padding: padding,
      child: child,
    );
    Widget result = Padding(padding: margin, child: card);
    if (clip) {
      result = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: result,
      );
    }
    if (onTap == null) {
      return result;
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: result,
      ),
    );
  }
}

/// 我的页 / 全部设备页使用的整卡行：图标 + 文字 + 右侧「>」，行间 1px 分隔线。
class MobileListRow extends StatelessWidget {
  const MobileListRow({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.showDivider = true,
    this.height = 56,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 16),
    this.labelStyle,
  });

  final String label;
  final String? subtitle;
  final MobileIconKind? icon;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;
  final double height;
  final EdgeInsetsGeometry contentPadding;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final MobileSurfaces surfaces = MobileSurfaces.of(context);
    final PobrPalette palette = PobrPalette.of(context);
    final Widget row = Padding(
      padding: contentPadding,
      child: SizedBox(
        height: height,
        child: Row(
          children: <Widget>[
            if (leading != null) ...<Widget>[
              leading!,
              const SizedBox(width: 12),
            ] else if (icon != null) ...<Widget>[
              MobileIcon(
                icon!,
                size: 20,
                color: palette.text,
                strokeWidth: 1.6,
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        labelStyle ??
                        context.type.bodyLarge!.copyWith(
                          height: 1.25,
                          color: palette.text,
                        ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySmall!.copyWith(
                        height: 1.3,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 10),
              trailing!,
            ] else ...<Widget>[
              const SizedBox(width: 10),
              MobileChevron(color: surfaces.chevron),
            ],
          ],
        ),
      ),
    );
    final Widget tappable = onTap == null
        ? row
        : MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: row,
            ),
          );
    if (!showDivider) {
      return tappable;
    }
    return Column(
      children: <Widget>[
        tappable,
        Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Container(height: 1, color: surfaces.divider),
        ),
      ],
    );
  }
}

/// 列表右侧的「>」。
class MobileChevron extends StatelessWidget {
  const MobileChevron({super.key, required this.color, this.size = 16});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return MobileIcon(
      MobileIconKind.chevronRight,
      size: size,
      color: color,
      strokeWidth: 1.6,
    );
  }
}

/// 小标签：「在线」「本机」。
class MobileTag extends StatelessWidget {
  const MobileTag({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.fontSize = 11,
    this.height = 18,
  });

  final String label;
  final Color background;
  final Color foreground;
  final double fontSize;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: context.type.labelSmall!.copyWith(
          fontSize: fontSize,
          height: 1.0,
          fontWeight: FontWeight.w500,
          color: foreground,
        ),
      ),
    );
  }
}

/// 小节标题（快速启动）。
class MobileSectionHeading extends StatelessWidget {
  const MobileSectionHeading({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: context.type.titleMedium!.copyWith(
              height: 1.2,
              color: palette.text,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// 虚线空卡（「+ 添加应用」）。
class MobileDashedCard extends StatelessWidget {
  const MobileDashedCard({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = MobileIconKind.plus,
    this.height = 120,
  });

  final String label;
  final VoidCallback onTap;
  final MobileIconKind icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final MobileSurfaces surfaces = MobileSurfaces.of(context);
    final PobrPalette palette = PobrPalette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: CustomPaint(
            painter: _DashedBorderPainter(
              color: surfaces.chevron.withValues(
                alpha: palette.isDark ? 0.7 : 0.9,
              ),
              radius: MobileSurfaces.cardRadius,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: surfaces.subtleCard,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: MobileIcon(
                      icon,
                      size: 20,
                      color: palette.muted,
                      strokeWidth: 1.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    style: context.type.bodySmall!.copyWith(
                      height: 1.2,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 轻提示：与 PobR 深色药丸 SnackBar 一致。
void showMobileToast(BuildContext context, String message) {
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) {
    return;
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 2200),
      ),
    );
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});

  static const double _dash = 6;
  static const double _gap = 5;
  static const double _strokeWidth = 1.3;

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect rect = (Offset.zero & size).deflate(_strokeWidth / 2 + 0.5);
    final Path path = smoothRRectPath(rect, smoothBorderRadius(radius));
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double next = math.min(distance + _dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}
