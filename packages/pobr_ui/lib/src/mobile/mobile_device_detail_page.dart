import 'package:material_ui/material_ui.dart';

import '../pages/stream_page.dart';
import '../services.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import '../uu/uu_tokens.dart';
import 'mobile_device_platform.dart';
import 'mobile_files_page.dart';
import 'mobile_more_page.dart';
import 'mobile_terminal_page.dart';

/// 设备详情页：按原版远控 v4.49.0 版式重绘。
///
/// 顶部「<」+ 在线胶囊 + 大号设备名 + ⋮；16:9 深色预览卡（日期时间 + 彩色细条 +
/// 「进入桌面 >」）；五等分功能条（文件传输 / 观看模式 / 终端 / 远程开机（灰）/ 更多）；
/// 「快速启动」虚线空卡。⋮ 菜单只有「设备详情」一项。
class MobileDeviceDetailPage extends StatelessWidget {
  const MobileDeviceDetailPage({super.key, required this.device});

  final PobrDevice device;

  @override
  Widget build(BuildContext context) {
    final bool online = device.online;
    return UuPageScaffold(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double h = UuSurfaces.pagePadding(constraints.maxWidth);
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
                      _DetailTopBar(device: device, online: online),
                      const SizedBox(height: 14),
                      _PreviewCard(
                        online: online,
                        onEnterDesktop: () => _openStream(context),
                      ),
                      const SizedBox(height: 14),
                      _FeatureStrip(
                        onFiles: () => _openPage(
                          context,
                          MobileFilesPage(device: device),
                        ),
                        onWatch: () => _openStream(context),
                        onTerminal: () => _openPage(
                          context,
                          MobileTerminalPage(device: device),
                        ),
                        onPower: () => showUuToast(
                          context,
                          '本版不支持远程开机：设置里可打开 Wake On LAN，但本机唤醒尚未接入',
                        ),
                        onMore: () => _openPage(
                          context,
                          MobileMorePage(device: device),
                        ),
                      ),
                      const UuSectionTitle(label: '快速启动'),
                      UuDashedCard(
                        label: '添加应用',
                        onTap: () => showUuToast(
                          context,
                          '本版快速启动仅保留入口，应用列表待后续版本接入',
                        ),
                      ),
                      UuNote(
                        device.isCrossDesk
                            ? '预览卡没有真实画面时显示深色占位；点「进入桌面」开始 CrossDesk 局域网直连，画面、声音与输入均走 MiniRTC。'
                            : '预览卡没有真实画面时显示深色占位；点「进入桌面」开始串流，画面由 Sunshine 被控端提供。',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openStream(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => StreamPage(device: device),
      ),
    );
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (BuildContext _) => page));
  }
}

class _DetailTopBar extends StatelessWidget {
  const _DetailTopBar({required this.device, required this.online});

