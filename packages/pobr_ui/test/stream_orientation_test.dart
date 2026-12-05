import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/pobr_ui.dart';

void main() {
  group('G11 按被控端宽高比自动选择', () {
    test('1920x1080 选横屏', () {
      final StreamOrientationDecision d =
          decideStreamOrientation(remotePixels: const Size(1920, 1080));
      expect(d.landscape, isTrue);
      expect(d.source, StreamOrientationSource.aspectRatio);
      expect(d.aspectRatio, closeTo(16 / 9, 1e-9));
      expect(d.description, contains('横屏'));
      expect(d.description, contains('1.78:1'));
    });

    test('2560x1440 选横屏', () {
      expect(decideStreamOrientation(remotePixels: const Size(2560, 1440)).landscape, isTrue);
    });

    test('1080x1920 选竖屏', () {
      final StreamOrientationDecision d =
          decideStreamOrientation(remotePixels: const Size(1080, 1920));
      expect(d.portrait, isTrue);
      expect(d.description, contains('1:1.78'));
    });

    test('720x1280 选竖屏', () {
      expect(decideStreamOrientation(remotePixels: const Size(720, 1280)).portrait, isTrue);
    });

    test('正方形按横屏（阈值 1.0）', () {
      expect(decideStreamOrientation(remotePixels: const Size(1000, 1000)).landscape, isTrue);
    });

    test('分辨率无效时兜底竖屏', () {
      final StreamOrientationDecision empty =
          decideStreamOrientation(remotePixels: Size.zero);
      expect(empty.portrait, isTrue);
      expect(empty.source, StreamOrientationSource.fallback);
      final StreamOrientationDecision nan =
          decideStreamOrientation(remotePixels: const Size(double.nan, 1080));
      expect(nan.portrait, isTrue);
      expect(nan.source, StreamOrientationSource.fallback);
    });
  });

  group('G12 会话内旋转设置优先于比例', () {
    test('横屏被控端 + 用户选竖屏 -> 竖屏', () {
      final StreamOrientationDecision d = decideStreamOrientation(
        remotePixels: const Size(2560, 1440),
        preference: StreamOrientationMode.portrait,
      );
      expect(d.portrait, isTrue);
      expect(d.source, StreamOrientationSource.sessionPreference);
      expect(d.description, contains('沿用本会话的旋转设置'));
    });

    test('竖屏被控端 + 用户选横屏 -> 横屏', () {
      final StreamOrientationDecision d = decideStreamOrientation(
        remotePixels: const Size(1080, 1920),
        preference: StreamOrientationMode.landscape,
      );
      expect(d.landscape, isTrue);
      expect(d.source, StreamOrientationSource.sessionPreference);
    });

    test('preference 为 auto 时仍按比例', () {
      final StreamOrientationDecision d = decideStreamOrientation(
        remotePixels: const Size(1080, 1920),
        preference: StreamOrientationMode.auto,
      );
      expect(d.portrait, isTrue);
      expect(d.source, StreamOrientationSource.aspectRatio);
    });

    test('toggle 在横竖屏之间切换并标记为手动设置', () {
      final StreamOrientationDecision start =
          decideStreamOrientation(remotePixels: const Size(1920, 1080));
      final StreamOrientationDecision flipped = toggleStreamOrientation(start);
      expect(flipped.portrait, isTrue);
      expect(flipped.source, StreamOrientationSource.sessionPreference);
      expect(toggleStreamOrientation(flipped).landscape, isTrue);
    });
  });

  group('StreamOrientationStore 按被控端记忆', () {
    test('保存后重连仍读得到同一设置（G12）', () {
      final StreamOrientationStore store = StreamOrientationStore();
      store.setFor('device-a', StreamOrientationMode.portrait);

      // 模拟重连：同一被控端先用 store 里的设置决定方向
      final StreamOrientationDecision first = decideStreamOrientation(
        remotePixels: const Size(2560, 1440),
        preference: store.settingFor('device-a'),
      );
      final StreamOrientationDecision reconnect = decideStreamOrientation(
        remotePixels: const Size(2560, 1440),
        preference: store.settingFor('device-a'),
      );
      expect(first.portrait, isTrue);
      expect(reconnect.portrait, isTrue);
      expect(reconnect.source, StreamOrientationSource.sessionPreference);
    });

    test('不同被控端互不影响', () {
      final StreamOrientationStore store = StreamOrientationStore();
      store.setFor('device-a', StreamOrientationMode.landscape);
      store.setFor('device-b', StreamOrientationMode.portrait);
      expect(store.settingFor('device-a'), StreamOrientationMode.landscape);
      expect(store.settingFor('device-b'), StreamOrientationMode.portrait);
      expect(store.settingFor('device-c'), isNull);
    });

    test('auto 等于清除；空 id 被忽略', () {
      final StreamOrientationStore store = StreamOrientationStore();
      store.setFor('device-a', StreamOrientationMode.landscape);
      store.setFor('device-a', StreamOrientationMode.auto);
      expect(store.settingFor('device-a'), isNull);
      expect(store.isEmpty, isTrue);
      store.setFor('   ', StreamOrientationMode.portrait);
      expect(store.isEmpty, isTrue);
    });

    test('clear 支持单个与全部', () {
      final StreamOrientationStore store = StreamOrientationStore();
      store.setFor('device-a', StreamOrientationMode.landscape);
      store.setFor('device-b', StreamOrientationMode.portrait);
      expect(store.length, 2);
      store.clear(deviceId: 'device-a');
      expect(store.settingFor('device-a'), isNull);
      expect(store.settingFor('device-b'), StreamOrientationMode.portrait);
      store.clear();
      expect(store.isEmpty, isTrue);
      expect(store.deviceIds, isEmpty);
    });

    test('shares 单例但测试可用独立实例', () {
      expect(StreamOrientationStore.instance, isA<StreamOrientationStore>());
      final StreamOrientationStore store = StreamOrientationStore();
      store.setFor('x', StreamOrientationMode.landscape);
      expect(StreamOrientationStore.instance.settingFor('x'), isNull);
    });
  });
}
