import 'package:material_ui/material_ui.dart';

/// 原版远控 v4.49.0 的界面令牌，逐条取自 APK 解包结果。
///
/// 取证来源（可复核）：
/// - 颜色：`aapt2 dump resources` → `E:\POBR\_src\uu449_res\colors.txt`
///   （APK `resources.arsc` 的 `color/*` 条目，值未改动）。
/// - 尺寸：同目录 `dimens.txt`（`dimen/*`）+ `E:\POBR\_e2e\uu_rc\report.md`
///   第 6 节的真机实测像素（1600x720 横屏）。
/// - 串流控制层的深色 scrim 取自 report.md 第 6 节实测值。
///
/// 只保留与界面绘制有关的令牌；APK 里与服务器、会员、支付相关的颜色
/// （vip / u_coin / campaign 等）已在解包阶段剔除，不进入本文件。
abstract final class UuTokens {
  // ------------------------------------------------------------ 品牌与状态
  /// `color/brand1_2` —— 选中态、开关 ON、分段选中、链接。
  static const Color brand = Color(0xFF3A7BFC);

  /// `color/brand2_font` —— 链接按下 / 深一档品牌色。
  static const Color brandDeep = Color(0xFF0B66DD);

  /// `color/brand7` —— 选中按下态。
  static const Color brandPressed = Color(0xFF275BD6);

  /// `color/brand1` —— 浅蓝填充（选中胶囊底、本机标签底）。
  static const Color brandFill = Color(0xFFE8F2FF);

  /// `color/brand3` —— 浅蓝描边 / 次级填充。
  static const Color brandFillStrong = Color(0xFFB5D3FF);

  /// `color/brand4` —— 浅蓝文字。
  static const Color brandOnFill = Color(0xFF8CB8FF);

  /// `color/connect_status_connected` —— 在线。
  static const Color online = Color(0xFF00E569);

  /// `color/connect_status_ready` —— 警示橙（提示文字）。
  static const Color warning = Color(0xFFF57C2C);

  /// `color/red1` —— 危险操作。
  static const Color danger = Color(0xFFE63E2A);

  /// `color/error` —— 错误提示。
  static const Color error = Color(0xFFFA4B5A);

  // ------------------------------------------------------------ 中性色（浅色页）
  /// `color/Brand6` —— 页面底色。
  static const Color page = Color(0xFFF0F4F7);

  /// `color/white` —— 卡片底色。
  static const Color card = Color(0xFFFFFFFF);

  /// `color/grey8` —— 次级卡片 / 分组底。
  static const Color subtle = Color(0xFFF2F4F8);

  /// `color/grey7` —— 胶囊底 / 按下态。
  static const Color pill = Color(0xFFE9ECF1);

  /// `color/grey6` —— 分隔线。
  static const Color divider = Color(0xFFE5E7EA);

  /// `color/grey5` —— 禁用描边。
  static const Color hairline = Color(0xFFD0D2D6);

  /// `color/grey4` —— 禁用文字 / 右箭头。
  static const Color disabled = Color(0xFFB0B3B8);

  /// `color/grey3` —— 说明文字。
  static const Color note = Color(0xFF8A8D91);

  /// `color/grey2` —— 次要文字。
  static const Color muted = Color(0xFF626269);

  /// `color/grey1` —— 主文字。
  static const Color text = Color(0xFF040B18);

  // ------------------------------------------------------------ 中性色（深色页）
  /// `color/bg100` —— 深色页面底。
  static const Color darkPage = Color(0xFF111114);

  /// `color/bg200` —— 深色卡片。
  static const Color darkCard = Color(0xFF16161A);

  /// `color/bg300` —— 深色次级卡片。
  static const Color darkSubtle = Color(0xFF1C1C20);

  /// `color/bg400` —— 深色胶囊 / 按下态。
  static const Color darkPill = Color(0xFF28282F);

  /// `color/custom_6` —— 深色分隔线。
  static const Color darkDivider = Color(0xFF585866);

  /// `color/white_alpha_70` —— 深色页次要文字。
  static const Color darkMuted = Color(0xB2FFFFFF);

  /// `color/white_alpha_40` —— 深色页说明文字。
  static const Color darkNote = Color(0x66FFFFFF);

  /// `color/white` —— 深色页主文字。
  static const Color darkText = Color(0xFFFFFFFF);

  // ------------------------------------------------------------ 串流控制层
  // 以下取自 E:\POBR\_e2e\uu_rc\report.md 第 6 节（真机 1600x720 实测）。
  /// 抽屉面板底色（半透明叠加在画面上）。
  static const Color scrimPanel = Color(0xF22E2E2E);

  /// 抽屉内分组卡片底色。
  static const Color scrimCard = Color(0xFF3C3C3C);

  /// 抽屉内次级卡片 / 未选中分段。
  static const Color scrimCardAlt = Color(0xFF4A4A4A);

  /// 快捷键卡片底色。
  static const Color scrimShortcut = Color(0xFF2D2D2D);

  /// 键盘键帽底色。
  static const Color scrimKey = Color(0xFF3A3A3A);

  /// 控制层主文字。
  static const Color scrimText = Color(0xFFFFFFFF);

  /// 控制层次级文字。
  static const Color scrimMuted = Color(0xFFB0B0B0);

  /// 控制层说明文字。
  static const Color scrimNote = Color(0xFF9A9A9A);

  /// 左侧 HUD / 右侧工具轨的渐变暗化起点。
  static const Color scrimEdge = Color(0x99000000);

  /// 警示橙（卡片描边，report.md 3.6）。
  static const Color scrimWarnBorder = Color(0xFFC8791E);

  /// 键盘 Tab 选中字色（report.md 3.9）。
  static const Color scrimTabActive = Color(0xFF3D8BFD);

  // ------------------------------------------------------------ 尺寸
  /// 页面横向留白（`dimen` 16dp）。
  static const double pagePadding = 16;

  /// 卡片圆角（report.md：卡片 16）。
  static const double cardRadius = 16;

  /// 键帽圆角（report.md：键帽 10）。
  static const double keyRadius = 10;

  /// 快捷键卡片圆角（report.md：12）。
  static const double shortcutRadius = 12;

  /// 卡片之间的间距（report.md：16）。
  static const double cardGap = 16;

  /// 列表行高（手机竖屏 56dp）。
  static const double rowHeight = 56;

  /// 抽屉内列表行高（report.md：104px @1600 宽 → 逻辑 52）。
  static const double scrimRowHeight = 52;

  /// 快捷宫格单格尺寸（report.md：118x88 @1600 宽 → 逻辑 59x44）。
  static const double quickTileWidth = 59;
  static const double quickTileHeight = 44;
  static const double quickTileGap = 10;

  /// 工具轨宽度（report.md：110px @1600 宽 → 逻辑 55）。
  static const double railWidth = 55;

  /// 左侧 HUD 宽度（report.md：150px @1600 宽 → 逻辑 75）。
  static const double hudWidth = 75;

  /// 抽屉宽度占比（report.md：519 / 1600 ≈ 32%）。
  static const double drawerWidthFactor = 0.32;
}
