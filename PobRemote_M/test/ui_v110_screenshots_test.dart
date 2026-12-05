import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// Alpha v0.0.110 移动端界面截图。
///
/// 逻辑尺寸 390x844、pixelRatio 2 -> 780x1688 PNG，输出到 E:/POBR/_e2e/ui_v110。
const String _outDir = 'E:/POBR/_e2e/ui_v110';
const Size _logicalSize = Size(390, 844);
const double _pixelRatio = 2;

/// 截图专用设备列表：一台在线电脑 + 若干离线手机/平板，其中一台与本机同名以展示「本机」标签。
class _ShotServices extends DemoServices {
  _ShotServices()
    : super(
        devices: const <PobrDevice>[
          PobrDevice(
            id: 'pobcomp',
            name: 'POBCOMP',
            host: '192.168.1.20',
            online: true,
          ),
          PobrDevice(
            id: 'redmi',
            name: 'Redmi23117RK66C',
            host: '192.168.1.33',
          ),
          PobrDevice(
            id: 'watch',
            name: 'BiDeZhiCD_Watch_A',
            host: '192.168.1.31',
          ),
          PobrDevice(id: 'honor', name: 'Honor V30 Pro', host: '192.168.1.32'),
          PobrDevice(
            id: 'matepad',
            name: 'HUAWEI MatePad Pro 10.8',
            host: '192.168.1.34',
          ),
        ],
      );
}

Future<void> _loadFonts() async {
  const List<List<String>> specs = <List<String>>[
    <String>['PobR CJK', 'C:/Windows/Fonts/Deng.ttf'],
    <String>['PobR Mono', 'C:/Windows/Fonts/consola.ttf'],
  ];
  for (final List<String> spec in specs) {
    if (!File(spec[1]).existsSync()) {
      continue;
    }
    final Uint8List bytes = File(spec[1]).readAsBytesSync();
    final FontLoader loader = FontLoader(spec[0])
      ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

ThemeData _themeFor({required bool dark}) {
  final ThemeData base = dark ? PobrTheme.dark : PobrTheme.light;
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'PobR CJK',
      fontFamilyFallback: const <String>['Microsoft YaHei', 'SimHei'],
    ),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'PobR CJK'),
  );
}

Widget _app({
  required GlobalKey shotKey,
  required bool dark,
  required PobrServices services,
  required PobrSettingsController settings,
  required PobrDeviceStore devices,
}) {
  // PobrScope 必须包在 Navigator 外层（与 PobrMobileApp 一致），否则 push 出去的
  // 页面拿不到 scope；RepaintBoundary 同理，放在 builder 里才能连 push 的页面一起截图。
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'PobR',
    theme: _themeFor(dark: dark),
    builder: (BuildContext context, Widget? child) {
      return RepaintBoundary(
        key: shotKey,
        child: PobrScope(
          services: services,
          settings: settings,
          devices: devices,
          child: child ?? const SizedBox.shrink(),
        ),
      );
    },
    home: const MobileHomePage(),
  );
}

Future<void> _shoot(WidgetTester tester, GlobalKey key, String name) async {
  debugPrint('截图开始：$name');
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(key));
  // toImage / toByteData 需要真实的光栅化异步，必须放进 runAsync，否则会卡死。
  final ByteData? data = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _pixelRatio);
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return png;
  });
  final Directory dir = Directory(_outDir);
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  final File file = File('$_outDir/$name');
  file.writeAsBytesSync(data!.buffer.asUint8List());
  debugPrint('截图完成：${file.path} (${data.lengthInBytes} 字节)');
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required GlobalKey shotKey,
  required bool dark,
}) async {
  tester.view.physicalSize = Size(
    _logicalSize.width * _pixelRatio,
    _logicalSize.height * _pixelRatio,
  );
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.reset);

  final PobrServices services = _ShotServices();
  final PobrSettingsController settings = PobrSettingsController(
    deviceName: 'Redmi23117RK66C',
    darkMode: dark,
  );
  final PobrDeviceStore devices = PobrDeviceStore(services);
  await devices.load();

  await tester.pumpWidget(
    _app(
      shotKey: shotKey,
      dark: dark,
      services: services,
      settings: settings,
      devices: devices,
    ),
  );
  await tester.pumpAndSettle();

  // phone.png 与 UU 原版贴图都是异步解码的资源：不预热的话第一张截图里
  // 图标还没画出来。这里用 runAsync 预解码一次。
  final BuildContext context = tester.element(find.byType(MobileHomePage));
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/phone.png', package: 'pobr_ui'),
      context,
    );
    for (final String asset in _uuPreloadAssets) {
      await precacheImage(AssetImage(asset, package: 'pobr_ui'), context);
    }
  });
  await tester.pumpAndSettle();
}

