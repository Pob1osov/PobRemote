import 'package:material_ui/material_ui.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';

import '../desktop/desktop_lens.dart';
import '../lens/kit/lens_kit.dart';
import '../liquid_glass.dart';
import '../smooth_rrect.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sunshine_config_map.dart';
import 'sunshine_config_schema.dart';

/// 单个 Sunshine 配置键的编辑控件。
///
/// 控件形态由字段类型决定：布尔用开关、枚举用胶囊、数字/文本用输入框、
/// 复杂结构（显示模式重映射、全局准备命令）用专用编辑器。
/// 所有改动都只写进草稿，点保存时才统一提交给服务端。
class SunshineFieldEditor extends StatelessWidget {
  const SunshineFieldEditor({
    super.key,
    required this.spec,
    required this.draft,
    required this.onChanged,
    this.enabled = true,
  });

  /// 字段定义（来自 sunshine_config_schema.dart）。
  final SunshineFieldSpec spec;

  /// 当前草稿。
  final SunshineConfigDraft draft;

  /// 草稿发生变化时通知上层重建。
  final VoidCallback onChanged;

  /// 是否允许编辑（保存中等场景可以临时禁用）。
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    switch (spec.kind) {
      case SunshineFieldKind.boolean:
        return KeyedSubtree(
          key: ValueKey<String>('sunshine-switch-${spec.key}'),
          child: PobrSettingRow(
            title: spec.label,
            subtitle: _subtitleOf(spec),
            trailing: PobrSwitch(
              value: draft.boolValue(spec.key),
              onChanged: enabled
                  ? (bool value) {
                      draft.setBool(spec.key, value);
                      onChanged();
                    }
                  : null,
            ),
          ),
        );
      case SunshineFieldKind.choice:
        final List<String> wires = draft.choiceWires(spec.key);
        final String current = draft.choiceValue(spec.key);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _FieldHeader(spec: spec),
              if (spec.description.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                _FieldDescription(text: _subtitleOf(spec)),
              ],
              const SizedBox(height: 10),
              // 枚举项：选项少（2..6）时用 lens 凹槽透镜（drop-select），
              // 选项多时退回 lens 胶囊（choices），两种都是同一套玻璃材质。
              if (wires.length >= 2 && wires.length <= 6)
                LensDropSelect(
                  label: spec.label,
                  options: <LensDropOption>[
                    for (final String wire in wires)
                      LensDropOption(
                        value: wire,
                        label: draft.choiceLabel(spec.key, wire),
                      ),
                  ],
                  value: current,
                  disabled: !enabled,
                  onChange: (String wire) {
                    if (!enabled) return;
                    draft.setChoice(spec.key, wire);
                    onChanged();
                  },
                  tokens: pobrLensTokens(context),
                )
              else
                LensChoices(
                  label: spec.label,
                  options: <LensChoiceOption>[
                    for (final String wire in wires)
                      LensChoiceOption(
                        value: wire,
                        label: draft.choiceLabel(spec.key, wire),
                      ),
                  ],
                  value: <String>{current},
                  onChange: (Set<String> next) {
                    final String? picked = pobrPickedChoice(next, current);
                    if (!enabled || picked == null) return;
                    draft.setChoice(spec.key, picked);
                    onChanged();
                  },
                  tokens: pobrLensTokens(context),
                ),
              if (draft.errorOf(spec.key) != null) ...<Widget>[
                const SizedBox(height: 6),
                _FieldError(text: draft.errorOf(spec.key)!),
              ],
            ],
          ),
        );
      case SunshineFieldKind.json:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: _SunshineJsonEditor(
            key: ValueKey<String>(
              'sunshine-json-${spec.key}@${_draftToken(draft)}',
            ),
            spec: spec,
            draft: draft,
            onChanged: onChanged,
            enabled: enabled,
          ),
        );
      case SunshineFieldKind.prepCommands:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SunshinePrepCommandsEditor(
            key: ValueKey<String>(
              'sunshine-prep-${spec.key}@${_draftToken(draft)}',
            ),
            field: spec,
            draft: draft,
            onChanged: onChanged,
            enabled: enabled,
          ),
        );
      case SunshineFieldKind.text:
      case SunshineFieldKind.integer:
      case SunshineFieldKind.decimal:
      case SunshineFieldKind.stringList:
      case SunshineFieldKind.intList:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: _SunshineTextEditor(
            key: ValueKey<String>(
              'sunshine-text-${spec.key}@${_draftToken(draft)}',
            ),
            spec: spec,
            draft: draft,
            onChanged: onChanged,
            enabled: enabled,
          ),
        );
    }
  }

  /// 草稿标识：草稿被替换或丢弃修改时，输入框需要重建自己的文本控制器。
  static String _draftToken(SunshineConfigDraft draft) =>
      '${draft.revision}#${identityHashCode(draft)}';

  /// 副标题：说明 + 旧版遗留提示。
  static String _subtitleOf(SunshineFieldSpec spec) {
    final StringBuffer buffer = StringBuffer(spec.description);
    if (spec.deprecated) {
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write('（$sunshineLegacyNotice）');
    }
    final String range = _rangeOf(spec);
    if (range.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(range);
    }
    return buffer.toString();
  }

  /// 数字字段的取值范围提示。
  static String _rangeOf(SunshineFieldSpec spec) {
    if (spec.min == null && spec.max == null) return '';
    final String minText = spec.min == null ? '不限' : spec.min!.toString();
    final String maxText = spec.max == null ? '不限' : spec.max!.toString();
    return '取值范围 $minText 到 $maxText。';
  }
}

