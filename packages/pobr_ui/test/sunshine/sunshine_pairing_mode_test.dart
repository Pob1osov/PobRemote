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

/// 假门户：只在内存里模拟网页面板，不碰网络。
class FakeSunshineGateway implements SunshineGateway {
  SunshineConfig config = _serverConfig();
  final List<SunshinePendingPairing> pairings = <SunshinePendingPairing>[
    SunshinePendingPairing(id: _pairingId, name: '客厅电视', address: '192.168.1.20'),
  ];
  int pendingPairingCalls = 0;
  bool closed = false;

  @override
  Future<bool> isRunning() async => true;

  @override
  Future<SunshineConfig> getConfig() async => config;

  @override
  Future<void> saveConfig(SunshineConfig value) async {
    config = value;
  }

  @override
  Future<List<SunshineClientInfo>> getClients() async => const <SunshineClientInfo>[];

  @override
  Future<void> deleteClient(String uuid) async {}

  @override
  Future<void> updateClient(String uuid, bool enabled) async {}

  @override
  Future<List<SunshinePendingPairing>> getPendingPairings() async {
    pendingPairingCalls++;
    return List<SunshinePendingPairing>.of(pairings);
  }

  @override
  Future<void> submitPin(String pairingId, String pin, String deviceName) async {
    pairings.removeWhere((SunshinePendingPairing item) => item.id == pairingId);
  }

  @override
  Future<void> cancelPairing(String pairingId) async {
    pairings.removeWhere((SunshinePendingPairing item) => item.id == pairingId);
  }

  @override
  Future<List<SunshineApp>> getApps() async => const <SunshineApp>[];

  @override
  Future<void> saveApp(SunshineApp app, {int index = -1}) async {}

  @override
  Future<void> deleteApp(int index) async {}

  @override
  Future<void> closeApp() async {}

  @override
  Future<void> restart() async {}

  @override
  void close() {
    closed = true;
  }
}

/// 假的配对接口探测/提交实现，记录调用次数与参数。
class FakePairingApi implements SunshinePairingApi {
  FakePairingApi({this.probeResult, this.probeError, this.submitError});

  SunshinePinProbeResult? probeResult;
  Object? probeError;
  Object? submitError;
  int probeCalls = 0;
  bool closed = false;
  String? submittedName;
  String? submittedPin;

  @override
  Future<SunshinePinProbeResult> probe() async {
    probeCalls++;
    final Object? failure = probeError;
    if (failure != null) throw failure;
    return probeResult ?? const SunshinePinProbeResult.pendingList();
  }

  @override
  Future<void> submitByName(String name, String pin) async {
    submittedName = name;
    submittedPin = pin;
    final Object? failure = submitError;
    if (failure != null) throw failure;
  }

  @override
  void close() {
    closed = true;
  }
}

SunshineController _controller(FakeSunshineGateway gateway, FakePairingApi api) {
  return SunshineController(
    gatewayFactory: (String username, String password) => gateway,
    pairingApiFactory: (String username, String password) => api,
    probe: () async => true,
  );
}

