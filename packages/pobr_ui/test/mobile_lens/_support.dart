import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/device_store.dart';
import 'package:pobr_ui/src/mobile/mobile_peer_gateway.dart';
import 'package:pobr_ui/src/scope.dart';
import 'package:pobr_ui/src/services.dart';
import 'package:pobr_ui/src/settings.dart';
import 'package:pobr_ui/src/theme.dart';

/// 截图用的画布 key：包在 MaterialApp 外层。
const Key kSceneKey = Key('mobile-lens-scene');

/// 手机竖屏画布（612 x 1312 逻辑像素，物理像素 x3）。
const Size kPhonePortrait = Size(612, 1312);

/// 平板横向画布（1600 x 1000 逻辑像素），用于响应式不溢出验证。
const Size kTabletLandscape = Size(1600, 1000);

/// 截图中文字体：等线 Deng.ttf 同时覆盖拉丁字母、数字与中文。
const String kCjkFontPath = r'C:\Windows\Fonts\Deng.ttf';

/// 截图目录：G14 移动端页面截图。
const String kShotDirDefault = r'E:\POBR\_e2e\v113_pages_mobile';

/// 需要登记同一份字体的家族名。
///
/// 测试环境的默认平台是 Android，[PobrFonts.uiFamily] 返回 null，文字会落到
/// [PobrFonts.uiFallback]（Noto Sans CJK SC / Noto Sans SC / Roboto）里的家族；
/// 在 Windows 宿主上直接跑测试时主族又是 Microsoft YaHei UI / Microsoft YaHei。
/// 全部登记成同一份等线，任何一条路径都不会渲染成方块。
const List<String> kCjkFamilies = <String>[
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Noto Sans CJK SC',
  'Noto Sans SC',
  'Roboto',
  'monospace',
  'Consolas',
];

/// 固定测试画布尺寸（物理像素 = 逻辑 x3）。
void sizeSurface(WidgetTester tester, {required Size logical}) {
  tester.view.physicalSize = logical * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 推进动画（不 pumpAndSettle：部分组件有无限循环动画）。
Future<void> settle([WidgetTester? tester]) async {
  if (tester == null) {
    return;
  }
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pump(const Duration(milliseconds: 320));
}

/// 加载中文字体（找不到就跳过，测试仍可跑）。
Future<void> loadCjkFont() async {
  final File file = File(kCjkFontPath);
  if (!file.existsSync()) {
    return;
  }
  final Uint8List bytes = file.readAsBytesSync();
  for (final String family in kCjkFamilies) {
    final FontLoader loader = FontLoader(family);
    loader.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

/// 把画布按 widget key 截成 PNG；目录默认 E:\POBR\_e2e\v113_pages_mobile。
Future<File> capturePng(
  WidgetTester tester, {
  required String name,
  Key key = kSceneKey,
  double pixelRatio = 1,
}) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final ByteData? png = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data;
  });
  expect(png, isNotNull);
  final String dirPath =
      Platform.environment['POBR_E2E_DIR'] ?? kShotDirDefault;
  final Directory dir = Directory(dirPath);
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  final File file = File('${dir.path}${Platform.pathSeparator}$name.png');
  file.writeAsBytesSync(png!.buffer.asUint8List(), flush: true);
  expect(file.lengthSync(), greaterThan(1024));
  return file;
}

/// 种子设备：与 [DemoServices] 的两台默认设备字段一致，方便单独构造页面。
PobrDevice sampleDevice({bool online = true, String name = '客厅主机'}) {
  return PobrDevice(
    id: online ? 'demo-online' : 'demo-offline',
    name: name,
    host: online ? '192.168.1.20' : '192.168.1.31',
    port: 47989,
    online: online,
  );
}

/// 一个页面测试壳：真主题 + PobrScope（内存设置 + DemoServices 设备）。
class MobilePageHarness {
  MobilePageHarness({
    required this.services,
    required this.store,
    required this.settings,
  });

  final PobrServices services;
  final PobrDeviceStore store;
  final PobrSettingsController settings;
}

