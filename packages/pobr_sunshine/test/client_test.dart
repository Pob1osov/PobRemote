import 'dart:convert';

import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:test/test.dart';

import 'fake_sunshine_server.dart';

void main() {
  late FakeSunshine server;
  late SunshineClient client;

  setUp(() async {
    server = FakeSunshine();
    server.config = <String, String>{
      'address_family': 'both',
      'display_device_prep': 'ensure_only_display',
      'fps': '[60,90,120,144]',
      'key_rightalt_to_key_win': 'enabled',
      'locale': 'zh',
      'output_name': '{f8eb32ab-e556-5015-b383-2f2dbbcc08b3}',
      'resolutions': '[1280x720,1920x1080,3840x2160]',
      'qp': '30',
      'port': '47989',
      'hevc_mode': '2',
      'setup_wizard_completed': 'true',
      'usb_forwarding_enabled': 'enabled',
      'widget_token_configured': 'false',
      'weird_key': 'keep-me',
    };
    server.env = <String, dynamic>{'FOO': 'bar'};
    server.apps = <Map<String, dynamic>>[
      <String, dynamic>{'name': 'Desktop', 'image-path': 'desktop.png'},
      <String, dynamic>{
        'name': 'Steam Big Picture',
        'cmd': 'steam://open/bigpicture',
        'prep-cmd': <Map<String, dynamic>>[
          <String, dynamic>{'do': '', 'undo': 'steam://close/bigpicture'},
        ],
        'auto-detach': 'true',
        'wait-all': 'true',
        'exit-timeout': '5',
        'image-path': 'steam.png',
      },
    ];
    server.clients = <Map<String, dynamic>>[
      <String, dynamic>{
        'name': 'OXF-AN10',
        'uuid': '005373F3-CDD2-4625-B7AE-938B4F47FA57',
        'enabled': true,
      },
    ];
    server.pairings = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'aabbccddeeff00112233445566778899',
        'name': 'Phone',
        'address': '192.168.1.5',
      },
    ];
    await server.start();
    client = SunshineClient(server.baseUrl, 'admin', 'secret');
  });

  tearDown(() async {
    client.close();
    await server.stop();
  });

  group('鉴权与请求头', () {
    test('使用 HTTP Basic 认证，且不发 Origin/Referer（免除 CSRF 校验）', () async {
      await client.getConfig();
      final RecordedRequest req = server.requests.last;
      final String expected = 'Basic ' + base64Encode(utf8.encode('admin:secret'));
      expect(req.authorization, equals(expected));
      expect(req.headers.containsKey('origin'), isFalse);
      expect(req.headers.containsKey('referer'), isFalse);
    });

    test('密码错误返回 401 -> SunshineAuthException', () async {
      final SunshineClient bad = SunshineClient(server.baseUrl, 'admin', 'wrong');
      addTearDown(bad.close);
      await expectLater(
        bad.getConfig(),
        throwsA(isA<SunshineAuthException>()
            .having((SunshineAuthException e) => e.statusCode, 'statusCode', 401)
            .having((SunshineAuthException e) => e.error, 'error', 'Unauthorized')),
      );
    });

    test('GET /api/configLocale 不需要鉴权', () async {
      final SunshineClient bad = SunshineClient(server.baseUrl, 'admin', 'wrong');
      addTearDown(bad.close);
      expect(await bad.getLocale(), equals('zh'));
    });

    test('连接被拒绝 -> SunshineNetworkException', () async {
      final SunshineClient dead = SunshineClient('http://127.0.0.1:1', 'admin', 'secret');
      addTearDown(dead.close);
      await expectLater(dead.getConfig(), throwsA(isA<SunshineNetworkException>()));
    });
  });

  group('getConfig', () {
    test('解析全部配置项，包括旧版残留键与未知键', () async {
      final SunshineConfig cfg = await client.getConfig();
      expect(cfg.version, equals(FakeSunshine.version));
      expect(cfg.platform, equals(FakeSunshine.platform));
      expect(cfg.qp, equals(30));
      expect(cfg.port, equals(47989));
      expect(cfg.hevcMode, equals(HevcMode.main));
      expect(cfg.addressFamily, equals(SunshineAddressFamily.both));
      expect(cfg.locale, equals(SunshineLocale.zh));
      expect(cfg.keyRightaltToKeyWin, isTrue);
      expect(cfg.outputName, equals('{f8eb32ab-e556-5015-b383-2f2dbbcc08b3}'));
      expect(cfg.resolutions, equals(<String>['1280x720', '1920x1080', '3840x2160']));
      expect(cfg.fps, equals(<int>[60, 90, 120, 144]));
      expect(cfg.displayDevicePrep, equals(DdConfigurationOption.ensureOnlyDisplay));
      expect(cfg.usbForwardingEnabled, isTrue);
      expect(cfg.setupWizardCompleted, isTrue);
      expect(cfg.widgetTokenConfigured, isFalse);
      expect(cfg.extra['weird_key'], equals('keep-me'));
    });

    test('未知但无法解析的已知键回落到 extra，保存时原样写回', () async {
      server.config['hevc_mode'] = 'bogus';
      server.config['port'] = 'abc';
      final SunshineConfig cfg = await client.getConfig();
      expect(cfg.hevcMode, isNull);
      expect(cfg.port, isNull);
      expect(cfg.extra['hevc_mode'], equals('bogus'));
      expect(cfg.extra['port'], equals('abc'));
      expect(cfg.toSunshineMap()['hevc_mode'], equals('bogus'));
      expect(cfg.toSunshineMap()['port'], equals('abc'));
    });
  });

  group('saveConfig', () {
    test('POST /api/config 全量回写（含残留键与未知键）', () async {
      final SunshineConfig cfg = await client.getConfig();
      cfg.port = 48000;
      server.requests.clear();
      await client.saveConfig(cfg);
      expect(server.requests, hasLength(1));
      final RecordedRequest req = server.requests.single;
      expect(req.method, equals('POST'));
      expect(req.path, equals('/api/config'));
      expect(req.headers['content-type'], contains('application/json'));
      expect(server.savedConfig, equals(cfg.toSunshineMap()));
      final Map<String, String> saved = server.savedConfig!;
      expect(saved['port'], equals('48000'));
      expect(saved['weird_key'], equals('keep-me'));
      expect(saved['resolutions'], equals('[1280x720,1920x1080,3840x2160]'));
    });

    test('空字符串与 null 字段不写入配置文件', () async {
      final SunshineConfig cfg = await client.getConfig();
      cfg.swTune = '';
      cfg.capture = null;
      await client.saveConfig(cfg);
      final Map<String, String> saved = server.savedConfig!;
      expect(saved.containsKey('sw_tune'), isFalse);
      expect(saved.containsKey('capture'), isFalse);
    });

    test('校验失败时不发请求（port 越界）', () async {
      final SunshineConfig cfg = await client.getConfig();
      cfg.port = 70000;
      server.requests.clear();
      await expectLater(
        client.saveConfig(cfg),
        throwsA(isA<SunshineValidationException>()),
      );
      expect(server.requests, isEmpty);
    });

    test('validate: false 时跳过本地校验', () async {
      final SunshineConfig cfg = await client.getConfig();
      cfg.port = 70000;
      await client.saveConfig(cfg, validate: false);
      expect(server.savedConfig!['port'], equals('70000'));
    });
  });

  group('apps', () {
    test('getApps 保留 env，并把旧格式字符串转成 bool/int', () async {
      final SunshineAppsFile file = await client.getAppsFile();
      expect(file.env, equals(<String, dynamic>{'FOO': 'bar'}));
      final List<SunshineApp> apps = await client.getApps();
      expect(apps, hasLength(2));
      final SunshineApp steam = apps[1];
      expect(steam.name, equals('Steam Big Picture'));
      expect(steam.cmd, equals('steam://open/bigpicture'));
      expect(steam.autoDetach, isTrue);
      expect(steam.waitAll, isTrue);
      expect(steam.exitTimeout, equals(5));
      expect(steam.prepCmd, hasLength(1));
      expect(steam.prepCmd!.single.doCommand, isEmpty);
      expect(steam.prepCmd!.single.undoCommand, equals('steam://close/bigpicture'));
    });

    test('saveApps 先删后改再增，index 语义与真实端点一致', () async {
      final List<SunshineApp> target = <SunshineApp>[
        SunshineApp(name: 'Desktop', cmd: 'C:/games/desktop.exe'),
        SunshineApp(name: 'New App'),
      ];
      server.requests.clear();
      await client.saveApps(target);
      expect(server.sequence, equals(<String>[
        'GET /api/apps',
        'DELETE /api/apps/1',
        'GET /api/apps',
        'POST /api/apps',
        'POST /api/apps',
      ]));
      final List<RecordedRequest> posts =
          server.requests.where((RecordedRequest r) => r.method == 'POST').toList();
      expect(posts, hasLength(2));
      expect(posts[0].json!['index'], equals(0));
      expect(posts[0].json!['cmd'], equals('C:/games/desktop.exe'));
      expect(posts[1].json!['index'], equals(-1));
      expect(posts[1].json!['name'], equals('New App'));
      expect(server.apps.map((Map<String, dynamic> a) => a['name']),
          equals(<String>['Desktop', 'New App']));
    });

    test('saveApps 内容未变化时不发写请求', () async {
      final List<SunshineApp> apps = await client.getApps();
      server.requests.clear();
      await client.saveApps(apps);
      expect(server.sequence, equals(<String>['GET /api/apps', 'GET /api/apps']));
    });

    test('deleteApp 走 DELETE /api/apps/<index>，越界抛 SunshineApiException', () async {
      server.requests.clear();
      await client.deleteApp(0);
      expect(server.sequence, equals(<String>['DELETE /api/apps/0']));
      expect(server.apps, hasLength(1));
      await expectLater(
        client.deleteApp(99),
        throwsA(isA<SunshineApiException>()
            .having((SunshineApiException e) => e.statusCode, 'statusCode', 400)),
      );
    });

    test('saveApp 的 name 为空时本地校验失败', () async {
      await expectLater(
        client.saveApp(SunshineApp(name: '   ')),
        throwsA(isA<SunshineValidationException>()),
      );
    });
  });

  group('配对', () {
    test('submitPin 发送 pairing_id/pin/name（pairing_id 小写）', () async {
      server.requests.clear();
      await client.submitPin('AABBCCDDEEFF00112233445566778899', '1234', 'My Phone');
      final RecordedRequest req = server.requests.single;
      expect(req.method, equals('POST'));
      expect(req.path, equals('/api/pin'));
      expect(req.json, equals(<String, dynamic>{
        'pairing_id': 'aabbccddeeff00112233445566778899',
        'pin': '1234',
        'name': 'My Phone',
      }));
    });

    test('本地校验 pairing_id/pin/name，不合法时一个请求也不发', () async {
      server.requests.clear();
      const String goodId = 'aabbccddeeff00112233445566778899';
      await expectLater(client.submitPin('abc', '1234', 'x'),
          throwsA(isA<SunshineValidationException>()));
      await expectLater(client.submitPin(goodId, '12', 'x'),
          throwsA(isA<SunshineValidationException>()));
      await expectLater(client.submitPin(goodId, '1234', ''),
          throwsA(isA<SunshineValidationException>()));
      await expectLater(client.submitPin(goodId, '1234', 'a' * 129),
          throwsA(isA<SunshineValidationException>()));
      expect(server.requests, isEmpty);
    });

    test('被控端返回 status:false 时抛 SunshineApiException', () async {
      server.pinResult = false;
      await expectLater(
        client.submitPin('aabbccddeeff00112233445566778899', '1234', 'Phone'),
        throwsA(isA<SunshineApiException>()
            .having((SunshineApiException e) => e.message, 'message', contains('PIN'))),
      );
    });

    test('getPendingPairings 解析待配对列表', () async {
      final List<SunshinePendingPairing> list = await client.getPendingPairings();
      expect(list, hasLength(1));
      expect(list.single.id, equals('aabbccddeeff00112233445566778899'));
      expect(list.single.name, equals('Phone'));
      expect(list.single.address, equals('192.168.1.5'));
    });

    test('cancelPairing 走 DELETE /api/pin', () async {
      server.requests.clear();
      await client.cancelPairing('AABBCCDDEEFF00112233445566778899');
      final RecordedRequest req = server.requests.single;
      expect(req.method, equals('DELETE'));
      expect(req.path, equals('/api/pin'));
      expect(req.json, equals(<String, dynamic>{
        'pairing_id': 'aabbccddeeff00112233445566778899',
      }));
    });
  });

  group('状态与客户端', () {
    test('getState 组合 config 与 clients/list', () async {
      final SunshineState state = await client.getState();
      expect(state.running, isTrue);
      expect(state.version, equals(FakeSunshine.version));
      expect(state.platform, equals('windows'));
      expect(state.clients, hasLength(1));
      expect(state.clients.single.name, equals('OXF-AN10'));
      expect(state.clients.single.uuid, equals('005373F3-CDD2-4625-B7AE-938B4F47FA57'));
      expect(state.clients.single.enabled, isTrue);
    });

    test('isRunning 在服务可达时为 true（即使密码错误、未设账号）', () async {
      expect(await client.isRunning(), isTrue);
      final SunshineClient wrong =
          SunshineClient(server.baseUrl, 'admin', 'wrong');
      addTearDown(wrong.close);
      expect(await wrong.isRunning(), isTrue);
    });

    test('isRunning 在服务不可达时为 false（不抛网络异常）', () async {
      final String deadUrl = server.baseUrl;
      await server.stop();
      final SunshineClient dead = SunshineClient(deadUrl, 'admin', 'secret');
      addTearDown(dead.close);
      expect(await dead.isRunning(), isFalse);
    });

    test('deleteClient 走 POST /api/clients/unpair（不是 /api/unpair）', () async {
      server.requests.clear();
      await client.deleteClient('005373F3-CDD2-4625-B7AE-938B4F47FA57');
      final RecordedRequest req = server.requests.single;
      expect(req.method, equals('POST'));
      expect(req.path, equals('/api/clients/unpair'));
      expect(req.path, isNot(equals('/api/unpair')));
      expect(req.json, equals(<String, dynamic>{
        'uuid': '005373F3-CDD2-4625-B7AE-938B4F47FA57',
      }));
    });

    test('unpairAll 走 POST /api/clients/unpair-all', () async {
      server.requests.clear();
      await client.unpairAll();
      expect(server.sequence, equals(<String>['POST /api/clients/unpair-all']));
    });
  });

  group('restart', () {
    test('正常空响应不抛异常', () async {
      server.requests.clear();
      await client.restart();
      expect(server.sequence, equals(<String>['POST /api/restart']));
    });

    test('服务端进程立刻断开连接时也视为成功', () async {
      server.destroyOnRestart = true;
      await client.restart();
      expect(server.sequence, equals(<String>['POST /api/restart']));
    });
  });

  group('真实实例的异常响应（对照本机实测）', () {
    test('未设置账号时的 307 重定向识别为尚未初始化，而不是空配置', () async {
      server.redirectToWelcome = true;
      await expectLater(
        client.getConfig(),
        throwsA(
          isA<SunshineNotConfiguredException>().having(
            (SunshineNotConfiguredException e) => e.message,
            'message',
            contains('welcome'),
          ),
        ),
      );
    });

    test('200 但响应体为空时抛异常，不静默当成空配置', () async {
      server.emptyConfigResponse = true;
      await expectLater(
        client.getConfig(),
        throwsA(
          isA<SunshineApiException>().having(
            (SunshineApiException e) => e.message,
            'message',
            contains('空响应'),
          ),
        ),
      );
    });

    test('status 是字符串 \'false\' 时同样按失败处理（本机分支行为）', () async {
      server.pinResult = false;
      server.pinStatusAsString = true;
      await expectLater(
        client.submitPin(
          'aabbccddeeff00112233445566778899',
          '1234',
          'Phone',
        ),
        throwsA(isA<SunshineApiException>()),
      );
    });
  });
}