Future<void> _pumpSection(WidgetTester tester, SunshineController controller) async {
  tester.view.physicalSize = const Size(1200, 3600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: PobrTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ControllerPairingSection(controller: controller),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

SunshinePinProbeResult _submitFormProbe() {
  return const SunshinePinProbeResult.submitForm(
    reason: '当前 Sunshine 没有注册配对请求列表接口（HTTP 444：服务端直接结束了连接），改为按「名称 + PIN」提交',
    statusCode: 444,
  );
}

void main() {
  group('配对接口探测', () {
    test('列表可用时走列表模式并读取待配对请求', () async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(
        probeResult: const SunshinePinProbeResult.pendingList(),
      );
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);

      expect(await controller.connect('admin', 'secret'), isTrue);
      expect(controller.pairingsUseSubmitForm, isFalse);
      expect(controller.pairings.length, 1);
      expect(api.probeCalls, 1);
      expect(gateway.pendingPairingCalls, 1);
    });

    test('探测到 444 时切表单模式且不再 GET 配对列表', () async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(probeResult: _submitFormProbe());
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);

      expect(await controller.connect('admin', 'secret'), isTrue);
      expect(controller.pairingsUseSubmitForm, isTrue);
      expect(controller.pairings, isEmpty);
      expect(controller.pinProbe?.statusCode, 444);
      expect(controller.pinProbe?.reason, contains('444'));
      expect(gateway.pendingPairingCalls, 0);
      expect(controller.pairingsError, isNull);
    });

    test('探测结果缓存复用，重新探测后重新请求', () async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(probeResult: _submitFormProbe());
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);

      await controller.connect('admin', 'secret');
      expect(api.probeCalls, 1);
      await controller.reloadPairings();
      await controller.reloadPairings();
      expect(api.probeCalls, 1);
      await controller.reprobePinEndpoint();
      expect(api.probeCalls, 2);
    });

    test('探测本身失败时给出可读原因而不是 444 文案', () async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(
        probeError: SunshineNetworkException('连不上 127.0.0.1:47990'),
      );
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);

      await controller.connect('admin', 'secret');
      expect(controller.pinProbe, isNull);
      expect(controller.pairingsUseSubmitForm, isFalse);
      expect(controller.pinProbeError, isNotNull);
      expect(controller.pinProbeError, contains('连不上 Sunshine 门户'));
      expect(controller.pinProbeError, isNot(contains('HTTP 444')));
      expect(controller.pairings, isEmpty);
      expect(gateway.pendingPairingCalls, 0);
    });

    test('表单模式提交名称 + PIN 成功', () async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(probeResult: _submitFormProbe());
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);

      await controller.connect('admin', 'secret');
      expect(
        await controller.approvePairingByName(deviceName: 'PobRemote', pin: '1234'),
        isTrue,
      );
      expect(controller.statusMessage, '已批准 PobRemote 的配对请求');
      expect(api.submittedName, 'PobRemote');
      expect(api.submittedPin, '1234');
    });

    test('表单模式 status=false 时提示可读原因且不含 444', () async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(
        probeResult: _submitFormProbe(),
        submitError: SunshinePinRejectedException(),
      );
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);

      await controller.connect('admin', 'secret');
      expect(
        await controller.approvePairingByName(deviceName: 'PobRemote', pin: '0000'),
        isFalse,
      );
      expect(
        controller.errorMessage,
        '没有匹配的待配对请求，或 PIN 不正确，请让主控端重新发起配对',
      );
      expect(controller.errorMessage, isNot(contains('444')));
    });

    test('表单模式先校验 PIN 和名称，不发请求', () async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(probeResult: _submitFormProbe());
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);

      await controller.connect('admin', 'secret');
      expect(
        await controller.approvePairingByName(deviceName: 'PobRemote', pin: '12'),
        isFalse,
      );
      expect(controller.errorMessage, 'PIN 必须是 4 位数字，例如 1234。');
      expect(
        await controller.approvePairingByName(deviceName: '  ', pin: '1234'),
        isFalse,
      );
      expect(controller.errorMessage, contains('请填写主控端名称'));
      expect(api.submittedName, isNull);
    });
  });

  group('添加被控端配对区', () {
    testWidgets('表单模式下渲染名称 + PIN 表单而不是空列表提示', (WidgetTester tester) async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(probeResult: _submitFormProbe());
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);
      await controller.connect('admin', 'secret');

      await _pumpSection(tester, controller);

      expect(find.byKey(const ValueKey<String>('controller-pin-manual')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('controller-pin-manual-reason')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('controller-pin-manual-name')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('controller-pin-manual-pin')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('controller-pin-empty')), findsNothing);
      expect(find.textContaining('444'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey<String>('controller-pin-manual-pin')),
        '2468',
      );
      await tester.tap(find.text('提交配对'));
      await tester.pumpAndSettle();

      expect(api.submittedName, 'PobRemote');
      expect(api.submittedPin, '2468');
      expect(find.text('已批准 PobRemote 的配对请求'), findsOneWidget);
    });

    testWidgets('表单模式 status=false 时界面显示可读原因而不是 444', (WidgetTester tester) async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(
        probeResult: _submitFormProbe(),
        submitError: SunshinePinRejectedException(),
      );
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);
      await controller.connect('admin', 'secret');

      await _pumpSection(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey<String>('controller-pin-manual-pin')),
        '0000',
      );
      await tester.tap(find.text('提交配对'));
      await tester.pumpAndSettle();

      expect(
        find.text('没有匹配的待配对请求，或 PIN 不正确，请让主控端重新发起配对'),
        findsOneWidget,
      );
      expect(find.textContaining('Sunshine 返回错误'), findsNothing);
      expect(find.textContaining('Sunshine 返回错误（HTTP 444）'), findsNothing);
    });

    testWidgets('列表模式下保留配对卡片与重新探测入口', (WidgetTester tester) async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(
        probeResult: const SunshinePinProbeResult.pendingList(),
      );
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);
      await controller.connect('admin', 'secret');

      await _pumpSection(tester, controller);

      expect(
        find.byKey(const ValueKey<String>('controller-pairing-$_pairingId')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('controller-pin-reprobe')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('controller-pin-manual')), findsNothing);
    });

    testWidgets('探测失败时显示可读原因与重新探测入口', (WidgetTester tester) async {
      final FakeSunshineGateway gateway = FakeSunshineGateway();
      final FakePairingApi api = FakePairingApi(
        probeError: SunshineNetworkException('连不上 127.0.0.1:47990'),
      );
      final SunshineController controller = _controller(gateway, api);
      addTearDown(controller.dispose);
      await controller.connect('admin', 'secret');

      await _pumpSection(tester, controller);

      expect(find.byKey(const ValueKey<String>('controller-pin-probe-error')), findsOneWidget);
      expect(find.textContaining('连不上 Sunshine 门户'), findsWidgets);
      expect(find.byKey(const ValueKey<String>('controller-pin-reprobe')), findsOneWidget);
    });
  });
}
