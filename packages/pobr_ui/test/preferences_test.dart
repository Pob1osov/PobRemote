import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/pobr_ui.dart';

void main() {
  group('设置持久化', () {
    test('写入后由新的控制器读回（模拟重启）', () {
      final Directory dir = Directory.systemTemp.createTempSync('pobr_prefs_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final FileSettingsPersistence store =
          FileSettingsPersistence.inDirectory(dir);
      final PobrSettingsController first = PobrSettingsController(
        persistence: store,
      );
      first.setDarkMode(true);
      first.setQuality('1440p');
      first.setFps(120);
      first.setDeviceName('书房主机');
      first.setAudioEnabled(false);
      first.setSunshineCredentials('pobr', 'secret-pass');

      final PobrSettingsController second = PobrSettingsController(
        persistence: store,
      );
      expect(second.darkMode, isTrue);
      expect(second.quality, '1440p');
      expect(second.fps, 120);
      expect(second.deviceName, '书房主机');
      expect(second.audioEnabled, isFalse);
      expect(second.sunshineUsername, 'pobr');
      expect(second.sunshinePassword, 'secret-pass');
    });

    test('显式参数优先于已保存的值', () {
      final Map<String, Object?> saved = <String, Object?>{
        'darkMode': true,
        'quality': '720p',
        'fps': 120,
      };
      final PobrSettingsController controller = PobrSettingsController(
        darkMode: false,
        quality: '1080p',
        persistence: MemorySettingsPersistence(saved),
      );
      expect(controller.darkMode, isFalse);
      expect(controller.quality, '1080p');
      // 未显式传入的项仍沿用已保存的值。
      expect(controller.fps, 120);
    });

    test('保存文件里的非法值被忽略并回退默认', () {
      final Map<String, Object?> saved = <String, Object?>{
        'quality': '8k 超清',
        'fps': 999,
        'language': 'Klingon',
      };
      final PobrSettingsController controller = PobrSettingsController(
        persistence: MemorySettingsPersistence(saved),
      );
      expect(controller.quality, '1080p');
      expect(controller.fps, 60);
      expect(controller.language, '简体中文');
    });

    test('每次修改都会落盘，且 JSON 可往返', () {
      final MemorySettingsPersistence store = MemorySettingsPersistence();
      final PobrSettingsController controller = PobrSettingsController(
        persistence: store,
      );
      controller.setDarkMode(true);
      expect(store.data['darkMode'], isTrue);
      controller.setShowDisplay(false);
      expect(store.data['showDisplay'], isFalse);
      final PobrSettingsController restored = PobrSettingsController(
        persistence: MemorySettingsPersistence(store.data),
      );
      expect(restored.darkMode, isTrue);
      expect(restored.showDisplay, isFalse);
    });

    test('文件不存在时不报错，返回空设置', () {
      final Directory dir = Directory.systemTemp.createTempSync('pobr_prefs_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final FileSettingsPersistence store =
          FileSettingsPersistence.inDirectory(dir);
      expect(store.load(), isEmpty);
      final PobrSettingsController controller = PobrSettingsController(
        persistence: store,
      );
      expect(controller.darkMode, isFalse);
    });
  });
}