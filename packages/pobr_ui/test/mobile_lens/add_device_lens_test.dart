import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/pages/add_device_page.dart';
import 'package:pobr_ui/src/services.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('添加设备页：默认 CrossDesk 局域网，IP/端口/密码与添加键（手机竖屏）', (
    WidgetTester tester,
  ) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness h) => const AddDevicePage(),
    );

    expect(find.text('添加设备'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('add-device-ip')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('add-device-port')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('add-device-password')),
      findsOneWidget,
    );
    expect(find.text('52888'), findsWidgets);
    expect(find.text('添加局域网设备'), findsOneWidget);
    // CrossDesk 模式不出现 Sunshine 配对面板。
    expect(
      find.byKey(const ValueKey<String>('controller-pin-not-connected')),
      findsNothing,
    );
    expect(find.byType(UuCard), findsWidgets);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_add_device');
  });

  testWidgets('添加设备页：切到 Sunshine 兼容后端口回 47989、按钮改生成 PIN、配对面板出现', (
    WidgetTester tester,
  ) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => const AddDevicePage(),
    );

    await tester.tap(find.text('Sunshine 兼容'));
    await tester.pumpAndSettle();
    expect(find.text('47989'), findsWidgets);
    expect(find.text('52888'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('add-device-password')),
      findsNothing,
    );
    expect(find.text('确认并生成 PIN'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('controller-pin-not-connected')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('controller-pin-manual')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    // 切回 CrossDesk。
    await tester.tap(find.text('CrossDesk 局域网'));
    await tester.pumpAndSettle();
    expect(find.text('52888'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('add-device-password')),
      findsOneWidget,
    );
  });

  testWidgets('添加设备页：IP 输入仍写进原控制器（替换外观不改变行为）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => const AddDevicePage(),
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('add-device-ip')),
      '192.168.1.77',
    );
    await tester.pump();
    expect(find.text('192.168.1.77'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('添加设备页：CrossDesk 模式校验 6 位密码，提交后写入带密码与传输方式的设备', (
    WidgetTester tester,
  ) async {
    MobilePageHarness? harness;
    await pumpMobilePage(
      tester,
      devices: const <PobrDevice>[],
      build: (MobilePageHarness h) {
        harness = h;
        return const AddDevicePage();
      },
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('add-device-ip')),
      '2408:8256:481:8e6e:d525:cb2:5a51:8999',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('add-device-password')),
      'ab12',
    );
    await tester.pump();
    await tester.tap(find.text('添加局域网设备'));
    await tester.pump();
    expect(find.text('请输入被控端显示的 6 位字母或数字密码'), findsOneWidget);
    expect(harness!.store.devices, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey<String>('add-device-password')),
      '5fnYYN',
    );
    await tester.pump();
    await tester.tap(find.text('添加局域网设备'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(harness!.store.devices, hasLength(1));
    final PobrDevice added = harness!.store.devices.single;
    expect(added.isCrossDesk, isTrue);
    expect(added.port, 52888);
    expect(added.password, '5fnYYN');
    expect(tester.takeException(), isNull);
  });
}
