import 'package:material_ui/material_ui.dart';

import '../device_store.dart';
import '../scope.dart';
import '../services.dart';
import '../settings.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import 'mobile_device_platform.dart';
import 'mobile_device_thumb.dart';

/// 「可控设备」主视图：按原版远控 v4.49.0 首页版式重绘。
///
/// 结构（真机 E:\POBR\_e2e\uu_rc\00_home.png）：
/// 左上大标题「可控设备」+ 右上「全部设备」胶囊；「在线设备 N」「离线设备 N」
/// 可折叠分组；每台设备一张白卡：左侧 16:9 缩略图 + 中间设备名与平台角标 +
/// 右侧「>」。整卡可点进设备详情。
class MobileDevicesView extends StatefulWidget {
  const MobileDevicesView({
    super.key,
    required this.onOpenDevice,
    required this.onOpenAllDevices,
  });

  final ValueChanged<PobrDevice> onOpenDevice;
  final VoidCallback onOpenAllDevices;

  @override
  State<MobileDevicesView> createState() => _MobileDevicesViewState();
}

class _MobileDevicesViewState extends State<MobileDevicesView> {
  bool _onlineExpanded = true;
  bool _offlineExpanded = true;

  @override
  Widget build(BuildContext context) {
    final PobrDeviceStore store = PobrScope.devicesOf(context);
    final PobrSettingsController settings = PobrScope.settingsOf(context);
    return ListenableBuilder(
      listenable: store,
      builder: (BuildContext context, Widget? _) {
        final List<PobrDevice> devices = store.devices;
        final List<PobrDevice> online = devices
            .where((PobrDevice d) => d.online)
            .toList();
        final List<PobrDevice> offline = devices
            .where((PobrDevice d) => !d.online)
            .toList();
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double h = UuSurfaces.pagePadding(constraints.maxWidth);
            return ListView(
              padding: EdgeInsets.fromLTRB(h, 12, h, 148),
              children: <Widget>[
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: UuSurfaces.maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        UuHeadlineRow(
                          title: '可控设备',
                          subtitle: 'PobR 远程串流 · ${PobrColors.versionLabel}',
                          trailing: UuPill(
                            label: '全部设备',
                            icon: UuAssets.allDevices,
                            onTap: widget.onOpenAllDevices,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (devices.isEmpty)
                          UuCard(
                            onTap: widget.onOpenAllDevices,
                            child: const UuEmptyState(
                              title: '还没有添加设备',
                              hint: '点击下方 + 添加被控端',
                              illustration: UuAssets.emptyComputer,
                            ),
                          )
                        else ...<Widget>[
                          if (online.isNotEmpty) ...<Widget>[
                            UuGroupHeader(
                              label: '在线设备',
                              count: online.length,
                              expanded: _onlineExpanded,
                              onTap: () => setState(
                                () => _onlineExpanded = !_onlineExpanded,
                              ),
                            ),
                            if (_onlineExpanded)
                              for (final PobrDevice device in online)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _DeviceCard(
                                    device: device,
                                    deviceName: settings.deviceName,
                                    onTap: () => widget.onOpenDevice(device),
                                  ),
                                ),
                          ],
                          if (offline.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 4),
                            UuGroupHeader(
                              label: '离线设备',
                              count: offline.length,
                              expanded: _offlineExpanded,
                              onTap: () => setState(
                                () => _offlineExpanded = !_offlineExpanded,
                              ),
                            ),
                            if (_offlineExpanded)
                              for (final PobrDevice device in offline)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _DeviceCard(
                                    device: device,
                                    deviceName: settings.deviceName,
                                    onTap: () => widget.onOpenDevice(device),
                                  ),
                                ),
                          ],
                        ],
                        if (store.error != null) ...<Widget>[
                          const SizedBox(height: 12),
                          UuCard(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              '同步失败：${store.error}',
                              style: context.type.bodySmall?.copyWith(
                                color: UuSurfaces.of(context).danger,
                              ),
                            ),
                          ),
                        ],
                        if (devices.isNotEmpty)
                          const UuNote(
                            '设备来自本机已配对的被控端；点开设备卡可进入详情并开始串流。',
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.deviceName,
    required this.onTap,
  });

  final PobrDevice device;
  final String deviceName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final MobileDevicePlatform platform = mobilePlatformOf(device);
    final bool local = isLocalDevice(device, deviceName);
    return UuCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: <Widget>[
            MobileDeviceThumb(online: device.online, platform: platform),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          device.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.titleSmall?.copyWith(
                            color: surfaces.text,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (local) ...<Widget>[
                        const SizedBox(width: 6),
                        UuTag(
                          label: '本机',
                          background: surfaces.brandFill,
                          foreground: surfaces.brandOnFill,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      MobilePlatformBadge(platform: platform),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          device.endpoint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.bodySmall?.copyWith(
                            color: surfaces.note,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            UuChevron(color: surfaces.disabled),
          ],
        ),
      ),
    );
  }
}
