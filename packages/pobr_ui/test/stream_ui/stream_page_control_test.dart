import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_control_drawer.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_hide_policy.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_hud.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_input_mode.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_keyboard_overlay.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_layout.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_operation_guide.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_tool_rail.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_virtual_mouse.dart';
import 'package:pobr_ui/src/services.dart';
import 'package:pobr_ui/src/stream_orientation.dart';
import 'package:pobr_ui/src/theme.dart';
import 'package:pobr_ui/src/uu/uu_keyboard_layout.dart';

import '_support.dart';

const ValueKey<String> kSurfaceKey = ValueKey<String>('stream-surface-area');
const ValueKey<String> kControlsKey = ValueKey<String>('stream-rail-controls');
const ValueKey<String> kKeyboardKey = ValueKey<String>('stream-rail-keyboard');

/// 单独挂一个控制抽屉，用假回调确认快捷操作确实接到回调。
Future<void> pumpDrawer(
  WidgetTester tester, {
  required VoidCallback onRotate,
  required VoidCallback onExit,
}) async {
  sizeStreamCanvas(tester, logical: const Size(1000, 2200));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: PobrTheme.light,
      home: ColoredBox(
        color: const Color(0xFF04090A),
        child: Row(
          children: <Widget>[
            const Expanded(child: SizedBox()),
            StreamControlDrawer(
              width: 560,
              visibility: StreamControlVisibility.duringMapping,
              onVisibilityChanged: (StreamControlVisibility value) {},
              resolution: 'follow',
              onResolutionChanged: (String value) {},
              frameRate: '60',
              onFrameRateChanged: (String value) {},
              bitrateMbps: 20,
              onBitrateChanged: (double value) {},
              scalePercent: 100,
              onScaleChanged: (double value) {},
              onResetScale: () {},
              orientationLabel: '横屏',
              onRotate: onRotate,
              onExit: onExit,
              onClose: () {},
            ),
          ],
        ),
      ),
    ),
  );
  await settle(tester);
}

