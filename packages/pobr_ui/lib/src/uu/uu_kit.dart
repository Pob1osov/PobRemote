import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'uu_assets.dart';
import 'uu_tokens.dart';

/// 当前明暗模式下的 UU 表面色。
@immutable
class UuSurfaces {
  const UuSurfaces({
    required this.isDark,
    required this.page,
    required this.card,
    required this.subtle,
    required this.pill,
    required this.divider,
    required this.hairline,
    required this.disabled,
    required this.note,
    required this.muted,
    required this.text,
    required this.brand,
    required this.brandFill,
    required this.brandOnFill,
    required this.online,
    required this.warning,
    required this.danger,
  });

  final bool isDark;
  final Color page;
  final Color card;
  final Color subtle;
  final Color pill;
  final Color divider;
  final Color hairline;
  final Color disabled;
  final Color note;
  final Color muted;
  final Color text;
  final Color brand;
  final Color brandFill;
  final Color brandOnFill;
  final Color online;
  final Color warning;
  final Color danger;

  static UuSurfaces of(BuildContext context) =>
      PobrPalette.of(context).isDark ? dark : light;

  static const UuSurfaces light = UuSurfaces(
    isDark: false,
    page: UuTokens.page,
    card: UuTokens.card,
    subtle: UuTokens.subtle,
    pill: UuTokens.pill,
    divider: UuTokens.divider,
    hairline: UuTokens.hairline,
    disabled: UuTokens.disabled,
    note: UuTokens.note,
    muted: UuTokens.muted,
    text: UuTokens.text,
    brand: UuTokens.brand,
    brandFill: UuTokens.brandFill,
    brandOnFill: UuTokens.brandDeep,
    online: UuTokens.online,
    warning: UuTokens.warning,
    danger: UuTokens.danger,
  );

  static const UuSurfaces dark = UuSurfaces(
    isDark: true,
    page: UuTokens.darkPage,
    card: UuTokens.darkCard,
    subtle: UuTokens.darkSubtle,
    pill: UuTokens.darkPill,
    divider: UuTokens.darkDivider,
    hairline: UuTokens.darkDivider,
    disabled: UuTokens.darkNote,
    note: UuTokens.darkNote,
    muted: UuTokens.darkMuted,
    text: UuTokens.darkText,
    brand: UuTokens.brand,
    brandFill: Color(0x333A7BFC),
    brandOnFill: UuTokens.brandOnFill,
    online: UuTokens.online,
    warning: UuTokens.warning,
    danger: UuTokens.error,
  );

  /// 页面横向留白（手机 16，平板 32）。
  static double pagePadding(double width) => width >= 760 ? 32 : 16;

  /// 内容最大宽度。
  static const double maxContentWidth = 760;

  /// 卡片圆角。
  static const double cardRadius = UuTokens.cardRadius;

  /// 卡片之间的间距。
  static const double cardGap = UuTokens.cardGap;
}

/// 页面骨架：平铺底色 + SafeArea。
class UuPageScaffold extends StatelessWidget {
  const UuPageScaffold({super.key, required this.child, this.background});

  final Widget child;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Scaffold(
      backgroundColor: background ?? surfaces.page,
      body: SafeArea(child: child),
    );
  }
}

