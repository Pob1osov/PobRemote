import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';

import '_support.dart';

void main() {
  testWidgets('notification 渲染标题与描述并可关闭', (WidgetTester tester) async {
    bool dismissed = false;
    await pumpScene(
      tester,
      LensNotification(
        title: '配对成功',
        description: '客厅主机已加入当前会话',
        onDismiss: () => dismissed = true,
      ),
    );
    expect(find.text('配对成功'), findsOneWidget);
    expect(find.text('客厅主机已加入当前会话'), findsOneWidget);
    final Rect rect = tester.getRect(find.byType(LensNotification));
    await tester.tapAt(Offset(rect.right - 27, rect.top + 27));
    await tester.pump(const Duration(milliseconds: 300));
    expect(dismissed, isTrue);
    expect(find.text('配对成功'), findsNothing);
  });

  testWidgets('menu 展开后点条目回调 action', (WidgetTester tester) async {
    String? action;
    await pumpScene(
      tester,
      LensMenu(
        label: '更多操作',
        options: const <LensMenuOption>[
          LensMenuOption(value: 'rename', label: '重命名设备'),
          LensMenuOption(value: 'reset', label: '重置连接'),
        ],
        onAction: (String next) => action = next,
      ),
    );
    expect(find.text('重命名设备'), findsNothing);
    await tester.tap(find.text('更多操作'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('重命名设备'), findsOneWidget);
    await tester.tap(find.text('重置连接'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(action, 'reset');
    expect(find.text('重命名设备'), findsNothing);
  });

  testWidgets('search 输入时回调文本', (WidgetTester tester) async {
    String? query;
    await pumpScene(
      tester,
      LensSearch(
        label: '搜索设备',
        placeholder: '输入设备名',
        onChange: (String next) => query = next,
      ),
    );
    await tester.enterText(find.byType(TextField), '书房');
    await tester.pump(const Duration(milliseconds: 200));
    expect(query, '书房');
  });

  testWidgets('progress 显示百分比并在满值时回调', (WidgetTester tester) async {
    int completed = 0;
    await pumpScene(
      tester,
      Column(
        children: <Widget>[
          LensProgress(
            label: '握手进度',
            value: 68,
            onComplete: () => completed++,
          ),
          const SizedBox(height: 24),
          const LensProgress(label: '传输完成', value: 100),
        ],
      ),
    );
    expect(find.text('68%'), findsOneWidget);
    expect(find.text('100% · 已完成'), findsOneWidget);
    expect(completed, 0);
  });

  testWidgets('progress 跨越满值时触发一次 onComplete', (WidgetTester tester) async {
    int completed = 0;
    double value = 40;
    late StateSetter setter;
    await pumpScene(
      tester,
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          setter = setState;
          return LensProgress(
            label: '传输',
            value: value,
            onComplete: () => completed++,
          );
        },
      ),
    );
    expect(completed, 0);
    setter(() => value = 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(completed, 1);
    setter(() => value = 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(completed, 1);
  });

  testWidgets('panel 渲染标签与子内容', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pumpScene(
      tester,
      const LensPanel(
        label: '连接状态',
        children: <Widget>[
          Text('延迟 12ms'),
          Text('码率 24Mbps'),
        ],
      ),
    );
    expect(find.bySemanticsLabel(RegExp('连接状态')), findsOneWidget);
    expect(find.text('延迟 12ms'), findsOneWidget);
    expect(find.text('码率 24Mbps'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('lens 渲染 caption 并可拖动不报错', (WidgetTester tester) async {
    await pumpScene(tester, const LensLens(label: '自由透镜', caption: '拖动观察'));
    expect(find.text('拖动观察'), findsOneWidget);
    final Rect rect = tester.getRect(find.byType(LensLens));
    await tester.dragFrom(rect.center, const Offset(30, -24));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });
}
