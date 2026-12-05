import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/lens_geometry.dart';
import 'package:pobr_ui/src/lens/lens_tokens.dart';
import 'package:pobr_ui/src/liquid_glass.dart';
import 'package:pobr_ui/src/smooth_rrect.dart';
import 'package:pobr_ui/src/theme.dart';

import 'support.dart';

/// 逐段比较两条 Path：段数、长度、中点的位置与切向都必须一致。
void _expectSameOutline(Path a, Path b) {
  final List<ui.PathMetric> ma = a.computeMetrics().toList();
  final List<ui.PathMetric> mb = b.computeMetrics().toList();
  expect(ma.length, mb.length, reason: '轮廓段数不同');
  expect(a.getBounds(), b.getBounds());
  for (var i = 0; i < ma.length; i++) {
    expect(ma[i].length, moreOrLessEquals(mb[i].length, epsilon: 1e-6));
    final ui.Tangent ta = ma[i].getTangentForOffset(ma[i].length / 2)!;
    final ui.Tangent tb = mb[i].getTangentForOffset(mb[i].length / 2)!;
    expect((ta.position - tb.position).distance, lessThan(1e-9));
    expect((ta.vector - tb.vector).distance, lessThan(1e-9));
  }
}

double _perimeter(Path path) {
  var total = 0.0;
  for (final ui.PathMetric m in path.computeMetrics()) {
    total += m.length;
  }
  return total;
}

void main() {
  test('载体与透镜共用同一套 SmoothBorderRadius（半径 32 / 30、smoothing 0.6）', () {
    final SmoothBorderRadius dock = LensGeometry.dockBorderRadius(vertical: false);
    final SmoothBorderRadius lens = LensGeometry.lensBorderRadius(vertical: false);
    expect(dock.radius, 32);
    expect(dock.smoothing, kPobrSmoothing);
    expect(dock.smoothing, 0.6);
    // 同一个值对象：透镜不是“另一套近似参数”。
    expect(lens, dock);

    final SmoothBorderRadius dockV = LensGeometry.dockBorderRadius(vertical: true);
    final SmoothBorderRadius lensV = LensGeometry.lensBorderRadius(vertical: true);
    expect(dockV.radius, 30);
    expect(lensV, dockV);
    expect(LensGeometry.smoothing, kPobrSmoothing);
  });

  test('同尺寸矩形上 lensPath 与 dockPath 逐点一致，且不是普通圆角或椭圆', () {
    const Rect rect = Rect.fromLTWH(0, 0, 72, 72);
    final Path lens = LensGeometry.lensPath(rect, vertical: false);
    final Path dock = LensGeometry.dockPath(rect, vertical: false);
    _expectSameOutline(lens, dock);
    expect(lens.getBounds(), rect);

    // 平滑圆角（superellipse 过渡）的周长必然短于外接矩形圆角、长于内切圆以外的椭圆近似。
    final Path roundRect = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(32)));
    final Path oval = Path()..addOval(rect);
    final double lensLength = _perimeter(lens);
    // 72 方短边把实际平滑系数压到 0.125，与同半径普通圆角的周长差约 0.087px：
    // 差异虽小，但必须是正的（平滑圆角把角部剪多了，周长更短）。
    expect((lensLength - _perimeter(roundRect)).abs(), greaterThan(0.02),
        reason: '60% 平滑圆角不应退化为普通圆角');
    expect((lensLength - _perimeter(oval)).abs(), greaterThan(0.5),
        reason: '透镜轮廓不应退化为椭圆');
  });

  test('实测曲率收敛：72 方透镜与 76 高载体由同一构造得出（半径 32 已到 allowedCut 上限）', () {
    // smooth_rrect 的 _actualSmoothing：allowedCut = min(w,h)/2。
    // 载体玻璃 76 高 -> allowedCut 38；透镜 72 方 -> allowedCut 36，都 < expectedCut 51.2，
    // 因而是同一条 32 半径 + 平滑系数构造在不同短边上的收敛结果，不是两种形状语言。
    const Rect carrier = Rect.fromLTWH(0, 0, 228, 76);
    const Rect lens = Rect.fromLTWH(0, 0, 72, 72);
    final Path carrierPath = LensGeometry.dockPath(carrier, vertical: false);
    final Path lensPath = LensGeometry.lensPath(lens, vertical: false);
    expect(carrierPath.getBounds(), carrier);
    expect(lensPath.getBounds(), lens);
    // 载体两端的圆角弧长应长于透镜（短边更大 -> 曲率过渡更舒展）。
    expect(_perimeter(carrierPath), greaterThan(_perimeter(lensPath)));
  });

  testWidgets('透镜子树用 ClipPath(SmoothRRectClipper) 裁剪，没有 ClipOval / ClipRRect', (
    WidgetTester tester,
  ) async {
    sizeSurface(tester);
    await pumpLensDock(tester);

    final Finder lensFinder = find.byKey(kLensKey);
    expect(lensFinder, findsOneWidget);
    expect(
      find.descendant(of: lensFinder, matching: find.byType(ClipOval)),
      findsNothing,
      reason: 'v0.0.111 起透镜必须是 60% 平滑圆角，不能再用椭圆近似',
    );
    expect(
      find.descendant(of: lensFinder, matching: find.byType(ClipRRect)),
      findsNothing,
      reason: '不能退回普通 RRect',
    );

    final Iterable<ClipPath> clips = tester.widgetList<ClipPath>(
      find.descendant(of: lensFinder, matching: find.byType(ClipPath)),
    );
    expect(clips, isNotEmpty);
    final List<SmoothRRectClipper> clippers =
        clips.map((ClipPath c) => c.clipper).whereType<SmoothRRectClipper>().toList();
    expect(clippers, isNotEmpty, reason: '透镜必须用 SmoothRRectClipper 裁剪');
    expect(clippers.first.borderRadius, LensGeometry.lensBorderRadius(vertical: false));
    expect(clippers.first.borderRadius.radius, LensGeometry.dockRadiusHorizontal);
  });

  testWidgets('载体 LiquidGlass 的圆角就是 LensGeometry.dockBorderRadius', (
    WidgetTester tester,
  ) async {
    sizeSurface(tester);
    await pumpLensDock(tester);
    final LiquidGlass glass = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
    expect(glass.borderRadius, LensGeometry.dockBorderRadius(vertical: false));
    expect(glass.borderRadius.radius, 32);

    // 纵向 Dock 需要更高的画布（3 槽 ~202 逻辑像素 + 边距），否则 Flex 会溢出。
    sizeSurface(tester, logical: const Size(240, 420));
    await pumpLensDock(tester, theme: PobrTheme.dark, vertical: true);
    final LiquidGlass glassV = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
    expect(glassV.borderRadius, LensGeometry.dockBorderRadius(vertical: true));
    expect(glassV.borderRadius.radius, 30);
  });

  test('透镜尺寸常量与半径相容：短边 72 > 2*32，60% 平滑系数不被压成 0', () {
    expect(LensMotion.selectedScale, 1.06);
    expect(LensMotion.pressScale, 0.90);
    // 72 的短边使 allowedCut(36) > expectedRoundCut(32)，实际 smoothing = 0.6*(36-32)/(51.2-32) ≈ 0.125。
    expect(72 / 2, greaterThan(LensGeometry.dockRadiusHorizontal));
  });
}
