import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pob_remote_c/peer_host.dart';
import 'package:pobr_live/pobr_live.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 界面截图测试：在真实 Windows 窗口里渲染 PobR 桌面端各页面并逐页存 PNG。
///
/// 运行：flutter test integration_test/ui_shots_test.dart -d windows
/// 产物：E:/POBR/_e2e/ui_v110/win_*.png
final GlobalKey _shotKey = GlobalKey();
const String _outDir = 'E:/POBR/_e2e/ui_v110';

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 450));
  final BuildContext? context = _shotKey.currentContext;
  if (context == null) {
    fail('找不到截图边界');
  }
  final RenderObject? renderObject = context.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    fail('截图边界类型不对');
  }
  final ui.Image image = await renderObject.toImage(pixelRatio: 1.0);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final Directory dir = Directory(_outDir)..createSync(recursive: true);
  File(dir.path + '/' + name + '.png')
      .writeAsBytesSync(data!.buffer.asUint8List());
  debugPrint('[shot] ' + dir.path + '/' + name + '.png');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 550));
}

Future<void> _back(WidgetTester tester) async {
  final Finder back = find.byKey(const ValueKey<String>('pobr-back-button'));
  if (back.evaluate().isEmpty) {
    return;
  }
  await _tap(tester, back);
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  final Finder scrollable = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(
    target,
    260,
    scrollable: scrollable,
  );
  await tester.pump(const Duration(milliseconds: 400));
}

List<PobrDevice> _fixturePhones() {
  return const <PobrDevice>[
    PobrDevice(id: 'fixture-phone-1', name: 'Honor V30 Pro', host: '192.168.1.31'),
    PobrDevice(id: 'fixture-phone-2', name: 'iPhone SE', host: '192.168.1.32'),
    PobrDevice(
      id: 'fixture-phone-3',
      name: 'HUAWEI MatePad Pro 10.8 英寸 Wi-Fi 版',
      host: '192.168.1.33',
    ),
  ];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('桌面端各页面截图', (WidgetTester tester) async {
    final LiveServices live = LiveServices(
      dataDirectory: Directory('E:/POBR/_e2e/appdata_c'),
    );
    addTearDown(live.dispose);

    await tester.pumpWidget(
      RepaintBoundary(
        key: _shotKey,
        child: PobrDesktopApp(
          services: live,
          homeBuilder: (_) => PeerHostScope(child: const DesktopShellPage()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1400));

    // 1) 我的设备（默认页）
    await _capture(tester, 'win_1_devices');

    // 2) 添加被控端（滚动到 C10 PIN 区）
    await _tap(tester, find.byKey(const ValueKey<String>('devices-quick-start-add')));
    await tester.pump(const Duration(milliseconds: 700));
    await _scrollTo(
      tester,
      find.byKey(const ValueKey<String>('controller-pin-refresh')),
    );
    await _capture(tester, 'win_2_add_device');
    await _back(tester);

    // 3) 设置（滚动到「被控服务」分区：端口 + 访问码）
    await _tap(tester, find.byKey(const ValueKey<String>('pobr-sidebar-settings')));
    await tester.pump(const Duration(milliseconds: 1200));
    await _scrollTo(
      tester,
      find.byKey(const ValueKey<String>('peer-host-token')),
    );
    await _capture(tester, 'win_3_settings');

    // 4) 全部设备
    await _tap(
      tester,
      find.byKey(const ValueKey<String>('pobr-sidebar-all-devices')),
    );
    await _capture(tester, 'win_4_all_devices');

    // 5) 收藏设备
    await _tap(
      tester,
      find.byKey(const ValueKey<String>('pobr-sidebar-group-favorites')),
    );
    await _capture(tester, 'win_5_favorites');

    // 6) 设备详情
    await _tap(
      tester,
      find.byKey(const ValueKey<String>('pobr-sidebar-all-devices')),
    );
    await _tap(tester, find.byType(PobrInfoButton).first);
    await _capture(tester, 'win_6_detail');
    await _back(tester);

    // 7) 文件传输 / 终端 / 端口映射
    await _tap(tester, find.byKey(const ValueKey<String>('pobr-sidebar-devices')));
    await _tap(tester, find.text('文件传输').first);
    await _capture(tester, 'win_7_file_transfer');
    await _back(tester);

    await _tap(tester, find.text('终端').first);
    await _capture(tester, 'win_8_terminal');
    await _back(tester);

    await _tap(tester, find.text('端口映射').first);
    await _capture(tester, 'win_9_port_mapping');
    await _back(tester);

    // 10) 深色 + 手机平台图标（fixture 仅用于截图，产品默认不造假数据）
    final PobrSettingsController darkSettings =
        PobrSettingsController(darkMode: true);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _shotKey,
        child: PobrDesktopApp(
          services: live,
          settings: darkSettings,
          homeBuilder: (_) => Scaffold(
            backgroundColor: Colors.transparent,
            body: PobrBackground(
              child: SafeArea(
                child: PobrDesktopAllDevicesView(
                  extraComputers: const <PobrDevice>[
                    PobrDevice(
                      id: 'fixture-pc-1',
                      name: 'POBCOMP',
                      host: '192.168.1.20',
                    ),
                  ],
                  extraPhones: _fixturePhones(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1400));
    await _capture(tester, 'win_dark_devices');
  });
}
