import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 移动端界面截图：以手机尺寸渲染 PobRemote_M 的页面并逐页存 PNG。
///
/// 运行：flutter test integration_test/mobile_shots_test.dart -d windows
/// 产物：E:/POBR/_e2e/ui_shots/mobile_*.png
final GlobalKey _shotKey = GlobalKey();

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 400));
  final BuildContext? context = _shotKey.currentContext;
  if (context == null) {
    fail('找不到截图边界');
  }
  final RenderObject? renderObject = context.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    fail('截图边界类型不对');
  }
  final ui.Image image = await renderObject.toImage(pixelRatio: 2.0);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final Directory dir = Directory('E:/POBR/_e2e/ui_shots')..createSync(recursive: true);
  File(dir.path + '/' + name + '.png').writeAsBytesSync(data!.buffer.asUint8List());
  debugPrint('[shot] ' + name + ' ' + image.width.toString() + 'x' + image.height.toString());
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('移动端各页面截图', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: _shotKey,
        child: const PobrMobileApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await _capture(tester, 'mobile_1_devices');

    await tester.tap(find.byKey(const ValueKey<String>('pobr-dock-add')));
    await tester.pump(const Duration(milliseconds: 600));
    await _capture(tester, 'mobile_2_add_device');

    await tester.enterText(
      find.byKey(const ValueKey<String>('add-device-ip')),
      '192.168.1.20',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('确认'));
    await tester.pump(const Duration(milliseconds: 900));
    await _capture(tester, 'mobile_3_pin_dialog');

    await tester.tap(find.text('取消'));
    await tester.pump(const Duration(milliseconds: 500));
    // 添加设备是独立路由，取消后要先退回主界面才能看到 Dock。
    final NavigatorState navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.pop();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byKey(const ValueKey<String>('pobr-dock-settings')));
    await tester.pump(const Duration(milliseconds: 900));
    await _capture(tester, 'mobile_4_settings');
  });
}
