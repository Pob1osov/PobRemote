import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 截图用的画布 key：包在 MaterialApp 外层。
const Key kSceneKey = Key('lens-kit-scene');

/// 截图中文字体：等线 Deng.ttf 同时覆盖拉丁字母、数字与中文（SimHei 的拉丁会回退成 Ahem 方块）。
const String kCjkFontPath = r'C:\Windows\Fonts\Deng.ttf';

/// 注册字体家族名：必须与 LensKitTokens.fontFallback 里的名字一致，样式才命中这个字体。
const String kCjkFamily = 'Microsoft YaHei';

/// 固定测试画布尺寸（物理像素 = 逻辑 x3）。
void sizeSurface(WidgetTester tester, {required Size logical}) {
  tester.view.physicalSize = logical * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 挂载单个组件：浅/深色主题 + 页面底色 + 外层滚动（避免 880 宽溢出）。
Future<void> pumpScene(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  Size logical = const Size(880, 720),
  bool wrapScroll = true,
}) async {
  sizeSurface(tester, logical: logical);
  final ThemeData theme = ThemeData(brightness: brightness);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: ColoredBox(
        color: brightness == Brightness.dark
            ? const Color(0xFF193F64)
            : const Color(0xFFF7F8FA),
        child: wrapScroll
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Center(child: child),
              )
            : child,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// 推进动画（不 pumpAndSettle：部分组件有无限循环动画）。
Future<void> settle([WidgetTester? tester]) async {
  if (tester == null) {
    return;
  }
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pump(const Duration(milliseconds: 320));
}

/// 把画布按 widget key 截成 PNG；目录默认 E:\POBR\_e2e\lens_kit。
Future<File> capturePng(
  WidgetTester tester, {
  required String name,
  Key key = kSceneKey,
  double pixelRatio = 1,
}) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final ByteData? png = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data;
  });
  expect(png, isNotNull);
  final String dirPath =
      Platform.environment['POBR_E2E_DIR'] ?? r'E:\POBR\_e2e\lens_kit';
  final Directory dir = Directory(dirPath);
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  final File file = File('${dir.path}${Platform.pathSeparator}$name.png');
  file.writeAsBytesSync(png!.buffer.asUint8List(), flush: true);
  expect(file.lengthSync(), greaterThan(1024));
  return file;
}

/// 加载中文字体（找不到就跳过，测试仍可跑）。
Future<void> loadCjkFont() async {
  final File file = File(kCjkFontPath);
  if (!file.existsSync()) {
    return;
  }
  final Uint8List bytes = file.readAsBytesSync();
  final FontLoader loader = FontLoader(kCjkFamily);
  loader.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
  // 画廊里的 tag 徽标用的是等宽字体（HTML 的 code 语义）；测试环境没有 monospace，同样登记一份免得渲染成方块。
  final FontLoader mono = FontLoader('monospace');
  mono.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await mono.load();
}
