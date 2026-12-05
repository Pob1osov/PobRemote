import 'package:flutter/widgets.dart';

import 'sunshine/sunshine_controller.dart';
import 'sunshine/sunshine_settings_panel.dart';

/// Sunshine 设置区块的构建器签名：宿主可用它整体替换真实面板（测试或特殊布局）。
typedef SunshineSectionBuilder = Widget Function(BuildContext context);

/// 本机被控端（Sunshine）设置区块。
///
/// 默认渲染真实面板：连接本机门户、编辑全部配置键、配对审批与应用管理。
class SunshineSettingsSection extends StatelessWidget {
  const SunshineSettingsSection({super.key, this.builder, this.controller});

  /// 替换整个区块（优先级最高）。
  final SunshineSectionBuilder? builder;

  /// 注入控制器（测试用）；为 null 时使用全局共享实例。
  final SunshineController? controller;

  @override
  Widget build(BuildContext context) {
    final Widget? custom = builder?.call(context);
    if (custom != null) return custom;
    return SunshineSettingsPanel(controller: controller);
  }
}
