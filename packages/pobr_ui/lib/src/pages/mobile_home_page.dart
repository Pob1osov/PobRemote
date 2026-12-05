import 'package:material_ui/material_ui.dart';

import '../dock.dart';
import '../mobile/mobile_all_devices_page.dart';
import '../mobile/mobile_device_detail_page.dart';
import '../mobile/mobile_devices_view.dart';
import '../mobile/mobile_mine_page.dart';
import '../services.dart';
import '../uu/uu_kit.dart';
import 'add_device_page.dart';
import 'mobile_settings_page.dart';

/// Android 主控主界面：可控设备 / 我的两个页面 + 底部浮动 Dock。
///
/// 页面结构与配色按原版远控 v4.49.0 首页重绘（真机取证
/// E:\POBR\_e2e\uu_rc\00_home.png）；底部仍是 PobR 自己的悬浮 Dock
/// （设备 / 加号 / 齿轮），这是用户指定的导航形态，不改成 UU 的三 Tab。
class MobileHomePage extends StatefulWidget {
  const MobileHomePage({super.key});

  @override
  State<MobileHomePage> createState() => _MobileHomePageState();
}

class _MobileHomePageState extends State<MobileHomePage> {
  PobrDockSection _section = PobrDockSection.devices;

  bool get _mineSelected => _section == PobrDockSection.settings;

  void _onDockSelected(PobrDockSection section) {
    if (section == PobrDockSection.addDevice) {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const AddDevicePage()));
      return;
    }
    setState(() => _section = section);
  }

  Future<void> _openDevice(PobrDevice device) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MobileDeviceDetailPage(device: device),
      ),
    );
  }

  Future<void> _openAllDevices() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MobileAllDevicesPage()),
    );
  }

  Future<void> _openSettings() {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const MobileSettingsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Scaffold(
      backgroundColor: surfaces.page,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: IndexedStack(
                index: _mineSelected ? 1 : 0,
                children: <Widget>[
                  MobileDevicesView(
                    onOpenDevice: _openDevice,
                    onOpenAllDevices: _openAllDevices,
                  ),
                  MobileMinePage(onOpenSettings: _openSettings),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Center(
                  child: PobrDock(
                    selected: _section,
                    onSelected: _onDockSelected,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
