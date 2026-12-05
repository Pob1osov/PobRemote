import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import 'smooth_rrect.dart';

/// PobR 设计系统色板与尺度。
///
/// 圆角与间距对齐 lens 设计系统的 :root 令牌（见 [PobrLens]），
/// 旧名保持不变以免破坏既有调用点。
abstract final class PobrColors {
  static const Color primary = Color(0xFF00C8C8);
  static const Color primaryDeep = Color(0xFF00A0A0);
  static const Color primaryLight = Color(0xFF5BE6E6);
  static const Color online = Color(0xFF19B36B);
  static const Color danger = Color(0xFFE2564D);
  static const Color warning = Color(0xFFE3A03C);

  /// --lg-radius-chrome：按钮 / 输入框 / chip 等控件。
  static const double radiusSm = PobrLens.radiusChrome;

  /// 介于控件与面板之间的过渡圆角（lens 无对应令牌，保留给旧调用点）。
  static const double radiusMd = 18;

  /// --lg-radius-panel：卡片 / 侧栏面板。
  static const double radiusLg = PobrLens.radiusPanel;

  /// --lg-radius-lens：透镜 / 大圆角容器。
  static const double radiusXl = PobrLens.radiusLens;

  static const List<String> qualityOptions = <String>['720p', '1080p', '1440p'];
  static const List<int> fpsOptions = <int>[60, 120];
  static const String versionLabel = 'Alpha v0.0.115';
  static const String repositoryLabel = 'PobRemote';
}

/// lens 设计系统（1.1.0-showcase.1）令牌的 Flutter 镜像。
///
/// 数值来源：`lab/design-system/tokens.css` 的 `:root` 变量与 `tokens.json`，
/// 两端页面、组件层、玻璃层都从这里取同一套数值。
abstract final class PobrLens {
  // ---------------------------------------------------------------- 颜色
  /// --lg-color-text
  static const Color text = Color(0xFF22252B);

  /// --lg-color-muted
  static const Color muted = Color(0xFF6B7079);

  /// --lg-color-accent
  static const Color accent = Color(0xFF2875ED);

  /// --lg-color-focus
  static const Color focus = Color(0xFF2576E8);

  /// --lg-color-page
  static const Color page = Color(0xFFF7F8FA);

  /// --lg-color-success
  static const Color success = Color(0xFF236442);

  /// ocean 深色场景（lens.html data-scene="ocean"）的文字色。
  static const Color oceanText = Color(0xFFF2F7FC);

  /// ocean 深色场景的页面底色。
  static const Color oceanPage = Color(0xFF193F64);

  /// ocean 深色场景的玻璃面色（#233e59 的 92% 不透明度）。
  static const Color oceanSurface = Color(0xFF233E59);
  static const double oceanSurfaceOpacity = 0.92;

  // ---------------------------------------------------------------- 字体
  /// --lg-font-body
  static const double fontBody = 16;

  /// --lg-font-control
  static const double fontControl = 14;

  /// --lg-font-caption
  static const double fontCaption = 12;

  // ---------------------------------------------------------------- 间距
  /// --lg-space-xs
  static const double spaceXs = 4;

  /// --lg-space-sm
  static const double spaceSm = 8;

  /// --lg-space-md
  static const double spaceMd = 16;

  /// --lg-space-lg
  static const double spaceLg = 24;

  /// --lg-space-xl
  static const double spaceXl = 32;

  // ---------------------------------------------------------------- 圆角
  /// --lg-radius-chrome
  static const double radiusChrome = 14;

  /// --lg-radius-panel
  static const double radiusPanel = 34;

  /// --lg-radius-lens
  static const double radiusLens = 60;

  /// --lg-radius-pill
  static const double radiusPill = 999;

  /// 控件的 60% 平滑圆角。
  static const SmoothBorderRadius chrome = SmoothBorderRadius(radiusChrome);

  /// 面板的 60% 平滑圆角。
  static const SmoothBorderRadius panel = SmoothBorderRadius(radiusPanel);

  /// 透镜的 60% 平滑圆角。
  static const SmoothBorderRadius lens = SmoothBorderRadius(radiusLens);

  // ---------------------------------------------------------------- 表面
  /// --lg-surface-fallback：rgba(245, 250, 255, 0.30)
  static const Color surfaceFallback = Color(0x4DF5FAFF);

  /// --lg-surface-solid
  static const Color surfaceSolid = Color(0xFFEEF2F8);

  /// --lg-surface-shadow 的内侧上方高光（inset 0 1px 0 #fff9）。
  static const Color highlightTop = Color(0x99FFFFFF);

