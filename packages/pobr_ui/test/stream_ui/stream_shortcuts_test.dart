import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_shortcuts.dart';

void main() {
  test('15 个快捷键全部有真实虚拟键码', () {
    expect(kStreamShortcutStrokes, hasLength(15));
    for (final StreamKeyStroke stroke in kStreamShortcutStrokes) {
      expect(stroke.keyCode, greaterThan(0), reason: stroke.label);
      expect(stroke.modifiers, inInclusiveRange(0, 15), reason: stroke.label);
    }
  });

  test('常用组合键的键码与修饰位正确', () {
    final StreamKeyStroke copy = streamShortcutFor('Ctrl+C')!;
    expect(copy.keyCode, 0x43);
    expect(copy.modifiers, 0x02);

    final StreamKeyStroke showDesktop = streamShortcutFor('Win+D')!;
    expect(showDesktop.keyCode, 0x44);
    expect(showDesktop.modifiers, 0x08);

    final StreamKeyStroke taskView = streamShortcutFor('Win+Tab')!;
    expect(taskView.keyCode, 0x09);
    expect(taskView.modifiers, 0x08);
  });

  test('未知组合返回 null，不静默映射到其他键', () {
    expect(streamShortcutFor('Ctrl+Alt+Del'), isNull);
  });
}
