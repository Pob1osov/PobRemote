import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/desktop/desktop_all_devices_view.dart';
import 'package:pobr_ui/src/desktop/desktop_common.dart';
import 'package:pobr_ui/src/desktop/desktop_device_detail_view.dart';
import 'package:pobr_ui/src/desktop/desktop_devices_view.dart';
import 'package:pobr_ui/src/desktop/desktop_favorites_view.dart';
import 'package:pobr_ui/src/desktop/desktop_sections.dart';
import 'package:pobr_ui/src/desktop/desktop_sidebar.dart';
import 'package:pobr_ui/src/desktop/favorites_store.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';
import 'package:pobr_ui/src/liquid_glass.dart';

import '_support.dart';

void main() {
  testWidgets('设备页：状态卡与功能条是 LensPanel，刷新是 LensButton', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) => const PobrDesktopDevicesView(),
    );

    expect(find.byType(LensPanel), findsWidgets);
    expect(find.text('本机被控端 · Sunshine'), findsOneWidget);
    expect(find.widgetWithText(LensButton, '刷新状态'), findsOneWidget);
    expect(find.text('快速启动'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('devices-quick-start-add')),
      findsOneWidget,
    );
    expect(find.text('文件传输'), findsOneWidget);
    expect(find.text('端口映射'), findsOneWidget);
    expectNoLayoutError(tester);
  });

  testWidgets('设备页深色：深色玻璃成立且无溢出', (WidgetTester tester) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      brightness: Brightness.dark,
      logical: kDesktopWide,
      build: (DesktopHarness harness) => const PobrDesktopDevicesView(),
    );

    expect(find.byType(LensPanel), findsWidgets);
    expect(find.text('本机被控端 · Sunshine'), findsOneWidget);
    expectNoLayoutError(tester);
  });

  testWidgets('全部设备：电脑 / 手机平板两个折叠分组保留，组体是 LensPanel', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) => const PobrDesktopAllDevicesView(),
    );

    expect(find.text('全部设备'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('all-devices-group-pc')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('all-devices-group-phone')),
      findsOneWidget,
    );
    expect(find.textContaining('手机/平板'), findsWidgets);
    expect(find.text(thisLocalDeviceName), findsOneWidget);
    expect(find.byType(LensPanel), findsWidgets);
    expectNoLayoutError(tester);
  });

  testWidgets('收藏页空态：玻璃空态面板 + 添加收藏按钮', (WidgetTester tester) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) =>
          PobrDesktopFavoritesView(store: harness.favorites),
    );

    expect(find.text('收藏设备'), findsOneWidget);
    expect(find.text('暂无收藏'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('favorites-add-button')),
      findsOneWidget,
    );
    expect(find.widgetWithText(LensButton, '添加收藏设备'), findsOneWidget);
    expect(find.byType(LensPanel), findsWidgets);
    expectNoLayoutError(tester);
  });

  testWidgets('收藏页列表：收藏行进入 LensPanel，行 key 保留', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    final PobrFavoritesStore store = tempFavoritesStore();
    // 真实文件 IO：放在 runAsync 里，避免 FakeAsync 下挂死。
    await tester.runAsync<void>(() async {
      await store.load();
      await store.add(
        const PobrFavoriteDevice(
          id: 'pc-1',
          name: '书房主机',
          host: '192.168.1.31',
          port: 47989,
        ),
      );
    });
    await pumpDesktopPage(
      tester,
      favorites: store,
      build: (DesktopHarness harness) =>
          PobrDesktopFavoritesView(store: harness.favorites),
    );

    expect(
      find.byKey(const ValueKey<String>('favorite-row-pc-1')),
      findsOneWidget,
    );
    expect(find.text('192.168.1.31:47989'), findsOneWidget);
    expect(find.byType(LensPanel), findsWidgets);
    expect(find.byType(LensIconButton), findsWidgets);
    expectNoLayoutError(tester);
  });

  testWidgets('设备详情：两张面板 + 进入桌面 / 收藏按钮是 LensButton', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) => PobrDeviceDetailPage(
        name: '书房主机',
        host: '192.168.1.31',
        port: 47989,
        online: true,
        favorites: harness.favorites,
      ),
    );

    expect(find.text('设备详情'), findsOneWidget);
    expect(find.text('IP 地址'), findsOneWidget);
    expect(find.text('连接地址'), findsOneWidget);
    expect(find.byType(LensPanel), findsNWidgets(2));
    expect(find.widgetWithText(LensButton, '进入桌面'), findsOneWidget);
    expect(find.widgetWithText(LensButton, '收藏设备'), findsOneWidget);
    expectNoLayoutError(tester);
  });

  testWidgets('侧栏：液态玻璃 + 既有四个导航 key 全部保留', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Row(
          children: <Widget>[
            PobrDesktopSidebar(
              section: PobrDesktopSection.devices,
              onSelected: (PobrDesktopSection section) {},
              localDeviceName: 'PobR 设备',
            ),
          ],
        ),
      ),
    );

    expect(find.byType(LiquidGlass), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('pobr-sidebar-group-my-devices')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('pobr-sidebar-devices')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('pobr-sidebar-all-devices')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('pobr-sidebar-settings')),
      findsOneWidget,
    );
    expect(find.text('设置'), findsOneWidget);
    expectNoLayoutError(tester);
  });

  testWidgets('菜单弹层：液态玻璃卡承接既有菜单项', (WidgetTester tester) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Builder(
          builder: (BuildContext context) => Center(
            child: LensButton(
              label: '打开菜单',
              onPress: () => showPobrMenu(
                context,
                items: <PobrMenuItem>[
                  PobrMenuItem(label: '刷新 Sunshine 状态', onSelected: () {}),
                  PobrMenuItem(label: '打开设置', onSelected: () {}),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开菜单'));
    await settle(tester);

    expect(find.text('刷新 Sunshine 状态'), findsOneWidget);
    expect(find.text('打开设置'), findsOneWidget);
    expect(find.byType(PobrFlatCard), findsWidgets);
    expectNoLayoutError(tester);
  });
}

/// 全部设备页里本机设备的默认名称。
const String thisLocalDeviceName = 'PobR 设备';