/// 字段标题（含旧版遗留角标）。
class _FieldHeader extends StatelessWidget {
  const _FieldHeader({required this.spec});

  final SunshineFieldSpec spec;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          spec.label,
          style: context.type.bodyLarge!.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.2,
            color: palette.text,
          ),
        ),
        if (spec.deprecated)
          const PobrStatusChip(label: sunshineLegacyNotice, color: PobrColors.warning),
      ],
    );
  }
}

/// 字段说明文字。
class _FieldDescription extends StatelessWidget {
  const _FieldDescription({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Text(
      text,
      style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.muted),
    );
  }
}

/// 字段即时错误。
class _FieldError extends StatelessWidget {
  const _FieldError({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Text(
      text,
      style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.danger),
    );
  }
}

/// 单行输入框：数字、文本、列表都走这里，格式检查在草稿里完成。
class _SunshineTextEditor extends StatefulWidget {
  const _SunshineTextEditor({
    super.key,
    required this.spec,
    required this.draft,
    required this.onChanged,
    required this.enabled,
  });

  final SunshineFieldSpec spec;
  final SunshineConfigDraft draft;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<_SunshineTextEditor> createState() => _SunshineTextEditorState();
}

class _SunshineTextEditorState extends State<_SunshineTextEditor> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.draft.displayValue(widget.spec.key));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  TextInputType _keyboardType() {
    switch (widget.spec.kind) {
      case SunshineFieldKind.integer:
        return TextInputType.number;
      case SunshineFieldKind.decimal:
        return const TextInputType.numberWithOptions(decimal: true);
      case SunshineFieldKind.text:
      case SunshineFieldKind.stringList:
      case SunshineFieldKind.intList:
      case SunshineFieldKind.json:
      case SunshineFieldKind.prepCommands:
      case SunshineFieldKind.boolean:
      case SunshineFieldKind.choice:
        return TextInputType.text;
    }
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final String? error = widget.draft.errorOf(widget.spec.key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PobrTextField(
          controller: _controller,
          label: widget.spec.label,
          hint: widget.spec.placeholder,
          errorText: error,
          keyboardType: _keyboardType(),
          fieldKey: ValueKey<String>('sunshine-field-${widget.spec.key}'),
          onChanged: (String value) {
            if (!widget.enabled) return;
            widget.draft.setValue(widget.spec.key, value);
            widget.onChanged();
          },
        ),
        if (widget.spec.description.isNotEmpty && error == null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            SunshineFieldEditor._subtitleOf(widget.spec),
            style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.muted),
          ),
        ],
      ],
    );
  }
}

/// 多行 JSON 输入框：显示模式重映射等结构化键使用。
class _SunshineJsonEditor extends StatefulWidget {
  const _SunshineJsonEditor({
    super.key,
    required this.spec,
    required this.draft,
    required this.onChanged,
    required this.enabled,
  });

  final SunshineFieldSpec spec;
  final SunshineConfigDraft draft;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<_SunshineJsonEditor> createState() => _SunshineJsonEditorState();
}

class _SunshineJsonEditorState extends State<_SunshineJsonEditor> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.draft.displayValue(widget.spec.key));
    _focusNode.addListener(_handleFocus);
  }

  void _handleFocus() {
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocus);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final String? error = widget.draft.errorOf(widget.spec.key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _FieldHeader(spec: widget.spec),
        const SizedBox(height: 8),
        LiquidGlass.flat(
          borderRadius: pobrRadiusMd,
          tint: _focused
              ? Color.alphaBlend(
                  PobrColors.primary.withValues(alpha: 0.10),
                  palette.glassTint,
                )
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: TextField(
            key: ValueKey<String>('sunshine-field-${widget.spec.key}'),
            controller: _controller,
            focusNode: _focusNode,
            enabled: widget.enabled,
            minLines: 3,
            maxLines: 8,
            style: context.type.bodyMedium!.copyWith(height: 1.4, color: palette.text),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              hintText: widget.spec.placeholder,
              hintStyle: context.type.bodyMedium!.copyWith(color: palette.faint),
            ),
            onChanged: (String value) {
              widget.draft.setValue(widget.spec.key, value);
              widget.onChanged();
            },
          ),
        ),
        if (error != null) ...<Widget>[
          const SizedBox(height: 6),
          _FieldError(text: error),
        ] else if (widget.spec.description.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          _FieldDescription(text: SunshineFieldEditor._subtitleOf(widget.spec)),
        ],
      ],
    );
  }
}

