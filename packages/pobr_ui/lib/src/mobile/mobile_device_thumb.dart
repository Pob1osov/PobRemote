import 'package:material_ui/material_ui.dart';

import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import 'mobile_device_platform.dart';

/// 设备卡左侧 16:9 缩略图。
///
/// 版式取自原版远控 v4.49.0「可控设备」页（真机 E:\POBR\_e2e\uu_rc\00_home.png）：
/// 在线 = 深色画面 + 左上绿色「在线」胶囊；离线 = 平台壁纸 + 平台剪影。
/// 贴图全部来自 APK `assets/composeRes/api-device/drawable/`。
class MobileDeviceThumb extends StatelessWidget {
  const MobileDeviceThumb({
    super.key,
    required this.online,
    required this.platform,
    this.width = 112,
    this.height = 70,
    this.radius = 10,
  });

  final bool online;
  final MobileDevicePlatform platform;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (online)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFF0E192D), Color(0xFF040B18)],
                  ),
                ),
              )
            else
              Image.asset(
                _wallpaperFor(platform),
                package: 'pobr_ui',
                fit: BoxFit.cover,
                errorBuilder:
                    (BuildContext context, Object error, StackTrace? stack) =>
                        const ColoredBox(color: Color(0xFF3A7BFC)),
              ),
            Center(
              child: UuAssetIcon(
                _deviceIcon(platform, online: online),
                size: online ? 30 : 38,
                opacity: online ? 0.92 : 0.96,
              ),
            ),
            if (online)
              Positioned(
                left: 6,
                top: 6,
                child: UuTag(
                  label: '在线',
                  background: surfaces.online,
                  foreground: Colors.white,
                  height: 17,
                  fontSize: 10,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _wallpaperFor(MobileDevicePlatform platform) {
  return switch (platform) {
    MobileDevicePlatform.computer => UuAssets.wallpaperWindows,
    MobileDevicePlatform.phone => UuAssets.wallpaperAndroid,
  };
}

String _deviceIcon(MobileDevicePlatform platform, {required bool online}) {
  return switch ((platform, online)) {
    (MobileDevicePlatform.computer, true) => UuAssets.deviceWinOnline,
    (MobileDevicePlatform.computer, false) => UuAssets.deviceWinOffline,
    (MobileDevicePlatform.phone, true) => UuAssets.deviceAndroidOnline,
    (MobileDevicePlatform.phone, false) => UuAssets.deviceAndroidOffline,
  };
}

/// 设备名下方的小平台角标（UU：Windows 蓝底方块 / Android 机器人）。
class MobilePlatformBadge extends StatelessWidget {
  const MobilePlatformBadge({
    super.key,
    required this.platform,
    this.size = 18,
  });

  final MobileDevicePlatform platform;
  final double size;

  @override
  Widget build(BuildContext context) {
    return UuAssetIcon(
      platform == MobileDevicePlatform.computer
          ? UuAssets.deviceWin
          : UuAssets.deviceAndroid,
      size: size,
    );
  }
}

/// 全部设备页左侧的平台图标（UU：蓝色圆角方块 + 白色平台图形）。
class MobilePlatformTile extends StatelessWidget {
  const MobilePlatformTile({
    super.key,
    required this.platform,
    this.size = 36,
  });

  final MobileDevicePlatform platform;
  final double size;

  @override
  Widget build(BuildContext context) {
    return UuAssetIcon(
      platform == MobileDevicePlatform.computer
          ? UuAssets.deviceWin
          : UuAssets.deviceAndroid,
      size: size,
    );
  }
}
