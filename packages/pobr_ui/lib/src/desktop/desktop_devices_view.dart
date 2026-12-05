import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../hand_drawn_icons.dart';
import '../lens/kit/lens_kit.dart';
import '../pages/add_device_page.dart';
import '../pages/stream_page.dart';
import '../scope.dart';
import '../services.dart';
import '../settings.dart';
import '../smooth_rrect.dart';
import '../sunshine_ports.dart';
import '../theme.dart';
import '../widgets.dart';
import 'desktop_common.dart';
import 'desktop_file_transfer_page.dart';
import 'desktop_icons.dart';
import 'desktop_lens.dart';
import 'desktop_port_mapping_page.dart';
import 'desktop_terminal_page.dart';

/// 「我的设备」页（默认页）：Sunshine 被控状态 + 本机设备预览 + 功能条 + 快速启动。
///
/// 结构对齐原版远控 Windows 版；v113 起所有区块改用 lens 玻璃部件（LensPanel /
/// LensButton / LensIconButton），排版顺序与文案保持不变。
class PobrDesktopDevicesView extends StatefulWidget {
  const PobrDesktopDevicesView({
    super.key,
    this.onOpenAddDevice,
    this.onOpenSettings,
  });

  /// 打开「添加被控端」页；为空时直接 push [AddDevicePage]。
  final VoidCallback? onOpenAddDevice;

  /// 打开设置页；为空时不显示该菜单项。
  final VoidCallback? onOpenSettings;

  @override
  State<PobrDesktopDevicesView> createState() => _PobrDesktopDevicesViewState();
}

class _PobrDesktopDevicesViewState extends State<PobrDesktopDevicesView> {
  ControlledStatus? _status;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    ControlledStatusBus.revision.addListener(_onControlledStatusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    ControlledStatusBus.revision.removeListener(_onControlledStatusChanged);
    super.dispose();
  }

  /// 启动时 Sunshine 是应用自己拉起的，起来之后要重新探测一次。
  void _onControlledStatusChanged() {
    if (!mounted) return;
    unawaited(_load());
  }

