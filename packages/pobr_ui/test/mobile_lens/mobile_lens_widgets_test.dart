import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/theme.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('UU 页头：返回键带 pobr-back-button key，且仍是无障碍按钮', (WidgetTester tester) async {
    sizeSurface(tester, logical: kPhonePortrait);
    int backs = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: PobrTheme.light,
        home: Scaffold(
          body: UuPageHeader(
            title: '全部设备',
            onBack: () => backs++,
          ),
        ),
      ),
    );
    await settle(tester);

    // 桌面壳 PobRemote_C 的 widget_test 按这个 key 定位返回键，必须保留。
    final Finder backKey = find.byKey(const ValueKey<String>('pobr-back-button'));
    expect(backKey, findsOneWidget);

    final Finder backButton = find.descendant(
      of: backKey,
      matching: find.byWidgetPredicate(
        (Widget w) => w is Semantics && w.properties.label == '返回',
      ),
    );
    expect(backButton, findsOneWidget);
    expect(find.text('全部设备'), findsOneWidget);

    await tester.tap(backKey);
    await settle(tester);
    expect(backs, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('UU 页头：右侧文字动作可点（更多工具页的「调整顺序」）', (WidgetTester tester) async {
    sizeSurface(tester, logical: kPhonePortrait);
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: PobrTheme.light,
        home: Scaffold(
          body: UuPageHeader(
            title: '更多工具',
            onBack: () {},
            trailingText: '调整顺序',
            onTrailing: () => taps++,
          ),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('调整顺序'), findsOneWidget);
    await tester.tap(find.text('调整顺序'));
    await settle(tester);
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });
}
