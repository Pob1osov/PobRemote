import 'package:material_ui/material_ui.dart';

import '../lens/kit/lens_kit.dart';
import 'mobile_icons.dart';

/// 移动端页面用 lens 部件拼装公共外壳。
///
/// 放在独立文件里（不动 mobile_widgets.dart，那是同事的写范围）：
/// 只做「lens 玻璃容器 + 可点语义 + 行/标题」这层壳，业务逻辑仍留在各页面。
/// 字体一律走 Theme 文本样式与 kit 的 fontFamilyFallback（G16：不设 fontFamily）。

/// 玻璃卡片：LensPanel 提供 34 圆角玻璃底，这里补上点击与鼠标指针。
class MobileLensCard extends StatelessWidget {
  const MobileLensCard({
    super.key,
    required this.label,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(20),
    this.minHeight,
  });

  /// 无障碍标签（LensPanel 只把它交给 Semantics，不渲染文字）。
  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final Widget panel = LensPanel(
      label: label,
      padding: padding,
      minHeight: minHeight,
      child: child,
    );
    if (onTap == null) {
      return panel;
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: panel,
      ),
    );
  }
}

/// 页面顶栏：返回用 icon-button（lens 规范），标题走 Theme 文本样式。
class MobileLensPageHeader extends StatelessWidget {
  const MobileLensPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final LensKitTokens tokens = LensKitTokens.of(context);
    return SizedBox(
      height: 48,
      child: Row(
        children: <Widget>[
          if (onBack != null) ...<Widget>[
            // 旧实现 PobrBackButton 内部带 ValueKey('pobr-back-button')，
            // 桌面壳 PobRemote_C 的 widget_test 与既有页面按此 key 定位返回键，
            // 换成 LensIconButton 后要在外层补回同一个 key（外观不变）。
            KeyedSubtree(
              key: const ValueKey<String>('pobr-back-button'),
              child: Transform.flip(
                flipX: true,
                child: LensIconButton(
                  label: '返回',
                  icon: LensGlyph.arrowRight,
                  onPress: onBack,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// 分区标题（「传输中 (2)」「手机 / 平板」这类小标题）。
class MobileLensSectionTitle extends StatelessWidget {
  const MobileLensSectionTitle({
    super.key,
    required this.label,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(4, 20, 4, 10),
  });

  final String label;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens tokens = LensKitTokens.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: tokens.labelStyle.copyWith(color: tokens.muted),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 玻璃行（图标 + 标题 + 副标题 + 尾部），供卡片内列表使用。
class MobileLensRow extends StatelessWidget {
  const MobileLensRow({
    super.key,
    required this.label,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showDivider = true,
    this.enabled = true,
    this.labelStyle,
  });

  final String label;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;
  final bool enabled;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens tokens = LensKitTokens.of(context);
    final String? note = subtitle;
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[
            leading!,
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle ??
                      tokens.controlStyle.copyWith(
                        color: enabled ? tokens.text : tokens.muted,
                        fontWeight: FontWeight.w500,
                      ),
                ),
                if (note != null && note.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.captionStyle.copyWith(color: tokens.muted),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
    final Widget tappable = onTap == null
        ? content
        : MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: content,
            ),
          );
    if (!showDivider) {
      return tappable;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        tappable,
        Divider(height: 1, thickness: 1, color: tokens.glassBorder),
      ],
    );
  }
}

/// 圆形玻璃图标钮（48），用来承载 kit 没有的自绘图标（文件、终端、开机…）。
class MobileLensIconTile extends StatelessWidget {
  const MobileLensIconTile({
    super.key,
    required this.label,
    required this.icon,
    this.onPress,
    this.selected = false,
    this.enabled = true,
  });

  final String label;
  final MobileIconKind icon;
  final VoidCallback? onPress;
  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens tokens = LensKitTokens.of(context);
    final bool active = enabled && onPress != null;
    return Semantics(
      button: true,
      enabled: active,
      selected: selected,
      label: label,
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: active ? onPress : null,
          child: Opacity(
            opacity: active ? 1 : 0.45,
            child: LensGlass(
              tokens: tokens,
              radius: LensKitTokens.radiusPill,
              width: 48,
              height: 48,
              tint: selected
                  ? Color.alphaBlend(
                      LensKitTokens.opticalGreen.withValues(alpha: 0.16),
                      tokens.surfaceFallback,
                    )
                  : null,
              glow: selected ? LensKitTokens.opticalGreen : null,
              child: Center(
                child: ExcludeSemantics(
                  child: MobileIcon(
                    icon,
                    size: 22,
                    color: selected ? LensKitTokens.opticalGreen : tokens.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 说明性小字（页面底部的 note）。
Widget mobileLensNote(
  BuildContext context,
  String text, {
  TextAlign? align,
  double? maxWidth,
}) {
  final LensKitTokens tokens = LensKitTokens.of(context);
  final ThemeData theme = Theme.of(context);
  return Text(
    text,
    textAlign: align,
    style: theme.textTheme.bodySmall?.copyWith(
      color: tokens.muted,
      height: 1.5,
    ),
  );
}