  Future<void> _load() async {
    final PobrServices services = PobrScope.servicesOf(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ControlledStatus status = await services.loadControlledStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  void _openStream(String deviceName) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => StreamPage(
          device: PobrDevice(
            id: 'local',
            name: deviceName,
            host: '127.0.0.1',
            port: _status?.port ?? PobrSunshinePorts.http,
            online: _status?.sunshineRunning ?? false,
          ),
        ),
      ),
    );
  }

  void _openAddDevice() {
    if (widget.onOpenAddDevice != null) {
      widget.onOpenAddDevice!();
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const AddDevicePage(title: '添加被控端'),
      ),
    );
  }

  void _openFeature(Widget page) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  void _showMoreMenu() {
    showPobrMenu(
      context,
      title: '更多操作',
      items: <PobrMenuItem>[
        PobrMenuItem(
          label: '刷新 Sunshine 状态',
          uiGlyph: PobrGlyph.refresh,
          onSelected: _load,
        ),
        PobrMenuItem(
          label: '添加被控端',
          glyph: PobrGlyph.plus,
          onSelected: _openAddDevice,
        ),
        if (widget.onOpenSettings != null)
          PobrMenuItem(
            label: '打开设置',
            glyph: PobrGlyph.gear,
            onSelected: widget.onOpenSettings!,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final PobrSettingsController settings = PobrScope.settingsOf(context);
    final String deviceName = settings.deviceName.trim().isEmpty
        ? 'PobR 设备'
        : settings.deviceName.trim();
    final bool online = _status?.sunshineRunning ?? false;
    return PobrDesktopBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _SunshineStatusCard(
            status: _status,
            loading: _loading,
            error: _error,
            onRefresh: _load,
          ),
          const SizedBox(height: 20),
          _DeviceTitleRow(
            online: online,
            deviceName: deviceName,
            onMore: _showMoreMenu,
          ),
          const SizedBox(height: 14),
          _DevicePreviewCard(online: online),
          const SizedBox(height: 12),
          _FeatureBar(
            onTransfer: () => _openFeature(const PobrFileTransferPage()),
            onWatch: () => _openStream(deviceName),
            onTerminal: () => _openFeature(const PobrTerminalPage()),
            onPorts: () => _openFeature(const PobrPortMappingPage()),
            onMore: _showMoreMenu,
          ),
          const SizedBox(height: 26),
          Text('快速启动', style: context.type.bodyLarge!.copyWith(
            fontWeight: FontWeight.w600,
            color: context.palette.text,
          )),
          const SizedBox(height: 10),
          PobrDashedCard(
            key: const ValueKey<String>('devices-quick-start-add'),
            height: 116,
            onTap: _openAddDevice,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                LensIconButton(
                  label: '添加设备',
                  icon: LensGlyph.plus,
                  onPress: _openAddDevice,
                  tokens: pobrLensTokens(context),
                ),
                const SizedBox(height: 6),
                Text(
                  '添加',
                  style: context.type.labelMedium!.copyWith(
                    color: context.palette.faint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Sunshine 被控端状态卡（C9 硬约束：本机运行状态必须在本页顶部可见）。
class _SunshineStatusCard extends StatelessWidget {
  const _SunshineStatusCard({
    required this.status,
    required this.loading,
    required this.error,
    required this.onRefresh,
  });

  final ControlledStatus? status;
  final bool loading;
  final String? error;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    final bool running = status?.sunshineRunning ?? false;
    final String version = (status?.version ?? '').trim();
    final String versionLabel = version.isEmpty
        ? '版本未知'
        : (version.toLowerCase().startsWith('sunshine')
              ? version
              : 'Sunshine ' + version);
    final int port = status?.port ?? PobrSunshinePorts.http;
    final int paired = status?.pairedClients ?? 0;
    return LensPanel(
      label: '本机被控端状态',
      motion: LensPanelMotion.none,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      tokens: k,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PobrColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(PobrLens.radiusChrome),
                ),
                child: const HandDrawnIcon(
                  PobrGlyph.monitor,
                  size: 21,
                  color: PobrColors.primaryDeep,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '本机被控端 · Sunshine',
                      style: context.type.titleSmall!.copyWith(
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      loading
                          ? '正在读取 Sunshine 状态…'
                          : running
                          ? 'Sunshine 运行中，可被已配对的主控端连接'
                          : 'Sunshine 未运行，被控功能当前不可用',
                      style: context.type.bodySmall!.copyWith(
                        color: palette.faint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              PobrStatusChip(
                label: loading
                    ? '检测中'
                    : running
                    ? '运行中'
                    : '未运行',
                color: loading
                    ? palette.faint
                    : running
                    ? palette.online
                    : palette.offline,
                icon: PobrGlyph.power,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              _StatCell(label: '版本', value: versionLabel),
              _StatDivider(),
              _StatCell(label: '端口', value: '$port'),
              _StatDivider(),
              _StatCell(
                label: '已配对客户端',
                value: status == null ? '—' : '$paired 台',
              ),
              const Spacer(),
              LensButton(
                label: '刷新状态',
                icon: LensGlyph.reset,
                onPress: loading ? null : onRefresh,
                tokens: k,
              ),
            ],
          ),
          if (error != null) ...<Widget>[
            const SizedBox(height: 14),
            LensNotification(
              title: '无法读取被控端状态',
              description: '$error',
              tokens: k,
            ),
          ],
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(label, style: pobrStatLabelStyle(context)),
          const SizedBox(height: 3),
          Text(value, style: pobrStatValueStyle(context)),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      color: PobrPalette.of(context).glassBorderTop,
    );
  }
}

/// 设备标题行：在线/离线徽章 + 大号设备名 + ⋮ 菜单。
class _DeviceTitleRow extends StatelessWidget {
  const _DeviceTitleRow({
    required this.online,
    required this.deviceName,
    required this.onMore,
  });

  final bool online;
  final String deviceName;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Row(
      children: <Widget>[
        PobrStatusChip(
          label: online ? '在线' : '离线',
          color: online ? palette.online : palette.offline,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            deviceName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.displaySmall!.copyWith(
              letterSpacing: 0.2,
              color: palette.text,
            ),
          ),
        ),
        const SizedBox(width: 6),
        LensIconButton(
          label: '更多操作',
          icon: LensGlyph.more,
          onPress: onMore,
          tokens: pobrLensTokens(context),
        ),
      ],
    );
  }
}

/// 大预览卡：无画面时深灰底 + 中央大字日期/时间 + 下方彩色细横条（UU 离线态）。
class _DevicePreviewCard extends StatelessWidget {
  const _DevicePreviewCard({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final TextStyle display = context.type.displayMedium!.copyWith(
      fontWeight: FontWeight.w500,
      letterSpacing: 1.2,
      color: const Color(0xFFEDEDED),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double height = (constraints.maxWidth * 9 / 16).clamp(
          220.0,
          330.0,
        );
        return SmoothRRect(
          borderRadius: smoothBorderRadius(PobrLens.radiusChrome),
          child: Container(
            height: height,
            color: PobrDesktopColors.previewBackdrop,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(pobrFormatDate(now), style: display),
                    Container(
                      width: 150,
                      height: 1,
                      margin: const EdgeInsets.symmetric(vertical: 10),
                      color: const Color(0x66FFFFFF),
                    ),
                    Text(pobrFormatClock(now), style: display),
                    const SizedBox(height: 12),
                    const _ColorRule(),
                  ],
                ),
                if (!online)
                  const Positioned(top: 16, child: _PreviewHint()),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PreviewHint extends StatelessWidget {
  const _PreviewHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(PobrLens.radiusPill),
      ),
      child: Text(
        '被控端离线，暂无画面',
        style: context.type.labelSmall!.copyWith(color: const Color(0xB3FFFFFF)),
      ),
    );
  }
}

/// UU 预览卡下方的小彩色细横条（红 / 蓝 / 青）。
class _ColorRule extends StatelessWidget {
  const _ColorRule();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _segment(0xFFD9635C),
        _segment(0xFF4F86E8),
        _segment(0xFF5FC6C0),
      ],
    );
  }

  Widget _segment(int value) {
    return Container(
      width: 34,
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: Color(value),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// 预览卡下功能条：文件传输 | 观看模式 | 终端 | 端口映射 | 九宫格更多。
class _FeatureBar extends StatelessWidget {
  const _FeatureBar({
    required this.onTransfer,
    required this.onWatch,
    required this.onTerminal,
    required this.onPorts,
    required this.onMore,
  });

  final VoidCallback onTransfer;
  final VoidCallback onWatch;
  final VoidCallback onTerminal;
  final VoidCallback onPorts;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final Color iconColor = palette.muted;
    return LensPanel(
      label: '设备功能',
      motion: LensPanelMotion.none,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      tokens: pobrLensTokens(context),
      child: Row(
        children: <Widget>[
          Expanded(
            child: PobrFeatureTile(
              label: '文件传输',
              onTap: onTransfer,
              child: PobrUiIcon(PobrGlyph.transfer, size: 20, color: iconColor),
            ),
          ),
          const PobrFeatureDivider(),
          Expanded(
            child: PobrFeatureTile(
              label: '观看模式',
              onTap: onWatch,
              child: PobrUiIcon(PobrGlyph.watch, size: 20, color: iconColor),
            ),
          ),
          const PobrFeatureDivider(),
          Expanded(
            child: PobrFeatureTile(
              label: '终端',
              onTap: onTerminal,
              child: PobrUiIcon(
                PobrGlyph.terminal,
                size: 20,
                color: iconColor,
              ),
            ),
          ),
          const PobrFeatureDivider(),
          Expanded(
            child: PobrFeatureTile(
              label: '端口映射',
              onTap: onPorts,
              child: PobrUiIcon(PobrGlyph.ports, size: 20, color: iconColor),
            ),
          ),
          const PobrFeatureDivider(),
          Expanded(
            child: PobrFeatureTile(
              label: '更多',
              onTap: onMore,
              child: PobrUiIcon(PobrGlyph.apps, size: 20, color: iconColor),
            ),
          ),
        ],
      ),
    );
  }
}
