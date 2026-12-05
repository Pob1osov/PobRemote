import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:test/test.dart';

import 'fake_sunshine_server.dart';

void main() {
  late FakeSunshine server;
  late SunshineClient client;

  setUp(() async {
    server = FakeSunshine();
    await server.start();
    client = SunshineClient(server.baseUrl, 'admin', 'secret');
  });

  tearDown(() async {
    client.close();
    await server.stop();
  });

  group('配对端点探测', () {
    test('444（路由未注册、响应体为空）判定为无列表端点，不再抛裸状态码', () async {
      server.pinListStatus = 444;
      final SunshinePinProbeResult probe = await client.probePinEndpoint();
      expect(probe.isSubmitForm, isTrue);
      expect(probe.statusCode, equals(444));
      expect(probe.reason, contains('HTTP 444'));
      expect(probe.reason, contains('没有注册配对请求列表接口'));
      expect(probe.reason, contains('名称 + PIN'));
      expect(probe.reason, isNot(contains('Sunshine 返回错误')));
    });

    test('404/405/501 同样回退到提交表单', () async {
      for (final int code in <int>[404, 405, 501]) {
        server.pinListStatus = code;
        final SunshinePinProbeResult probe = await client.probePinEndpoint();
        expect(probe.isSubmitForm, isTrue, reason: 'HTTP ' + code.toString());
        expect(probe.statusCode, equals(code));
        expect(probe.reason, contains(code.toString()));
      }
    });

    test('200 空响应体回退到提交表单', () async {
      server.pinListEmptyBody = true;
      final SunshinePinProbeResult probe = await client.probePinEndpoint();
      expect(probe.isSubmitForm, isTrue);
      expect(probe.reason, contains('空响应'));
    });

    test('200 返回网页而不是 JSON 时回退到提交表单', () async {
      server.pinListBody = '<html><body>Sunshine</body></html>';
      final SunshinePinProbeResult probe = await client.probePinEndpoint();
      expect(probe.isSubmitForm, isTrue);
      expect(probe.reason, contains('不是 JSON'));
    });

    test('200 返回 pairings 列表时为列表模式', () async {
      server.pairings = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'aabbccddeeff00112233445566778899',
          'name': 'Phone',
          'address': '192.168.1.5',
        },
      ];
      final SunshinePinProbeResult probe = await client.probePinEndpoint();
      expect(probe.isPendingList, isTrue);
      expect(probe.reason, isNull);
      expect(probe.statusCode, isNull);
    });

    test('401 仍是鉴权异常，不伪装成没有列表端点', () async {
      final SunshineClient bad =
          SunshineClient(server.baseUrl, 'admin', 'wrong-password');
      addTearDown(bad.close);
      await expectLater(
        bad.probePinEndpoint(),
        throwsA(isA<SunshineAuthException>()),
      );
    });
  });

  group('按名称 + PIN 提交（精简分支）', () {
    test('POST /api/pin 只带 name + pin，status "true" 视为成功', () async {
      server.pinByNameResult = 'true';
      await client.submitPinByName(' PobRemote ', '1234');
      final RecordedRequest req = server.requests.last;
      expect(req.method, equals('POST'));
      expect(req.path, equals('/api/pin'));
      final Map<String, dynamic> body = req.json!;
      expect(body['name'], equals('PobRemote'));
      expect(body['pin'], equals('1234'));
      expect(body.containsKey('pairing_id'), isFalse);
    });

    test('status "false" 抛“没有匹配的待配对请求”文案，而不是 HTTP 状态错误', () async {
      server.pinByNameResult = 'false';
      await expectLater(
        client.submitPinByName('PobRemote', '9999'),
        throwsA(predicate((Object e) =>
            e is SunshinePinRejectedException &&
            e.message.contains('没有匹配的待配对请求') &&
            e.message.contains('请让主控端重新发起配对'))),
      );
      try {
        await client.submitPinByName('PobRemote', '9999');
        fail('应当抛出异常');
      } on SunshinePinRejectedException catch (e) {
        expect(e.toString(), isNot(contains('Sunshine 返回错误')));
      }
    });

    test('本地先校验 PIN 与设备名长度，不发请求', () async {
      await expectLater(
        client.submitPinByName('PobRemote', '12'),
        throwsA(isA<SunshineValidationException>()),
      );
      await expectLater(
        client.submitPinByName('', '1234'),
        throwsA(isA<SunshineValidationException>()),
      );
      await expectLater(
        client.submitPinByName('a' * 129, '1234'),
        throwsA(isA<SunshineValidationException>()),
      );
      expect(server.requests, isEmpty);
    });

    test('200 但空响应体给出“无法确认”的可读错误', () async {
      server.pinByNameStatus = 200;
      await expectLater(
        client.submitPinByName('PobRemote', '1234'),
        throwsA(predicate((Object e) =>
            e is SunshineApiException && e.message.contains('没有返回结果'))),
      );
    });

    test('400 被翻译成可读原因 + 下一步，而不是裸状态码', () async {
      server.pinByNameStatus = 400;
      try {
        await client.submitPinByName('PobRemote', '1234');
        fail('应当抛出异常');
      } on SunshineApiException catch (e) {
        expect(e.message, contains('HTTP 400'));
        expect(e.message, contains('网页门户'));
        expect(e.message, isNot(contains('Sunshine 返回错误（HTTP 400）')));
      }
    });

    test('444 走到提交路径时同样是可读原因', () async {
      server.pinByNameStatus = 444;
      try {
        await client.submitPinByName('PobRemote', '1234');
        fail('应当抛出异常');
      } on SunshineApiException catch (e) {
        expect(e.message, contains('HTTP 444'));
        expect(e.message, contains('版本差异'));
        expect(e.message, isNot(contains('Sunshine 返回错误（HTTP 444）')));
      }
    });
  });
}