  /// --lg-surface-shadow 的内侧左侧高光（inset 1px 0 0 #fff3）。
  static const Color highlightSide = Color(0x33FFFFFF);

  /// --lg-surface-shadow 的外阴影色（0 12px 24px -12px #2135524d）。
  static const Color shadowTint = Color(0x4D213552);
  static const double shadowBlur = 24;
  static const double shadowOffsetY = 12;
  static const double shadowSpread = -12;

  /// 面板外阴影：0 12px 24px -12px。
  static const List<BoxShadow> surfaceShadows = <BoxShadow>[
    BoxShadow(
      color: shadowTint,
      blurRadius: shadowBlur,
      offset: Offset(0, shadowOffsetY),
      spreadRadius: shadowSpread,
    ),
  ];

  // ---------------------------------------------------------------- 动效
  /// --lg-ease-spring
  static const Cubic spring = Cubic(0.2, 0.9, 0.25, 1.22);

  /// tokens.json motion.elasticity
  static const double elasticity = 0.7;

  /// --lg-duration-fast
  static const Duration fast = Duration(milliseconds: 160);

  /// --lg-duration-normal
  static const Duration normal = Duration(milliseconds: 240);

  /// --lg-duration-feedback
  static const Duration feedback = Duration(milliseconds: 520);

  /// tokens.json optics.flowDuration
  static const Duration flow = Duration(milliseconds: 1100);

  // ---------------------------------------------------------------- 光学
  static const Color opticGold = Color(0xFFE2B54E);
  static const Color opticGreen = Color(0xFF52BB83);
  static const Color opticLight = Color(0xFF90E8FA);
  static const double magnification = 1.8;

  // ---------------------------------------------------------------- 图标
  static const double iconSize = 20;
  static const double iconStroke = 1.65;
}

/// 两端字体策略：只用系统字体，不打包任何字体文件。
///
/// Windows 统一用系统自带的 Microsoft YaHei UI 同时排中英文：此前交给引擎默认族时，
/// 西文落到 Segoe UI、中文落到 Microsoft YaHei，同一条文案里两种字体的字面高度与
/// 基线不一致，看起来就是「中文字符大小不一」。Android 交给系统（Roboto + Noto/思源），
/// 不指定族名即为系统默认。
abstract final class PobrFonts {
  static bool get _windows => defaultTargetPlatform == TargetPlatform.windows;
  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  /// 界面主族；返回 null 表示交给平台默认字体。
  static String? get uiFamily => _windows ? 'Microsoft YaHei UI' : null;

  /// 主族缺失时的兜底族（macOS / Android 上仍走系统 CJK 字体）。
  static List<String>? get uiFallback {
    if (_windows) {
      return const <String>[
        'Microsoft YaHei',
        'Segoe UI',
        'PingFang SC',
        'Noto Sans SC',
      ];
    }
    if (_android) {
      return const <String>['Noto Sans CJK SC', 'Noto Sans SC', 'Roboto'];
    }
    return null;
  }

  /// 数字 / 等宽场景的系统等宽族。
  static String get monoFamily {
    if (_windows) return 'Consolas';
    if (_android) return 'monospace';
    return 'Menlo';
  }

  static List<String> get monoFallback {
    if (_windows) return const <String>['Cascadia Mono', 'Courier New', 'monospace'];
    if (_android) return const <String>['Courier New', 'monospace'];
    return const <String>['monospace'];
  }

  /// 给任意样式套上系统字体族（保留字号 / 字重 / 行高）。
  static TextStyle ui(TextStyle style) => style.copyWith(
    fontFamily: uiFamily,
    fontFamilyFallback: uiFallback,
  );

  /// 给任意样式套上系统等宽族。
  static TextStyle mono(TextStyle style) => style.copyWith(
    fontFamily: monoFamily,
    fontFamilyFallback: monoFallback,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );
}

/// 主题扩展：所有界面通过它取当前明暗模式下的玻璃/文字/背景颜色。
@immutable
class PobrPalette extends ThemeExtension<PobrPalette> {
  const PobrPalette({
    required this.brightness,
    required this.text,
    required this.muted,
    required this.faint,
    required this.backgroundTop,
    required this.backgroundBottom,
    required this.glassTint,
    required this.glassOpacity,
    required this.glassBorderTop,
    required this.glassBorderBottom,
    required this.glassShadow,
    required this.blobPrimary,
    required this.blobSecondary,
    required this.blobWarm,
    required this.chipTint,
    required this.online,
    required this.offline,
    required this.danger,
  });

