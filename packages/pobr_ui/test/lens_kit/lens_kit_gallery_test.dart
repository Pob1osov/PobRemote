import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';

import '_support.dart';

Widget scene(Brightness brightness) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: brightness, fontFamily: kCjkFamily),
    home: const RepaintBoundary(
      key: kSceneKey,
      // 测试环境默认字体是 Ahem（拉丁全是方块），这里显式把根样式指到已加载的等线字体。
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: kCjkFamily, fontSize: 16, height: 1.5),
        child: LensKitGallery(),
      ),
    ),
  );
}

void main() {
  testWidgets('gallery 显示标题与全部 22 个组件名', (WidgetTester tester) async {
    sizeSurface(tester, logical: const Size(1600, 1000));
    await tester.pumpWidget(scene(Brightness.light));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('组件索引 / 18 个可复用组件与 4 个数据展示'), findsWidgets);
    const List<String> tags = <String>[
      'button', 'icon-button', 'switch', 'toggle-tile', 'choices', 'tabs',
      'dock', 'slider', 'stepper', 'notification', 'menu', 'search', 'panel',
      'lens', 'card-list', 'progress', 'drop-select', 'xy-slider',
      'line-chart', 'bar-chart', 'ring-chart', 'records-table',
    ];
    for (final String tag in tags) {
      expect(find.text(tag), findsWidgets, reason: '缺少组件卡片 $tag');
    }
    expect(find.textContaining('Lens Design System'), findsOneWidget);
  });

  testWidgets('gallery 深色与浅色整页截图', (WidgetTester tester) async {
    await loadCjkFont();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> shoot(Brightness brightness, String name) async {
      // 每轮先从视口尺寸量起，否则上一轮留下的整页高度会让 maxScrollExtent 变 0。
      tester.view.physicalSize = const Size(1600, 1000);
      await tester.pumpWidget(scene(brightness));
      await tester.pump(const Duration(milliseconds: 400));
      final ScrollableState scrollable =
          tester.state<ScrollableState>(find.byType(Scrollable).first);
      final double extent = scrollable.position.maxScrollExtent;
      final double height = 1000 + extent;
      tester.view.physicalSize = Size(1600, height);
      await tester.pumpWidget(scene(brightness));
      await tester.pump(const Duration(milliseconds: 400));
      final File file = await capturePng(tester, name: name);
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(20000));
    }

    await shoot(Brightness.light, 'lens_kit_light');
    await shoot(Brightness.dark, 'lens_kit_dark');

    final Directory dir = Directory(
      Platform.environment['POBR_E2E_DIR'] ?? r'E:\POBR\_e2e\lens_kit',
    );
    expect(File('${dir.path}${Platform.pathSeparator}lens_kit_light.png').existsSync(), isTrue);
    expect(File('${dir.path}${Platform.pathSeparator}lens_kit_dark.png').existsSync(), isTrue);
  });
}
