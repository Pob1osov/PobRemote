import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_core/pobr_core.dart';
import 'package:pobr_live/pobr_live.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 创建临时数据目录，测试结束由 tearDown 删除。
Directory createTempDir() {
  final Directory dir = Directory.systemTemp.createTempSync('pobr_live_test');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return dir;
}

void main() {
  group('PIN 生成', () {
    test('始终是 4 位数字', () {
      final math.Random random = math.Random(7);
      final RegExp pattern = RegExp(r'^[1-9][0-9]{3}$');
      for (int i = 0; i < 300; i++) {
        final String pin = LiveServices.generatePin(random: random);
        expect(pin.length, 4, reason: '第 $i 次生成的 PIN 长度不对：$pin');
        expect(pattern.hasMatch(pin), isTrue, reason: '不是 4 位数字：$pin');
        final int value = int.parse(pin);
        expect(value, greaterThanOrEqualTo(1000));
        expect(value, lessThanOrEqualTo(9999));
      }
    });

    test('同一个随机种子生成同一串 PIN', () {
      final math.Random first = math.Random(2026);
      final math.Random second = math.Random(2026);
      for (int i = 0; i < 20; i++) {
        expect(
          LiveServices.generatePin(random: first),
          LiveServices.generatePin(random: second),
        );
      }
    });

    test('POBR_DEBUG_PIN 为 4 位数字时直接采用', () {
      expect(
        LiveServices.debugPinFromEnvironment(<String, String>{
          LiveServices.debugPinEnvironmentKey: '5338',
        }),
        '5338',
      );
      // 前后空格不影响结果。
      expect(
        LiveServices.debugPinFromEnvironment(<String, String>{
          LiveServices.debugPinEnvironmentKey: ' 0123 ',
        }),
        '0123',
      );
    });

    test('POBR_DEBUG_PIN 不是 4 位数字时忽略', () {
      for (final String bad in <String>[
        '533',
        '53381',
        'abcd',
        '',
        '   ',
        '12a4',
      ]) {
        expect(
          LiveServices.debugPinFromEnvironment(<String, String>{
            LiveServices.debugPinEnvironmentKey: bad,
          }),
          isNull,
          reason: '不该接受 $bad',
        );
      }
      expect(LiveServices.debugPinFromEnvironment(<String, String>{}), isNull);
    });
  });

  group('端口换算', () {
    test('47989 对应 47984', () {
      expect(LiveServices.controlPortFor(47989), 47984);
      expect(LiveServices.controlPortFor(48010), 48005);
      expect(LiveServices.controlPortFor(3), 3);
    });
  });

  group('设备列表 JSON 往返', () {
    test('保存后重新读出来内容一致', () async {
      final Directory dir = createTempDir();
      final LiveStore store = LiveStore(rootDirectory: dir);
      const List<PobrDevice> devices = <PobrDevice>[
        PobrDevice(
          id: 'live-192.168.1.20',
          name: '客厅主机',
          host: '192.168.1.20',
          port: 47989,
          online: true,
        ),
        PobrDevice(id: 'live-192.168.1.31', name: '书房主机', host: '192.168.1.31'),
      ];
      await store.saveDevices(devices);

      final LiveStore reopened = LiveStore(rootDirectory: dir);
      final List<PobrDevice> loaded = await reopened.loadDevices();
      expect(loaded.length, 2);
      expect(loaded[0].id, devices[0].id);
      expect(loaded[0].name, devices[0].name);
      expect(loaded[0].host, devices[0].host);
      expect(loaded[0].port, 47989);
      expect(loaded[0].online, isTrue);
      expect(loaded[1].port, 47989);
      expect(loaded[1].online, isFalse);
    });

    test('字段缺失或类型不对时跳过而不是抛异常', () {
      final List<PobrDevice> devices = LiveStore.decodeDevices(
        <String, Object?>{
          'devices': <Object?>[
            'bad',
            <String, Object?>{'id': 'no-host'},
            <String, Object?>{'id': 'ok', 'host': '10.0.0.2', 'port': 'abc'},
            <String, Object?>{'id': 'ok', 'host': '10.0.0.3'},
          ],
        },
      );
      expect(devices.length, 1);
      expect(devices.single.id, 'ok');
      expect(devices.single.port, 47989);
      expect(devices.single.name, '10.0.0.2');
    });

    test('文件损坏时返回空列表', () async {
      final Directory dir = createTempDir();
      final File file = File(
        '${dir.path}${Platform.pathSeparator}${LiveStore.devicesFileName}',
      );
      await file.writeAsString('{ 这不是 JSON');
      final LiveStore store = LiveStore(rootDirectory: dir);
      expect(await store.loadDevices(), isEmpty);
    });
  });

  group('身份持久化', () {
    test('首次生成后复用同一份证书与 uniqueId', () async {
      final Directory dir = createTempDir();
      final LiveStore store = LiveStore(rootDirectory: dir);
      final LiveIdentityRecord first = await store.loadOrCreateIdentity(
        deviceName: '测试设备',
      );
      expect(first.identity.certificatePem, contains('BEGIN CERTIFICATE'));
      expect(first.uniqueId.length, 36);
      expect(first.deviceName, '测试设备');

      final LiveStore reopened = LiveStore(rootDirectory: dir);
      final LiveIdentityRecord second = await reopened.loadOrCreateIdentity();
      expect(second.identity.certificatePem, first.identity.certificatePem);
      expect(second.identity.privateKeyPem, first.identity.privateKeyPem);
      expect(second.uniqueId, first.uniqueId);
      expect(second.deviceName, '测试设备');
    });
  });

  group('Android 等不支持原生串流的平台', () {
    test('connect 给出中文异常且不崩溃', () async {
      final Directory dir = createTempDir();
      final LiveServices services = LiveServices(
        store: LiveStore(rootDirectory: dir),
        nativeStreamingEnabled: false,
      );
      expect(services.supported, isFalse);
      expect(services.frameSource, isNull);
      expect(services.inputSink, isNull);

      await expectLater(
        services.connect('192.168.1.20', 47989, appId: 1),
        throwsA(
          isA<LiveServiceException>().having(
            (LiveServiceException error) => error.message,
            'message',
            contains('不支持原生串流'),
          ),
        ),
      );
      // 失败后依然可以正常断开、读统计，不会留下半初始化状态。
      await services.disconnect();
      final StreamStats stats = await services.stats();
      expect(stats.fps, 0);
    });

    test('loadControlledStatus 返回默认值而不是抛异常', () async {
      final Directory dir = createTempDir();
      final LiveServices services = LiveServices(
        store: LiveStore(rootDirectory: dir),
        nativeStreamingEnabled: false,
      );
      final ControlledStatus status = await services.loadControlledStatus();
      expect(status.port, 47989);
      expect(status.pairedClients, 0);
    });
  });

  group('配对句柄', () {
    test('立即返回 4 位 PIN，cancel 幂等且 completed 不再完成', () async {
      final Directory dir = createTempDir();
      final LiveServices services = LiveServices(
        store: LiveStore(rootDirectory: dir),
        nativeStreamingEnabled: false,
        pinRandom: math.Random(3),
      );
      final PairHandle handle = await services.beginPairing('127.0.0.1', 1);
      expect(handle.pin.length, 4);
      expect(RegExp(r'^[0-9]{4}$').hasMatch(handle.pin), isTrue);

      await handle.cancel();
      await handle.cancel();
      bool completed = false;
      unawaited(
        handle.completed.then((PobrDevice device) {
          completed = true;
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(completed, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(completed, isFalse);
    });

    test('连不上被控端时把中文错误交给 UI，completed 不抛错', () async {
      final Directory dir = createTempDir();
      final List<String> failures = <String>[];
      final LiveServices services = LiveServices(
        store: LiveStore(rootDirectory: dir),
        nativeStreamingEnabled: false,
        onPairingFailed: failures.add,
      );
      final PairHandle handle = await services.beginPairing('127.0.0.1', 1);
      final LivePairHandle live = handle as LivePairHandle;
      final String? reason = await _waitForFailure(live, failures);
      expect(reason, isNotNull);
      expect(reason!, isNotEmpty);
      expect(failures, isNotEmpty);
      expect(failures.single, reason);
      // completed 保持未完成，因此不会有未捕获的异步异常。
      expect(handle.completed, isA<Future<PobrDevice>>());
    });
  });

  group('统计换算', () {
    test('codec 名称按 videoFormat 映射', () {
      expect(codecNameFor(videoFormatH264), 'H264');
      expect(codecNameFor(videoFormatHevc), 'HEVC');
      expect(codecNameFor(videoFormatHevcMain10), 'HEVC');
      expect(codecNameFor(videoFormatAv1), 'AV1');
      expect(codecNameFor(0x9999), 'H264');
    });

    test('配对阶段有中文文案', () {
      for (final PairingStage stage in PairingStage.values) {
        expect(LiveServices.describeStage(stage), isNotEmpty);
      }
    });
  });

  group('串流状态文案', () {
    test('没有画面也没有阶段时报等待画面而不是抛异常', () {
      expect(describeStreamStatus(), '已连接，正在等待画面…');
    });

    test('有阶段时显示阶段文案', () {
      expect(describeStreamStatus(stage: 'RTSP 握手…'), 'RTSP 握手…');
    });

    test('收到画面后显示分辨率', () {
      expect(
        describeStreamStatus(
          hasFrame: true,
          frameWidth: 1280,
          frameHeight: 720,
        ),
        '串流中 1280×720',
      );
      expect(describeStreamStatus(hasFrame: true), '串流中');
    });

    test('会话被终止时提示断开原因', () {
      expect(describeStreamStatus(terminated: '对端关闭了连接'), '串流已断开：对端关闭了连接');
    });

    test('阶段已连上时回落到日志文案', () {
      expect(describeStreamStatus(stage: 'connected', log: '解码器已就绪'), '解码器已就绪');
      expect(describeStreamStatus(stage: 'Connected'), '已连接，正在等待画面…');
    });
  });

  group('串流地址主机名改写', () {
    test('被控端返回 127.0.0.1 时改写成本次连接用的地址', () {
      // 场景：MuMu 模拟器 / NAT 下 Sunshine 用自己看到的源地址拼 sessionUrl0。
      expect(
        LiveServices.rewriteSessionUrlHost(
          'rtsp://127.0.0.1:48010',
          '10.0.2.2',
        ),
        'rtsp://10.0.2.2:48010',
      );
    });

    test('主机名一致时原样返回，Windows 直连行为不变', () {
      expect(
        LiveServices.rewriteSessionUrlHost(
          'rtsp://127.0.0.1:48010',
          '127.0.0.1',
        ),
        'rtsp://127.0.0.1:48010',
      );
    });

    test('保留端口、路径与查询参数', () {
      expect(
        LiveServices.rewriteSessionUrlHost(
          'rtsp://192.168.1.20:48010/stream?x=1',
          '192.168.1.99',
        ),
        'rtsp://192.168.1.99:48010/stream?x=1',
      );
    });

    test('无法解析的地址原样返回', () {
      expect(
        LiveServices.rewriteSessionUrlHost('not-a-url', '127.0.0.1'),
        'not-a-url',
      );
    });
  });
}

/// 轮询等配对失败原因出现。
Future<String?> _waitForFailure(
  LivePairHandle handle,
  List<String> failures,
) async {
  for (int i = 0; i < 100; i++) {
    final String? reason = handle.failure.value;
    if (reason != null && failures.isNotEmpty) return reason;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return handle.failure.value;
}