void main() {
  setUpAll(() async {
    await loadCjkFont();
  });
  tearDown(() {
    StreamOrientationStore.instance.resetForTest();
  });

  testWidgets('工具轨四项常驻：操作 / 键盘 / 显示桌面 / 显示所有窗口', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    expect(find.byType(StreamToolRail), findsOneWidget);
    for (final String label in <String>['操作', '键盘', '显示桌面', '显示所有窗口']) {
      expect(find.text(label), findsOneWidget, reason: '工具轨缺少「$label」');
    }
    for (final String key in <String>[
      'controls',
      'keyboard',
      'showDesktop',
      'allWindows',
    ]) {
      expect(find.byKey(ValueKey<String>('stream-rail-$key')), findsOneWidget);
    }
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('360 高真机逻辑画布下四项工具轨等分且不溢出', (WidgetTester tester) async {
    await pumpStreamPage(tester, logical: const Size(748, 360));
    expect(find.byType(StreamToolRail), findsOneWidget);
    for (final String key in <String>[
      'controls',
      'keyboard',
      'showDesktop',
      'allWindows',
    ]) {
      final Rect rect = tester.getRect(
        find.byKey(ValueKey<String>('stream-rail-$key')),
      );
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(360));
    }
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('点「操作」滑入抽屉，根页是 UU 式快捷操作与操作模式', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    expect(find.byType(StreamControlDrawer), findsNothing);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    expect(find.byType(StreamControlDrawer), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('stream-quick-exit')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('stream-quick-rotate')),
      findsOneWidget,
    );
    expect(find.text('屏幕触控'), findsOneWidget);
    expect(find.text('鼠标指针'), findsOneWidget);
    expect(find.text('按键映射'), findsOneWidget);
    final Rect drawer = tester.getRect(find.byType(StreamControlDrawer));
    expect(drawer.width, closeTo(streamDrawerWidth(1600), 1));
    expect(drawer.right, closeTo(1600 - kStreamDrawerRightGap, 1));
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('抽屉「显示」子页可返回，并显示 UU 四档帧率', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-nav-display')));
    await settle(tester);
    expect(find.text('90 帧'), findsOneWidget);
    expect(find.text('144 帧'), findsOneWidget);
    expect(find.text('分辨率'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('stream-drawer-back')));
    await settle(tester);
    expect(find.text('屏幕触控'), findsOneWidget);
    await unmountPage(tester);
  });

  testWidgets('抽屉快捷区「旋转屏幕」和「退出远控」走注入的回调', (WidgetTester tester) async {
    int rotations = 0;
    int exits = 0;
    await pumpDrawer(
      tester,
      onRotate: () => rotations += 1,
      onExit: () => exits += 1,
    );
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-rotate')));
    await settle(tester);
    expect(rotations, 1);
    expect(exits, 0);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-exit')));
    await settle(tester);
    expect(exits, 1);
  });

  testWidgets('页面级：抽屉「旋转屏幕」真的改方向并写入方向状态', (WidgetTester tester) async {
    await pumpStreamPage(tester, logical: const Size(1600, 1500));
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    expect(find.text('屏幕方向：横屏'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-rotate')));
    await settle(tester);
    expect(find.text('屏幕方向：竖屏'), findsOneWidget);
    expect(
      StreamOrientationStore.instance.settingFor('demo'),
      StreamOrientationMode.portrait,
    );
    await unmountPage(tester);
  });

  testWidgets('键盘浮层把画面等比压缩到上方（不是覆盖）', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    final double before = tester.getSize(find.byKey(kSurfaceKey)).height;
    expect(before, closeTo(720, 1));
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    final double after = tester.getSize(find.byKey(kSurfaceKey)).height;
    expect(after, lessThan(before));
    expect(after, closeTo(720 - streamKeyboardRegionHeight(720), 1));
    expect(find.byType(StreamKeyboardOverlay), findsOneWidget);
    expect(find.text('系统键盘'), findsOneWidget);
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('系统输入法页把输入文字发送到远端', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('stream-system-ime-field')),
      '你好 PobR',
    );
    await settle(tester);
    expect(harness.sink.texts, contains('你好 PobR'));
    await unmountPage(tester);
  });

  testWidgets('电脑键盘页按 APK 原版阵列：主键区 74 / 功能键 13 / 小键盘 14 键', (WidgetTester tester) async {
    expect(uuKeyCount(kUuFullKeyboardMain), 74);
    expect(uuKeyCount(kUuFullKeyboardFunc), 13);
    expect(uuKeyCount(kUuFullKeyboardNum), 14);
    expect(kHardwareKeyCount, 101);

    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    await tester.tap(find.text('电脑键盘'));
    await settle(tester);
    expect(find.text('主键区'), findsOneWidget);
    expect(find.text('功能键'), findsOneWidget);
    expect(find.text('小键盘'), findsOneWidget);
    // 主键区首行是 Esc + F1..F12，末行左右各一个 Ctrl（APK 原版阵列）。
    expect(find.text('Q'), findsOneWidget);
    expect(find.text('F1'), findsOneWidget);
    expect(find.text('Ctrl'), findsNWidgets(2));
    await tester.tap(find.text('功能键'));
    await settle(tester);
    // 功能键区是 Prtsc / Scroll / Pause / Ins / Home / Page Up / Delete / End /
    // Page Down 与方向键，F1 不在这里。
    expect(find.text('Prtsc'), findsOneWidget);
    expect(find.text('Page Up'), findsOneWidget);
    expect(find.text('F1'), findsNothing);
    await tester.tap(find.text('小键盘'));
    await settle(tester);
    expect(find.text('Num'), findsOneWidget);
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('电脑键盘页点「A」真的发键给被控端', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    await tester.tap(find.text('电脑键盘'));
    await settle(tester);
    await tester.tap(find.text('A'));
    await settle(tester);
    expect(harness.sink.keys, <String>['65:true:0', '65:false:0']);
    await unmountPage(tester);
  });

  testWidgets('快捷键页「复制」真实发送 Ctrl+C', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.byKey(kKeyboardKey));
    await settle(tester);
    await tester.tap(find.text('快捷键'));
    await settle(tester);
    expect(find.text('Ctrl+C'), findsOneWidget);
    await tester.tap(find.text('复制'));
    await settle(tester);
    expect(harness.sink.keys, <String>['67:true:2', '67:false:2']);
    await unmountPage(tester);
  });

  testWidgets('默认跟随 UU 使用「按键映射时隐藏」，控制层仍常驻', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    expect(find.byType(StreamHud), findsOneWidget);
    expect(find.byType(StreamToolRail), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(find.byType(StreamHud), findsOneWidget);
    expect(find.byType(StreamToolRail), findsOneWidget);
    expect(find.text('显示桌面'), findsOneWidget);
    await unmountPage(tester);
  });

  testWidgets('左侧 HUD 恰好 9 行，真值行走 stats', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    expect(find.byType(StreamHud), findsOneWidget);
    const List<String> labels = <String>[
      '时长',
      '传输',
      '帧率',
      '码率',
      '延迟',
      '帧延',
      '丢包',
      '上限',
      '链路',
    ];
    for (final String label in labels) {
      expect(find.text(label), findsOneWidget, reason: 'HUD 缺少「$label」');
    }
    for (final String key in <String>[
      'session',
      'transport',
      'fps',
      'bitrate',
      'latency',
      'frame-latency',
      'loss',
      'bitrate-cap',
      'link',
    ]) {
      expect(
        find.byKey(ValueKey<String>('stream-hud-row-$key')),
        findsOneWidget,
        reason: 'HUD 缺少行 key $key',
      );
    }
    expect(find.text('59 fps'), findsOneWidget);
    expect(find.text('1.2 Mbps'), findsOneWidget);
    expect(find.text('8 ms'), findsOneWidget);
    expect(find.text(kStreamHudPlaceholder), findsNWidgets(5));
    await unmountPage(tester);
  });

  testWidgets('自动隐藏子页：全局隐藏后点画面唤回', (WidgetTester tester) async {
    await pumpStreamPage(tester, logical: const Size(1600, 1500));
    expect(find.byType(StreamHud), findsOneWidget);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-nav-more')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-nav-autohide')));
    await settle(tester);
    expect(find.text('全局隐藏'), findsOneWidget);
    await tester.tap(find.text('全局隐藏'));
    await settle(tester);
    expect(find.byType(StreamHud), findsNothing);
    expect(find.byType(StreamToolRail), findsNothing);
    await tester.tapAt(const Offset(700, 700));
    await settle(tester);
    expect(find.byType(StreamHud), findsOneWidget);
    expect(find.byType(StreamToolRail), findsOneWidget);
    await unmountPage(tester);
  });

  testWidgets('360 高真机下操作抽屉与三页指南都不溢出', (WidgetTester tester) async {
    await pumpStreamPage(tester, logical: const Size(748, 360));
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    expectNoLayoutError(tester);
    await unmountPage(tester);

    sizeStreamCanvas(tester, logical: const Size(748, 360));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: Colors.black,
          body: StreamOperationGuide(onClose: () {}),
        ),
      ),
    );
    await settle(tester);
    expectNoLayoutError(tester);
    for (int page = 0; page < 3; page++) {
      await tester.tap(find.byKey(const ValueKey<String>('stream-guide-next')));
      await settle(tester);
      expectNoLayoutError(tester);
    }
  });

  testWidgets('操控指南三页可前进、返回并在末页关闭', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-guide')));
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('stream-operation-guide')),
      findsOneWidget,
    );
    expect(find.text('按下拖动'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('stream-guide-next')));
    await settle(tester);
    expect(find.text('右键操作模式'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey<String>('stream-guide-next')));
    await settle(tester);
    expect(find.text('控制中心与按键映射'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('stream-guide-next')));
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('stream-operation-guide')),
      findsNothing,
    );
    await unmountPage(tester);
  });

  testWidgets('鼠标指针模式长按 600ms 后转为右键，松开释放右键', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(kSurfaceKey)),
    );
    await tester.pump(const Duration(milliseconds: 650));
    expect(
      harness.sink.buttons,
      containsAll(<String>['1:true', '1:false', '3:true']),
    );
    await gesture.up();
    await settle(tester);
    expect(harness.sink.buttons.last, '3:false');
    expect(find.textContaining('右键模式'), findsOneWidget);
    await unmountPage(tester);
  });

  testWidgets('触摸被系统取消时释放鼠标键且不残留按下态', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(kSurfaceKey)),
    );
    expect(harness.sink.buttons, <String>['1:true']);
    await gesture.cancel();
    await settle(tester);
    expect(harness.sink.buttons, <String>['1:true', '1:false']);
    await unmountPage(tester);
  });

  testWidgets('双指上下滑动产生滚轮，而不是鼠标拖动', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    final TestGesture first = await tester.startGesture(
      const Offset(650, 300),
      pointer: 1,
    );
    final TestGesture second = await tester.startGesture(
      const Offset(950, 300),
      pointer: 2,
    );
    for (int i = 0; i < 3; i++) {
      await first.moveBy(const Offset(0, 18));
      await second.moveBy(const Offset(0, 18));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await first.up();
    await second.up();
    await settle(tester);
    expect(harness.sink.scrolls.abs(), greaterThan(0));
    expect(
      harness.sink.buttons.where((String value) => value == '1:true').length,
      1,
    );
    await unmountPage(tester);
  });

  testWidgets('工具轨「显示桌面」真的发 Win+D 给被控端', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.text('显示桌面'));
    await settle(tester);
    expect(harness.sink.keys, <String>['68:true:8', '68:false:8']);
    expect(find.textContaining('已发送给被控端'), findsOneWidget);
    await unmountPage(tester);
  });

  testWidgets('抽屉「退出远控」真的走断开连接', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(
      tester,
      logical: const Size(1600, 1500),
    );
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-exit')));
    await settle(tester);
    expect(harness.services.disconnects, 1);
    await unmountPage(tester);
  });

  testWidgets('系统返回先关闭抽屉和指南，再断流退出', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    expect(find.byType(StreamControlDrawer), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(StreamControlDrawer), findsNothing);
    expect(harness.services.disconnects, 0);

    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-guide')));
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('stream-operation-guide')),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('stream-operation-guide')),
      findsNothing,
    );
    expect(harness.services.disconnects, 0);
    await unmountPage(tester);
  });

  testWidgets('仅观看会阻止触摸与键盘注入', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-watch')));
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tapAt(tester.getCenter(find.byKey(kSurfaceKey)));
    await settle(tester);
    expect(harness.sink.buttons, isEmpty);
    expect(harness.sink.moves, isEmpty);
    await unmountPage(tester);
  });

  testWidgets('系统返回键先断流再退出页面', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(harness.services.disconnects, 1);
    await unmountPage(tester);
  });

  testWidgets('抽屉「静音」快捷项调用音频控制并反映当前状态', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    expect(find.text('静音'), findsOneWidget);
    expect(find.text('已静音'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-mute')));
    await settle(tester);
    expect(harness.services.mutes, <bool>[true]);
    expect(find.text('已静音'), findsOneWidget);
    expect(find.text('静音'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-mute')));
    await settle(tester);
    expect(harness.services.mutes, <bool>[true, false]);
    expect(find.text('静音'), findsOneWidget);
    expect(find.text('已静音'), findsNothing);
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('抽屉提供四种输入模式：屏幕触控 / 鼠标指针 / 平板触控 / 虚拟鼠标', (WidgetTester tester) async {
    await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    for (final String label in <String>['屏幕触控', '鼠标指针', '平板触控', '虚拟鼠标']) {
      expect(find.text(label), findsOneWidget, reason: '缺少模式「$label」');
    }
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('虚拟鼠标模式：显示指针与左键 / 滚轮 / 右键浮条，按键真实下发', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.text('虚拟鼠标'));
    await settle(tester);
    expect(find.byType(StreamVirtualMouse), findsOneWidget);
    expect(find.text('左键'), findsOneWidget);
    expect(find.text('右键'), findsOneWidget);

    // 画面上移动只移动指针，不按下任何键。
    await tester.binding.handlePopRoute();
    await settle(tester);
    final int movesBefore = harness.sink.moves.length;
    await tester.dragFrom(
      tester.getCenter(find.byKey(kSurfaceKey)),
      const Offset(40, 30),
    );
    await settle(tester);
    expect(harness.sink.moves.length, greaterThan(movesBefore));
    expect(harness.sink.buttons, isEmpty);

    // 浮条左键按下再松开。
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey<String>('stream-virtual-左键'))),
    );
    await settle(tester);
    expect(harness.sink.buttons, contains('1:true'));
    await gesture.up();
    await settle(tester);
    expect(harness.sink.buttons.last, '1:false');
    expectNoLayoutError(tester);
    await unmountPage(tester);
  });

  testWidgets('平板触控模式：链路不支持时如实提示并保持单点指针', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    harness.sink.multiTouch = false;
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.text('平板触控'));
    await settle(tester);
    expect(find.textContaining(kStreamMultiTouchUnavailable), findsWidgets);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tapAt(tester.getCenter(find.byKey(kSurfaceKey)));
    await settle(tester);
    expect(harness.sink.touches, isEmpty);
    expect(harness.sink.buttons, isNotEmpty);
    await unmountPage(tester);
  });

  testWidgets('平板触控模式：链路支持时每个触点独立下发 down / move / up', (WidgetTester tester) async {
    final StreamHarness harness = await pumpStreamPage(tester);
    harness.sink.multiTouch = true;
    await tester.tap(find.byKey(kControlsKey));
    await settle(tester);
    await tester.tap(find.text('平板触控'));
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);

    final Offset center = tester.getCenter(find.byKey(kSurfaceKey));
    final TestGesture first = await tester.startGesture(center, pointer: 1);
    final TestGesture second = await tester.startGesture(
      center + const Offset(120, 0),
      pointer: 2,
    );
    await first.moveBy(const Offset(10, 0));
    await settle(tester);
    await first.up();
    await second.up();
    await settle(tester);

    expect(harness.sink.touches, isNotEmpty);
    expect(
      harness.sink.touches.where((String t) => t.startsWith('${kStreamTouchDown}:')),
      isNotEmpty,
    );
    expect(
      harness.sink.touches.where((String t) => t.startsWith('${kStreamTouchUp}:')),
      isNotEmpty,
    );
    // 平板触控下不再走鼠标通道。
    expect(harness.sink.buttons, isEmpty);
    await unmountPage(tester);
  });
}
