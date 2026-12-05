import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/mobile/mobile_mine_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';
import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('我的页：账号区保留、四个入口保留、设置入口仍回调（手机竖屏 612x1312）', (WidgetTester tester) async {
    bool settingsOpened = false;
    await pumpMobilePage(
      tester,
      // 我的页是首页里的一个 Tab（真实场景由 MobileHomePage 的 Scaffold 承载），
      // 单独渲染时同样补上 Scaffold，保证 Material 祖先存在。
      build: (MobilePageHarness harness) => Scaffold(
        backgroundColor: const Color(0xFFF0F4F7),
        body: MobileMinePage(
          onOpenSettings: () {
            settingsOpened = true;
          },
        ),
      ),
    );

    expect(find.text('我的账号'), findsWidgets);
    expect(find.byType(UuCard), findsWidgets);
    for (final String label in <String>['已接收文件', '消息中心', '帮助与反馈', '设置']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_mine');

    await tester.tap(find.text('设置'));
    await tester.pump();
    expect(settingsOpened, isTrue);
    expect(tester.takeException(), isNull);
  });
}
