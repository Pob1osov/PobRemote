import 'package:material_ui/material_ui.dart';

/// 「我的设备」里使用的手机图标。
///
/// 源图来自 E:\\POBR\\AgentFiles\\phone.png（用户指定，见 C12），
/// 深色模式下整体反色，避免黑图标在黑底上看不见。
class PhoneDeviceIcon extends StatelessWidget {
  const PhoneDeviceIcon({super.key, this.size = 22, this.inverted = false, this.opacity = 1});

  final double size;

  /// true 时反色（深色模式用）。
  final bool inverted;

  final double opacity;

  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      'assets/phone.png',
      package: 'pobr_ui',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      isAntiAlias: true,
    );
    if (inverted) {
      image = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          -1, 0, 0, 0, 255,
          0, -1, 0, 0, 255,
          0, 0, -1, 0, 255,
          0, 0, 0, 1, 0,
        ]),
        child: image,
      );
    }
    if (opacity < 1) {
      image = Opacity(opacity: opacity, child: image);
    }
    return SizedBox(width: size, height: size, child: image);
  }
}

/// 深色模式判定的便捷封装：`PhoneDeviceIcon(inverted: PobrDark.isDark(context))`。
class PobrDark {
  const PobrDark._();

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
}