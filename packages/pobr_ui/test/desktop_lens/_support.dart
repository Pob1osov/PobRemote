import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/desktop/favorites_store.dart';
import 'package:pobr_ui/src/device_store.dart';
import 'package:pobr_ui/src/scope.dart';
import 'package:pobr_ui/src/services.dart';
import 'package:pobr_ui/src/settings.dart';
import 'package:pobr_ui/src/theme.dart';

/// 截图用的画布 key：包在 MaterialApp 外层。
const Key kDesktopSceneKey = Key('desktop-lens-scene');

/// 桌面主窗口画布（1440 x 900 逻辑像素，物理像素 x2）。
const Size kDesktopWindow = Size(1440, 900);

/// 更宽的窗口，用于验证宽屏下不溢出。
const Size kDesktopWide = Size(1680, 1000);

/// 中文字体：等线 Deng.ttf 同时覆盖中文、拉丁字母与数字。
const String kCjkFontPath = r'C:\Windows\Fonts\Deng.ttf';

/// 截图目录（v113 电脑端页面截图）。
const String kShotDirDefault = r'E:\POBR\_e2e\v113_pages_desktop';

/// 需要登记同一份字体的家族名。
///
/// 测试默认平台是 Android，[PobrFonts.uiFamily] 在该平台返回 null，文字会落到
/// Noto Sans CJK SC / Roboto；在 Windows 宿主上跑测试时主族又是 Microsoft
/// YaHei UI。全部登记成等线，任何路径都不会渲染成方块。
const List<String> kCjkFamilies = <String>[
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Noto Sans CJK SC',
  'Noto Sans SC',
  'Roboto',
  'monospace',
  'Consolas',
];

/// 固定测试画布尺寸（物理像素 = 逻辑 x2）。
void sizeSurface(WidgetTester tester, {required Size logical}) {
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 推进动画（不用 pumpAndSettle：部分组件有无限循环波纹动画）。
Future<void> settle([WidgetTester? tester]) async {
  if (tester == null) {
    return;
  }
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pump(const Duration(milliseconds: 320));
}

/// 让真实的异步 IO（NetworkInterface.list 等）跑完，再推一帧。
Future<void> waitForIo(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pump(const Duration(milliseconds: 16));
}

/// 加载中文字体（文件缺失时跳过，测试仍可运行）。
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

/// 把画布按 widget key 截成 PNG；目录默认 E:\POBR\_e2e\v113_pages_desktop。
Future<File> capturePng(
  WidgetTester tester, {
  required String name,
  Key key = kDesktopSceneKey,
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
  final String dirPath = Platform.environment['POBR_E2E_DIR'] ?? kShotDirDefault;
  final Directory dir = Directory(dirPath);
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  final File file = File(dir.path + Platform.pathSeparator + name + '.png');
  file.writeAsBytesSync(png!.buffer.asUint8List(), flush: true);
  expect(file.lengthSync(), greaterThan(1024));
  return file;
}

/// 收藏仓库的临时文件：不读写用户真实的收藏列表。
PobrFavoritesStore tempFavoritesStore() {
  final Directory dir = Directory.systemTemp.createTempSync('pobr-fav-');
  addTearDown(() {
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  });
  return PobrFavoritesStore(
    file: File(dir.path + Platform.pathSeparator + 'favorites.json'),
  );
}

/// 页面测试壳：真主题 + PobrScope（内存设置 + DemoServices 设备）。
class DesktopHarness {
  DesktopHarness({
    required this.services,
    required this.store,
    required this.settings,
    required this.favorites,
  });

  final PobrServices services;
  final PobrDeviceStore store;
  final PobrSettingsController settings;
  final PobrFavoritesStore favorites;

  /// 一台种子设备（与 DemoServices 的在线设备字段一致）。
  PobrDevice get firstOnlineDevice {
    return store.devices.firstWhere(
      (PobrDevice device) => device.online,
      orElse: () => store.devices.first,
    );
  }
}

/// 挂载一个电脑端页面。
Future<DesktopHarness> pumpDesktopPage(
  WidgetTester tester, {
  required Widget Function(DesktopHarness harness) build,
  Size logical = kDesktopWindow,
  Brightness brightness = Brightness.light,
  List<PobrDevice>? devices,
  String deviceName = 'PobR 设备',
  PobrFavoritesStore? favorites,
}) async {
  sizeSurface(tester, logical: logical);
  final PobrServices services = DemoServices(devices: devices);
  final PobrDeviceStore store = PobrDeviceStore(services);
  await tester.runAsync<void>(() async {
    await store.load();
  });
  final PobrSettingsController settings = PobrSettingsController(
    deviceName: deviceName,
    darkMode: brightness == Brightness.dark,
  );
  final PobrFavoritesStore fav = favorites ?? tempFavoritesStore();
  // 收藏仓库读写真实文件：必须放在 runAsync 里，否则 FakeAsync 下 IO 永不返回。
  await tester.runAsync<void>(() async {
    await fav.load();
  });
  final DesktopHarness harness = DesktopHarness(
    services: services,
    store: store,
    settings: settings,
    favorites: fav,
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: kDesktopSceneKey,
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
  await settle(tester);
  return harness;
}

/// 断言这次渲染没有溢出 / 布局异常。
void expectNoLayoutError(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}