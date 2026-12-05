
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 固定的待配对 id（Sunshine 要求 32 位十六进制）。
const String _pairingId = '0123456789abcdef0123456789abcdef';

SunshineConfig _serverConfig() {
  return SunshineConfig.fromSunshineMap(<String, dynamic>{
    'sunshine_name': '测试主机',
    'system_tray': 'disabled',
    'qp': '20',
    'locale': 'zh',
  });
}

/// 假门户：只在内存里模拟 Sunshine 的行为，不碰网络。
class FakeSunshineGateway implements SunshineGateway {
  FakeSunshineGateway({SunshineConfig? config}) : config = config ?? _serverConfig();

  SunshineConfig config;
  final List<SunshinePendingPairing> pairings = <SunshinePendingPairing>[
    SunshinePendingPairing(id: _pairingId, name: '客厅电视', address: '192.168.1.20'),
  ];
  final List<SunshineClientInfo> clients = <SunshineClientInfo>[
    SunshineClientInfo(name: '书房电脑', uuid: 'uuid-1', enabled: true),
  ];
  final List<SunshineApp> apps = <SunshineApp>[
    SunshineApp(name: '桌面', cmd: 'C:/Windows/explorer.exe'),
  ];

  bool failApps = false;
  bool closed = false;
  int restartCalls = 0;
  int saveConfigCalls = 0;
  SunshineConfig? savedConfig;
  String? submittedPairingId;
  String? submittedPin;
  int? savedAppIndex;
  SunshineApp? savedApp;
  int? deletedAppIndex;

  @override
  Future<bool> isRunning() async => true;

  @override
  Future<SunshineConfig> getConfig() async => config;

  @override
  Future<void> saveConfig(SunshineConfig value) async {
    saveConfigCalls++;
    savedConfig = value;
    config = value;
  }

  @override
  Future<List<SunshineClientInfo>> getClients() async =>
      List<SunshineClientInfo>.of(clients);

  @override
  Future<void> deleteClient(String uuid) async {
    clients.removeWhere((SunshineClientInfo client) => client.uuid == uuid);
  }

  @override
  Future<void> updateClient(String uuid, bool enabled) async {
    for (final SunshineClientInfo client in clients) {
      if (client.uuid == uuid) client.enabled = enabled;
    }
  }

  @override
  Future<List<SunshinePendingPairing>> getPendingPairings() async =>
      List<SunshinePendingPairing>.of(pairings);

  @override
  Future<void> submitPin(String pairingId, String pin, String deviceName) async {
    submittedPairingId = pairingId;
    submittedPin = pin;
    pairings.removeWhere((SunshinePendingPairing item) => item.id == pairingId);
  }

  @override
  Future<void> cancelPairing(String pairingId) async {
    pairings.removeWhere((SunshinePendingPairing item) => item.id == pairingId);
  }

  @override
  Future<List<SunshineApp>> getApps() async {
    if (failApps) {
      throw SunshineApiException('读取应用列表失败（测试）', statusCode: 500);
    }
    return List<SunshineApp>.of(apps);
  }

  @override
  Future<void> saveApp(SunshineApp app, {int index = -1}) async {
    savedApp = app;
    savedAppIndex = index;
    if (index < 0) {
      apps.add(app);
    } else {
      apps[index] = app;
    }
  }

  @override
  Future<void> deleteApp(int index) async {
    deletedAppIndex = index;
    apps.removeAt(index);
  }

  @override
  Future<void> closeApp() async {}

  @override
  Future<void> restart() async {
    restartCalls++;
  }

  @override
  void close() {
    closed = true;
  }
}

SunshineController _controller(FakeSunshineGateway gateway) {
  return SunshineController(
    gatewayFactory: (String username, String password) => gateway,
    probe: () async => true,
  );
}

