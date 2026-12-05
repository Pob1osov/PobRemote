import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';

import '_support.dart';

void main() {
  testWidgets('button 渲染标签并在点击时回调', (WidgetTester tester) async {
    int pressed = 0;
    await pumpScene(
      tester,
      LensButton(label: '开始串流', onPress: () => pressed++),
    );
    expect(find.text('开始串流'), findsOneWidget);
    await tester.tap(find.text('开始串流'));
    await tester.pump();
    expect(pressed, 1);
  });

  testWidgets('button 禁用后不触发回调', (WidgetTester tester) async {
    int pressed = 0;
    await pumpScene(
      tester,
      LensButton(label: '不可用', disabled: true, onPress: () => pressed++),
    );
    await tester.tap(find.text('不可用'));
    await tester.pump();
    expect(pressed, 0);
  });

  testWidgets('button 成功变体可渲染', (WidgetTester tester) async {
    await pumpScene(
      tester,
      LensButton(
        label: '已连接',
        variant: LensButtonVariant.success,
        icon: LensGlyph.check,
        onPress: () {},
      ),
    );
    expect(find.byType(LensButton), findsOneWidget);
    expect(find.text('已连接'), findsOneWidget);
  });

  testWidgets('icon-button 在可切换时切换 pressed', (WidgetTester tester) async {
    bool? value;
    await pumpScene(
      tester,
      LensIconButton(
        label: '收藏',
        pressed: false,
        onChange: (bool next) => value = next,
      ),
    );
    await tester.tap(find.byType(LensIconButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, isTrue);
  });

  testWidgets('switch 点击轨道后切换', (WidgetTester tester) async {
    bool? value;
    await pumpScene(
      tester,
      LensSwitch(
        label: '自动同步',
        checked: false,
        onChange: (bool next) => value = next,
      ),
    );
    final Rect rect = tester.getRect(find.byType(LensSwitch));
    await tester.tapAt(Offset(rect.right - 36, rect.center.dy));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, isTrue);
  });

  testWidgets('switch 禁用时不切换', (WidgetTester tester) async {
    bool? value;
    await pumpScene(
      tester,
      LensSwitch(
        label: '自动同步',
        checked: false,
        disabled: true,
        onChange: (bool next) => value = next,
      ),
    );
    final Rect rect = tester.getRect(find.byType(LensSwitch));
    await tester.tapAt(Offset(rect.right - 36, rect.center.dy));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, isNull);
  });

  testWidgets('toggle-tile 切换后显示 onLabel', (WidgetTester tester) async {
    bool? value;
    await pumpScene(
      tester,
      LensToggleTile(
        label: '无线网络',
        checked: false,
        onChange: (bool next) => value = next,
      ),
    );
    expect(find.text('未连接'), findsOneWidget);
    await tester.tap(find.byType(LensToggleTile));
    await tester.pump(const Duration(milliseconds: 400));
    expect(value, isTrue);
    expect(find.text('已连接'), findsOneWidget);
  });

  testWidgets('choices 点选后集合变化', (WidgetTester tester) async {
    Set<String>? value;
    await pumpScene(
      tester,
      LensChoices(
        label: '关注范围',
        options: const <LensChoiceOption>[
          LensChoiceOption(value: 'focus', label: '专注'),
          LensChoiceOption(value: 'rest', label: '休息'),
        ],
        value: const <String>{'focus'},
        onChange: (Set<String> next) => value = next,
      ),
    );
    await tester.tap(find.text('休息'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, containsAll(<String>['focus', 'rest']));
  });

  testWidgets('tabs 点击分段后切换并回调', (WidgetTester tester) async {
    String? value;
    await pumpScene(
      tester,
      LensTabs(
        label: '视图',
        options: const <LensTabOption>[
          LensTabOption(value: 'rhythm', label: '节律', content: Text('节律内容')),
          LensTabOption(value: 'detail', label: '细节', content: Text('细节内容')),
        ],
        value: 'rhythm',
        onChange: (String next) => value = next,
      ),
    );
    expect(find.text('节律内容'), findsOneWidget);
    await tester.tap(find.text('细节'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(value, 'detail');
    expect(find.text('细节内容'), findsOneWidget);
  });

  testWidgets('dock 点击图标项后切换', (WidgetTester tester) async {
    String? value;
    await pumpScene(
      tester,
      LensDock(
        label: '导航',
        options: const <LensDockOption>[
          LensDockOption(value: 'home', label: '首页', icon: LensGlyph.home),
          LensDockOption(value: 'layers', label: '图层', icon: LensGlyph.layers),
        ],
        value: 'home',
        onChange: (String next) => value = next,
      ),
    );
    await tester.tap(find.text('图层'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(value, 'layers');
  });

  testWidgets('slider 点击右侧把值推高', (WidgetTester tester) async {
    double? value;
    await pumpScene(
      tester,
      SizedBox(
        width: 400,
        child: LensSlider(
          label: '亮度',
          value: 40,
          onChange: (double next) => value = next,
        ),
      ),
    );
    final Rect rect = tester.getRect(find.byType(LensSlider));
    await tester.tapAt(Offset(rect.right - 26, rect.bottom - 18));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, isNotNull);
    expect(value!, greaterThan(80));
  });

  testWidgets('stepper 增加按钮把数值加一个步长', (WidgetTester tester) async {
    double? value;
    await pumpScene(
      tester,
      LensStepper(
        label: '音量',
        value: 25,
        onChange: (double next) => value = next,
      ),
    );
    expect(find.text('25'), findsOneWidget);
    final Rect rect = tester.getRect(find.byType(LensStepper));
    await tester.tapAt(Offset(rect.right - 22, rect.center.dy));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, 30);
    expect(find.text('30'), findsOneWidget);
  });
}
