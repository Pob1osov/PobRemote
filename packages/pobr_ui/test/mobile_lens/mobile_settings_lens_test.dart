import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/pages/mobile_settings_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('设置页：三个标签、开关是 UuSwitch、画质帧率是 UuSegmented（手机竖屏）',
      (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => const MobileSettingsPage(),
    );

    expect(find.byType(UuSwitch), findsNWidgets(2));
    expect(find.text('远程开机支持 Wake On LAN'), findsOneWidget);
    expect(find.text('允许本机共享屏幕'), findsOneWidget);
    expect(find.text('常规'), findsOneWidget);
    expect(find.text('串流'), findsOneWidget);
    expect(find.text('外观'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_settings_general');

    await tester.tap(find.text('串流'));
    await settle(tester);
    expect(find.byType(UuSwitch), findsNWidgets(3));
    expect(find.byType(UuSegmented), findsNWidgets(2));
    expect(find.text('显示画面'), findsOneWidget);
    expect(find.text('声音'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_settings_stream');

    await tester.tap(find.text('外观'));
    await settle(tester);
    expect(find.byType(UuSwitch), findsNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置页：平板横向 1600x1000 不溢出', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      logical: kTabletLandscape,
      build: (MobilePageHarness harness) => const MobileSettingsPage(),
    );

    expect(find.byType(UuSwitch), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_settings_tablet');
  });
}
