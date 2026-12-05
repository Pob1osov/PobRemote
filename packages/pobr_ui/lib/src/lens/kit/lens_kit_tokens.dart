import 'package:material_ui/material_ui.dart';

/// lens 设计系统的 Flutter token 层（只读镜像，不依赖 theme.dart）。
///
/// 数值来源（逐条抄录，未自行发明）：
/// - E:\POBR\_src\design-systems\design-systems-main\lens\lab\design-system\tokens.json
/// - E:\POBR\_src\design-systems\design-systems-main\lens\lens.html :root
/// - 深色态取自 lens.html 的 data-scene="ocean" 变体
///
/// 一份 token 同时描述浅色与深色。默认由 [LensKitTokens.of] 依据
/// Theme.of(context).brightness 选择；每个组件都允许显式传入覆盖。
@immutable
class LensKitTokens {
  const LensKitTokens({
    required this.brightness,
    required this.text,
    required this.muted,
    required this.accent,
    required this.focus,
    required this.page,
    required this.success,
    required this.onAccent,
    required this.surfaceFallback,
    required this.surfaceSolid,
    required this.glassBorder,
    required this.highlight,
    required this.menuHover,
    required this.choicePressedText,
    required this.choicePressedOutline,
    required this.wellIcon,
    required this.pressedInk,
    required this.stageBg,
    required this.shadowColor,
  });

  /// 浅色：lens.html :root 的可用值。
  const LensKitTokens.light()
      : this(
          brightness: Brightness.light,
          text: const Color(0xFF22252B),
          muted: const Color(0xFF6B7079),
          accent: const Color(0xFF2875ED),
          focus: const Color(0xFF2576E8),
          page: const Color(0xFFF7F8FA),
          success: const Color(0xFF236442),
          onAccent: const Color(0xFFFFFFFF),
          surfaceFallback: const Color(0x4DF5FAFF),
          surfaceSolid: const Color(0xFFEEF2F8),
          glassBorder: const Color(0x61FFFFFF),
          highlight: const Color(0x99FFFFFF),
          menuHover: const Color(0x55FFFFFF),
          choicePressedText: const Color(0xFF215887),
          choicePressedOutline: const Color(0x7549709B),
          wellIcon: const Color(0xFF3C5462),
          pressedInk: const Color(0xFF206747),
          stageBg: const Color(0xFFF7F8FA),
          shadowColor: const Color(0x4D213552),
        );

  /// 深色：lens.html data-scene="ocean"。
  const LensKitTokens.dark()
      : this(
          brightness: Brightness.dark,
          text: const Color(0xFFF2F7FC),
          muted: const Color(0xFFA9C6DD),
          accent: const Color(0xFF6AA8FF),
          focus: const Color(0xFF8FC0FF),
          page: const Color(0xFF193F64),
          success: const Color(0xFFD8F6E5),
          onAccent: const Color(0xFF0A1A2A),
          surfaceFallback: const Color(0xEB233E59),
          surfaceSolid: const Color(0xFF2B4A66),
          glassBorder: const Color(0x59FFFFFF),
          highlight: const Color(0x8CFFFFFF),
          menuHover: const Color(0x2BA2D4E5),
          choicePressedText: const Color(0xFFDEEEFF),
          choicePressedOutline: const Color(0xFFA9C8E4),
          wellIcon: const Color(0xFFD3E8FA),
          pressedInk: const Color(0xFFD6FFED),
          stageBg: const Color(0xFF193F64),
          shadowColor: const Color(0x66081B2C),
        );

  final Brightness brightness;
  final Color text;
  final Color muted;
  final Color accent;
  final Color focus;
  final Color page;
  final Color success;
  final Color onAccent;
  final Color surfaceFallback;
  final Color surfaceSolid;
  final Color glassBorder;
  final Color highlight;
  final Color menuHover;
  final Color choicePressedText;
  final Color choicePressedOutline;
  final Color wellIcon;
  final Color pressedInk;
  final Color stageBg;
  final Color shadowColor;

  static const LensKitTokens lightTokens = LensKitTokens.light();
  static const LensKitTokens darkTokens = LensKitTokens.dark();

  /// 跟随 Theme 的明暗；显式覆盖优先。
  static LensKitTokens of(BuildContext context, {LensKitTokens? override}) {
    if (override != null) {
      return override;
    }
    return Theme.of(context).brightness == Brightness.dark
        ? darkTokens
        : lightTokens;
  }

