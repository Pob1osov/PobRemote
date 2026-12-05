import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/lens/dock_lens.dart' as lens_dock;
import 'package:pobr_ui/src/mobile/mobile_device_thumb.dart';
import 'package:pobr_ui/src/pages/mobile_home_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('设备卡是 UU 白卡、底部是透镜 Dock（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(tester, build: (MobilePageHarness harness) => const MobileHomePage());

    expect(find.text('可控设备'), findsOneWidget);
    expect(find.text('客厅主机'), findsOneWidget);
    expect(find.text('书房主机'), findsOneWidget);

    // 每台设备卡都是一张 UU 白卡：缩略图一定在 UuCard 里。
    expect(
      find.ancestor(
        of: find.byType(MobileDeviceThumb).first,
        matching: find.byType(UuCard),
      ),
      findsOneWidget,
    );
    expect(find.byType(UuCard), findsWidgets);

    // 底部导航是 lens 风格的透镜 Dock（lens/dock_lens.dart），不是 kit 的静态 LensDock。
    expect(find.byType(lens_dock.LensDock), findsOneWidget);

    expect(tester.takeException(), isNull);
    await capturePng(tester, name: 'mobile_home_devices');
  });
}
