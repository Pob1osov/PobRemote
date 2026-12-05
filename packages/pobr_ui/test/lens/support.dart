import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/background.dart';
import 'package:pobr_ui/src/dock.dart';
import 'package:pobr_ui/src/lens/lens_press_scale.dart';
import 'package:pobr_ui/src/theme.dart';

/// v0.0.111 测试脚手架：真实页面同款组合（PobrBackground + 悬浮 PobrDock），
/// 外面包一层 RepaintBoundary 供离屏导出 PNG。
const ValueKey<String> kDevicesKey = ValueKey<String>('pobr-dock-devices');
const ValueKey<String> kAddKey = ValueKey<String>('pobr-dock-add');
const ValueKey<String> kSettingsKey = ValueKey<String>('pobr-dock-settings');
const ValueKey<String> kPlusKey = ValueKey<String>('pobr-dock-add-plus');
const ValueKey<String> kLensKey = ValueKey<String>('pobr-dock-lens');
const ValueKey<String> kDevicesScaleKey =
    ValueKey<String>('pobr-dock-devices-scale');
const ValueKey<String> kAddScaleKey = ValueKey<String>('pobr-dock-add-scale');
const ValueKey<String> kSettingsScaleKey =
    ValueKey<String>('pobr-dock-settings-scale');

const String kDefaultOutputDir = r'E:\POBR\_e2e\ui_v111';

void sizeSurface(WidgetTester tester, {Size logical = const Size(480, 200)}) {
  tester.view.physicalSize = logical * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class LensDockHarness extends StatefulWidget {
  const LensDockHarness({
    super.key,
    required this.theme,
    this.initial = PobrDockSection.devices,
    this.vertical = false,
    this.onSelected,
    this.fixedSelection = false,
  });

  static const ValueKey<String> sceneKey = ValueKey<String>('pobr-dock-scene');

  final ThemeData theme;
  final PobrDockSection initial;
  final bool vertical;
  final ValueChanged<PobrDockSection>? onSelected;

  /// true 时不跟随点击改选中项，方便断言按钮的基准缩放。
  final bool fixedSelection;

  @override
  State<LensDockHarness> createState() => _LensDockHarnessState();
}

class _LensDockHarnessState extends State<LensDockHarness> {
  late PobrDockSection _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: LensDockHarness.sceneKey,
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
                  widget.onSelected?.call(section);
                  if (!widget.fixedSelection) {
                    setState(() => _selected = section);
                  }
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> pumpLensDock(
  WidgetTester tester, {
  ThemeData? theme,
  PobrDockSection initial = PobrDockSection.devices,
  bool vertical = false,
  ValueChanged<PobrDockSection>? onSelected,
  bool fixedSelection = false,
}) async {
  await tester.pumpWidget(
    LensDockHarness(
      theme: theme ?? PobrTheme.light,
      initial: initial,
      vertical: vertical,
      onSelected: onSelected,
      fixedSelection: fixedSelection,
    ),
  );
  await tester.pumpAndSettle();
}

/// 取某个按压缩放节点的当前 scale。
///
/// 注意：镜片里的放大内容会重绘最近槽位（同一棵按钮子树），所以同一个 pressKey
/// 在树上出现两次；取 .first —— 树序上真实槽位一定在镜片覆盖层之前。
double pressScale(WidgetTester tester, ValueKey<String> key) {
  return tester.state<LensPressScaleState>(find.byKey(key).first).scale;
}

/// 把场景 RepaintBoundary 编码成 PNG 写盘，返回写入的字节数。
Future<int> captureScene(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(LensDockHarness.sceneKey),
  );
  final ByteData? png = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data;
  });
  expect(png, isNotNull, reason: 'PNG 编码失败: $name');

  final Directory outDir = Directory(
    Platform.environment['POBR_E2E_DIR'] ?? kDefaultOutputDir,
  );
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }
  final File file = File('${outDir.path}${Platform.pathSeparator}$name.png');
  file.writeAsBytesSync(png!.buffer.asUint8List(), flush: true);
  debugPrint('lens PNG -> ${file.path} (${file.lengthSync()} bytes)');
  return file.lengthSync();
}