  // ---------------------------------------------------------------- radius
  /// chrome 14 / panel 34 / lens 60 / pill 999（tokens.json）。
  static const double radiusChrome = 14;
  static const double radiusPanel = 34;
  static const double radiusLens = 60;
  static const double radiusPill = 999;
  /// components.css 里 .lg-lens 实际用 48（:root 的 lens 60 是给更大的镜片容器）。
  static const double radiusLensComponent = 48;
  /// .lg-notification 26 / .lg-toggle-tile 22 / .lg-menu-popover 20 /
  /// .lg-menu-item 13 / .lg-card 34 / .lg-dock 27 / .lg-segment-indicator 23。
  static const double radiusNotification = 26;
  static const double radiusTile = 22;
  static const double radiusPopover = 20;
  static const double radiusMenuItem = 13;
  static const double radiusCard = 34;
  static const double radiusDock = 27;
  static const double radiusDockIndicator = 23;

  // ----------------------------------------------------------------- space
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  // --------------------------------------------------------------- motion
  /// spring cubic-bezier(.2,.9,.25,1.22)
  static const Cubic spring = Cubic(0.2, 0.9, 0.25, 1.22);
  /// .lg-segment-indicator / progress / bar 用的收束曲线 cubic-bezier(.16,1,.3,1)
  static const Cubic settle = Cubic(0.16, 1, 0.3, 1);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration feedback = Duration(milliseconds: 520);
  static const Duration indicator = Duration(milliseconds: 280);
  static const Duration barFill = Duration(milliseconds: 450);
  static const Duration menuOpen = Duration(milliseconds: 220);
  static const Duration menuClose = Duration(milliseconds: 150);
  static const Duration wave = Duration(milliseconds: 3600);

  // --------------------------------------------------------------- optics
  static const Color opticalGold = Color(0xFFE2B54E);
  static const Color opticalGreen = Color(0xFF52BB83);
  static const Color opticalLight = Color(0xFF90E8FA);
  static const Color fiber = Color(0xFFEAFFFF);
  static const Color chartLine = Color(0xFF357E75);
  static const Color chartArea = Color(0xFF7FB7AA);
  static const Color chartGuide = Color(0xFF648B83);
  static const Color chartScrub = Color(0xFF4B9785);

  /// 分类色（showcase-data.js showcaseCategories）。
  static const Color categoryDesign = Color(0xFF4D9689);
  static const Color categoryReading = Color(0xFF658DC3);
  static const Color categoryBuilding = Color(0xFFAA8EBD);
  static const Color categoryPlanning = Color(0xFFC2A061);

  /// 60% 平滑圆角（复用 smooth_rrect.dart 的默认值）。
  static const double smoothing = 0.6;

  static const double iconSize = 20;
  static const double iconStroke = 1.65;
  static const double minTouch = 44;

  static const List<String> fontFallback = <String>[
    '-apple-system',
    'BlinkMacSystemFont',
    'Segoe UI',
    'PingFang SC',
    'Microsoft YaHei',
  ];

  TextStyle get bodyStyle => TextStyle(
        fontSize: 16,
        height: 1.5,
        color: text,
        fontFamilyFallback: fontFallback,
      );

  TextStyle get controlStyle => TextStyle(
        fontSize: 14,
        height: 1.35,
        color: text,
        fontFamilyFallback: fontFallback,
      );

  TextStyle get captionStyle => TextStyle(
        fontSize: 12,
        height: 1.4,
        color: muted,
        fontFamilyFallback: fontFallback,
      );

  TextStyle get labelStyle => TextStyle(
        fontSize: 13,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: text,
        fontFamilyFallback: fontFallback,
      );

  /// .lg-surface 的投影：0 12px 24px -12px #2135524d（Flutter 无内阴影，
  /// 内高光由 LensGlass 的描边绘制补足）。
  List<BoxShadow> get surfaceShadow => <BoxShadow>[
        BoxShadow(
          color: shadowColor,
          offset: const Offset(0, 12),
          blurRadius: 24,
          spreadRadius: -12,
        ),
      ];

  /// 选中的光色（.lg-choice 用 currentColor 的 38% 混色）。
  Color selectedInk(Color optical) =>
      Color.alphaBlend(optical.withValues(alpha: 0.38), const Color(0xFF152D34));

  Color get wellShadowTop => brightness == Brightness.dark
      ? const Color(0x44000000)
      : const Color(0x35263956);

  Color get wellInnerHighlight => brightness == Brightness.dark
      ? const Color(0x33000000)
      : const Color(0xB0FFFFFF);
}
