import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/pobr_ui.dart';

const ValueKey<String> dockDevicesKey = ValueKey<String>('pobr-dock-devices');
const ValueKey<String> dockAddKey = ValueKey<String>('pobr-dock-add');
const ValueKey<String> dockSettingsKey = ValueKey<String>('pobr-dock-settings');
const ValueKey<String> ipFieldKey = ValueKey<String>('add-device-ip');
const ValueKey<String> portFieldKey = ValueKey<String>('add-device-port');
const ValueKey<String> pinDialogKey = ValueKey<String>('pairing-pin-dialog');
const ValueKey<String> moreMenuKey = ValueKey<String>('device-more-menu');

/// Demo 种子里的在线设备名（DemoServices._seedDevices）。
const String demoOnlineDevice = '客厅主机';

Future<void> pumpMobileApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const PobrMobileApp());
  await tester.pumpAndSettle();
}

Future<void> openAddDevicePage(WidgetTester tester) async {
  await pumpMobileApp(tester);
  await tester.tap(find.byKey(dockAddKey));
  await tester.pumpAndSettle();
}

Future<void> openDeviceDetail(WidgetTester tester) async {
  await pumpMobileApp(tester);
  await tester.tap(find.text(demoOnlineDevice));
  await tester.pumpAndSettle();
}

Future<void> openFilesPage(WidgetTester tester) async {
  await openDeviceDetail(tester);
  await tester.ensureVisible(find.text('文件传输'));
  await tester.tap(find.text('文件传输'));
  await tester.pumpAndSettle();
}