  final Brightness brightness;
  final Color text;
  final Color muted;
  final Color faint;
  final Color backgroundTop;
  final Color backgroundBottom;
  final Color glassTint;
  final double glassOpacity;
  final Color glassBorderTop;
  final Color glassBorderBottom;
  final Color glassShadow;
  final Color blobPrimary;
  final Color blobSecondary;
  final Color blobWarm;
  final Color chipTint;
  final Color online;
  final Color offline;
  final Color danger;

  bool get isDark => brightness == Brightness.dark;

  static PobrPalette of(BuildContext context) {
    return Theme.of(context).extension<PobrPalette>() ?? PobrPalette.light;
  }

  /// 浅色：文字 / 次要 / 底色 / 玻璃面 / 高光 / 阴影全部取 lens :root 令牌。
  static const PobrPalette light = PobrPalette(
    brightness: Brightness.light,
    text: PobrLens.text,
    muted: PobrLens.muted,
    faint: Color(0xFF979CA5),
    backgroundTop: PobrLens.page,
    backgroundBottom: PobrLens.surfaceSolid,
    glassTint: Color(0xFFF5FAFF),
    glassOpacity: 0.30,
    glassBorderTop: PobrLens.highlightTop,
    glassBorderBottom: PobrLens.highlightSide,
    glassShadow: PobrLens.shadowTint,
    blobPrimary: Color(0x2A00C8C8),
    blobSecondary: Color(0x242875ED),
    blobWarm: Color(0x1FF5B65C),
    chipTint: Color(0x66FFFFFF),
    online: Color(0xFF19B36B),
    offline: Color(0xFF9AA0A8),
    danger: Color(0xFFD94B43),
  );

  /// 深色：保留 PobR 的青黑玻璃底（品牌基调），文字与描边对齐 lens ocean 场景。
  static const PobrPalette dark = PobrPalette(
    brightness: Brightness.dark,
    text: PobrLens.oceanText,
    muted: Color(0xFF9FB2BE),
    faint: Color(0xFF6B8496),
    backgroundTop: Color(0xFF071214),
    backgroundBottom: Color(0xFF0C1B1D),
    glassTint: Color(0xFF0B2427),
    glassOpacity: 0.52,
    glassBorderTop: Color(0x59FFFFFF),
    glassBorderBottom: Color(0x1AFFFFFF),
    glassShadow: Color(0x66000000),
    blobPrimary: Color(0x4400C8C8),
    blobSecondary: Color(0x3D2E7BFF),
    blobWarm: Color(0x2EF5A64C),
    chipTint: Color(0x1FFFFFFF),
    online: Color(0xFF3BD98C),
    offline: Color(0xFF6F8281),
    danger: Color(0xFFFF7A70),
  );

  @override
  PobrPalette copyWith({
    Brightness? brightness,
    Color? text,
    Color? muted,
    Color? faint,
    Color? backgroundTop,
    Color? backgroundBottom,
    Color? glassTint,
    double? glassOpacity,
    Color? glassBorderTop,
    Color? glassBorderBottom,
    Color? glassShadow,
    Color? blobPrimary,
    Color? blobSecondary,
    Color? blobWarm,
    Color? chipTint,
    Color? online,
    Color? offline,
    Color? danger,
  }) {
    return PobrPalette(
      brightness: brightness ?? this.brightness,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      faint: faint ?? this.faint,
      backgroundTop: backgroundTop ?? this.backgroundTop,
      backgroundBottom: backgroundBottom ?? this.backgroundBottom,
      glassTint: glassTint ?? this.glassTint,
      glassOpacity: glassOpacity ?? this.glassOpacity,
      glassBorderTop: glassBorderTop ?? this.glassBorderTop,
      glassBorderBottom: glassBorderBottom ?? this.glassBorderBottom,
      glassShadow: glassShadow ?? this.glassShadow,
      blobPrimary: blobPrimary ?? this.blobPrimary,
      blobSecondary: blobSecondary ?? this.blobSecondary,
      blobWarm: blobWarm ?? this.blobWarm,
      chipTint: chipTint ?? this.chipTint,
      online: online ?? this.online,
      offline: offline ?? this.offline,
      danger: danger ?? this.danger,
    );
  }

