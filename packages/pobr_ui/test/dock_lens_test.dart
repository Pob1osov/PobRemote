import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/background.dart';
import 'package:pobr_ui/src/dock.dart';
import 'package:pobr_ui/src/lens/plus_mark.dart';
import 'package:pobr_ui/src/theme.dart';

// 直接 import 子文件（不走 package:pobr_ui/pobr_ui.dart 桶文件），
// 这样本测试只依赖 dock 及其底座，不会被同仓库其他并发改动的页面文件拖挂。
const ValueKey<String> _devicesKey = ValueKey<String>('pobr-dock-devices');
const ValueKey<String> _addKey = ValueKey<String>('pobr-dock-add');
const ValueKey<String> _settingsKey = ValueKey<String>('pobr-dock-settings');
const ValueKey<String> _plusKey = ValueKey<String>('pobr-dock-add-plus');
const ValueKey<String> _lensKey = ValueKey<String>('pobr-dock-lens');

const String _defaultOutputDir = r'E:\POBR\_e2e\ui_v110';

/// 固定测试画布：横向 Dock 480x200 逻辑像素（dpr 3，导出 1440x600 PNG）。
void _sizeSurface(WidgetTester tester, {Size logical = const Size(480, 200)}) {
  tester.view.physicalSize = logical * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 测试脚手架：真实页面同款组合（背景 + 悬浮 Dock），并包一层 RepaintBoundary
/// 供导出 PNG；RepaintBoundary 必须包住背景，BackdropFilter 才有内容可模糊。
class _DockHarness extends StatefulWidget {
  const _DockHarness({
    super.key,
    required this.theme,
    this.initial = PobrDockSection.devices,
    this.vertical = false,
    this.onSelected,
  });

  static const ValueKey<String> sceneKey = ValueKey<String>('pobr-dock-scene');

  final ThemeData theme;
  final PobrDockSection initial;
  final bool vertical;
  final ValueChanged<PobrDockSection>? onSelected;

  @override
  State<_DockHarness> createState() => _DockHarnessState();
}

class _DockHarnessState extends State<_DockHarness> {
  late PobrDockSection _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: _DockHarness.sceneKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: widget.theme,
        home: PobrBackground(
          child: Align(
            alignment: widget.vertical
                ? Alignment.centerLeft
                : Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: PobrDock(
                selected: _selected,
                vertical: widget.vertical,
                onSelected: (PobrDockSection section) {
                  final ValueChanged<PobrDockSection>? callback =
                      widget.onSelected;
                  if (callback != null) {
                    callback(section);
                  }
                  setState(() => _selected = section);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _pumpDock(
  WidgetTester tester, {
  ThemeData? theme,
  PobrDockSection initial = PobrDockSection.devices,
  bool vertical = false,
  ValueChanged<PobrDockSection>? onSelected,
  String? tag,
}) async {
  await tester.pumpWidget(
    _DockHarness(
      key: tag == null ? null : ValueKey<String>('harness-$tag'),
      theme: theme ?? PobrTheme.light,
      initial: initial,
      vertical: vertical,
      onSelected: onSelected,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_DockHarness.sceneKey),
  );
  final ByteData? png = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return data;
  });
  expect(png, isNotNull, reason: 'PNG 编码失败: $name');

  final Directory outDir = Directory(
    Platform.environment['POBR_E2E_DIR'] ?? _defaultOutputDir,
  );
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }
  final File file = File(
    '${outDir.path}${Platform.pathSeparator}dock_$name.png',
  );
  file.writeAsBytesSync(png!.buffer.asUint8List(), flush: true);
  debugPrint('dock PNG -> ${file.path} (${file.lengthSync()} bytes)');
}

void main() {
  testWidgets('三槽位与透镜存在，且 Dock 内没有任何文字', (WidgetTester tester) async {
    _sizeSurface(tester);
    await _pumpDock(tester);

    expect(find.byKey(_devicesKey), findsOneWidget);
    expect(find.byKey(_addKey), findsOneWidget);
    expect(find.byKey(_settingsKey), findsOneWidget);
    expect(find.byKey(_lensKey), findsOneWidget);
    expect(find.byType(Text), findsNothing);

    final Rect lens = tester.getRect(find.byKey(_lensKey));
    final Rect devices = tester.getRect(find.byKey(_devicesKey));
    // v0.0.111：透镜与载体共用同一套 60% 平滑圆角，短边需与载体一致，故 72x72。
    expect(lens.width, moreOrLessEquals(72, epsilon: 0.01));
    expect(lens.height, moreOrLessEquals(72, epsilon: 0.01));
    expect((lens.center.dx - devices.center.dx).abs(), lessThan(1.0));
    expect((lens.center.dy - devices.center.dy).abs(), lessThan(1.0));
  });

  testWidgets('加号几何中心与按钮中心误差 < 1px', (WidgetTester tester) async {
    _sizeSurface(tester);
    await _pumpDock(tester);

    final Rect plus = tester.getRect(find.byKey(_plusKey));
    final Rect button = tester.getRect(find.byKey(_addKey));
    expect(plus.width, moreOrLessEquals(26, epsilon: 0.01));
    expect(plus.height, moreOrLessEquals(26, epsilon: 0.01));
    expect((plus.center.dx - button.center.dx).abs(), lessThan(1.0));
    expect((plus.center.dy - button.center.dy).abs(), lessThan(1.0));
  });

  testWidgets('加号墨迹重心落在画布中心（像素级，误差 < 1px）', (WidgetTester tester) async {
    const int extent = 26;
    final ByteData? bytes = await tester.runAsync<ByteData?>(() async {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);
      const LensPlusPainter painter = LensPlusPainter(
        color: Color(0xFFFFFFFF),
        strokeWidth: 2.8,
        arm: extent * 0.323,
      );
      painter.paint(canvas, const Size.square(26));
      final ui.Picture picture = recorder.endRecording();
      final ui.Image image = await picture.toImage(extent, extent);
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      image.dispose();
      picture.dispose();
      return data;
    });
    expect(bytes, isNotNull);

    final Uint8List pixels = bytes!.buffer.asUint8List();
    double total = 0;
    double sumX = 0;
    double sumY = 0;
    for (var y = 0; y < extent; y++) {
      for (var x = 0; x < extent; x++) {
        final int alpha = pixels[(y * extent + x) * 4 + 3];
        if (alpha == 0) {
          continue;
        }
        final double weight = alpha.toDouble();
        total += weight;
        sumX += weight * (x + 0.5);
        sumY += weight * (y + 0.5);
      }
    }
    expect(total, greaterThan(0));
    final double centroidX = sumX / total;
    final double centroidY = sumY / total;
    expect(centroidX, moreOrLessEquals(extent / 2, epsilon: 1.0));
    expect(centroidY, moreOrLessEquals(extent / 2, epsilon: 1.0));
  });

  testWidgets('点击三个槽位分别回调对应的 section', (WidgetTester tester) async {
    _sizeSurface(tester);
    final List<PobrDockSection> calls = <PobrDockSection>[];
    await _pumpDock(tester, onSelected: calls.add);

    await tester.tap(find.byKey(_devicesKey), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls.last, PobrDockSection.devices);

    await tester.tap(find.byKey(_addKey), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls.last, PobrDockSection.addDevice);

    await tester.tap(find.byKey(_settingsKey), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls.last, PobrDockSection.settings);
  });

  testWidgets('透镜可拖动：跟手、松手吸附到最近槽位并切换选中项', (WidgetTester tester) async {
    _sizeSurface(tester);
    final List<PobrDockSection> calls = <PobrDockSection>[];
    await _pumpDock(tester, onSelected: calls.add);

    final Rect devices = tester.getRect(find.byKey(_devicesKey));
    final Rect add = tester.getRect(find.byKey(_addKey));
    final double travel = add.center.dx - devices.center.dx;

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_lensKey)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    // 第一段位移只用于越过 18px 触摸斜率（DragStartBehavior.start 会吞掉它并触发 onPanStart），
    // 第二段才是真正喂给 onPanUpdate 的增量。
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(Offset(travel - 20, 0));
    await tester.pump(const Duration(milliseconds: 16));

    final Rect midDrag = tester.getRect(find.byKey(_lensKey));
    expect(
      midDrag.center.dx,
      greaterThan(devices.center.dx + 8),
      reason: '拖动时透镜应跟手移动',
    );

    await gesture.up();
    await tester.pumpAndSettle();

    final Rect settled = tester.getRect(find.byKey(_lensKey));
    expect(
      (settled.center.dx - add.center.dx).abs(),
      lessThan(1.0),
      reason: '松手后应吸附到最近的添加设备槽位',
    );
    expect(calls, contains(PobrDockSection.addDevice));
  });

  testWidgets('纵向 Dock：三槽位竖排，透镜仍在选中项', (WidgetTester tester) async {
    _sizeSurface(tester, logical: const Size(220, 420));
    await _pumpDock(tester, theme: PobrTheme.dark, vertical: true);

    final Rect devices = tester.getRect(find.byKey(_devicesKey));
    final Rect add = tester.getRect(find.byKey(_addKey));
    final Rect settings = tester.getRect(find.byKey(_settingsKey));
    expect(devices.top, lessThan(add.top));
    expect(add.top, lessThan(settings.top));
    expect(devices.center.dx, moreOrLessEquals(add.center.dx));
    expect(add.center.dx, moreOrLessEquals(settings.center.dx));

    final Rect lens = tester.getRect(find.byKey(_lensKey));
    expect(lens.width, moreOrLessEquals(72, epsilon: 0.01));
    expect(lens.height, moreOrLessEquals(72, epsilon: 0.01));
    expect((lens.center.dx - devices.center.dx).abs(), lessThan(1.0));
    expect((lens.center.dy - devices.center.dy).abs(), lessThan(1.0));
  });

  testWidgets('导出浅色 / 深色 / 拖动中 / 纵向四张 PNG', (WidgetTester tester) async {
    _sizeSurface(tester);

    await _pumpDock(tester, tag: 'light');
    await _capture(tester, 'light');

    await _pumpDock(
      tester,
      theme: PobrTheme.dark,
      initial: PobrDockSection.settings,
      tag: 'dark',
    );
    await _capture(tester, 'dark');

    await _pumpDock(tester, tag: 'drag');
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_lensKey)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    // 第一段吃掉触摸斜率，第二段把透镜推到两个槽位之间，
    // 再空转 3 帧让形变弹簧把横向拉伸长出来，这样截图里能看到液体形变。
    await gesture.moveBy(const Offset(22, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(16, 0));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _capture(tester, 'dragging');
    await gesture.up();
    await tester.pumpAndSettle();

    // 纵向（Windows 左侧）样式：单独换画布 240 x 420 逻辑像素 -> 720 x 1260 PNG。
    _sizeSurface(tester, logical: const Size(240, 420));
    await _pumpDock(
      tester,
      theme: PobrTheme.dark,
      initial: PobrDockSection.settings,
      vertical: true,
      tag: 'vertical',
    );
    await _capture(tester, 'vertical_dark');
  });
}
