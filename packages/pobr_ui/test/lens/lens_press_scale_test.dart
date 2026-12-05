import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/dock.dart';
import 'package:pobr_ui/src/lens/lens_press_scale.dart';
import 'package:pobr_ui/src/lens/lens_tokens.dart';

import 'support.dart';

void main() {
  testWidgets('按下 0/60/140/260ms 的缩放序列：0.90 弹簧，不是硬切', (WidgetTester tester) async {
    sizeSurface(tester);
    await pumpLensDock(tester, fixedSelection: true);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(kAddKey)),
    );
    await tester.pump();
    final double s0 = pressScale(tester, kAddScaleKey);
    await tester.pump(const Duration(milliseconds: 60));
    final double s60 = pressScale(tester, kAddScaleKey);
    await tester.pump(const Duration(milliseconds: 80));
    final double s140 = pressScale(tester, kAddScaleKey);
    await tester.pump(const Duration(milliseconds: 120));
    final double s260 = pressScale(tester, kAddScaleKey);
    debugPrint('press scales 0/60/140/260 = '
        '${s0.toStringAsFixed(4)} / ${s60.toStringAsFixed(4)} / '
        '${s140.toStringAsFixed(4)} / ${s260.toStringAsFixed(4)}');

    expect(s0, greaterThan(0.99), reason: '按下第一帧还不该跳变');
    expect(s60, lessThan(0.98), reason: '60ms 应明显收缩');
    expect(s60, greaterThan(0.90), reason: '60ms 不该已经过冲到 0.90 以下');
    expect(s140, lessThan(0.93), reason: '140ms 应落到约 0.89-0.90');
    expect(s260, closeTo(LensMotion.pressScale, 0.02), reason: '260ms 应收敛到 0.90');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(pressScale(tester, kAddScaleKey), closeTo(1.0, 0.005));
  });

  testWidgets('松手回弹有轻微过冲，最终稳定在基准缩放', (WidgetTester tester) async {
    sizeSurface(tester);
    await pumpLensDock(tester, fixedSelection: true);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(kAddKey)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await gesture.up();

    double maxScale = 0;
    double minScale = 2;
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final double s = pressScale(tester, kAddScaleKey);
      if (s > maxScale) {
        maxScale = s;
      }
      if (s < minScale) {
        minScale = s;
      }
    }
    debugPrint('release range = ${minScale.toStringAsFixed(4)} .. '
        '${maxScale.toStringAsFixed(4)}');
    expect(maxScale, greaterThan(1.002), reason: '回弹应略微过冲 1.0');
    expect(maxScale, lessThan(1.06), reason: '过冲幅度应克制');

    await tester.pumpAndSettle();
    expect(pressScale(tester, kAddScaleKey), closeTo(1.0, 0.002));
  });

  testWidgets('选中项基准缩放 1.06，未选中项 1.0，加号常驻 1.0', (WidgetTester tester) async {
    sizeSurface(tester);
    await pumpLensDock(tester, fixedSelection: true);
    expect(pressScale(tester, kDevicesScaleKey), closeTo(1.06, 0.001));
    expect(pressScale(tester, kSettingsScaleKey), closeTo(1.0, 0.001));
    expect(pressScale(tester, kAddScaleKey), closeTo(1.0, 0.001));
    // 选中态基准就是 LensMotion.selectedScale，未选中态是 1.0。
    expect(LensMotion.selectedScale, 1.06);
  });

  testWidgets('连续两次快速点击后收敛到基准缩放，不抖动', (WidgetTester tester) async {
    sizeSurface(tester);
    final List<PobrDockSection> calls = <PobrDockSection>[];
    await pumpLensDock(tester, onSelected: calls.add, fixedSelection: true);

    await tester.tap(find.byKey(kAddKey));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(kAddKey));
    await tester.pumpAndSettle();

    expect(calls.length, 2);
    final double settled = pressScale(tester, kAddScaleKey);
    expect(settled, closeTo(1.0, 0.002));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 32));
      expect(pressScale(tester, kAddScaleKey), closeTo(settled, 0.001));
    }
  });

  testWidgets('动画中途销毁组件不抛异常（controller 正确释放）', (WidgetTester tester) async {
    sizeSurface(tester);
    await pumpLensDock(tester, fixedSelection: true);
    await tester.startGesture(tester.getCenter(find.byKey(kAddKey)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(
      tester.state<LensPressScaleState>(find.byKey(kAddScaleKey)).scale,
      lessThan(0.99),
    );
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