  final PobrDevice device;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Row(
      children: <Widget>[
        KeyedSubtree(
          key: const ValueKey<String>('pobr-back-button'),
          child: Semantics(
            button: true,
            label: '返回',
            child: InkResponse(
              onTap: () => Navigator.of(context).maybePop(),
              radius: 22,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Transform.rotate(
                    angle: 3.141592653589793,
                    child: UuAssetIcon(
                      UuAssets.arrowRight,
                      size: 20,
                      color: surfaces.text,
                      invert: surfaces.isDark,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _OnlinePill(online: online),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            device.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.headlineSmall?.copyWith(
              color: surfaces.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 6),
        _MoreButton(device: device),
      ],
    );
  }
}

class _OnlinePill extends StatelessWidget {
  const _OnlinePill({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final Color color = online ? surfaces.online : surfaces.disabled;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            online ? '在线' : '离线',
            style: const TextStyle(
              fontSize: 11,
              height: 1.0,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.device});

  final PobrDevice device;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return PopupMenuButton<void>(
      key: const ValueKey<String>('device-more-menu'),
      tooltip: '更多',
      offset: const Offset(0, 40),
      color: surfaces.card,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (BuildContext menuContext) => <PopupMenuEntry<void>>[
        PopupMenuItem<void>(
          height: 44,
          onTap: () => _showDeviceInfo(context),
          child: Row(
            children: <Widget>[
              UuAssetIcon(
                UuAssets.gridMore,
                size: 17,
                color: surfaces.muted,
                invert: surfaces.isDark,
              ),
              const SizedBox(width: 10),
              Text(
                '设备详情',
                style: context.type.bodyMedium?.copyWith(
                  color: surfaces.text,
                ),
              ),
            ],
          ),
        ),
      ],
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: UuAssetIcon(
            UuAssets.moreVertical,
            size: 20,
            color: surfaces.text,
            invert: surfaces.isDark,
          ),
        ),
      ),
    );
  }

  void _showDeviceInfo(BuildContext context) {
    final MobileDevicePlatform platform = mobilePlatformOf(device);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0x00000000),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: UuSheet(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '设备详情',
                    style: context.type.titleSmall?.copyWith(
                      color: UuSurfaces.of(context).text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _InfoRow(label: '名称', value: device.name),
                  _InfoRow(label: '地址', value: device.host),
                  _InfoRow(label: '端口', value: '${device.port}'),
                  _InfoRow(label: '状态', value: device.online ? '在线' : '离线'),
                  _InfoRow(
                    label: '类型',
                    value: platform == MobileDevicePlatform.phone
                        ? '手机 / 平板'
                        : '电脑',
                  ),
                  const SizedBox(height: 8),
                  UuTextButton(
                    label: '关闭',
                    filled: true,
                    onTap: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: context.type.bodyMedium?.copyWith(color: surfaces.note),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: context.type.bodyMedium?.copyWith(color: surfaces.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// 大预览卡：深色底 + 中央日期时间 + 彩色细横条 + 「进入桌面 >」。
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.online, required this.onEnterDesktop});

  final bool online;
  final VoidCallback onEnterDesktop;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    return UuCard(
      padding: const EdgeInsets.all(0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(UuTokens.cardRadius),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFF1C2430), Color(0xFF0E141C)],
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '${now.year}.${_two(now.month)}.${_two(now.day)}',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        letterSpacing: 0.5,
                        color: Color(0xFFB0B3B8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_two(now.hour)}:${_two(now.minute)}:${_two(now.second)}',
                      style: const TextStyle(
                        fontSize: 34,
                        height: 1.0,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const _ColorBar(),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 14,
                child: Center(child: _EnterDesktopButton(onTap: onEnterDesktop)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}

class _ColorBar extends StatelessWidget {
  const _ColorBar();

  @override
  Widget build(BuildContext context) {
    const List<Color> colors = <Color>[
      Color(0xFFE63E2A),
      Color(0xFF3A7BFC),
      Color(0xFF00E569),
    ];
    return Container(
      width: 72,
      height: 3,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        gradient: const LinearGradient(colors: colors),
      ),
    );
  }
}

class _EnterDesktopButton extends StatelessWidget {
  const _EnterDesktopButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '进入桌面',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.20),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                '进入桌面',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.0,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 4),
              UuAssetIcon(
                UuAssets.arrowRight,
                size: 14,
                color: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 预览卡下的 5 项功能条：文件传输 / 观看模式 / 终端 / 远程开机（禁用）/ 更多。
class _FeatureStrip extends StatelessWidget {
  const _FeatureStrip({
    required this.onFiles,
    required this.onWatch,
    required this.onTerminal,
    required this.onPower,
    required this.onMore,
  });

  final VoidCallback onFiles;
  final VoidCallback onWatch;
  final VoidCallback onTerminal;
  final VoidCallback onPower;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return UuCard(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: UuFeatureButton(
              icon: UuAssets.toolFileTransfer,
              label: '文件传输',
              onTap: onFiles,
            ),
          ),
          Expanded(
            child: UuFeatureButton(
              icon: UuAssets.toolViewMode,
              label: '观看模式',
              onTap: onWatch,
            ),
          ),
          Expanded(
            child: UuFeatureButton(
              icon: UuAssets.toolTerminal,
              label: '终端',
              onTap: onTerminal,
            ),
          ),
          Expanded(
            child: UuFeatureButton(
              icon: UuAssets.toolWakeOnLan,
              label: '远程开机',
              onTap: onPower,
              enabled: false,
            ),
          ),
          Expanded(
            child: UuFeatureButton(
              icon: UuAssets.gridMore,
              label: '更多',
              onTap: onMore,
            ),
          ),
        ],
      ),
    );
  }
}
