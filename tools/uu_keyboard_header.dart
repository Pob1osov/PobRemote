/// UU 远程 v4.49.0 的「电脑键盘」页按键定义。
///
/// 数据来源：APK 内 `assets/fullkeyboard/*.json`（`keyRowList[].keyItemList[]`），
/// 逐键保留 `keyCode`（Android KeyEvent 码）、`displayName`、`width`、`startMargin`。
/// 发送时由 [uuWindowsVirtualKey] 把 Android 码换算成 Windows 虚拟键码。
class UuKeySpec {
  const UuKeySpec({
    required this.androidCode,
    required this.label,
    required this.width,
    required this.startMargin,
  });

  /// Android KeyEvent 键码（APK 原值）。
  final int androidCode;

  /// 键帽文字（APK `displayName`，换行已压成空格）。
  final String label;

  /// 相对单位宽度（1.0 = 标准键）。
  final double width;

  /// 相对单位左边距。
  final double startMargin;

  /// 发送用 Windows 虚拟键码；无法映射时为 null。
  int? get virtualKey => uuWindowsVirtualKey(androidCode);
}

class UuKeyRow {
  const UuKeyRow({
    required this.height,
    required this.topMargin,
    required this.keys,
  });

  final double height;
  final double topMargin;
  final List<UuKeySpec> keys;
}

/// Android KeyEvent 键码 → Windows 虚拟键码。
///
/// 映射表取自 APK `assets/key_codes.json` 的键名，再按 Windows VK 表取值；
/// 未能映射的键返回 null，界面会如实提示未映射。
int? uuWindowsVirtualKey(int androidCode) {
  if (androidCode >= 29 && androidCode <= 54) return 0x41 + (androidCode - 29);
  if (androidCode >= 7 && androidCode <= 16) return 0x30 + (androidCode - 7);
  if (androidCode >= 131 && androidCode <= 142) return 0x70 + (androidCode - 131);
  if (androidCode >= 144 && androidCode <= 153) return 0x60 + (androidCode - 144);
  return _uuFixedVirtualKeys[androidCode];
}

const Map<int, int> _uuFixedVirtualKeys = <int, int>{
  111: 0x1B, // Esc
  61: 0x09, // Tab
  62: 0x20, // Space
  66: 0x0D, // Enter
  67: 0x08, // Backspace
  124: 0x2D, // Insert
  112: 0x2E, // Delete
  122: 0x24, // Home
  123: 0x23, // End
  92: 0x21, // PageUp
  93: 0x22, // PageDown
  116: 0x91, // ScrollLock
  120: 0x2C, // PrintScreen
  121: 0x13, // Pause
  113: 0x11, // Left Ctrl
  114: 0x11, // Right Ctrl
  57: 0x12, // Left Alt
  58: 0x12, // Right Alt
  59: 0x10, // Left Shift
  60: 0x10, // Right Shift
  117: 0x5B, // Left Win
  118: 0x5C, // Right Win
  82: 0x5D, // Menu / Apps
  115: 0x14, // Caps Lock
  19: 0x26, // Up
  20: 0x28, // Down
  21: 0x25, // Left
  22: 0x27, // Right
  68: 0xC0, // `
  69: 0xBD, // -
  70: 0xBB, // =
  71: 0xDB, // [
  72: 0xDD, // ]
  73: 0xDC, // \
  74: 0xBA, // ;
  75: 0xDE, // '
  76: 0xBF, // /
  55: 0xBC, // ,
  56: 0xBE, // .
  143: 0x90, // NumLock
  154: 0x6F, // Numpad /
  155: 0x6A, // Numpad *
  156: 0x6D, // Numpad -
  157: 0x6B, // Numpad +
  158: 0x6E, // Numpad .
};

