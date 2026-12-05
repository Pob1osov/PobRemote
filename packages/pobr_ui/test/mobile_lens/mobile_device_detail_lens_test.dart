import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/mobile/mobile_device_detail_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('设备详情页：预览卡是 UU 白卡、五个功能入口保留（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => MobileDeviceDetailPage(device: sampleDevice()),
    );

    expect(find.text('进入桌面'), findsOneWidget);
    for (final String label in <String>['文件传输', '观看模式', '终端', '远程开机', '更多']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(
      find.ancestor(of: find.text('进入桌面'), matching: find.byType(UuCard)),
      findsWidgets,
    );
    expect(find.text('添加应用'), findsOneWidget);
    expect(find.byType(UuCard), findsWidgets);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_device_detail');
  });
}
