import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/mobile/mobile_terminal_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('终端页：清屏 / 发送入口保留、输出区在 UU 白卡里（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => MobileTerminalPage(device: sampleDevice()),
    );

    expect(find.text('终端'), findsWidgets);
    expect(find.text('清屏'), findsOneWidget);
    expect(find.text('发送'), findsOneWidget);
    expect(find.textContaining('需要访问码'), findsWidgets);
    expect(find.byType(UuCard), findsWidgets);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_terminal');
  });
}