Future<void> openMoreToolsPage(WidgetTester tester) async {
  await openDeviceDetail(tester);
  await tester.ensureVisible(find.text('更多'));
  await tester.tap(find.text('更多'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('底部 Dock 三个按钮存在且没有文字标签', (tester) async {
    await pumpMobileApp(tester);
    final dock = find.byType(PobrDock);
    expect(dock, findsOneWidget);
    expect(
      find.descendant(of: dock, matching: find.byKey(dockDevicesKey)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dock, matching: find.byKey(dockAddKey)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dock, matching: find.byKey(dockSettingsKey)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dock, matching: find.byType(Text)),
      findsNothing,
    );
  });

  testWidgets('可控设备页按在线/离线分组，卡片上没有连接按钮', (tester) async {
    await pumpMobileApp(tester);
    expect(find.text('可控设备'), findsOneWidget);
    expect(find.textContaining('在线设备'), findsOneWidget);
    expect(find.textContaining('离线设备'), findsOneWidget);
    // 设备卡只负责进入详情，不再直接提供「连接」入口。
    expect(find.text('连接'), findsNothing);
  });

  testWidgets('点击加号进入添加设备独立页面', (tester) async {
    await openAddDevicePage(tester);
    expect(find.byKey(ipFieldKey), findsOneWidget);
    expect(find.byKey(portFieldKey), findsOneWidget);
    expect(find.text('添加设备'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('pobr-back-button')),
      findsOneWidget,
    );
  });

  testWidgets('非法 IP 只在输入框下方提示，不弹出 PIN 对话框', (tester) async {
    // v0.0.115 起默认走 CrossDesk 局域网：校验失败同样只在内联提示，不弹 PIN。
    await openAddDevicePage(tester);
    await tester.enterText(find.byKey(ipFieldKey), '999.999.1.1');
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
    await tester.enterText(find.byKey(ipFieldKey), '192.168.1.50');
    await tester.tap(find.text('确认并生成 PIN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(pinDialogKey), findsOneWidget);
    expect(find.text('使用以下PIN码连接被控端：'), findsOneWidget);

    // barrierDismissible=false：点击遮罩不应关闭对话框。
    await tester.tapAt(const Offset(6, 6));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(pinDialogKey), findsOneWidget);

    // 只有「取消」可以关闭。
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byKey(pinDialogKey), findsNothing);
  });

  testWidgets('设备卡进详情，点「进入桌面」进入串流页并在断开后返回', (tester) async {
    await openDeviceDetail(tester);
    expect(find.text('进入桌面'), findsOneWidget);
    expect(find.text('快速启动'), findsOneWidget);
    expect(find.text('文件传输'), findsOneWidget);
    expect(find.text('观看模式'), findsOneWidget);
    expect(find.text('终端'), findsOneWidget);
    expect(find.text('远程开机'), findsOneWidget);
    expect(find.text('更多'), findsOneWidget);

    await tester.tap(find.text('进入桌面'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('正在连接…'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('正在连接…'), findsNothing);
    // 串流页在 launch 成功、尚未收到首帧时显示「已连接，等待画面…」。
    expect(find.textContaining('已连接'), findsOneWidget);

    // 串流页按 UU 版式重绘后不再有底部「断开」按钮：右侧工具轨「操作」打开抽屉，
    // v0.0.114 起「退出远控」在抽屉根页快捷区，不再需要滚到底部。
    // 串流页有每秒刷新的会话计时器，pumpAndSettle 永远不会静止，只能按固定时长推进。
    await tester.tap(find.text('操作'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey<String>('stream-quick-exit')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('stream-quick-exit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    // 回到设备详情页。
    expect(find.text('进入桌面'), findsOneWidget);
  });

  testWidgets('详情页「远程开机」为禁用态，点击给出本版提示', (tester) async {
    await openDeviceDetail(tester);
    await tester.tap(find.text('远程开机'));
    await tester.pump();
    expect(find.textContaining('本版不支持远程开机'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('详情页「⋮」菜单只有一项「设备详情」', (tester) async {
    await openDeviceDetail(tester);
    await tester.tap(find.byKey(moreMenuKey));
    await tester.pumpAndSettle();
    expect(find.text('设备详情'), findsOneWidget);
    expect(find.text('文件传输'), findsOneWidget);
    expect(find.text('快速启动'), findsOneWidget);

    await tester.tap(find.text('设备详情'));
    await tester.pumpAndSettle();
    expect(find.text('关闭'), findsOneWidget);
  });

  testWidgets('全部设备页按平台分组并标注本机', (tester) async {
    await pumpMobileApp(tester);
    await tester.tap(find.text('全部设备').first);
    await tester.pumpAndSettle();
    expect(find.text('全部设备'), findsWidgets);
    expect(find.textContaining('电脑'), findsWidgets);
    expect(find.text(demoOnlineDevice), findsOneWidget);
  });

  testWidgets('我的页保留四项入口，设置页含远程开机与共享屏幕开关', (tester) async {
    await pumpMobileApp(tester);
    await tester.tap(find.byKey(dockSettingsKey));
    await tester.pumpAndSettle();

    expect(find.text('我的账号'), findsOneWidget);
    expect(find.text('已接收文件'), findsOneWidget);
    expect(find.text('消息中心'), findsOneWidget);
    expect(find.text('帮助与反馈'), findsOneWidget);
    for (final gone in <String>['我的卡券', '在线客服', '退出登录', '远程协助']) {
      expect(find.text(gone), findsNothing);
    }

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    expect(find.text('远程开机支持 Wake On LAN'), findsOneWidget);
    expect(find.text('允许本机共享屏幕'), findsOneWidget);
    expect(find.text('关于'), findsOneWidget);
    expect(find.textContaining(PobrColors.versionLabel), findsWidgets);
    for (final forbidden in <String>[
      '远程协助',
      '无线副屏',
      '账户',
      '网易',
      'UU',
      '退出登录',
    ]) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });

  testWidgets('文件传输页按 UU 结构：三入口 + 三段列表 + 接收目录', (tester) async {
    await openFilesPage(tester);
    expect(find.byKey(const ValueKey<String>('files-close')), findsOneWidget);
    expect(find.text('发送照片 & 视频'), findsOneWidget);
    expect(find.text('发送文件'), findsOneWidget);
    expect(find.text('从电脑下载文件到手机'), findsOneWidget);
    expect(find.text('传输中 (0)'), findsOneWidget);
    expect(find.text('已接收 (0)'), findsOneWidget);
    expect(find.text('已发送 (0)'), findsOneWidget);
    // 没连上被控端时给出可重试的访问码入口，而不是空白页。
    expect(find.text('需要访问码'), findsOneWidget);
    expect(find.textContaining('手机接收目录：'), findsOneWidget);
  });

  testWidgets('更多工具页按 UU 顺序，重启与关机需 peer 通道', (tester) async {
    await openMoreToolsPage(tester);
    expect(find.text('更多工具'), findsOneWidget);
    expect(find.text('调整顺序'), findsOneWidget);
    for (final label in <String>['文件传输', '观看模式', '终端', '远程开机', '重启', '关机']) {
      expect(find.text(label), findsOneWidget);
    }
    // 测试环境没有注入 peer 通道：重启与关机给出原因而不是可点。
    expect(find.textContaining('需先在主控 app 接入 peer 通道'), findsNWidgets(2));

    await tester.tap(find.text('调整顺序'));
    await tester.pumpAndSettle();
    expect(find.text('完成'), findsOneWidget);
    expect(find.textContaining('拖动右侧手柄调整顺序'), findsOneWidget);
  });
}
