import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pobr_live/pobr_live.dart';
import 'package:pobr_ui/pobr_ui.dart';

import 'peer_bridge.dart';
import 'preferences_bridge.dart';

/// PobR Android 主控入口。
///
/// Android 只允许写应用私有目录，所以先用 path_provider 取到应用支持目录，
/// 再把 `PobR/` 交给 LiveServices 保存证书与设备列表；取不到时退回服务层默认目录，
/// 保证即使目录异常应用也能起来。设置（深色模式、画质、帧率等）存在同一目录的
/// preferences.json，重启后保持。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 手机端默认竖屏；进入串流页后由串流页按被控端比例在横屏/竖屏之间切换（G11）。
  try {
    await SystemChrome.setPreferredOrientations(
      const <DeviceOrientation>[DeviceOrientation.portraitUp],
    );
  } catch (error) {
    debugPrint('锁定竖屏失败：' + error.toString());
  }
  Directory? dataDirectory;
  try {
    final Directory support = await getApplicationSupportDirectory();
    dataDirectory = Directory(
      support.path + Platform.pathSeparator + LiveStore.folderName,
    );
  } catch (error) {
    debugPrint('获取应用私有目录失败，改用默认目录：' + error.toString());
  }
  final FileSettingsPersistence persistence = FileSettingsPersistence.inDirectory(
    dataDirectory ?? Directory.current,
  );
  final PobrSettingsController settings = PobrSettingsController(
    persistence: persistence,
  );
  // 把真实的 PeerClient 接进 UI 的薄适配器（文件传输 / 终端）。
  installPeerBridge();
  // 「更多工具」的排序等本机偏好存到应用私有目录。
  installLocalPreferences();
  runApp(
    PobrMobileApp(
      services: LiveServices(
        dataDirectory: dataDirectory,
        // 让被控端按它自己的桌面分辨率编码，进入串流时按被控端比例选横屏/竖屏。
        followRemoteResolution: true,
      ),
      settings: settings,
    ),
  );
}