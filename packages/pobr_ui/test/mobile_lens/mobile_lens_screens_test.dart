import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/dock_lens.dart' as lens_dock;
import 'package:pobr_ui/src/pages/mobile_home_page.dart';
import 'package:pobr_ui/src/services.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('深色模式：主控台页面跟随主题（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      brightness: Brightness.dark,
      build: (MobilePageHarness harness) => const MobileHomePage(),
    );

    expect(find.text('可控设备'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_home_dark');
  });

  testWidgets('平板横向 1600x1000：主控台不溢出、底部仍是透镜 Dock', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      logical: kTabletLandscape,
      build: (MobilePageHarness harness) => const MobileHomePage(),
    );

    expect(find.text('可控设备'), findsOneWidget);
    expect(find.byType(lens_dock.LensDock), findsOneWidget);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_home_tablet');
  });

  testWidgets('空设备列表：空态占位是 lens 面板、底部 Dock 仍在（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      devices: const <PobrDevice>[],
      build: (MobilePageHarness harness) => const MobileHomePage(),
    );

    expect(find.text('还没有添加设备'), findsOneWidget);
    expect(find.text('点击下方 + 添加被控端'), findsOneWidget);
    expect(find.byType(lens_dock.LensDock), findsOneWidget);
    expect(find.text('在线设备'), findsNothing);
    expect(find.text('离线设备'), findsNothing);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_home_empty');
  });

  testWidgets('超长设备名：卡片单行省略、不溢出（手机竖屏 612x1312）', (WidgetTester tester) async {
    const String longName =
        '客厅主机-超长设备名测试-0123456789-abcdefghijklmnopqrstuvwxyz-书房备用机';
    await pumpMobilePage(
      tester,
      devices: const <PobrDevice>[
        PobrDevice(
          id: 'long-name',
          name: longName,
          host: '192.168.1.99',
          online: true,
        ),
      ],
      build: (MobilePageHarness harness) => const MobileHomePage(),
    );

    expect(find.text(longName), findsOneWidget);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_home_long_name');
  });

  testWidgets('全部离线：只在离线分组里出现设备（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      devices: <PobrDevice>[sampleDevice(online: false)],
      build: (MobilePageHarness harness) => const MobileHomePage(),
    );

    expect(find.textContaining('离线设备'), findsOneWidget);
    expect(find.textContaining('在线设备'), findsNothing);
    expect(find.text('客厅主机'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
