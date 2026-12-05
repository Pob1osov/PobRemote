import 'package:material_ui/material_ui.dart';

import '../device_store.dart';
import '../scope.dart';
import '../services.dart';
import '../uu/uu_kit.dart';
import 'mobile_device_detail_page.dart';
import 'mobile_device_platform.dart';
import 'mobile_device_thumb.dart';

/// 全部设备页：按原版远控 v4.49.0 版式重绘。
///
/// 左「<」+ 居中标题「全部设备」；按「手机/平板」「电脑」分组；每行 =
/// 平台图标 + 名称（+「本机」标签）+ 右侧「>」。
class MobileAllDevicesPage extends StatelessWidget {
  const MobileAllDevicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final PobrDeviceStore store = PobrScope.devicesOf(context);
    final String localName = PobrScope.settingsOf(context).deviceName;
    return UuPageScaffold(
      child: ListenableBuilder(
        listenable: store,
        builder: (BuildContext context, Widget? child) {
          final List<PobrDevice> phones = <PobrDevice>[];
          final List<PobrDevice> computers = <PobrDevice>[];
          for (final PobrDevice device in store.devices) {
            if (mobilePlatformOf(device) == MobileDevicePlatform.phone) {
              phones.add(device);
            } else {
              computers.add(device);
            }
          }
          return Column(
            children: <Widget>[
              UuPageHeader(
                title: '全部设备',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final double h = UuSurfaces.pagePadding(
                      constraints.maxWidth,
                    );
                    return ListView(
                      padding: EdgeInsets.fromLTRB(h, 6, h, 28),
                      children: <Widget>[
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: UuSurfaces.maxContentWidth,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                if (store.devices.isEmpty)
                                  const UuCard(
                                    child: UuEmptyState(
                                      title: '还没有添加设备',
                                      hint: '回到可控设备页，点击下方 + 添加被控端',
                                    ),
                                  ),
                                if (phones.isNotEmpty)
                                  _GroupSection(
                                    label: '手机/平板',
                                    devices: phones,
                                    localName: localName,
                                    onOpen: (PobrDevice device) =>
                                        _openDetail(context, device),
                                  ),
                                if (phones.isNotEmpty &&
                                    computers.isNotEmpty)
                                  const SizedBox(height: 20),
                                if (computers.isNotEmpty)
                                  _GroupSection(
                                    label: '电脑',
                                    devices: computers,
                                    localName: localName,
                                    onOpen: (PobrDevice device) =>
                                        _openDetail(context, device),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openDetail(BuildContext context, PobrDevice device) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            MobileDeviceDetailPage(device: device),
      ),
    );
  }
}

class _GroupSection extends StatelessWidget {
  const _GroupSection({
    required this.label,
    required this.devices,
    required this.localName,
    required this.onOpen,
  });

  final String label;
  final List<PobrDevice> devices;
  final String localName;
  final ValueChanged<PobrDevice> onOpen;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UuSectionTitle(
          label: '$label ${devices.length}',
          padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
        ),
        UuCard(
          child: Column(
            children: <Widget>[
              for (int i = 0; i < devices.length; i++)
                UuListRow(
                  label: devices[i].name,
                  leading: MobilePlatformTile(
                    platform: mobilePlatformOf(devices[i]),
                    size: 32,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (isLocalDevice(devices[i], localName)) ...<Widget>[
                        UuTag(
                          label: '本机',
                          background: surfaces.brandFill,
                          foreground: surfaces.brandOnFill,
                        ),
                        const SizedBox(width: 8),
                      ],
                      UuChevron(color: surfaces.disabled, size: 15),
                    ],
                  ),
                  showDivider: i != devices.length - 1,
                  onTap: () => onOpen(devices[i]),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