Future<void> _pumpPanel(WidgetTester tester, SunshineController controller) async {
  tester.view.physicalSize = const Size(1200, 3600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: PobrTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: SunshineSettingsPanel(controller: controller),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _connectByUi(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('sunshine-username')),
    'admin',
  );
  await tester.enterText(
    find.byKey(const ValueKey<String>('sunshine-password')),
    'secret',
  );
  await tester.tap(find.text('连接'));
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('未连接时显示登录卡与首次使用提示', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);

    expect(find.text('连接 Sunshine 门户'), findsOneWidget);
    expect(find.text('第一次使用？'), findsOneWidget);
    expect(find.text('用户名'), findsOneWidget);
    expect(find.text('密码'), findsOneWidget);
    expect(find.text('设置分组'), findsNothing);
    controller.dispose();
  });

  testWidgets('输入账号后连接成功并渲染全部配置分组', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    expect(controller.isConnected, isTrue);
    expect(find.text('已连接'), findsOneWidget);
    expect(find.text('设置分组'), findsOneWidget);
    expect(find.text('保存设置'), findsOneWidget);

    final SunshineConfigGroup first = sunshineConfigGroups.first;
    final String chip = '${first.title}（${first.fields.length}）';
    expect(find.text(chip), findsOneWidget);

    final SunshineFieldSpec nameField = sunshineFieldByKey('sunshine_name')!;
    expect(find.text(nameField.label), findsOneWidget);
    expect(find.text('客厅电视'), findsOneWidget);
    expect(find.text('书房电脑'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('切换分组显示对应字段，旧版键标注不生效', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    final SunshineConfigGroup legacy = sunshineConfigGroups
        .firstWhere((SunshineConfigGroup group) => group.id == 'legacy');
    final String legacyChip = '${legacy.title}（${legacy.fields.length}）';
    await _tapVisible(tester, find.text(legacyChip));

    expect(controller.selectedGroupId, 'legacy');
    expect(find.text(sunshineLegacyNotice), findsWidgets);
    final SunshineFieldSpec firstLegacy = legacy.fields.first;
    expect(find.text(firstLegacy.label), findsOneWidget);
    controller.dispose();
  });

  testWidgets('修改开关后保存会写回 Sunshine 并重新读取配置', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    final Finder switchFinder = find.descendant(
      of: find.byKey(const ValueKey<String>('sunshine-switch-system_tray')),
      matching: find.byType(PobrSwitch),
    );
    expect(switchFinder, findsOneWidget);
    await _tapVisible(tester, switchFinder);

    expect(controller.hasChanges, isTrue);
    expect(find.textContaining('已修改'), findsOneWidget);

    await _tapVisible(tester, find.text('保存到 Sunshine'));
    expect(gateway.saveConfigCalls, 1);
    expect(gateway.savedConfig?.systemTray, isTrue);
    expect(controller.hasChanges, isFalse);
    controller.dispose();
  });

  testWidgets('输入 4 位 PIN 可以批准配对，列表随之刷新', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    expect(find.text('客厅电视'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey<String>('sunshine-pin-$_pairingId')),
      '1234',
    );
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('批准配对'));

    expect(gateway.submittedPairingId, _pairingId);
    expect(gateway.submittedPin, '1234');
    expect(find.text('当前没有等待批准的配对请求。'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('PIN 不够 4 位时批准按钮不可用', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    await tester.enterText(
      find.byKey(const ValueKey<String>('sunshine-pin-$_pairingId')),
      '12',
    );
    await tester.pumpAndSettle();
    final Finder approve = find.widgetWithText(PrimaryButton, '批准配对');
    expect(tester.widget<PrimaryButton>(approve).onPressed, isNull);
    expect(gateway.submittedPin, isNull);
    controller.dispose();
  });

  testWidgets('可以解除已配对设备的配对', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    expect(find.text('书房电脑'), findsOneWidget);
    await _tapVisible(tester, find.text('解除配对'));
    expect(gateway.clients, isEmpty);
    expect(find.text('还没有已配对的设备。'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('可以新增应用与删除应用', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    expect(find.text('桌面'), findsOneWidget);
    await _tapVisible(tester, find.text('删除'));
    expect(gateway.deletedAppIndex, 0);
    expect(find.text('桌面'), findsNothing);

    await _tapVisible(tester, find.text('新增应用'));
    expect(find.byKey(const ValueKey<String>('sunshine-app-form')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey<String>('sunshine-app-name')),
      'Steam 大屏',
    );
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('保存应用'));

    expect(gateway.savedAppIndex, -1);
    expect(gateway.savedApp?.name, 'Steam 大屏');
    expect(find.text('Steam 大屏'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('读取应用失败时显示中文错误，重试后恢复', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway()..failApps = true;
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    expect(find.textContaining('读取应用列表失败'), findsWidgets);
    expect(find.text('桌面'), findsNothing);

    gateway.failApps = false;
    await _tapVisible(tester, find.text('重试').first);
    expect(controller.appsError, isNull);
    expect(find.text('桌面'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('重启 Sunshine 需要二次确认', (WidgetTester tester) async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    await _pumpPanel(tester, controller);
    await _connectByUi(tester);

    await _tapVisible(tester, find.text('重启 Sunshine'));
    expect(find.text('确认重启'), findsOneWidget);
    await _tapVisible(tester, find.text('确认重启'));
    expect(gateway.restartCalls, 1);
    controller.dispose();
  });

  test('未连接时保存会明确报错，不会伪造成功', () async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    expect(await controller.save(), isFalse);
    expect(controller.errorMessage, contains('还没有连接 Sunshine 门户'));
    expect(gateway.saveConfigCalls, 0);
    controller.dispose();
  });

  test('PIN 不是 4 位数字时控制器直接拒绝', () async {
    final FakeSunshineGateway gateway = FakeSunshineGateway();
    final SunshineController controller = _controller(gateway);
    expect(await controller.connect('admin', 'secret'), isTrue);
    final bool ok = await controller.approvePairing(gateway.pairings.first, '12');
    expect(ok, isFalse);
    expect(controller.errorMessage, contains('4 位数字'));
    expect(gateway.submittedPin, isNull);
    controller.dispose();
  });
}
