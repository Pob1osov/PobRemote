import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';
import 'package:pobr_ui/src/pages/desktop_settings_page.dart';

import '_support.dart';

Widget _flushSunshine(BuildContext context) => const SizedBox.shrink();

Future<void> _pumpSettings(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
}) {
  return pumpDesktopPage(
    tester,
    brightness: brightness,
    logical: kDesktopWide,
    build: (DesktopHarness harness) =>
        DesktopSettingsView(sunshineBuilder: _flushSunshine),
  );
}

void main() {
  testWidgets('设置页：四段 LensTabs + 玻璃面板，既有 tab key 与文案保留', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await _pumpSettings(tester);

    expect(find.text('设置'), findsWidgets);
    expect(find.byType(LensTabs), findsOneWidget);
    for (int i = 0; i < 4; i++) {
      expect(
        find.byKey(ValueKey<String>('settings-tab-' + i.toString())),
        findsOneWidget,
      );
    }
    for (final String label in <String>['常规', '安全', '键盘', '网络']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.byType(LensPanel), findsWidgets);
    expect(find.text('本机被控端（Sunshine）'), findsOneWidget);
    expect(find.byType(LensSwitch), findsWidgets);
    // 常规 tab 的按钮位于安全 / 键盘 tab，这里断言选项胶囊，按钮在其余用例覆盖。
    expect(find.byType(LensChoices), findsWidgets);
    expectNoLayoutError(tester);
  });

  testWidgets('设置页切换 tab：安全 / 键盘 / 网络 关键文案仍在', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await _pumpSettings(tester);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-1')));
    await settle(tester);
    expect(find.textContaining('已配对的主控端'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-2')));
    await settle(tester);
    expect(find.text('键盘与鼠标注入'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-3')));
    await settle(tester);
    expect(find.textContaining('IPv4'), findsWidgets);
    expectNoLayoutError(tester);
  });

  testWidgets('设置页网络 tab：只读地址列表交给 LensRecordsTable', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await _pumpSettings(tester);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-3')));
    await settle(tester);
    await waitForIo(tester);

    expect(find.text('本机 IPv4 地址'), findsOneWidget);
    expect(find.byType(LensRecordsTable), findsOneWidget);
    expect(find.text('端口'), findsOneWidget);
    expect(find.textContaining('不经过任何中转服务器'), findsWidgets);
    expectNoLayoutError(tester);
  });

  testWidgets('设置页深色：深色玻璃成立，四 tab 均可渲染', (WidgetTester tester) async {
    await loadCjkFont();
    await _pumpSettings(tester, brightness: Brightness.dark);

    expect(find.byType(LensTabs), findsOneWidget);
    expect(find.text('本机被控端（Sunshine）'), findsOneWidget);
    for (int i = 0; i < 4; i++) {
      await tester.tap(
        find.byKey(ValueKey<String>('settings-tab-' + i.toString())),
      );
      await settle(tester);
      expectNoLayoutError(tester);
    }
  });
}