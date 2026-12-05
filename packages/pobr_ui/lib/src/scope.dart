import 'package:flutter/widgets.dart';

import 'device_store.dart';
import 'services.dart';
import 'settings.dart';

/// 依赖注入点：App 入口把服务实现、设置、设备状态注入 UI 树。
class PobrScope extends InheritedWidget {
  const PobrScope({
    super.key,
    required this.services,
    required this.settings,
    required this.devices,
    required super.child,
  });

  final PobrServices services;
  final PobrSettingsController settings;
  final PobrDeviceStore devices;

  static PobrScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PobrScope>();
    assert(scope != null, '未找到 PobrScope，请用 PobrMobileApp / PobrDesktopApp 包裹。');
    return scope!;
  }

  static PobrServices servicesOf(BuildContext context) => of(context).services;

  static PobrSettingsController settingsOf(BuildContext context) =>
      of(context).settings;

  static PobrDeviceStore devicesOf(BuildContext context) => of(context).devices;

  @override
  bool updateShouldNotify(PobrScope oldWidget) {
    return services != oldWidget.services ||
        settings != oldWidget.settings ||
        devices != oldWidget.devices;
  }
}
