import 'package:material_ui/material_ui.dart';

import '../background.dart';
import '../hand_drawn_icons.dart';
import '../lens/kit/lens_kit.dart';
import '../phone_icon.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import '../pages/stream_page.dart';
import 'desktop_common.dart';
import 'desktop_icons.dart';
import 'desktop_lens.dart';
import 'favorites_store.dart';

/// 设备详情页：显示设备信息、收藏开关与连接入口。
///
/// v113：卡片换成 lens 玻璃面板，按钮换成 lens 玻璃胶囊；信息顺序与文案不变。
class PobrDeviceDetailPage extends StatelessWidget {
  const PobrDeviceDetailPage({
    super.key,
    required this.name,
    required this.host,
    required this.port,
    this.phone = false,
    this.isLocal = false,
    this.online = false,
    this.favorites,
  });

  final String name;
  final String host;
  final int port;
  final bool phone;
  final bool isLocal;
  final bool online;

  /// 收藏仓库（测试可注入临时文件上的实例）。
  final PobrFavoritesStore? favorites;

  PobrFavoritesStore get _store => favorites ?? PobrFavoritesStore.shared;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    final PobrFavoritesStore store = _store;
    final String deviceId = host + ':' + port.toString();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PobrBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              PobrPageHeader(
                title: '设备详情',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: PobrDesktopBody(
                  maxWidth: 720,
                  child: AnimatedBuilder(
                    animation: store,
                    builder: (BuildContext context, Widget? _) {
                      final bool favorite = store.contains(deviceId);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          LensPanel(
                            label: '设备信息',
                            motion: LensPanelMotion.none,
                            tokens: k,
                            child: Row(
                              children: <Widget>[
                                PobrPlatformBadge(
                                  size: 56,
                                  glyph: phone ? null : PobrGlyph.monitor,
                                  child: phone
                                      ? PhoneDeviceIcon(
                                          size: 30,
                                          inverted: PobrDark.isDark(context),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Flexible(
                                            child: Text(
                                              name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: context.type.headlineMedium!
                                                  .copyWith(color: palette.text),
                                            ),
                                          ),
                                          if (isLocal) ...<Widget>[
                                            const SizedBox(width: 8),
                                            const PobrLocalTag(),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        phone ? '手机 / 平板' : '电脑',
                                        style: context.type.bodySmall!.copyWith(
                                          color: palette.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PobrStatusChip(
                                  label: online ? '在线' : '离线',
                                  color: online ? palette.online : palette.faint,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          LensPanel(
                            label: '连接信息',
                            motion: LensPanelMotion.none,
                            padding: EdgeInsets.zero,
                            tokens: k,
                            child: Column(
                              children: <Widget>[
                                PobrDesktopRow(
                                  title: 'IP 地址',
                                  leading: PobrUiIcon(
                                    PobrGlyph.grid,
                                    size: 18,
                                    color: palette.muted,
                                  ),
                                  trailing: Text(
                                    host,
                                    style: context.type.bodyMedium!.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                  showDivider: true,
                                ),
                                PobrDesktopRow(
                                  title: '配对端口',
                                  leading: PobrUiIcon(
                                    PobrGlyph.ports,
                                    size: 18,
                                    color: palette.muted,
                                  ),
                                  trailing: Text(
                                    port.toString(),
                                    style: context.type.bodyMedium!.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                  showDivider: true,
                                ),
                                PobrDesktopRow(
                                  title: '连接地址',
                                  leading: PobrUiIcon(
                                    PobrGlyph.transfer,
                                    size: 18,
                                    color: palette.muted,
                                  ),
                                  trailing: Text(
                                    deviceId,
                                    style: context.type.bodyMedium!.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: <Widget>[
                              LensButton(
                                label: '进入桌面',
                                icon: LensGlyph.arrowRight,
                                onPress: () => _openStream(context),
                                tokens: k,
                              ),
                              const SizedBox(width: 12),
                              LensButton(
                                label: favorite ? '取消收藏' : '收藏设备',
                                icon: LensGlyph.heart,
                                onPress: () =>
                                    _toggleFavorite(store, deviceId),
                                tokens: k,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            '「进入桌面」使用 Sunshine / Moonlight 协议串流；被控端需要先安装并运行 PobR（Sunshine 服务）。',
                            style: context.type.bodySmall!.copyWith(
                              height: 1.6,
                              color: palette.faint,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openStream(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => StreamPage(
          device: PobrDevice(
            id: host + ':' + port.toString(),
            name: name,
            host: host,
            port: port,
            online: online,
          ),
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(PobrFavoritesStore store, String deviceId) async {
    if (store.contains(deviceId)) {
      await store.remove(deviceId);
      return;
    }
    await store.add(
      PobrFavoriteDevice(
        id: deviceId,
        name: name,
        host: host,
        port: port,
        platform: phone ? 'phone' : 'pc',
        note: isLocal ? '本机' : '',
      ),
    );
  }
}
