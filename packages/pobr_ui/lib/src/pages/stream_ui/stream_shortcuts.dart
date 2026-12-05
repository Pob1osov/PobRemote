/// 一个可直接发送到被控端的键盘动作。
class StreamKeyStroke {
  const StreamKeyStroke({
    required this.label,
    required this.keyCode,
    this.modifiers = 0,
  });

  /// UI 上展示的组合键名称。
  final String label;

  /// Windows 虚拟键码。
  final int keyCode;

  /// 修饰键位：1=Shift、2=Ctrl、4=Alt、8=Win。
  final int modifiers;
}

/// UU 远控页「快捷键」Tab 中的 14 个组合键。
///
/// 顺序与真机 v4.49.0 一致；按键值使用 Windows 虚拟键码。
const List<StreamKeyStroke> kStreamShortcutStrokes = <StreamKeyStroke>[
  StreamKeyStroke(label: 'Win+R', keyCode: 0x52, modifiers: 0x08),
  StreamKeyStroke(label: 'Alt+Space', keyCode: 0x20, modifiers: 0x04),
  StreamKeyStroke(label: 'Alt+\\', keyCode: 0xDC, modifiers: 0x04),
  StreamKeyStroke(label: 'Caps Lock', keyCode: 0x14),
  StreamKeyStroke(label: 'Ctrl+C', keyCode: 0x43, modifiers: 0x02),
  StreamKeyStroke(label: 'Ctrl+V', keyCode: 0x56, modifiers: 0x02),
  StreamKeyStroke(label: 'Ctrl+X', keyCode: 0x58, modifiers: 0x02),
  StreamKeyStroke(label: 'Ctrl+A', keyCode: 0x41, modifiers: 0x02),
  StreamKeyStroke(label: 'Ctrl+Z', keyCode: 0x5A, modifiers: 0x02),
  StreamKeyStroke(label: 'Ctrl+S', keyCode: 0x53, modifiers: 0x02),
  StreamKeyStroke(
    label: 'Ctrl+Shift+Esc',
    keyCode: 0x1B,
    modifiers: 0x02 | 0x01,
  ),
  StreamKeyStroke(label: 'Win', keyCode: 0x5B),
  StreamKeyStroke(label: 'Win+D', keyCode: 0x44, modifiers: 0x08),
  StreamKeyStroke(label: 'Win+Tab', keyCode: 0x09, modifiers: 0x08),
  StreamKeyStroke(label: 'Win+L', keyCode: 0x4C, modifiers: 0x08),
];

/// 按组合键名取动作；未知组合返回 null。
StreamKeyStroke? streamShortcutFor(String label) {
  for (final StreamKeyStroke stroke in kStreamShortcutStrokes) {
    if (stroke.label == label) return stroke;
  }
  return null;
}
