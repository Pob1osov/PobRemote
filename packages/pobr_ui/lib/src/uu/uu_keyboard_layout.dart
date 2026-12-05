// GENERATED from E:\POBR\_src\uu449\assets\fullkeyboard\*.json (UU v4.49.0 APK).
// Do not hand-edit: regenerate with tools/gen_uu_keyboard.ps1.

/// 原版远控 v4.49.0 的「电脑键盘」页按键定义。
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

const List<UuKeyRow> kUuFullKeyboardMain = <UuKeyRow>[
  UuKeyRow(
    height: 1,
    topMargin: 0,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 111, label: 'Esc', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 131, label: 'F1', width: 1, startMargin: 5.1117),
      UuKeySpec(androidCode: 132, label: 'F2', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 133, label: 'F3', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 134, label: 'F4', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 135, label: 'F5', width: 1, startMargin: 5.1117),
      UuKeySpec(androidCode: 136, label: 'F6', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 137, label: 'F7', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 138, label: 'F8', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 139, label: 'F9', width: 1, startMargin: 5.1117),
      UuKeySpec(androidCode: 140, label: 'F10', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 141, label: 'F11', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 142, label: 'F12', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 68, label: '`', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 8, label: '1', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 9, label: '2', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 10, label: '3', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 11, label: '4', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 12, label: '5', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 13, label: '6', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 14, label: '7', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 15, label: '8', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 16, label: '9', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 7, label: '0', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 69, label: '-', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 70, label: '=', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 67, label: 'Backspace', width: 1.8889, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 61, label: 'Tab', width: 1.5556, startMargin: 0),
      UuKeySpec(androidCode: 45, label: 'Q', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 51, label: 'W', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 33, label: 'E', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 46, label: 'R', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 48, label: 'T', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 53, label: 'Y', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 49, label: 'U', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 37, label: 'I', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 43, label: 'O', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 44, label: 'P', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 71, label: '[', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 72, label: ']', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 73, label: '\\', width: 1.3333, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 115, label: 'Caps', width: 2.1111, startMargin: 0),
      UuKeySpec(androidCode: 29, label: 'A', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 47, label: 'S', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 32, label: 'D', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 34, label: 'F', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 35, label: 'G', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 36, label: 'H', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 38, label: 'J', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 39, label: 'K', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 40, label: 'L', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 74, label: ';', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 75, label: "'", width: 1, startMargin: 1),
      UuKeySpec(androidCode: 66, label: 'Enter', width: 1.9444, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 59, label: 'Shift', width: 2.6111, startMargin: 0),
      UuKeySpec(androidCode: 54, label: 'Z', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 52, label: 'X', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 31, label: 'C', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 50, label: 'V', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 30, label: 'B', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 42, label: 'N', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 41, label: 'M', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 55, label: ',', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 56, label: '.', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 76, label: '/', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 60, label: 'Shift', width: 2.6111, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 113, label: 'Ctrl', width: 1.2222, startMargin: 0),
      UuKeySpec(androidCode: 117, label: 'Win', width: 1.2222, startMargin: 1),
      UuKeySpec(androidCode: 57, label: 'Alt', width: 1.2222, startMargin: 1),
      UuKeySpec(androidCode: 62, label: 'Space', width: 7.38, startMargin: 1),
      UuKeySpec(androidCode: 58, label: 'Alt', width: 1.2222, startMargin: 1),
      UuKeySpec(androidCode: 118, label: 'Win', width: 1.2222, startMargin: 1),
      UuKeySpec(androidCode: 82, label: 'Menu', width: 1.2222, startMargin: 1),
      UuKeySpec(androidCode: 114, label: 'Ctrl', width: 1.2222, startMargin: 1),
    ],
  ),
];

const List<UuKeyRow> kUuFullKeyboardFunc = <UuKeyRow>[
  UuKeyRow(
    height: 1,
    topMargin: 0,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 120, label: 'Prtsc', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 116, label: 'Scroll', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 121, label: 'Pause', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 124, label: 'Ins', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 122, label: 'Home', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 92, label: 'Page Up', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 112, label: 'Delete', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 123, label: 'End', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 93, label: 'Page Down', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 19, label: '↑', width: 1, startMargin: 9.3333),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 21, label: '←', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 20, label: '↓', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 22, label: '→', width: 1, startMargin: 1),
    ],
  ),
];

const List<UuKeyRow> kUuFullKeyboardNum = <UuKeyRow>[
  UuKeyRow(
    height: 1,
    topMargin: 0,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 143, label: 'Num', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 154, label: '/', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 155, label: '*', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 151, label: '7', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 152, label: '8', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 153, label: '9', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 148, label: '4', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 149, label: '5', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 150, label: '6', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 145, label: '1', width: 1, startMargin: 0),
      UuKeySpec(androidCode: 146, label: '2', width: 1, startMargin: 1),
      UuKeySpec(androidCode: 147, label: '3', width: 1, startMargin: 1),
    ],
  ),
  UuKeyRow(
    height: 1,
    topMargin: 1,
    keys: <UuKeySpec>[
      UuKeySpec(androidCode: 144, label: '0', width: 2.1667, startMargin: 0),
      UuKeySpec(androidCode: 158, label: '.', width: 1, startMargin: 1),
    ],
  ),
];

/// 键数统计（测试用）：主键区 / 功能键 / 小键盘。
int uuKeyCount(List<UuKeyRow> rows) =>
    rows.fold<int>(0, (int sum, UuKeyRow row) => sum + row.keys.length);