/// 二级页顶栏：左「<」+ 居中标题 + 可选右侧动作。
class UuPageHeader extends StatelessWidget {
  const UuPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
    this.trailingText,
    this.onTrailing,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;
  final String? trailingText;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return SizedBox(
      height: 48,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 48,
            child: onBack == null
                ? null
                : KeyedSubtree(
                    key: const ValueKey<String>('pobr-back-button'),
                    child: Semantics(
                      button: true,
                      label: '返回',
                      child: InkResponse(
                        onTap: onBack,
                        radius: 22,
                        child: Center(
                          // APK 只有向右箭头贴图（ic_arrow_right_16），
                          // 返回键旋转 180° 得到「<」。
                          child: Transform.rotate(
                            angle: math.pi,
                            child: UuAssetIcon(
                              UuAssets.arrowRight,
                              size: 20,
                              color: surfaces.text,
                              invert: surfaces.isDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleMedium?.copyWith(
                color: surfaces.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 72,
            child: trailing ??
                (trailingText == null
                    ? null
                    : Align(
                        alignment: Alignment.centerRight,
                        child: InkResponse(
                          onTap: onTrailing,
                          radius: 22,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                            child: Text(
                              trailingText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.bodyMedium?.copyWith(
                                color: surfaces.brand,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      )),
          ),
        ],
      ),
    );
  }
}

/// 首页大标题行：左大标题（可带副标题）+ 右侧胶囊。
class UuHeadlineRow extends StatelessWidget {
  const UuHeadlineRow({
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
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: context.type.headlineLarge?.copyWith(
                  color: surfaces.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: context.type.bodySmall?.copyWith(
                    color: surfaces.muted,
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

/// 右上角浅灰胶囊按钮（UU「全部设备」）。
class UuPill extends StatelessWidget {
  const UuPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.height = 34,
  });

  final String label;
  final VoidCallback onTap;
  final String? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: height,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: surfaces.pill,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                UuAssetIcon(
                  icon!,
                  size: 16,
                  color: surfaces.text,
                  invert: surfaces.isDark,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: context.type.bodyMedium?.copyWith(
                  color: surfaces.text,
                  fontWeight: FontWeight.w500,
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
class UuGroupHeader extends StatelessWidget {
  const UuGroupHeader({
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
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Semantics(
      button: true,
      label: '$label $count',
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: <Widget>[
              Text(
                '$label $count',
                style: context.type.bodyMedium?.copyWith(
                  color: surfaces.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              UuAssetIcon(
                expanded ? UuAssets.chevronUp : UuAssets.chevronDown,
                size: 12,
                color: surfaces.note,
                invert: surfaces.isDark,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 白卡容器（UU 卡片：白底、16 圆角、极淡描边）。
class UuCard extends StatelessWidget {
  const UuCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.onTap,
    this.color,
    this.radius = UuTokens.cardRadius,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final Widget card = Container(
      decoration: BoxDecoration(
        color: color ?? surfaces.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: border ?? surfaces.divider,
          width: border == null ? 1 : 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      padding: padding,
      child: child,
    );
    if (onTap == null) {
      return card;
    }
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: card,
      ),
    );
  }
}

/// 卡片内的列表行：左图标 + 标题（+ 副标题）+ 右侧「>」/ 自定义尾部。
class UuListRow extends StatelessWidget {
  const UuListRow({
    super.key,
    required this.label,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showDivider = true,
    this.enabled = true,
    this.height = UuTokens.rowHeight,
    this.labelStyle,
  });

  final String label;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;
  final bool enabled;
  final double height;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: <Widget>[
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          labelStyle ??
                          context.type.bodyLarge?.copyWith(
                            color: enabled ? surfaces.text : surfaces.disabled,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: context.type.bodySmall?.copyWith(
                          color: surfaces.note,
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
                UuChevron(color: surfaces.disabled),
              ],
            ],
          ),
        ),
      ),
    );
    final Widget tappable = onTap == null
        ? row
        : InkWell(onTap: onTap, child: row);
    if (!showDivider) {
      return tappable;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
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
class UuChevron extends StatelessWidget {
  const UuChevron({super.key, required this.color, this.size = 16});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return UuAssetIcon(
      UuAssets.arrowRight,
      size: size,
      color: color,
      invert: UuSurfaces.of(context).isDark,
    );
  }
}

/// 小标签（「在线」「本机」）。
class UuTag extends StatelessWidget {
  const UuTag({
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
        style: TextStyle(
          fontSize: fontSize,
          height: 1.0,
          fontWeight: FontWeight.w500,
          color: foreground,
        ),
      ),
    );
  }
}

/// 小节标题（「快速启动」）。
class UuSectionTitle extends StatelessWidget {
  const UuSectionTitle({
    super.key,
    required this.label,
    this.padding = const EdgeInsets.fromLTRB(2, 20, 2, 10),
  });

  final String label;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Padding(
      padding: padding,
      child: Text(
        label,
        style: context.type.titleSmall?.copyWith(
          color: surfaces.text,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// UU 风格开关：轨道 + 白色圆点。
class UuSwitch extends StatelessWidget {
  const UuSwitch({
    super.key,
    required this.checked,
    required this.onChanged,
    this.label,
    this.enabled = true,
  });

  final bool checked;
  final ValueChanged<bool> onChanged;
  final String? label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final Color track = !enabled
        ? surfaces.hairline
        : checked
        ? surfaces.brand
        : surfaces.hairline;
    return Semantics(
      button: true,
      toggled: checked,
      enabled: enabled,
      label: label,
      child: InkResponse(
        onTap: enabled ? () => onChanged(!checked) : null,
        radius: 24,
        child: SizedBox(
          width: 44,
          height: 24,
          child: Stack(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  color: track,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                alignment: checked
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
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

/// 开关行：标题（+ 副标题）+ 右侧开关。
class UuSwitchRow extends StatelessWidget {
  const UuSwitchRow({
    super.key,
    required this.label,
    required this.checked,
    required this.onChanged,
    this.subtitle,
    this.leading,
    this.showDivider = false,
  });

  final String label;
  final bool checked;
  final ValueChanged<bool> onChanged;
  final String? subtitle;
  final Widget? leading;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return UuListRow(
      label: label,
      subtitle: subtitle,
      leading: leading,
      showDivider: showDivider,
      trailing: UuSwitch(
        label: label,
        checked: checked,
        onChanged: onChanged,
      ),
    );
  }
}

/// 二段式 / 多段式分段控件（UU「屏幕触控 / 鼠标指针」「30/60/90/144 帧」）。
class UuSegmented extends StatelessWidget {
  const UuSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 44,
  });

  /// (值, 标签) 列表。
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          for (final (String optionValue, String label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: optionValue == value,
                label: label,
                child: InkWell(
                  onTap: () => onChanged(optionValue),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: optionValue == value
                          ? surfaces.brand
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyMedium?.copyWith(
                        color: optionValue == value
                            ? Colors.white
                            : surfaces.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 快捷宫格（UU「退出远控 / 旋转屏幕 / 声音 / 仅观看」）。
class UuQuickTile extends StatelessWidget {
  const UuQuickTile({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.active = false,
    this.width = UuTokens.quickTileWidth,
    this.height = UuTokens.quickTileHeight,
  });

  final String label;
  final VoidCallback onTap;
  final String? icon;
  final bool active;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: active ? surfaces.brand : surfaces.subtle,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (icon != null)
                UuAssetIcon(
                  icon!,
                  size: 20,
                  color: active ? Colors.white : surfaces.text,
                  invert: surfaces.isDark && !active,
                ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.labelSmall?.copyWith(
                  color: active ? Colors.white : surfaces.text,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 功能条按钮：图标在上、文字在下（UU 设备详情五格功能条）。
class UuFeatureButton extends StatelessWidget {
  const UuFeatureButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.enabled = true,
    this.size = 24,
  });

  final String label;
  final String icon;
  final VoidCallback onTap;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final Color color = enabled ? surfaces.text : surfaces.disabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // 功能条贴图是黑色线性图标：浅色页染成文字色，深色页反色成白色，
              // 禁用态统一染成 disabled 灰。
              UuAssetIcon(
                icon,
                size: size,
                color: color,
                invert: surfaces.isDark && enabled,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySmall?.copyWith(
                  color: enabled ? surfaces.muted : surfaces.disabled,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 虚线空卡（「+ 添加应用」）。
class UuDashedCard extends StatelessWidget {
  const UuDashedCard({
    super.key,
    required this.label,
    required this.onTap,
    this.height = 120,
  });

  final String label;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(UuTokens.cardRadius),
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: surfaces.card,
            borderRadius: BorderRadius.circular(UuTokens.cardRadius),
            border: Border.all(color: surfaces.hairline, width: 1),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: surfaces.subtle,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: UuAssetIcon(
                    UuAssets.appGridAdd,
                    size: 20,
                    color: surfaces.muted,
                    invert: surfaces.isDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: context.type.bodySmall?.copyWith(
                    color: surfaces.muted,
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

/// 空状态：插画 + 标题 + 提示。
class UuEmptyState extends StatelessWidget {
  const UuEmptyState({
    super.key,
    required this.title,
    this.hint,
    this.illustration,
  });

  final String title;
  final String? hint;
  final String? illustration;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (illustration != null) ...<Widget>[
            UuAssetIcon(illustration!, size: 96),
            const SizedBox(height: 16),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.type.titleSmall?.copyWith(
              color: surfaces.text,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (hint != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: context.type.bodySmall?.copyWith(color: surfaces.note),
            ),
          ],
        ],
      ),
    );
  }
}

/// 说明小字。
class UuNote extends StatelessWidget {
  const UuNote(this.text, {super.key, this.padding});

  final String text;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(4, 10, 4, 0),
      child: Text(
        text,
        style: context.type.bodySmall?.copyWith(
          color: surfaces.note,
          height: 1.5,
        ),
      ),
    );
  }
}

/// 弹出层容器（玻璃卡 + 内边距），供 dialog / bottom sheet 复用。
class UuSheet extends StatelessWidget {
  const UuSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.width = 340,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double width;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return SizedBox(
      width: width,
      child: Container(
        decoration: BoxDecoration(
          color: surfaces.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: surfaces.divider),
        ),
        padding: padding,
        child: child,
      ),
    );
  }
}

/// 文本按钮（弹层里的「取消 / 关闭」）。
class UuTextButton extends StatelessWidget {
  const UuTextButton({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? surfaces.brand : surfaces.subtle,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: context.type.bodyMedium?.copyWith(
              color: filled ? Colors.white : surfaces.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// 轻提示。
void showUuToast(BuildContext context, String message) {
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
