import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/mobile/mobile_all_devices_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('全部设备页：分组与设备行都落在 UU 白卡上（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => const MobileAllDevicesPage(),
    );

    expect(find.text('全部设备'), findsOneWidget);
    expect(find.text('客厅主机'), findsOneWidget);
    expect(find.text('书房主机'), findsOneWidget);
    expect(find.byType(UuCard), findsWidgets);
    expect(find.textContaining('电脑'), findsWidgets);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_all_devices');
  });
}
