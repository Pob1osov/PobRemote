import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_hud.dart';
import 'package:pobr_ui/src/theme.dart';

import '_support.dart';

const ValueKey<String> kControlsKey = ValueKey<String>('stream-rail-controls');
const ValueKey<String> kKeyboardKey = ValueKey<String>('stream-rail-keyboard');

/// 左侧 HUD 特写场景：深色底 + 标题 + 9 行 HUD。
Widget buildHudScene() {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PobrTheme.dark,
    home: RepaintBoundary(
      key: kStreamSceneKey,
      child: Builder(
        builder: (BuildContext context) {
          final TextTheme type = context.type;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              const ColoredBox(color: Color(0xFF071012)),
              Padding(
                padding: const EdgeInsets.fromLTRB(56, 48, 56, 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '左侧常驻性能 HUD（9 行）',
                      style: type.headlineMedium?.copyWith(
                        color: context.palette.text,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '真值：时长 / 帧率 / 码率 / 延迟；占位：传输 / 帧延 / 丢包 / 上限 / 链路',
                      style: type.bodyMedium?.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: StreamHud(
                          width: 620,
                          data: StreamHudData(
                            sessionElapsed: Duration(minutes: 3, seconds: 27),
                            fps: 59,
                            latencyMs: 8,
                            bitrateMbps: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await loadCjkFont();
  });

  testWidgets('01 默认常驻态', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.pump(const Duration(seconds: 5));
    await capturePng(tester, name: '01_default_resident');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('02 操作抽屉展开', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await capturePng(tester, name: '02_control_drawer');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('03 键盘浮层 QWERTY', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    await capturePng(tester, name: '03_keyboard_qwerty');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('04 键盘快捷键网格', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    await tester.tap(find.text('快捷键'));
    await settle(tester);
    await capturePng(tester, name: '04_keyboard_shortcuts');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('04b 电脑键盘（APK 原版阵列，上 1/3 留画面）', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    await tester.tap(find.text('电脑键盘'));
    await settle(tester);
    await capturePng(tester, name: '04b_keyboard_hardware_main');
    await tester.tap(find.text('功能键'));
    await settle(tester);
    await capturePng(tester, name: '04c_keyboard_hardware_func');
    await tester.tap(find.text('小键盘'));
    await settle(tester);
    await capturePng(tester, name: '04d_keyboard_hardware_num');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('04e 虚拟鼠标模式', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.text('虚拟鼠标'));
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await capturePng(tester, name: '04e_virtual_mouse');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('05 深色主题 + 抽屉', (WidgetTester tester) async {
    await pumpStreamPage(tester, brightness: Brightness.dark);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await capturePng(tester, name: '05_dark_drawer');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('06 HUD 特写', (WidgetTester tester) async {
    sizeStreamCanvas(tester);
    await tester.pumpWidget(buildHudScene());
    await settle(tester);
    await capturePng(tester, name: '06_hud_closeup');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('07 显示子页', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-nav-display')));
    await settle(tester);
    await capturePng(tester, name: '07_display_page');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('08 操控指南 1/3 手势', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-guide')));
    await settle(tester);
    await capturePng(tester, name: '08_guide_gestures');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('09 操控指南 2/3 右键', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-guide')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-guide-next')));
    await settle(tester);
    await capturePng(tester, name: '09_guide_right_click');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('10 操控指南 3/3 控制中心', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-guide')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-guide-next')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-guide-next')));
    await settle(tester);
    await capturePng(tester, name: '10_guide_control_center');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });
}
