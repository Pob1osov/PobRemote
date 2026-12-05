import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_live/pobr_live.dart';

void main() {
  // dispose() 会清掉全局方法通道的处理器，需要 binding 存在。
  TestWidgetsFlutterBinding.ensureInitialized();

  group('resolveCrossDeskLatency', () {
    test('正常的非负延迟四舍五入为整数毫秒', () {
      expect(resolveCrossDeskLatency(4.4, 0), 4);
      expect(resolveCrossDeskLatency(4.6, 0), 5);
      expect(resolveCrossDeskLatency(30, 0), 30);
      expect(resolveCrossDeskLatency(0, 99), 0);
    });

    test('宿主尚无样本时的负值不当作延迟，沿用上一有效值', () {
      expect(resolveCrossDeskLatency(-1, 5), 5);
      expect(resolveCrossDeskLatency(-0.5, 12), 12);
    });

    test('非数值、NaN 与无穷同样视为暂无样本', () {
      expect(resolveCrossDeskLatency(null, 7), 7);
      expect(resolveCrossDeskLatency('8', 7), 7);
      expect(resolveCrossDeskLatency(double.nan, 7), 7);
      expect(resolveCrossDeskLatency(double.infinity, 7), 7);
    });
  });

  group('CrossDeskSession 静音与音频状态', () {
    test('mute 走方法通道并同步 audioEnabled', () async {
      final List<MethodCall> calls = <MethodCall>[];
      final CrossDeskSession session = CrossDeskSession.forTesting(
        _RecordingChannel(calls),
      );
      addTearDown(session.dispose);

      expect(session.audioEnabled.value, isTrue);
      await session.mute(true);
      expect(calls.single.method, 'mute');
      expect(calls.single.arguments, <String, Object?>{'value': true});
      expect(session.audioEnabled.value, isFalse);

      await session.mute(false);
      expect(calls.last.arguments, <String, Object?>{'value': false});
      expect(session.audioEnabled.value, isTrue);
    });

    test('原生事件：码率/解码器更新，负 rtt 沿用上一有效延迟', () async {
      final CrossDeskSession session = CrossDeskSession.forTesting(
        _RecordingChannel(<MethodCall>[]),
      );
      addTearDown(session.dispose);

      Future<void> push(Map<String, Object?> data) => session.debugHandleMethod(
        MethodCall('event', <String, Object?>{'type': 'data', 'data': data}),
      );

      await push(<String, Object?>{
        'rtt': 5,
        'decoder': 'h264',
        'video': <String, Object?>{'inbound': 2500000},
      });
      expect(session.stats.value.latencyMs, 5);
      expect(session.stats.value.bitrateMbps, closeTo(2.5, 1e-9));
      expect(session.stats.value.codec, 'h264');

      // 宿主暂时没有 RTT 样本：不能把 -1 画到 HUD 上。
      await push(<String, Object?>{
        'rtt': -1,
        'decoder': 'h264',
        'video': <String, Object?>{'inbound': 800000},
      });
      expect(session.stats.value.latencyMs, 5);
      expect(session.stats.value.bitrateMbps, closeTo(0.8, 1e-9));
    });

    test('原生事件：audio off 同步到 audioEnabled，videoSize 记录远端分辨率', () async {
      final CrossDeskSession session = CrossDeskSession.forTesting(
        _RecordingChannel(<MethodCall>[]),
      );
      addTearDown(session.dispose);

      await session.debugHandleMethod(
        MethodCall('event', <String, Object?>{
          'type': 'audio',
          'message': 'off',
        }),
      );
      expect(session.audioEnabled.value, isFalse);

      await session.debugHandleMethod(
        MethodCall('event', <String, Object?>{
          'type': 'videoSize',
          'width': 2560,
          'height': 1440,
        }),
      );
      expect(session.videoSize.value?.width, 2560);
      expect(session.videoSize.value?.height, 1440);
      expect(session.status.value, contains('2560×1440'));
    });
  });
}

class _RecordingChannel implements MethodChannel {
  _RecordingChannel(this.calls);

  final List<MethodCall> calls;

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    calls.add(MethodCall(method, arguments));
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未在测试桩中实现');
}