  @override
  PobrPalette lerp(ThemeExtension<PobrPalette>? other, double t) {
    if (other is! PobrPalette) return this;
    return PobrPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      backgroundTop: Color.lerp(backgroundTop, other.backgroundTop, t)!,
      backgroundBottom: Color.lerp(backgroundBottom, other.backgroundBottom, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      glassOpacity: glassOpacity + (other.glassOpacity - glassOpacity) * t,
      glassBorderTop: Color.lerp(glassBorderTop, other.glassBorderTop, t)!,
      glassBorderBottom: Color.lerp(glassBorderBottom, other.glassBorderBottom, t)!,
      glassShadow: Color.lerp(glassShadow, other.glassShadow, t)!,
      blobPrimary: Color.lerp(blobPrimary, other.blobPrimary, t)!,
      blobSecondary: Color.lerp(blobSecondary, other.blobSecondary, t)!,
      blobWarm: Color.lerp(blobWarm, other.blobWarm, t)!,
      chipTint: Color.lerp(chipTint, other.chipTint, t)!,
      online: Color.lerp(online, other.online, t)!,
      offline: Color.lerp(offline, other.offline, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

/// 语义取字入口：组件一律通过 `context.type` / `context.palette` 取样式，
/// 不再写死 fontSize。
extension PobrThemeAccess on BuildContext {
  /// 当前主题的语义字阶（display / headline / title / body / label）。
  TextTheme get type => Theme.of(this).textTheme;

  /// 当前明暗模式的色板。
  PobrPalette get palette => PobrPalette.of(this);
}

/// PobR 亮色 / 深色主题。
abstract final class PobrTheme {
  static ThemeData get light => _build(Brightness.light, PobrPalette.light);
  static ThemeData get dark => _build(Brightness.dark, PobrPalette.dark);

  /// 语义字阶：15 个槽位全部显式给出字号与行高，避免出现「只设 height 不设字号」
  /// 导致的中文大小跳变。数值取自工程里原有字号的公约数（40/34/27/24/22/20/19/
  /// 17/16/14.5/13.5/12/14/12/11），组件一律按语义槽位取样式，不再自己写
  /// 12.5 / 11.5 / 10.5 这类零散半像素值——那正是「中文字符大小不一」的根因：
  /// Windows 的 Microsoft YaHei UI 与 Android 的思源对半像素字号取整方式不同。
  static const TextTheme _scale = TextTheme(
    displayLarge: TextStyle(
      fontSize: 40,
      fontWeight: FontWeight.w800,
      height: 1.1,
      letterSpacing: -1.0,
    ),
    displayMedium: TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w800,
      height: 1.12,
      letterSpacing: -0.8,
    ),
    displaySmall: TextStyle(
      fontSize: 27,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.2,
    ),
    headlineLarge: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w800,
      height: 1.18,
      letterSpacing: -0.4,
    ),
    headlineMedium: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -0.3,
    ),
    headlineSmall: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: 0.4,
    ),
    titleLarge: TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.25,
    ),
    titleMedium: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    titleSmall: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    bodyLarge: TextStyle(fontSize: 14.5, height: 1.4),
    bodyMedium: TextStyle(fontSize: 13.5, height: 1.45),
    bodySmall: TextStyle(fontSize: 12, height: 1.45),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.2,
      letterSpacing: 0.1,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.2,
      letterSpacing: 0.2,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      height: 1.2,
      letterSpacing: 0.4,
    ),
  );

  static ThemeData _build(Brightness brightness, PobrPalette palette) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: PobrColors.primary,
      brightness: brightness,
    ).copyWith(
      primary: PobrColors.primary,
      surface: palette.backgroundTop,
      error: palette.danger,
    );

    final baseText = _scale
        .apply(
          bodyColor: palette.text,
          displayColor: palette.text,
          fontFamily: PobrFonts.uiFamily,
          fontFamilyFallback: PobrFonts.uiFallback,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      fontFamily: PobrFonts.uiFamily,
      fontFamilyFallback: PobrFonts.uiFallback,
      textTheme: baseText,
      scaffoldBackgroundColor: const Color(0x00000000),
      canvasColor: palette.backgroundTop,
      splashFactory: NoSplash.splashFactory,
      highlightColor: const Color(0x00000000),
      hoverColor: const Color(0x0F00C8C8),
      extensions: <ThemeExtension<dynamic>>[palette],
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: PobrColors.primary,
        selectionColor: PobrColors.primary.withValues(alpha: 0.24),
        selectionHandleColor: PobrColors.primary,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0x00000000),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.text,
        contentTextStyle: baseText.bodyMedium?.copyWith(color: palette.backgroundTop),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(PobrColors.radiusMd)),
        ),
      ),
    );
  }
}
