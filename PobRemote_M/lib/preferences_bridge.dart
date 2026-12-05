import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 把「更多工具」的排序等本机偏好落到应用私有目录。
///
/// pobr_ui 只声明 [mobilePreferenceReader] / [mobilePreferenceWriter] 两个注入点，
/// 真实的存储介质由宿主 app 决定：Android 上写在应用支持目录的 prefs/ 下，
/// 每个 key 一个文本文件，内容就是纯文本值（顺序列表用逗号分隔）。
void installLocalPreferences() {
  mobilePreferenceReader = (String key) async {
    final File? file = await _fileFor(key);
    if (file == null || !file.existsSync()) {
      return null;
    }
    try {
      return file.readAsStringSync();
    } catch (error) {
      debugPrint('读取本机偏好失败（' + key + '）：' + error.toString());
      return null;
    }
  };
  mobilePreferenceWriter = (String key, String value) async {
    final File? file = await _fileFor(key);
    if (file == null) {
      return;
    }
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(value, flush: true);
    } catch (error) {
      debugPrint('写入本机偏好失败（' + key + '）：' + error.toString());
    }
  };
}

Future<File?> _fileFor(String key) async {
  try {
    final Directory support = await getApplicationSupportDirectory();
    final Directory prefs = Directory(
      support.path + Platform.pathSeparator + 'prefs',
    );
    return File(
      prefs.path + Platform.pathSeparator + _fileNameFor(key) + '.txt',
    );
  } catch (error) {
    debugPrint('获取偏好目录失败：' + error.toString());
    return null;
  }
}

String _fileNameFor(String key) {
  final StringBuffer buffer = StringBuffer();
  for (final int rune in key.runes) {
    final String char = String.fromCharCode(rune);
    final bool safe =
        (rune >= 0x30 && rune <= 0x39) ||
        (rune >= 0x41 && rune <= 0x5A) ||
        (rune >= 0x61 && rune <= 0x7A) ||
        char == '_' ||
        char == '-' ||
        char == '.';
    buffer.write(safe ? char : '_');
  }
  return buffer.isEmpty ? 'default' : buffer.toString();
}
