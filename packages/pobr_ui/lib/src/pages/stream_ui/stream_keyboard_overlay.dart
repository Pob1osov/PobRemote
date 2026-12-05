import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/theme.dart';
import 'package:pobr_ui/src/uu/uu_assets.dart';
import 'package:pobr_ui/src/uu/uu_keyboard_layout.dart';
import 'package:pobr_ui/src/uu/uu_tokens.dart';

/// 键盘浮层的三页：系统输入法 / 常用快捷键 / 电脑键盘。
///
/// 页面结构与配色按原版远控 v4.49.0 键盘浮层重绘（真机
/// E:\POBR\_e2e\uu_rc\18_keyboard.png ~ 20_pckeyboard.png）：
/// 顶部三 Tab（选中项蓝字 + 4px 蓝下划线）+ 右侧圆形关闭钮；
/// 键帽 #3A3A3A / 圆角 10；快捷键卡片 #2D2D2D / 圆角 12。
/// 「电脑键盘」页的键位阵列直接取自 APK `assets/fullkeyboard/*.json`
/// （见 [kUuFullKeyboardMain] / [kUuFullKeyboardFunc] / [kUuFullKeyboardNum]）。
enum StreamKeyboardLayer {
  system('系统键盘'),
  shortcuts('快捷键'),
  hardware('电脑键盘');

  const StreamKeyboardLayer(this.label);

  final String label;

  static StreamKeyboardLayer fromValue(String value) {
    for (final StreamKeyboardLayer layer in values) {
      if (layer.name == value) return layer;
    }
    return StreamKeyboardLayer.system;
  }
}

/// 未映射按键的统一提示文案。
const String kStreamUnavailableNotice = '该键尚未映射';

/// 「电脑键盘」页的三个板块：主键区 / 功能键 / 小键盘。
enum StreamHardwareSection {
  main('主键区'),
  func('功能键'),
  num('小键盘');

  const StreamHardwareSection(this.label);

  final String label;
}

/// 电脑键盘页的键数：主键区 74 + 功能键 13 + 小键盘 14 = 101。
int get kHardwareKeyCount =>
    uuKeyCount(kUuFullKeyboardMain) +
    uuKeyCount(kUuFullKeyboardFunc) +
    uuKeyCount(kUuFullKeyboardNum);

/// 常用快捷键：复制 / 粘贴 / 保存 / 全选 / 任务管理器。
const List<(String, String)> kPresetShortcuts = <(String, String)>[
  ('Ctrl+C', '复制'),
  ('Ctrl+V', '粘贴'),
  ('Ctrl+S', '保存'),
  ('Ctrl+A', '全选'),
  ('Ctrl+Shift+Esc', '任务管理器'),
];

class StreamKeyboardOverlay extends StatefulWidget {
  const StreamKeyboardOverlay({
    super.key,
    this.initialLayer = StreamKeyboardLayer.system,
    this.onClose,
    this.onText,
    this.onKeyTap,
    this.onShortcut,
  });

  final StreamKeyboardLayer initialLayer;
  final VoidCallback? onClose;
  final ValueChanged<String>? onText;
  final void Function(int keyCode, int modifiers)? onKeyTap;
  final ValueChanged<String>? onShortcut;

  @override
  State<StreamKeyboardOverlay> createState() => _StreamKeyboardOverlayState();
}

class _StreamKeyboardOverlayState extends State<StreamKeyboardOverlay> {
  static const int _shift = 0x01;
  static const int _ctrl = 0x02;
  static const int _alt = 0x04;
  static const int _win = 0x08;

  late StreamKeyboardLayer _layer = widget.initialLayer;
  final TextEditingController _ime = TextEditingController();
  final FocusNode _imeFocus = FocusNode(debugLabel: 'pobr-system-ime');
  StreamHardwareSection _section = StreamHardwareSection.main;
  int _modifiers = 0;
  bool _shiftLock = false;
  String? _notice;
  String _lastCommitted = '';

  @override
  void initState() {
    super.initState();
    _ime.addListener(_onImeChanged);
    if (_layer == StreamKeyboardLayer.system) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _imeFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _ime.removeListener(_onImeChanged);
    _ime.dispose();
    _imeFocus.dispose();
    super.dispose();
  }

