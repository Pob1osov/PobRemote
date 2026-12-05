import 'package:material_ui/material_ui.dart';

import '../lens/kit/lens_kit.dart';
import '../theme.dart';

/// 电脑端页面统一取用的 lens 玻璃令牌。
///
/// 浅色直接用 kit 的 lens light 令牌（与 [PobrPalette.light] 同源，数值一致）；
/// 深色换回 PobR 的青黑玻璃：kit 的深色是 ocean 蓝面（#233E59 92% 不透明），
/// 铺在页面深青底 #071214 上会变成第二种材质，深色页就「糊成一片玻璃板」。
/// 这里按 [PobrPalette.dark] 重新给一遍玻璃面、描边与文字，让深浅两套是同一块玻璃。
LensKitTokens pobrLensTokens(BuildContext context) {
  final PobrPalette palette = context.palette;
  if (!palette.isDark) {
    return LensKitTokens.lightTokens;
  }
  return LensKitTokens(
    brightness: Brightness.dark,
    text: palette.text,
    muted: palette.muted,
    accent: PobrColors.primary,
    focus: PobrColors.primaryLight,
    page: palette.backgroundTop,
    success: palette.online,
    onAccent: const Color(0xFF04211F),
    // 深色玻璃面保留一点透明度，BackdropFilter 的模糊与页面光斑才能透出来。
    surfaceFallback: palette.glassTint.withValues(alpha: 0.82),
    surfaceSolid: const Color(0xFF123033),
    glassBorder: palette.glassBorderTop,
    highlight: const Color(0x8CFFFFFF),
    menuHover: const Color(0x24FFFFFF),
    choicePressedText: const Color(0xFFD6F7F5),
    choicePressedOutline: const Color(0xFF7FD9D5),
    wellIcon: const Color(0xFFCFE7E4),
    pressedInk: const Color(0xFFBFF7E4),
    stageBg: palette.backgroundTop,
    shadowColor: palette.glassShadow,
  );
}

/// 面板内的小节标题（原来是写死的 14.5 / w600）。
TextStyle pobrPanelTitleStyle(BuildContext context) =>
    context.type.titleSmall!.copyWith(color: context.palette.text);

/// 面板内的说明文字（原来是写死的 12 / palette.muted）。
TextStyle pobrPanelHintStyle(BuildContext context) =>
    context.type.bodySmall!.copyWith(color: context.palette.muted);

/// 面板内的正文（原来是写死的 13 / palette.muted）。
TextStyle pobrPanelBodyStyle(BuildContext context) =>
    context.type.bodyMedium!.copyWith(color: context.palette.muted);

/// 面板内的强提示（原来是写死的 12.5 / PobrColors.danger）。
TextStyle pobrPanelErrorStyle(BuildContext context) =>
    context.type.bodySmall!.copyWith(color: PobrColors.danger);

/// 面板内的成功提示（原来是写死的 12.5 / PobrColors.online）。
TextStyle pobrPanelSuccessStyle(BuildContext context) =>
    context.type.bodySmall!.copyWith(color: PobrColors.online);

/// 统计格里的数值：等宽数字 + 语义标题字阶。
TextStyle pobrStatValueStyle(BuildContext context) => PobrFonts.mono(
  context.type.titleMedium!.copyWith(color: context.palette.text),
);

/// 统计格里的标签。
TextStyle pobrStatLabelStyle(BuildContext context) =>
    context.type.labelSmall!.copyWith(color: context.palette.faint);


/// LensChoices 是「多选胶囊」语义：点一下把选项加入集合（再点取消）。
///
/// 单选场景要取「相对 [current] 新出现的那一项」；返回 null 表示这次点击只是
/// 取消了当前选项，调用方应保持原值不动（避免把取消误当成选择）。
String? pobrPickedChoice(Set<String> next, String current) {
  for (final String value in next) {
    if (value != current) {
      return value;
    }
  }
  return null;
}
