import 'package:material_ui/material_ui.dart';

import '../scope.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';

/// 我的页：按原版远控 v4.49.0 版式重绘。
///
/// 顶部：圆形头像 + 本机名 + 「我的账号 >」；下面一张白卡列表：
/// 已接收文件 / 消息中心 / 帮助与反馈 / 设置。本版没有账号体系，
/// 因此没有「退出登录」，也没有付费、客服、消息推送等服务项。
class MobileMinePage extends StatelessWidget {
  const MobileMinePage({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final String deviceName = PobrScope.settingsOf(context).deviceName;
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
                    _ProfileHeader(
                      deviceName: deviceName,
                      onAccountTap: () =>
                          showUuToast(context, '本版无账号体系，无需登录即可使用'),
                    ),
                    const SizedBox(height: 16),
                    UuCard(
                      child: Column(
                        children: <Widget>[
                          UuListRow(
                            label: '已接收文件',
                            leading: UuAssetIcon(
                              UuAssets.downloadFile,
                              size: 22,
                              color: surfaces.text,
                              invert: surfaces.isDark,
                            ),
                            onTap: () => showUuToast(
                              context,
                              '本版尚未接入文件传输，已接收文件为空',
                            ),
                          ),
                          UuListRow(
                            label: '消息中心',
                            leading: UuAssetIcon(
                              UuAssets.info,
                              size: 22,
                              color: surfaces.text,
                              invert: surfaces.isDark,
                            ),
                            onTap: () => showUuToast(context, '本版没有云端消息'),
                          ),
                          UuListRow(
                            label: '帮助与反馈',
                            leading: UuAssetIcon(
                              UuAssets.warnBlue,
                              size: 22,
                              color: surfaces.text,
                              invert: surfaces.isDark,
                            ),
                            onTap: () => showUuToast(
                              context,
                              '本版为内部测试版，反馈请直接联系开发者',
                            ),
                          ),
                          UuListRow(
                            label: '设置',
                            leading: UuAssetIcon(
                              UuAssets.toolbarAdvanced,
                              size: 22,
                              color: surfaces.text,
                              invert: surfaces.isDark,
                            ),
                            showDivider: false,
                            onTap: onOpenSettings,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'PobR · ${PobrColors.versionLabel}',
                      textAlign: TextAlign.center,
                      style: context.type.bodySmall?.copyWith(
                        color: surfaces.disabled,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '移动端仅作主控：添加被控端后即可串流桌面',
                      textAlign: TextAlign.center,
                      style: context.type.bodySmall?.copyWith(
                        color: surfaces.note,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.deviceName, required this.onAccountTap});

  final String deviceName;
  final VoidCallback onAccountTap;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFF639CFF), Color(0xFF3A7BFC)],
              ),
            ),
            child: const Center(
              child: UuAssetIcon(
                UuAssets.deviceAndroid,
                size: 30,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  deviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleMedium?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: onAccountTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '我的账号',
                        style: context.type.bodySmall?.copyWith(
                          color: surfaces.muted,
                        ),
                      ),
                      const SizedBox(width: 4),
                      UuChevron(color: surfaces.disabled, size: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