  void _setLayer(StreamKeyboardLayer layer) {
    if (_layer == layer) return;
    setState(() => _layer = layer);
    if (layer == StreamKeyboardLayer.system) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _imeFocus.requestFocus();
      });
    } else {
      _imeFocus.unfocus();
    }
  }

  void _close() {
    _imeFocus.unfocus();
    widget.onClose?.call();
  }

  void _onImeChanged() {
    final TextEditingValue value = _ime.value;
    // 组字中的拼音不发送，避免远端收到半成品。
    if (value.composing.isValid && !value.composing.isCollapsed) return;
    final String next = value.text;
    if (next == _lastCommitted) return;
    final int common = _commonPrefix(_lastCommitted, next);
    final int deletions = _lastCommitted.length - common;
    if (deletions > 0) {
      for (int i = 0; i < deletions; i++) {
        widget.onKeyTap?.call(0x08, 0);
      }
    }
    final String added = next.substring(common);
    if (added.isNotEmpty) widget.onText?.call(added);
    _lastCommitted = next;
  }

  static int _commonPrefix(String a, String b) {
    final int max = a.length < b.length ? a.length : b.length;
    int index = 0;
    while (index < max && a.codeUnitAt(index) == b.codeUnitAt(index)) {
      index++;
    }
    return index;
  }

  void _sendCharacter(String label) {
    if (_modifiers != 0) {
      final int? code = _virtualCode(label);
      if (code == null) {
        _showNotice('$label 没有可用的 Windows 虚拟键码');
        return;
      }
      widget.onKeyTap?.call(code, _modifiers);
      setState(() {
        _modifiers = 0;
        _shiftLock = false;
      });
      return;
    }
    String text = label;
    if (label.length == 1) {
      text = _shiftLock ? label.toUpperCase() : label.toLowerCase();
    }
    widget.onText?.call(text);
    if (_shiftLock) setState(() => _shiftLock = false);
  }

  void _toggleModifier(int bit) {
    setState(() => _modifiers ^= bit);
  }

  void _showNotice(String message) => setState(() => _notice = message);

  /// 修饰键：只切换锁定态，不直接发送。
  bool _toggleNamedModifier(String label) {
    switch (label) {
      case 'Ctrl':
        _toggleModifier(_ctrl);
        return true;
      case 'Shift':
        _toggleModifier(_shift);
        return true;
      case 'Alt':
        _toggleModifier(_alt);
        return true;
      case 'Win':
        _toggleModifier(_win);
        return true;
      case 'Caps':
        setState(() => _shiftLock = !_shiftLock);
        return true;
    }
    return false;
  }

  /// 按 APK 原版阵列的键定义发送一次按键。
  void _onKey(UuKeySpec key) {
    final String label = key.label;
    if (_toggleNamedModifier(label)) return;
    if (label == 'Fn') {
      _showNotice('Fn 组合键由电脑端键盘固件处理，虚拟键盘不单独发送');
      return;
    }
    final int? code = key.virtualKey;
    if (code == null) {
      _showNotice('$label：$kStreamUnavailableNotice');
      return;
    }
    widget.onKeyTap?.call(code, _modifiers);
    setState(() {
      _modifiers = 0;
      _shiftLock = false;
    });
  }

  static int? _virtualCode(String label) {
    if (label.length == 1) {
      final int unit = label.toUpperCase().codeUnitAt(0);
      if (unit >= 0x41 && unit <= 0x5A) return unit;
      if (unit >= 0x30 && unit <= 0x39) return unit;
      const Map<String, int> punct = <String, int>{
        '-': 0xBD,
        '=': 0xBB,
        '[': 0xDB,
        ']': 0xDD,
        '\\': 0xDC,
        ';': 0xBA,
        "'": 0xDE,
        ',': 0xBC,
        '.': 0xBE,
        '/': 0xBF,
        '`': 0xC0,
      };
      return punct[label];
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Theme(data: PobrTheme.dark, child: _buildSurface(context));
  }

  Widget _buildSurface(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFA1E2226),
        border: Border(top: BorderSide(color: Color(0x1FFFFFFF))),
      ),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: _layerTabs()),
                const SizedBox(width: 8),
                _CloseButton(onTap: _close),
              ],
            ),
            if (_notice != null) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                _notice!,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySmall?.copyWith(
                  color: UuTokens.scrimMuted,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Expanded(
              child: switch (_layer) {
                StreamKeyboardLayer.system => _systemImePage(),
                StreamKeyboardLayer.shortcuts => _shortcutPage(),
                StreamKeyboardLayer.hardware => _hardwarePage(),
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 顶部三 Tab：选中项蓝字 + 4px 蓝下划线（report.md 3.9）。
  Widget _layerTabs() {
    return Row(
      children: <Widget>[
        for (final StreamKeyboardLayer layer in StreamKeyboardLayer.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: layer == _layer,
              label: layer.label,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _setLayer(layer),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: layer == _layer
                            ? UuTokens.scrimTabActive
                            : Colors.transparent,
                        width: 4,
                      ),
                    ),
                  ),
                  child: Text(
                    layer.label,
                    style: context.type.titleMedium?.copyWith(
                      color: layer == _layer
                          ? UuTokens.scrimTabActive
                          : UuTokens.scrimText,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _systemImePage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '调用安卓系统输入法，支持中文联想、纠错与听写；确认后的文字直接发送到电脑。',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.bodySmall?.copyWith(color: UuTokens.scrimMuted),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: UuTokens.scrimShortcut,
              borderRadius: BorderRadius.circular(UuTokens.shortcutRadius),
            ),
            child: TextField(
              key: const ValueKey<String>('stream-system-ime-field'),
              controller: _ime,
              focusNode: _imeFocus,
              autofocus: true,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              keyboardType: TextInputType.multiline,
              style: context.type.titleMedium?.copyWith(
                color: UuTokens.scrimText,
                height: 1.5,
              ),
              cursorColor: UuTokens.scrimTabActive,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: '在这里使用系统输入法输入…',
                hintStyle: context.type.bodyLarge?.copyWith(
                  color: UuTokens.scrimNote,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _shortcutPage() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 680;
        final double cardWidth = wide
            ? (constraints.maxWidth - 24) / 3
            : (constraints.maxWidth - 12) / 2;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '预制常用组合键，点按即发送；不需要先锁定修饰键。',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodySmall?.copyWith(
                    color: UuTokens.scrimMuted,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  for (final (String combo, String name) in kPresetShortcuts)
                    SizedBox(
                      width: cardWidth.clamp(180.0, 300.0),
                      child: _ShortcutCard(
                        combo: combo,
                        label: name,
                        onTap: () => widget.onShortcut?.call(combo),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _hardwarePage() {
    final List<UuKeyRow> rows = switch (_section) {
      StreamHardwareSection.main => kUuFullKeyboardMain,
      StreamHardwareSection.func => kUuFullKeyboardFunc,
      StreamHardwareSection.num => kUuFullKeyboardNum,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            for (final StreamHardwareSection section
                in StreamHardwareSection.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _SectionChip(
                  label: section.label,
                  active: _section == section,
                  onTap: () => setState(() => _section = section),
                ),
              ),
            const Spacer(),
            if (_modifiers != 0)
              Text(
                _modifierLabel(),
                style: context.type.labelMedium?.copyWith(
                  color: UuTokens.scrimTabActive,
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Column(
            key: ValueKey<String>('stream-hardware-keyboard-${_section.name}'),
            children: <Widget>[
              for (final UuKeyRow row in rows)
                Expanded(
                  flex: (row.height * 100).round().clamp(1, 1000),
                  child: Padding(
                    padding: EdgeInsets.only(top: row.topMargin > 0 ? 2 : 0),
                    child: _keyboardRow(row),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _modifierLabel() {
    final List<String> labels = <String>[
      if (_modifiers & _ctrl != 0) 'Ctrl',
      if (_modifiers & _shift != 0) 'Shift',
      if (_modifiers & _alt != 0) 'Alt',
      if (_modifiers & _win != 0) 'Win',
    ];
    return labels.join(' + ');
  }

  /// 按 APK 的 `width` / `startMargin` 相对单位排一行键帽。
  Widget _keyboardRow(UuKeyRow row) {
    return Row(
      children: <Widget>[
        for (final UuKeySpec key in row.keys) ...<Widget>[
          if (key.startMargin > 0)
            Expanded(
              flex: (key.startMargin * 100).round().clamp(1, 10000),
              child: const SizedBox.shrink(),
            ),
          Expanded(
            flex: (key.width * 100).round().clamp(1, 10000),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: _HardwareKey(
                spec: key,
                active: _isActive(key.label),
                compact: row.keys.length > 12,
                onTap: () => _onKey(key),
              ),
            ),
          ),
        ],
      ],
    );
  }

  bool _isActive(String label) {
    if (label == 'Ctrl') return _modifiers & _ctrl != 0;
    if (label == 'Shift') return _modifiers & _shift != 0;
    if (label == 'Alt') return _modifiers & _alt != 0;
    if (label == 'Win') return _modifiers & _win != 0;
    if (label == 'Caps') return _shiftLock;
    return false;
  }
}

/// 右上角圆形关闭钮（report.md 3.9：直径约 40、白描边）。
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '收起键盘',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: UuTokens.scrimMuted, width: 1.4),
          ),
          alignment: Alignment.center,
          child: UuAssetIcon(
            UuAssets.closeGrey,
            size: 18,
            color: UuTokens.scrimText,
          ),
        ),
      ),
    );
  }
}

class _SectionChip extends StatelessWidget {
  const _SectionChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active ? UuTokens.brand : UuTokens.scrimShortcut,
            borderRadius: BorderRadius.circular(UuTokens.keyRadius),
          ),
          child: Text(
            label,
            style: context.type.labelMedium?.copyWith(
              color: UuTokens.scrimText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _HardwareKey extends StatelessWidget {
  const _HardwareKey({
    required this.spec,
    required this.active,
    required this.compact,
    required this.onTap,
  });

  final UuKeySpec spec;
  final bool active;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String label = spec.label;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: active ? UuTokens.brand : UuTokens.scrimKey,
            borderRadius: BorderRadius.circular(UuTokens.keyRadius),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Text(
            label,
            maxLines: 1,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: context.type.labelMedium?.copyWith(
              color: UuTokens.scrimText,
              fontSize: compact ? 10 : 12,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.combo,
    required this.label,
    required this.onTap,
  });

  final String combo;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$combo $label',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: UuTokens.scrimShortcut,
            borderRadius: BorderRadius.circular(UuTokens.shortcutRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                combo,
                style: PobrFonts.mono(
                  context.type.titleMedium ?? const TextStyle(),
                ).copyWith(
                  color: UuTokens.scrimText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: context.type.bodySmall?.copyWith(
                  color: UuTokens.scrimMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
