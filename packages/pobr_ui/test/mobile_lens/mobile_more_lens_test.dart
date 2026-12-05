import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/mobile/mobile_more_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('更多工具页：六行工具都在 UU 白卡里、行 key 保留、可切到排序态（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => MobileMorePage(device: sampleDevice()),
    );

    for (final String key in <String>[
      'more-row-files',
      'more-row-view',
      'more-row-terminal',
      'more-row-wake',
      'more-row-restart',
      'more-row-shutdown',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOneWidget);
    }
    expect(find.byType(UuCard), findsWidgets);
    expect(find.byType(UuListRow), findsWidgets);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_more');

    await tester.tap(find.text('调整顺序'));
    await settle(tester);
    expect(find.text('完成'), findsOneWidget);
    expect(find.textContaining('拖动右侧手柄调整顺序'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
