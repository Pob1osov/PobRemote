import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/lens/lens_tokens.dart';
import 'package:pobr_ui/src/theme.dart';

import 'support.dart';

/// v0.0.111 动画证据：按下加号后的 0 / 60 / 140 / 260ms 各截一张离屏 PNG，
/// 另补松手 160ms（过冲）与设置按钮按下 260ms 两张，写到 E:\POBR\_e2e\ui_v111\。
/// 注意：RenderRepaintBoundary.toImage 离屏捕获里 BackdropFilter 不生效，
/// 这些图只用于核对几何/圆角/缩放，磨砂与折射仍需真实窗口截图。
void main() {
  testWidgets('导出按压动画关键帧 PNG（0/60/140/260ms）', (WidgetTester tester) async {
    sizeSurface(tester);
    await pumpLensDock(tester, fixedSelection: true);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(kAddKey)),
    );
    await tester.pump();
    final int b0 = await captureScene(tester, 'dock_anim_add_0ms');
    expect(pressScale(tester, kAddScaleKey), closeTo(1.0, 0.001));

    await tester.pump(const Duration(milliseconds: 60));
    final int b60 = await captureScene(tester, 'dock_anim_add_60ms');
    expect(pressScale(tester, kAddScaleKey), closeTo(0.9395, 0.01));

    await tester.pump(const Duration(milliseconds: 80));
    final int b140 = await captureScene(tester, 'dock_anim_add_140ms');
    expect(pressScale(tester, kAddScaleKey), lessThan(0.90));

    await tester.pump(const Duration(milliseconds: 120));
    final int b260 = await captureScene(tester, 'dock_anim_add_260ms');
    expect(pressScale(tester, kAddScaleKey), closeTo(LensMotion.pressScale, 0.02));

    // 松手：手势回调在 up() 之后的第一个帧生效，所以先 pump() 一帧再前进 160ms，
    // 否则 160ms 这一帧还是按下时的画面（曾经在这里截到与 260ms 逐字节相同的图）。
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    final int bRelease = await captureScene(tester, 'dock_anim_add_release_160ms');
    final double released = pressScale(tester, kAddScaleKey);
    expect(released, greaterThan(0.99), reason: '松手 160ms 应已弹回基准附近');
    expect(released, greaterThan(1.0), reason: '应能看到轻微过冲');
    await tester.pumpAndSettle();

    for (final int bytes in <int>[b0, b60, b140, b260, bRelease]) {
      expect(bytes, greaterThan(10000), reason: 'PNG 过小，可能没画出内容');
    }
  });

  testWidgets('导出未选中按钮按压帧 PNG（260ms）', (WidgetTester tester) async {
    sizeSurface(tester);
    await pumpLensDock(tester, fixedSelection: true);

    // 选中槽（设备）被透镜覆盖，指针落在透镜上（点透镜=选中最近槽），
    // 所以按压帧改取设置按钮——它同样是 52x52 的图标槽位。
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(kSettingsKey)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    final int bytes = await captureScene(tester, 'dock_anim_settings_260ms');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(bytes, greaterThan(10000));
  });

  testWidgets('导出深色主题按压帧 PNG（260ms）', (WidgetTester tester) async {
    sizeSurface(tester);
    await pumpLensDock(tester, theme: PobrTheme.dark, fixedSelection: true);
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(kAddKey)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    final int bytes = await captureScene(tester, 'dock_anim_add_dark_260ms');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(bytes, greaterThan(10000));
  });
}
