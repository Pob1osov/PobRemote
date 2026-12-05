import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'theme.dart';

/// 客户端设置。
///
/// 传入 [persistence] 后：构造时用已存的值覆盖默认值（显式传参优先），
/// 每个 setter 立即写盘，所以「开启深色模式 → 退出 → 再启动」保持深色。
class PobrSettingsController extends ChangeNotifier {
  PobrSettingsController({
    String? deviceName,
    String? quality,
    int? fps,
    bool? showDisplay,
    bool? audioEnabled,
    bool? darkMode,
    String? language,
    String? sunshineUsername,
    String? sunshinePassword,
    SettingsPersistence? persistence,
  })  : _persistence = persistence,
        _deviceName = deviceName ?? 'PobR 设备',
        _quality = quality ?? '1080p',
        _fps = fps ?? 60,
        _showDisplay = showDisplay ?? true,
        _audioEnabled = audioEnabled ?? true,
        _darkMode = darkMode ?? false,
        _language = language ?? '简体中文',
        _sunshineUsername = sunshineUsername,
        _sunshinePassword = sunshinePassword {
    final Map<String, Object?> stored = persistence?.load() ??
        const <String, Object?>{};
    if (stored.isEmpty) {
      return;
    }
    if (deviceName == null) {
      _deviceName = _string(stored['deviceName']) ?? _deviceName;
    }
    if (quality == null) {
      final String? value = _string(stored['quality']);
      if (value != null && PobrColors.qualityOptions.contains(value)) {
        _quality = value;
      }
    }
    if (fps == null) {
      final int? value = _int(stored['fps']);
      if (value != null && PobrColors.fpsOptions.contains(value)) {
        _fps = value;
      }
    }
    if (showDisplay == null) {
      _showDisplay = _bool(stored['showDisplay']) ?? _showDisplay;
    }
    if (audioEnabled == null) {
      _audioEnabled = _bool(stored['audioEnabled']) ?? _audioEnabled;
    }
    if (darkMode == null) {
      _darkMode = _bool(stored['darkMode']) ?? _darkMode;
    }
    if (language == null) {
      final String? value = _string(stored['language']);
      if (value != null && languages.contains(value)) {
        _language = value;
      }
    }
    if (sunshineUsername == null) {
      _sunshineUsername = _string(stored['sunshineUsername']);
    }
    if (sunshinePassword == null) {
      _sunshinePassword = _string(stored['sunshinePassword']);
    }
  }

  final SettingsPersistence? _persistence;

  String _deviceName;
  String _quality;
  int _fps;
  bool _showDisplay;
  bool _audioEnabled;
  bool _darkMode;
  String _language;
  String? _sunshineUsername;
  String? _sunshinePassword;

  String get deviceName => _deviceName;
  String get quality => _quality;
  int get fps => _fps;
  bool get showDisplay => _showDisplay;
  bool get audioEnabled => _audioEnabled;
  bool get darkMode => _darkMode;
  String get language => _language;
  ThemeMode get themeMode => _darkMode ? ThemeMode.dark : ThemeMode.light;

  /// 本机 Sunshine 门户账号（由宿主在自启 Sunshine 时生成/读取）。
  String? get sunshineUsername => _sunshineUsername;
  String? get sunshinePassword => _sunshinePassword;

  static const List<String> qualities = PobrColors.qualityOptions;
  static const List<int> frameRates = PobrColors.fpsOptions;
  static const List<String> languages = <String>['简体中文', 'English'];

  /// 当前设置序列化后的样子（写入持久化文件的内容）。
  Map<String, Object?> toJson() => <String, Object?>{
        'deviceName': _deviceName,
        'quality': _quality,
        'fps': _fps,
        'showDisplay': _showDisplay,
        'audioEnabled': _audioEnabled,
        'darkMode': _darkMode,
        'language': _language,
        if (_sunshineUsername != null) 'sunshineUsername': _sunshineUsername,
        if (_sunshinePassword != null) 'sunshinePassword': _sunshinePassword,
      };

  void _persist() {
    _persistence?.save(toJson());
  }

  void setDeviceName(String value) {
    if (value == _deviceName) return;
    _deviceName = value;
    _persist();
    notifyListeners();
  }

  void setQuality(String value) {
    if (value == _quality) return;
    _quality = value;
    _persist();
    notifyListeners();
  }

  void setFps(int value) {
    if (value == _fps) return;
    _fps = value;
    _persist();
    notifyListeners();
  }

  void setShowDisplay(bool value) {
    if (value == _showDisplay) return;
    _showDisplay = value;
    _persist();
    notifyListeners();
  }

  void setAudioEnabled(bool value) {
    if (value == _audioEnabled) return;
    _audioEnabled = value;
    _persist();
    notifyListeners();
  }

  void setDarkMode(bool value) {
    if (value == _darkMode) return;
    _darkMode = value;
    _persist();
    notifyListeners();
  }

  void setLanguage(String value) {
    if (value == _language) return;
    _language = value;
    _persist();
    notifyListeners();
  }

  /// 记住本机 Sunshine 门户账号，下次启动自动登录（配对请求才能直接列出）。
  void setSunshineCredentials(String username, String password) {
    if (username == _sunshineUsername && password == _sunshinePassword) {
      return;
    }
    _sunshineUsername = username;
    _sunshinePassword = password;
    _persist();
    notifyListeners();
  }

  static String? _string(Object? value) {
    if (value is String && value.isNotEmpty) return value;
    return null;
  }

  static int? _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  static bool? _bool(Object? value) {
    if (value is bool) return value;
    return null;
  }
}