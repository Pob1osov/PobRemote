import 'package:material_ui/material_ui.dart';

import '../device_store.dart';
import '../hand_drawn_icons.dart';
import '../lens/kit/lens_kit.dart';
import '../phone_icon.dart';
import '../scope.dart';
import '../services.dart';
import '../theme.dart';
import 'desktop_common.dart';
import 'desktop_device_detail_view.dart';
import 'desktop_icons.dart';
import 'desktop_lens.dart';

/// 全部设备页：按「电脑」「手机/平板」分组列出本机、已配对主机和附加设备。
///
/// 分组标题带数量与折叠箭头，行内是平台图标 + 名称 + 在线点 + 「本机」标签 + ⓘ；
/// 非本机行右侧多一个 ›，点整行进入设备详情。
///
/// v113：分组体换成 lens 玻璃面板；折叠交互、分组顺序与文案保持不变（没有改成
/// LensTabs，因为 tabs 会丢掉折叠与两组同屏可见的结构）。
class PobrDesktopAllDevicesView extends StatefulWidget {
  const PobrDesktopAllDevicesView({
    super.key,
    this.extraComputers = const <PobrDevice>[],
    this.extraPhones = const <PobrDevice>[],
  });

  /// 追加展示的电脑设备（截图 / 集成测试 fixture 用；产品默认不注入假数据）。
  final List<PobrDevice> extraComputers;

  /// 追加展示的手机 / 平板设备（同上）。
  final List<PobrDevice> extraPhones;

  @override
  State<PobrDesktopAllDevicesView> createState() =>
      _PobrDesktopAllDevicesViewState();
}

class _PobrDesktopAllDevicesViewState extends State<PobrDesktopAllDevicesView> {
  bool _computersExpanded = true;
  bool _phonesExpanded = true;

  @override
  Widget build(BuildContext context) {
    final PobrDeviceStore store = PobrScope.devicesOf(context);
    final String localName = PobrScope.settingsOf(context).deviceName.trim();
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, Widget? _) {
        final List<_DeviceEntry> computers = <_DeviceEntry>[
          _DeviceEntry(
            name: localName.isEmpty ? 'PobR 设备' : localName,
            host: '127.0.0.1',
            port: 47989,
            isPhone: false,
            isLocal: true,
            online: true,
          ),
        ];
        for (final PobrDevice device in store.devices) {
          if (device.host == '127.0.0.1') continue;
          computers.add(
            _DeviceEntry(
              name: device.name,
              host: device.host,
              port: device.port,
              isPhone: false,
              isLocal: false,
              online: device.online,
            ),
          );
        }
        for (final PobrDevice device in widget.extraComputers) {
          computers.add(
            _DeviceEntry(
              name: device.name,
              host: device.host,
              port: device.port,
              isPhone: false,
              isLocal: false,
              online: device.online,
            ),
          );
        }
        final List<_DeviceEntry> phones = <_DeviceEntry>[
          for (final PobrDevice device in widget.extraPhones)
            _DeviceEntry(
              name: device.name,
              host: device.host,
              port: device.port,
              isPhone: true,
              isLocal: false,
              online: device.online,
            ),
        ];

        return PobrDesktopBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const PobrDesktopTitle(
                title: '全部设备',
                subtitle: '本机与所有已经配对过的电脑、手机与平板',
              ),
              const SizedBox(height: 22),
              _buildGroup(
                context,
                key: const ValueKey<String>('all-devices-group-pc'),
                label: '电脑',
                entries: computers,
                expanded: _computersExpanded,
                onToggle: () =>
                    setState(() => _computersExpanded = !_computersExpanded),
                emptyHint: '暂时只有本机这一台电脑。',
              ),
              const SizedBox(height: 20),
              _buildGroup(
                context,
                key: const ValueKey<String>('all-devices-group-phone'),
                label: '手机/平板',
                entries: phones,
                expanded: _phonesExpanded,
                onToggle: () =>
                    setState(() => _phonesExpanded = !_phonesExpanded),
                emptyHint: '还没有手机 / 平板设备。PobR 移动端与本机配对后会出现在这里。',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGroup(
    BuildContext context, {
    required Key key,
    required String label,
    required List<_DeviceEntry> entries,
    required bool expanded,
    required VoidCallback onToggle,
    required String emptyHint,
  }) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Row(
                children: <Widget>[
                  AnimatedRotation(
                    turns: expanded ? 0 : -0.25,
                    duration: const Duration(milliseconds: 140),
                    child: PobrUiIcon(
                      PobrGlyph.chevronDown,
                      size: 16,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label + ' ' + entries.length.toString(),
                    style: context.type.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSize(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.topCenter,
          child: expanded
              ? (entries.isEmpty
                  ? LensPanel(
                      label: label + '（空）',
                      motion: LensPanelMotion.none,
                      padding: const EdgeInsets.symmetric(
                        vertical: 22,
                        horizontal: 18,
                      ),
                      tokens: k,
                      child: Text(
                        emptyHint,
                        style: context.type.bodySmall!.copyWith(
                          height: 1.5,
                          color: palette.faint,
                        ),
                      ),
                    )
                  : LensPanel(
                      label: label + '设备列表',
                      motion: LensPanelMotion.none,
                      padding: EdgeInsets.zero,
                      tokens: k,
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < entries.length; i++)
                            _buildRow(
                              context,
                              entries[i],
                              isLast: i == entries.length - 1,
                            ),
                        ],
                      ),
                    ))
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _buildRow(
    BuildContext context,
    _DeviceEntry entry, {
    required bool isLast,
  }) {
    final PobrPalette palette = PobrPalette.of(context);
    return PobrDesktopRow(
      key: ValueKey<String>('all-devices-row-' + entry.name),
      title: entry.name,
      titleWidget: Row(
        children: <Widget>[
          Flexible(
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodyLarge!.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: palette.text,
              ),
            ),
          ),
          if (entry.isLocal) ...<Widget>[
            const SizedBox(width: 8),
            const PobrLocalTag(),
          ],
        ],
      ),
      leading: PobrPlatformBadge(
        glyph: entry.isPhone ? null : PobrGlyph.monitor,
        child: entry.isPhone
            ? PhoneDeviceIcon(inverted: PobrDark.isDark(context))
            : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: entry.online
                  ? palette.online
                  : palette.faint.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(width: 12),
          PobrInfoButton(onTap: () => _openDetail(context, entry)),
          if (!entry.isLocal) ...<Widget>[
            const SizedBox(width: 10),
            PobrUiIcon(PobrGlyph.chevronRight, size: 16, color: palette.faint),
          ],
        ],
      ),
      onTap: () => _openDetail(context, entry),
      showDivider: !isLast,
    );
  }

  void _openDetail(BuildContext context, _DeviceEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => PobrDeviceDetailPage(
          name: entry.name,
          host: entry.host,
          port: entry.port,
          phone: entry.isPhone,
          isLocal: entry.isLocal,
          online: entry.online,
        ),
      ),
    );
  }
}

/// 列表用的轻量设备视图模型。
class _DeviceEntry {
  const _DeviceEntry({
    required this.name,
    required this.host,
    required this.port,
    required this.isPhone,
    required this.isLocal,
    required this.online,
  });

  final String name;
  final String host;
  final int port;
  final bool isPhone;
  final bool isLocal;
  final bool online;

  String get id => host + ':' + port.toString();
}
