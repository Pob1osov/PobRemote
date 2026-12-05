import 'package:material_ui/material_ui.dart';

import '../background.dart';
import '../desktop/desktop_all_devices_view.dart';
import '../desktop/desktop_devices_view.dart';
import '../desktop/desktop_favorites_view.dart';
import '../desktop/desktop_sections.dart';
import '../desktop/desktop_sidebar.dart';
import '../scope.dart';
import '../settings.dart';
import '../sunshine_section.dart';
import 'add_device_page.dart';
import 'desktop_settings_page.dart';

/// Windows 端外壳：左侧 UU 式分组栏 + 右侧内容区。
///
/// 结构与原版远控 Windows 版一致（左侧可折叠分组导航、右侧整页内容），
/// 视觉仍沿用 PobR 的液态玻璃与青色主色；不出现账户、远程协助、无线副屏。
class DesktopShellPage extends StatefulWidget {
  const DesktopShellPage({
    super.key,
    this.sunshineBuilder,
    this.initialSection = PobrDesktopSection.devices,
    this.revealSettingsPeerHost = false,
  });

  /// 由宿主 App 注入的 Sunshine 门户面板构建器（设置页原样嵌入）。
  final SunshineSectionBuilder? sunshineBuilder;

  /// 启动时选中的分组；默认「我的设备」。仅用于宿主脚本指定首屏（真实窗口截图），
  /// 界面内切换不受影响。
  final PobrDesktopSection initialSection;

  /// 打开设置页时把「被控服务」区块滚到可见（真实窗口截图用，默认关闭）。
  final bool revealSettingsPeerHost;

  @override
  State<DesktopShellPage> createState() => _DesktopShellPageState();
}

class _DesktopShellPageState extends State<DesktopShellPage> {
  late PobrDesktopSection _section = widget.initialSection;

  void _select(PobrDesktopSection section) {
    if (_section == section) return;
    setState(() => _section = section);
  }

  void _openAddDevice() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const AddDevicePage(title: '添加被控端'),
      ),
    );
  }

  Widget _buildPage(PobrSettingsController settings) {
    switch (_section) {
      case PobrDesktopSection.devices:
        return PobrDesktopDevicesView(
          onOpenAddDevice: _openAddDevice,
          onOpenSettings: () => _select(PobrDesktopSection.settings),
        );
      case PobrDesktopSection.allDevices:
        return const PobrDesktopAllDevicesView();
      case PobrDesktopSection.favorites:
        return const PobrDesktopFavoritesView();
      case PobrDesktopSection.settings:
        return DesktopSettingsView(
          sunshineBuilder: widget.sunshineBuilder,
          revealPeerHost: widget.revealSettingsPeerHost,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final PobrSettingsController settings = PobrScope.settingsOf(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PobrBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: settings,
            builder: (BuildContext context, Widget? child) {
              final String localName = settings.deviceName.trim();
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PobrDesktopSidebar(
                    section: _section,
                    onSelected: _select,
                    localDeviceName: localName.isEmpty ? 'PobR 设备' : localName,
                  ),
                  Expanded(
                    child: ClipRect(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (Widget child, Animation<double> animation) {
                          return FadeTransition(opacity: animation, child: child);
                        },
                        // 页面贴顶铺满内容区。AnimatedSwitcher 默认的 Stack 是
                        // Alignment.center，会让内容较短的页面整体垂直居中、
                        // 标题浮到页面中部，与 UU 的顶部对齐结构不符。
                        layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
                          return Stack(
                            alignment: Alignment.topCenter,
                            fit: StackFit.expand,
                            children: <Widget>[
                              ...previousChildren,
                              if (currentChild != null) currentChild,
                            ],
                          );
                        },
                        child: KeyedSubtree(
                          key: ValueKey<PobrDesktopSection>(_section),
                          child: _buildPage(settings),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
