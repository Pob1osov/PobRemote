import 'package:flutter/widgets.dart';

import '../theme.dart';

/// 移动端（UU 结构）表面色板：白卡、浅灰胶囊、分组标题、深色预览卡等。
///
/// PobR 的原生视觉（青色主色、60% 平滑圆角、液态玻璃 Dock）保持不变，
/// 这里只提供“页面结构对齐 UU”所需的卡面与文字层级颜色。
@immutable
class MobileSurfaces {
  /// 按当前主题取浅色 / 深色表面色板。
  static MobileSurfaces of(BuildContext context) =>
      PobrPalette.of(context).isDark ? dark : light;

  const MobileSurfaces({
    required this.card,
    required this.cardBorder,
    required this.cardShadow,
    required this.subtleCard,
    required this.divider,
    required this.pillBackground,
    required this.pillForeground,
    required this.groupTitle,
    required this.chevron,
    required this.preview,
    required this.previewText,
    required this.previewDim,
    required this.onlineTag,
    required this.localTagBackground,
    required this.localTagForeground,
    required this.platformTile,
    required this.platformGlyph,
    required this.note,
    required this.terminalBackground,
    required this.terminalText,
    required this.disabled,
  });

  /// 主卡片底色（等同于页面上的“白卡”）。
  final Color card;

  /// 卡片描边，用来在近白背景上勾出边界。
  final Color cardBorder;

  /// 卡片投影色。
  final Color cardShadow;

  /// 次级卡片（分组行、分隔内的浅底）。
  final Color subtleCard;

  final Color divider;

  /// 右上胶囊按钮（全部设备）。
  final Color pillBackground;
  final Color pillForeground;

  /// 「在线设备 3」这类分组标题。
  final Color groupTitle;

  /// 列表右侧的「>」。
  final Color chevron;

  /// 设备详情大预览卡的深色底。
  final Color preview;
  final Color previewText;
  final Color previewDim;

  /// 缩略图左上角的绿色「在线」标签。
  final Color onlineTag;

  /// 「本机」浅蓝标签。
  final Color localTagBackground;
  final Color localTagForeground;

  /// 平台图标底块（蓝底 + 白色简笔图标）。
  final Color platformTile;
  final Color platformGlyph;

  /// 说明文字（开关下方灰字）。
  final Color note;

  final Color terminalBackground;
  final Color terminalText;

  /// 禁用态（远程开机）。
  final Color disabled;

  static const MobileSurfaces light = MobileSurfaces(
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0x0F0E2322),
    cardShadow: Color(0x0D124544),
    subtleCard: Color(0xFFF4F7F8),
    divider: Color(0xFFEDF1F2),
    pillBackground: Color(0xFFEDEFF2),
    pillForeground: Color(0xFF2C3B3A),
    groupTitle: Color(0xFF6E8281),
    chevron: Color(0xFFC2CFCE),
    preview: Color(0xFF0E1416),
    previewText: Color(0xFFF2F7F7),
    previewDim: Color(0xFF8EA0A0),
    onlineTag: Color(0xFF19B36B),
    localTagBackground: Color(0xFFE8F0FE),
    localTagForeground: Color(0xFF3F71F0),
    platformTile: Color(0xFFEAF2FE),
    platformGlyph: Color(0xFF3B6FF0),
    note: Color(0xFF7C8F8E),
    terminalBackground: Color(0xFF10181A),
    terminalText: Color(0xFFD7E6E4),
    disabled: Color(0xFFBFC9C8),
  );

  static const MobileSurfaces dark = MobileSurfaces(
    card: Color(0xFF0F2326),
    cardBorder: Color(0x14FFFFFF),
    cardShadow: Color(0x66000000),
    subtleCard: Color(0xFF13292C),
    divider: Color(0x14FFFFFF),
    pillBackground: Color(0x1FFFFFFF),
    pillForeground: Color(0xFFE9F7F6),
    groupTitle: Color(0xFF9DB4B3),
    chevron: Color(0xFF5C7271),
    preview: Color(0xFF05090A),
    previewText: Color(0xFFEAF5F4),
    previewDim: Color(0xFF7E9493),
    onlineTag: Color(0xFF19B36B),
    localTagBackground: Color(0x332F6BFF),
    localTagForeground: Color(0xFF8FB4FF),
    platformTile: Color(0x1F3B6FF0),
    platformGlyph: Color(0xFF8FB4FF),
    note: Color(0xFF8CA2A1),
    terminalBackground: Color(0xFF060D0E),
    terminalText: Color(0xFFCFE2E0),
    disabled: Color(0xFF4C5B5A),
  );

  /// 页面横向留白（手机 20，平板/桌面 40）。
  static double horizontalPadding(double width) => width >= 760 ? 40 : 20;

  /// 内容最大宽度，避免平板上卡片铺满。
  static const double maxContentWidth = 760;

  /// 为 Dock 预留的底部滚动空间。
  static const double dockReserve = 148;

  /// 卡片圆角（UU 卡 ≈ 16，这里保持 PobR 平滑圆角语义）。
  static const double cardRadius = 18;

  static const List<BoxShadow> cardShadows = <BoxShadow>[
    BoxShadow(color: Color(0x0A124544), blurRadius: 18, offset: Offset(0, 6)),
  ];
}
