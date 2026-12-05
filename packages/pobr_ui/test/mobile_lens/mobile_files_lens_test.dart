import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/mobile/mobile_files_page.dart';
import 'package:pobr_ui/src/uu/uu_kit.dart';

import '_support.dart';

void main() {
  setUpAll(loadCjkFont);

  testWidgets('文件传输页：关闭键与三入口都是 UU 无障碍按钮（手机竖屏 612x1312）', (WidgetTester tester) async {
    await pumpMobilePage(
      tester,
      build: (MobilePageHarness harness) => MobileFilesPage(device: sampleDevice()),
    );

    expect(find.byKey(const ValueKey<String>('files-close')), findsOneWidget);

    for (final String label in <String>['发送照片 & 视频', '发送文件', '从电脑下载文件到手机']) {
      expect(find.text(label), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (Widget widget) => widget is Semantics && widget.properties.label == label,
        ),
        findsOneWidget,
      );
    }

    expect(find.byType(UuCard), findsWidgets);
    expect(find.text('文件通道未接入'), findsOneWidget);
    expect(find.text('需要访问码'), findsWidgets);
    expect(tester.takeException(), isNull);

    await capturePng(tester, name: 'mobile_files');
  });
}
