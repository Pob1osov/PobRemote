import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';

import '_support.dart';

final List<LensLinePoint> kPoints = <LensLinePoint>[
  const LensLinePoint(label: '9 月 5 日', value: 85),
  const LensLinePoint(label: '9 月 6 日', value: 115),
  const LensLinePoint(label: '9 月 7 日', value: 70),
  const LensLinePoint(label: '9 月 8 日', value: 125),
  const LensLinePoint(label: '9 月 9 日', value: 140),
];

final List<LensRecord> kRecords = <LensRecord>[
  for (int i = 0; i < 12; i++)
    LensRecord(
      id: 'r$i',
      title: '记录 $i',
      category: i.isEven ? '设计' : '阅读',
      date: '9 月 ${(i + 5).toString().padLeft(2, '0')} 日',
      duration: '${10 + i} 分钟',
      progress: i == 3 ? 0.72 : 1,
    ),
];

void main() {
  testWidgets('line-chart 渲染读数与首尾日期', (WidgetTester tester) async {
    await pumpScene(
      tester,
      LensLineChart(label: '每日专注时长', points: kPoints),
    );
    expect(find.textContaining('9 月 5 日'), findsWidgets);
    expect(find.textContaining('9 月 9 日'), findsWidgets);
    expect(find.textContaining('分钟'), findsWidgets);
  });

  testWidgets('line-chart 点击图表区域切换选中点', (WidgetTester tester) async {
    int? selected;
    await pumpScene(
      tester,
      LensLineChart(
        label: '每日专注时长',
        points: kPoints,
        onSelect: (int index) => selected = index,
      ),
    );
    final Rect rect = tester.getRect(find.byType(LensLineChart));
    await tester.tapAt(Offset(rect.center.dx, rect.center.dy));
    await tester.pump(const Duration(milliseconds: 300));
    expect(selected, isNotNull);
    expect(selected!, inInclusiveRange(0, kPoints.length - 1));
  });

  testWidgets('bar-chart 渲染标签并点击回调', (WidgetTester tester) async {
    int? selected;
    await pumpScene(
      tester,
      LensBarChart(
        label: '分类时长',
        items: const <LensBarItem>[
          LensBarItem(label: '设计', value: 1425, color: LensKitTokens.categoryDesign),
          LensBarItem(label: '阅读', value: 760, color: LensKitTokens.categoryReading),
        ],
        onSelect: (int index) => selected = index,
      ),
    );
    expect(find.text('设计'), findsWidgets);
    await tester.tap(find.text('阅读'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(selected, 1);
  });

  testWidgets('ring-chart 显示总时长并支持图例选中', (WidgetTester tester) async {
    int? selected;
    await pumpScene(
      tester,
      LensRingChart(
        label: '时间分布',
        segments: const <LensRingSegment>[
          LensRingSegment(label: '设计', value: 600, color: LensKitTokens.categoryDesign),
          LensRingSegment(label: '阅读', value: 400, color: LensKitTokens.categoryReading),
        ],
        onSelect: (int index) => selected = index,
      ),
    );
    expect(find.text('1000'), findsOneWidget);
    await tester.tap(find.text('阅读'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(selected, 1);
  });

  testWidgets('records-table 搜索过滤后仍显示命中行', (WidgetTester tester) async {
    await pumpScene(
      tester,
      LensRecordsTable(
        label: '专注记录',
        records: kRecords,
        pageSize: 12,
      ),
      logical: const Size(1280, 1400),
    );
    expect(find.text('共 12 条'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '11');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('记录 11'), findsOneWidget);
    expect(find.text('记录 10'), findsNothing);
    expect(find.text('记录 0'), findsNothing);
  });

  testWidgets('records-table 选中行后显示细节', (WidgetTester tester) async {
    LensRecord? selected;
    await pumpScene(
      tester,
      LensRecordsTable(
        label: '专注记录',
        records: kRecords,
        pageSize: 12,
        onSelect: (LensRecord record) => selected = record,
      ),
      logical: const Size(1280, 1400),
    );
    await tester.tap(find.text('记录 2'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(selected, isNotNull);
    expect(selected!.id, 'r2');
    expect(find.textContaining('记录 2 ·'), findsOneWidget);
  });

  testWidgets('records-table 分页可翻到下一页', (WidgetTester tester) async {
    await pumpScene(
      tester,
      LensRecordsTable(label: '专注记录', records: kRecords, pageSize: 8),
      logical: const Size(1280, 1400),
    );
    expect(find.text('1–8 / 12'), findsOneWidget);
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel('下一页'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('9–12 / 12'), findsOneWidget);
    handle.dispose();
  });
}