/// 全局准备命令编辑器：逐条增删 do / undo / elevated。
class SunshinePrepCommandsEditor extends StatefulWidget {
  const SunshinePrepCommandsEditor({
    super.key,
    required this.field,
    required this.draft,
    required this.onChanged,
    this.enabled = true,
  });

  final SunshineFieldSpec field;
  final SunshineConfigDraft draft;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<SunshinePrepCommandsEditor> createState() =>
      _SunshinePrepCommandsEditorState();
}

class _SunshinePrepCommandsEditorState extends State<SunshinePrepCommandsEditor> {
  final List<_PrepRow> _rows = <_PrepRow>[];
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    _loadFromDraft();
  }

  @override
  void didUpdateWidget(covariant SunshinePrepCommandsEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.draft, widget.draft) ||
        oldWidget.draft.revision != widget.draft.revision) {
      for (final _PrepRow row in _rows) {
        row.dispose();
      }
      _rows.clear();
      _loadFromDraft();
    }
  }

  void _loadFromDraft() {
    for (final GlobalPrepCmd command in widget.draft.prepCommands(widget.field.key)) {
      _rows.add(
        _PrepRow(
          id: _nextId++,
          doCommand: command.doCommand,
          undoCommand: command.undoCommand,
          elevated: command.elevated,
        ),
      );
    }
  }

  /// 把界面上的命令写回草稿。
  void _push() {
    final List<GlobalPrepCmd> commands = <GlobalPrepCmd>[
      for (final _PrepRow row in _rows)
        GlobalPrepCmd(
          doCommand: row.doController.text.trim(),
          undoCommand: row.undoController.text.trim(),
          elevated: row.elevated,
        ),
    ];
    widget.draft.setPrepCommands(widget.field.key, commands);
    widget.onChanged();
  }

  void _addRow() {
    setState(() {
      _rows.add(_PrepRow(id: _nextId++, doCommand: '', undoCommand: '', elevated: false));
    });
  }

  void _removeRow(_PrepRow row) {
    setState(() {
      _rows.remove(row);
    });
    row.dispose();
    _push();
  }

  @override
  void dispose() {
    for (final _PrepRow row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final String? error = widget.draft.errorOf(widget.field.key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _FieldHeader(spec: widget.field),
        const SizedBox(height: 4),
        _FieldDescription(text: SunshineFieldEditor._subtitleOf(widget.field)),
        const SizedBox(height: 10),
        if (_rows.isEmpty)
          Text(
            '还没有准备命令。',
            style: context.type.bodySmall!.copyWith(color: palette.muted),
          )
        else
          for (final _PrepRow row in _rows) _buildRow(context, palette, row),
        if (error != null) ...<Widget>[
          const SizedBox(height: 4),
          _FieldError(text: error),
        ],
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: LensButton(
            label: '添加一条命令',
            icon: LensGlyph.plus,
            onPress: widget.enabled ? _addRow : null,
            tokens: pobrLensTokens(context),
          ),
        ),
      ],
    );
  }

  Widget _buildRow(BuildContext context, PobrPalette palette, _PrepRow row) {
    return Padding(
      key: ValueKey<int>(row.id),
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PobrTextField(
            controller: row.doController,
            label: '开始前执行（do）',
            hint: '命令行，例如 my_tool --enable',
            fieldKey: ValueKey<String>(
              'sunshine-prep-do-${widget.field.key}-${row.id}',
            ),
            onChanged: (String value) {
              if (!widget.enabled) return;
              _push();
            },
          ),
          const SizedBox(height: 10),
          PobrTextField(
            controller: row.undoController,
            label: '结束后撤销（undo，可留空）',
            hint: '命令行，例如 my_tool --disable',
            fieldKey: ValueKey<String>(
              'sunshine-prep-undo-${widget.field.key}-${row.id}',
            ),
            onChanged: (String value) {
              if (!widget.enabled) return;
              _push();
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              PobrSwitch(
                value: row.elevated,
                onChanged: widget.enabled
                    ? (bool value) {
                        setState(() => row.elevated = value);
                        _push();
                      }
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '以管理员权限运行',
                  style: context.type.bodySmall!.copyWith(color: palette.muted),
                ),
              ),
              LensButton(
                label: '删除',
                onPress: widget.enabled ? () => _removeRow(row) : null,
                tokens: pobrLensTokens(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 一条准备命令的编辑状态。
class _PrepRow {
  _PrepRow({
    required this.id,
    required String doCommand,
    required String undoCommand,
    required this.elevated,
  })  : doController = TextEditingController(text: doCommand),
        undoController = TextEditingController(text: undoCommand);

  final int id;
  final TextEditingController doController;
  final TextEditingController undoController;
  bool elevated;

  void dispose() {
    doController.dispose();
    undoController.dispose();
  }
}
