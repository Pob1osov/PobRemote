import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// 设置持久化接口：宿主决定把设置写到哪里（桌面 JSON 文件、移动端私有目录）。
///
/// 只保存标量（字符串 / 数字 / 布尔），够放全部客户端设置与本机 Sunshine 门户凭据。
abstract class SettingsPersistence {
  Map<String, Object?> load();

  void save(Map<String, Object?> data);
}

/// 基于 JSON 文件的实现：先写临时文件再 rename，避免写到一半掉电留下半截文件。
class FileSettingsPersistence implements SettingsPersistence {
  FileSettingsPersistence(this.file);

  factory FileSettingsPersistence.inDirectory(
    Directory directory, {
    String fileName = 'preferences.json',
  }) {
    return FileSettingsPersistence(
      File(directory.path + Platform.pathSeparator + fileName),
    );
  }

  /// Windows 上默认写到 `%APPDATA%\\PobR\\preferences.json`，与 devices.json 同目录。
  static FileSettingsPersistence? defaultForDesktop() {
    final Map<String, String> env = Platform.environment;
    final String? appData = env['APPDATA'] ?? env['LOCALAPPDATA'];
    if (appData == null || appData.isEmpty) {
      return null;
    }
    final Directory dir = Directory(
      appData + Platform.pathSeparator + 'PobR',
    );
    return FileSettingsPersistence.inDirectory(dir);
  }

  final File file;

  @override
  Map<String, Object?> load() {
    try {
      if (!file.existsSync()) {
        return <String, Object?>{};
      }
      final Object? decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map) {
        return decoded.map<String, Object?>(
          (Object? key, Object? value) => MapEntry<String, Object?>(
            key.toString(),
            value,
          ),
        );
      }
    } catch (error) {
      debugPrint('读取设置失败（' + file.path + '）：' + error.toString());
    }
    return <String, Object?>{};
  }

  @override
  void save(Map<String, Object?> data) {
    try {
      file.parent.createSync(recursive: true);
      final File tmp = File(file.path + '.tmp');
      tmp.writeAsStringSync(jsonEncode(data), flush: true);
      tmp.renameSync(file.path);
    } catch (error) {
      debugPrint('保存设置失败（' + file.path + '）：' + error.toString());
    }
  }
}

/// 内存实现：测试与不支持文件系统的平台使用。
class MemorySettingsPersistence implements SettingsPersistence {
  MemorySettingsPersistence([Map<String, Object?>? initial])
      : _data = Map<String, Object?>.of(initial ?? <String, Object?>{});

  final Map<String, Object?> _data;

  Map<String, Object?> get data => Map<String, Object?>.unmodifiable(_data);

  @override
  Map<String, Object?> load() => Map<String, Object?>.of(_data);

  @override
  void save(Map<String, Object?> data) {
    _data
      ..clear()
      ..addAll(data);
  }
}