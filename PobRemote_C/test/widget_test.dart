import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/pobr_ui.dart';

const ValueKey<String> sidebarDevicesKey = ValueKey<String>(
  'pobr-sidebar-devices',
);
const ValueKey<String> sidebarAllDevicesKey = ValueKey<String>(
  'pobr-sidebar-all-devices',
);
const ValueKey<String> sidebarFavoritesKey = ValueKey<String>(
  'pobr-sidebar-group-favorites',
);
const ValueKey<String> sidebarSettingsKey = ValueKey<String>(
  'pobr-sidebar-settings',
);
const ValueKey<String> quickStartAddKey = ValueKey<String>(
  'devices-quick-start-add',
);
const ValueKey<String> ipFieldKey = ValueKey<String>('add-device-ip');
const ValueKey<String> portFieldKey = ValueKey<String>('add-device-port');
const ValueKey<String> pinDialogKey = ValueKey<String>('pairing-pin-dialog');

Future<void> pumpDesktopApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const PobrDesktopApp());
  await tester.pumpAndSettle();
}

Future<void> tapSidebar(WidgetTester tester, ValueKey<String> key) async {
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> openAddDevicePage(WidgetTester tester) async {
  await pumpDesktopApp(tester);
  await tester.tap(find.byKey(quickStartAddKey));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('左侧栏是 UU 式分组栏：品牌、我的设备、全部设备、收藏、设置', (tester) async {
    await pumpDesktopApp(tester);

    // 不再使用悬浮 Dock。
    expect(find.byType(PobrDock), findsNothing);

    expect(find.text('PobR'), findsWidgets);
    expect(find.text('我的设备'), findsWidgets);
    expect(find.text('全部设备'), findsWidgets);
    expect(find.text('收藏设备'), findsWidgets);
    expect(find.text('设置'), findsWidgets);

    expect(find.byKey(sidebarDevicesKey), findsOneWidget);
    expect(find.byKey(sidebarAllDevicesKey), findsOneWidget);
    expect(find.byKey(sidebarFavoritesKey), findsOneWidget);
    expect(find.byKey(sidebarSettingsKey), findsOneWidget);

    // 被删除的功能不得出现。
    for (final String forbidden in <String>[
      '远程协助',
      '开始协助',
      '无线副屏',
      '账户',
      '登录',
      '网易',
      'UU',
    ]) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });

  testWidgets('默认页显示 Sunshine 状态、设备标题、功能条与快速启动', (tester) async {
    await pumpDesktopApp(tester);

    expect(find.textContaining('Sunshine'), findsWidgets);
    expect(find.text('快速启动'), findsOneWidget);

    for (final String feature in <String>['文件传输', '观看模式', '终端', '端口映射', '更多']) {
      expect(find.text(feature), findsWidgets);
    }
  });

  testWidgets('全部设备页有电脑分组与本机标签', (tester) async {
    await pumpDesktopApp(tester);
    await tapSidebar(tester, sidebarAllDevicesKey);

    expect(
      find.byKey(const ValueKey<String>('all-devices-group-pc')),
      findsOneWidget,
    );
    expect(find.textContaining('电脑'), findsWidgets);
    expect(find.textContaining('手机/平板'), findsWidgets);
    expect(find.text('本机'), findsWidgets);
  });

  testWidgets('收藏设备页有添加按钮与暂无收藏空状态', (tester) async {
    await pumpDesktopApp(tester);
    await tapSidebar(tester, sidebarFavoritesKey);

    expect(
      find.byKey(const ValueKey<String>('favorites-add-button')),
      findsOneWidget,
    );
    expect(find.text('暂无收藏'), findsOneWidget);
  });

  testWidgets('设置页有四个 tab 且包含 Sunshine 与被控服务分区', (tester) async {
    await pumpDesktopApp(tester);
    await tapSidebar(tester, sidebarSettingsKey);

    for (int i = 0; i < 4; i++) {
      expect(
        find.byKey(ValueKey<String>('settings-tab-' + i.toString())),
        findsOneWidget,
      );
    }
    expect(find.text('常规'), findsWidgets);
    expect(find.text('安全'), findsWidgets);
    expect(find.text('键盘'), findsWidgets);
    expect(find.text('网络'), findsWidgets);

    expect(find.text('本机被控端（Sunshine）'), findsOneWidget);
    expect(find.textContaining('被控服务'), findsWidgets);

    for (final String forbidden in <String>[
      '远程协助',
      '开始协助',
      '剪贴板识别',
      '账户',
      '网易',
      'UU',
    ]) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });

  testWidgets('点击快速启动添加卡进入添加被控端页面（含 C10 PIN 区）', (tester) async {
    await openAddDevicePage(tester);

    expect(find.byKey(ipFieldKey), findsOneWidget);
    expect(find.byKey(portFieldKey), findsOneWidget);
    expect(find.text('添加被控端'), findsWidgets);
    // v0.0.115 起默认 CrossDesk 局域网：不显示 Sunshine 的 C10 PIN 区，而是 6 位密码字段。
    expect(find.textContaining('连接主控端 / 输入 PIN 码'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('add-device-password')),
      findsOneWidget,
    );
    // 切到 Sunshine 兼容后才出现 C10 PIN 区。
    await tester.tap(find.text('Sunshine 兼容'));
    await tester.pumpAndSettle();
    expect(find.textContaining('连接主控端 / 输入 PIN 码'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('controller-pin-refresh')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('pobr-back-button')),
      findsOneWidget,
    );
  });

  testWidgets('非法 IP 只在输入框下方提示，不弹出 PIN 对话框', (tester) async {
    // v0.0.115 起默认走 CrossDesk 局域网：校验失败同样只在内联提示，不弹 PIN。
    await openAddDevicePage(tester);
    await tester.enterText(find.byKey(ipFieldKey), '300.1.1');
    await tester.tap(find.text('添加局域网设备'));
    await tester.pumpAndSettle();
    expect(find.text('请输入合法的 IPv4 或 IPv6 地址'), findsOneWidget);
    expect(find.byKey(pinDialogKey), findsNothing);
  });

  testWidgets('合法 IP 弹出不可外部关闭的 PIN 对话框', (tester) async {
    await openAddDevicePage(tester);
    // PIN 配对属于 Sunshine 兼容路径，先从默认的 CrossDesk 模式切过去。
    await tester.tap(find.text('Sunshine 兼容'));
    await tester.pumpAndSettle();
    expect(find.text('47989'), findsWidgets);
    await tester.enterText(find.byKey(ipFieldKey), '192.168.1.60');
    await tester.tap(find.text('确认并生成 PIN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(pinDialogKey), findsOneWidget);
    expect(find.text('使用以下PIN码连接被控端：'), findsOneWidget);

    await tester.tapAt(const Offset(6, 6));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(pinDialogKey), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byKey(pinDialogKey), findsNothing);
  });

  testWidgets('全部设备点行进入设备详情页', (tester) async {
    await pumpDesktopApp(tester);
    await tapSidebar(tester, sidebarAllDevicesKey);

    await tester.tap(
      find.byKey(const ValueKey<String>('all-devices-row-PobR 设备')),
    );
    await tester.pumpAndSettle();

    expect(find.text('设备详情'), findsWidgets);
    expect(find.textContaining('IP 地址'), findsWidgets);
    expect(find.text('本机'), findsWidgets);
  });

  testWidgets('设置页四个 tab 可以切换并显示各自真实内容', (tester) async {
    await pumpDesktopApp(tester);
    await tapSidebar(tester, sidebarSettingsKey);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('已配对的主控端'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-2')));
    await tester.pumpAndSettle();
    expect(find.textContaining('键盘与鼠标注入'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-3')));
    await tester.pumpAndSettle();
    expect(find.textContaining('IPv4'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-0')));
    await tester.pumpAndSettle();
    expect(find.text('本机被控端（Sunshine）'), findsOneWidget);
  });

  testWidgets('设置页网络 tab 滚到底也不出现网易/UU 等服务字样', (tester) async {
    await pumpDesktopApp(tester);
    await tapSidebar(tester, sidebarSettingsKey);

    await tester.tap(find.byKey(const ValueKey<String>('settings-tab-3')));
    await tester.pumpAndSettle();

    final Finder hint = find.textContaining('中转服务器');
    await tester.scrollUntilVisible(
      hint,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(hint, findsWidgets);

    for (final String forbidden in <String>['网易', 'UU', '远程协助', '无线副屏', '账户']) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });
}