/// 页面里用到的 UU 原版贴图（预解码清单）。
const List<String> _uuPreloadAssets = <String>[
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
];

void main() {
  setUpAll(_loadFonts);

  testWidgets('导出可控设备页截图', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await _pumpApp(tester, shotKey: key, dark: false);
    expect(find.text('可控设备'), findsOneWidget);
    expect(find.text('全部设备'), findsWidgets);
    await _shoot(tester, key, 'mob_devices.png');
  });

  testWidgets('导出全部设备页截图', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await _pumpApp(tester, shotKey: key, dark: false);
    await tester.tap(find.text('全部设备').first);
    await tester.pumpAndSettle();
    // 分组标题现在是「手机/平板 · N」形式（lens 组件索引重绘后的标题携带数量）。
    expect(find.textContaining('手机/平板'), findsWidgets);
    await _shoot(tester, key, 'mob_alldevices.png');
  });

  testWidgets('导出设备详情页截图', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await _pumpApp(tester, shotKey: key, dark: false);
    await tester.tap(find.text('POBCOMP'));
    await tester.pumpAndSettle();
    expect(find.text('进入桌面'), findsOneWidget);
    expect(find.text('快速启动'), findsOneWidget);
    await _shoot(tester, key, 'mob_device_detail.png');
  });

  testWidgets('导出我的页与设置页截图', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await _pumpApp(tester, shotKey: key, dark: false);
    await tester.tap(find.byKey(const Key('pobr-dock-settings')));
    await tester.pumpAndSettle();
    expect(find.text('我的账号'), findsOneWidget);
    await _shoot(tester, key, 'mob_mine.png');

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('远程开机支持 Wake On LAN'), findsOneWidget);
    await _shoot(tester, key, 'mob_settings.png');
  });

  testWidgets('导出文件传输与终端页截图', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await _pumpApp(tester, shotKey: key, dark: false);
    await tester.tap(find.text('POBCOMP'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('文件传输').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('需要访问码'), findsWidgets);
    await _shoot(tester, key, 'mob_files.png');

    // 文件传输页的 files-close 是包在 UuPageHeader 外层的 KeyedSubtree，
    // 真正可点的是里面的返回键（pobr-back-button）。
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('files-close')),
        matching: find.byKey(const Key('pobr-back-button')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('终端').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('需要访问码'), findsWidgets);
    await _shoot(tester, key, 'mob_terminal.png');
  });

  testWidgets('导出深色版截图', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await _pumpApp(tester, shotKey: key, dark: true);
    await _shoot(tester, key, 'mob_dark_devices.png');

    await tester.tap(find.text('POBCOMP'));
    await tester.pumpAndSettle();
    await _shoot(tester, key, 'mob_dark_device_detail.png');

    // 设备详情页顶栏的返回是 lens 图标按钮（只有语义标签「返回」，没有通用 key）。
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel('返回').first);
    semantics.dispose();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pobr-dock-settings')));
    await tester.pumpAndSettle();
    await _shoot(tester, key, 'mob_dark_mine.png');

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await _shoot(tester, key, 'mob_dark_settings.png');
  });
}