/// 截图前预解码 UU 原版贴图。
///
/// `Image.asset` 是异步解码：不预热的话截图那一刻图标还没画出来
/// （旧实现只预热了 phone.png，所以 UU 贴图在截图里是空的）。
Future<void> precacheUuAssets(WidgetTester tester) async {
  final BuildContext context = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final String asset in kUuPreloadAssets) {
      await precacheImage(AssetImage(asset, package: 'pobr_ui'), context);
    }
  });
  await tester.pump();
}

/// 页面里用到的 UU 原版贴图（预解码清单）。
const List<String> kUuPreloadAssets = <String>[
  'assets/uu/api_device__ic_device_type_win.png',
  'assets/uu/api_device__ic_device_type_win_online.png',
  'assets/uu/api_device__ic_device_type_win_offline.png',
  'assets/uu/api_device__ic_device_type_android.png',
  'assets/uu/api_device__ic_device_type_android_online.png',
  'assets/uu/api_device__ic_device_type_android_offline.png',
  'assets/uu/api_device__wallpaper_windows.webp',
  'assets/uu/api_device__wallpaper_android.webp',
  'assets/uu/app__ic_home_all_devices.png',
  'assets/uu/app__ic_home_up_arrow.png',
  'assets/uu/app__ic_home_down_arrow.png',
  'assets/uu/app__ic_arrow_right_16.png',
  'assets/uu/app__ic_more_vertical_black_20.png',
  'assets/uu/app__ic_grid_more_black_20.png',
  'assets/uu/app__ic_tool_file_transfer.png',
  'assets/uu/app__ic_tool_view_mode.png',
  'assets/uu/app__ic_tool_terminal.png',
  'assets/uu/app__ic_tool_wake_on_lan.png',
  'assets/uu/app__ic_tool_reboot.png',
  'assets/uu/app__ic_tool_shutdown.png',
  'assets/uu/app__ic_toolbar_display_24.png',
  'assets/uu/app__ic_toolbar_fullscreen_24.png',
  'assets/uu/app__ic_toolbar_hide_toolbar_24.png',
  'assets/uu/app__ic_toolbar_audio_on_24.png',
  'assets/uu/app__ic_toolbar_advanced_options.png',
  'assets/uu/app__ic_info_20.png',
  'assets/uu/app__ic_warn_blue_16.png',
  'assets/uu/app__ic_app_grid_add.png',
  'assets/uu/app__ic_gallery.webp',
  'assets/uu/app__ic_upload_file_12.webp',
  'assets/uu/app__ic_download_file_12.webp',
  'assets/uu/app__ic_transfer_from_device.webp',
  'assets/uu/app__ic_tool_file_transfer.png',
  'assets/uu/app__ic_yellow_folder.webp',
  'assets/uu/app__ic_warn_yellow_36.png',
  'assets/uu/app__ic_warn_red_36.png',
  'assets/uu/app__empty_device_guide_computer.webp',
];

/// 挂载一个移动端页面。
///
/// [build] 拿到已加载设备与设置后返回页面 widget；[devices] 为 null 时用
/// [DemoServices] 的种子设备（客厅主机在线 / 书房主机离线）。
Future<MobilePageHarness> pumpMobilePage(
  WidgetTester tester, {
  required Widget Function(MobilePageHarness harness) build,
  Size logical = kPhonePortrait,
  Brightness brightness = Brightness.light,
  List<PobrDevice>? devices,
  String deviceName = 'PobR 设备',
}) async {
  sizeSurface(tester, logical: logical);
  MobilePeerCredentialsStore.clear();
  final PobrServices services = DemoServices(devices: devices);
  final PobrDeviceStore store = PobrDeviceStore(services);
  await store.load();
  final PobrSettingsController settings =
      PobrSettingsController(deviceName: deviceName);
  final MobilePageHarness harness = MobilePageHarness(
    services: services,
    store: store,
    settings: settings,
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: kSceneKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? PobrTheme.dark : PobrTheme.light,
        home: Builder(
          builder: (BuildContext context) => PobrScope(
            services: services,
            settings: settings,
            devices: store,
            child: build(harness),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await precacheUuAssets(tester);
  await settle(tester);
  return harness;
}
