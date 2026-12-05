import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';

import '_support.dart';

void main() {
  testWidgets('drop-select 点选凹槽后切换并回调', (WidgetTester tester) async {
    String? value;
    await pumpScene(
      tester,
      LensDropSelect(
        label: '光学校色',
        options: const <LensDropOption>[
          LensDropOption(value: 'green', label: '青绿'),
          LensDropOption(value: 'gold', label: '暖金', icon: LensGlyph.sun),
          LensDropOption(value: 'light', label: '冷光'),
        ],
        value: 'green',
        onChange: (String next) => value = next,
      ),
    );
    await tester.tap(find.text('暖金'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(value, 'gold');
  });

  testWidgets('drop-select capsule 变体可渲染选项', (WidgetTester tester) async {
    await pumpScene(
      tester,
      LensDropSelect(
        label: '紧凑选择',
        variant: LensDropSelectVariant.capsule,
        options: const <LensDropOption>[
          LensDropOption(value: 'a', label: '自动'),
          LensDropOption(value: 'b', label: '手动'),
        ],
      ),
    );
    expect(find.text('自动'), findsWidgets);
    expect(find.text('手动'), findsOneWidget);
  });

  testWidgets('xy-slider 点击垫子右上角提高 x 与 y', (WidgetTester tester) async {
    Offset? value;
    await pumpScene(
      tester,
      LensXySlider(
        label: '画面滤镜',
        value: Offset.zero,
        onChange: (Offset next) => value = next,
      ),
    );
    final Rect rect = tester.getRect(find.byType(LensXySlider));
    await tester.tapAt(Offset(rect.right - 40, rect.top + 40));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, isNotNull);
    expect(value!.dx, greaterThan(20));
    expect(value!.dy, greaterThan(20));
  });

  testWidgets('xy-slider 读数包含双轴标签', (WidgetTester tester) async {
    await pumpScene(
      tester,
      const LensXySlider(label: '画面滤镜', value: Offset(12, -5)),
    );
    expect(find.textContaining('暖度'), findsWidgets);
    expect(find.textContaining('色调'), findsWidgets);
  });

  testWidgets('card-list 渲染卡片标题与描述', (WidgetTester tester) async {
    await pumpScene(
      tester,
      const LensCardList(
        label: '最近设备',
        items: <LensCardItem>[
          LensCardItem(
            id: '1',
            label: '客厅主机',
            title: '客厅主机',
            description: '局域网直连 · 延迟 9ms',
          ),
          LensCardItem(
            id: '2',
            label: '书房工作站',
            title: '书房工作站',
            description: '广域网中继 · 延迟 38ms',
          ),
        ],
      ),
    );
    expect(find.text('客厅主机'), findsOneWidget);
    expect(find.text('局域网直连 · 延迟 9ms'), findsOneWidget);
    expect(find.text('书房工作站'), findsOneWidget);
  });

  testWidgets('card-list 空列表显示空态文案', (WidgetTester tester) async {
    await pumpScene(
      tester,
      const LensCardList(label: '最近设备', items: <LensCardItem>[]),
    );
    expect(find.text('暂无卡片'), findsOneWidget);
  });
}
