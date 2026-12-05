import 'dart:convert';

import 'package:pobr_sunshine/pobr_sunshine.dart';

import 'sunshine_config_schema.dart';

/// 编辑中的 Sunshine 配置草稿。
///
/// POST /api/config 是整体覆盖写，所以草稿必须先把官方默认值填满：
/// 服务端返回里没有的键代表「使用默认值」，如果直接按服务端返回原样回写，
/// 覆盖写会把那些键落成空串（等价于改用默认值），默认值和当前值不一致时就丢配置。
/// 因此这里的顺序是：默认值打底 → 服务端值覆盖 → 未知键进 extra 原样写回。
class SunshineConfigDraft {
  SunshineConfigDraft._(
    this._values,
    this._defaults,
    this._baseline,
    this._extra, {
    this.platform,
    this.version,
  });

  /// 从服务端配置构造草稿。
  factory SunshineConfigDraft.fromConfig(SunshineConfig config) {
    final Map<String, String> defaults = SunshineConfig.defaults().toSunshineMap();
    final Map<String, String> baseline = config.toSunshineMap();
    final Map<String, String> values = <String, String>{}
      ..addAll(defaults)
      ..addAll(baseline);
    return SunshineConfigDraft._(
      values,
      defaults,
      baseline,
      Map<String, String>.of(config.extra),
      platform: config.platform,
      version: config.version,
    );
  }

  /// 当前草稿值（wire 格式，和服务端原文一致）。
  final Map<String, String> _values;

  /// 官方默认值，用于「清空某个键 = 回到默认值」。
  final Map<String, String> _defaults;

  /// 服务端原始值，用于判断某个键是否被改过。
  final Map<String, String> _baseline;

  /// 服务端返回里我们不认识的键，保存时原样写回。
  final Map<String, String> _extra;

  /// 各字段的即时输入错误（键 → 中文提示）。
  final Map<String, String> _fieldErrors = <String, String>{};

  /// 服务端报告的运行平台（只读）。
  final String? platform;

  /// 服务端报告的 Sunshine 版本号（只读）。
  final String? version;

  /// 丢弃修改时递增，输入框据此重建自己的文本控制器。
  int get revision => _revision;
  int _revision = 0;

  /// 服务端返回但界面不认识、需要原样保留的键数量。
  int get preservedExtraCount => _extra.length;

  /// 只读拷贝：需要展示或测试时使用。
  Map<String, String> get preservedExtra => Map<String, String>.unmodifiable(_extra);

  /// 原始值（未设置返回 null）。
  String? valueOf(String key) => _values[key];

  /// 服务端原始值（未设置返回 null）。
  String? baselineOf(String key) => _baseline[key];

  /// 用于输入框显示的文本：小数去掉多余的 .0，其余原样。
  String displayValue(String key) {
    final String? raw = _values[key];
    if (raw == null) return '';
    final SunshineFieldSpec? spec = sunshineFieldByKey(key);
    if (spec != null && spec.kind == SunshineFieldKind.decimal) {
      final double? value = parseDoubleValue(raw);
      if (value != null && value == value.roundToDouble()) {
        return value.toStringAsFixed(0);
      }
    }
    return raw;
  }

  /// 布尔值；未设置时按未启用处理。
  bool boolValue(String key) => parseConfigBool(_values[key]) ?? false;

  /// 当前枚举 wire 值；未设置返回空串。
  String choiceValue(String key) => (_values[key] ?? '').trim();

  /// 字段当前的即时错误（无错误返回 null）。
  String? errorOf(String key) => _fieldErrors[key];

  /// 是否有字段存在输入错误。
  bool get hasFieldErrors => _fieldErrors.isNotEmpty;

  /// 原始（默认值 + 服务端值）对照，用于判断改动。
  Map<String, String> get _original => <String, String>{}
    ..addAll(_defaults)
    ..addAll(_baseline);

  static String _normalize(String? value) => value == null ? '' : value.trim();

  /// 某个键是否被用户改过。
  bool isModified(String key) => _normalize(_values[key]) != _normalize(_original[key]);

  /// 被改动过的键（按 schema 顺序）。
  List<String> get changedKeys => <String>[
        for (final String key in sunshineConfigKeys)
          if (isModified(key)) key,
      ];

  /// 是否有未保存的改动。
  bool get hasChanges => changedKeys.isNotEmpty;

  /// 输入校验：先看字段级即时错误，再交给 SunshineConfig.validate。
  List<String> validate() {
    if (_fieldErrors.isNotEmpty) {
      final List<String> issues = <String>[];
      for (final String key in sunshineConfigKeys) {
        final String? message = _fieldErrors[key];
        if (message != null) issues.add(message);
      }
      for (final String key in _fieldErrors.keys) {
        if (sunshineFieldByKey(key) == null) issues.add(_fieldErrors[key]!);
      }
      return issues;
    }
    return toConfig().validate();
  }

  /// 转成强类型配置对象（已合并 extra，可直接交给 saveConfig）。
  SunshineConfig toConfig() {
    final Map<String, dynamic> map = <String, dynamic>{};
    _values.forEach((String key, String value) {
      if (value.trim().isNotEmpty) map[key] = value;
    });
    _extra.forEach((String key, String value) {
      if (value.trim().isNotEmpty) map.putIfAbsent(key, () => value);
    });
    return SunshineConfig.fromSunshineMap(map);
  }

  /// 丢弃全部改动，回到服务端值。
  void discardChanges() {
    _values
      ..clear()
      ..addAll(_defaults)
      ..addAll(_baseline);
    _fieldErrors.clear();
    _revision++;
  }

  /// 写入原始文本（字符串按原样，数值/列表会做格式检查）。
  void setValue(String key, String? raw) {
    _fieldErrors.remove(key);
    final SunshineFieldSpec? spec = sunshineFieldByKey(key);
    final String text = raw == null ? '' : raw.trim();
    if (text.isEmpty) {
      _values.remove(key);
      return;
    }
    if (spec == null) {
      _values[key] = text;
      return;
    }
    switch (spec.kind) {
      case SunshineFieldKind.integer:
        final int? value = parseIntValue(text);
        if (value == null) {
          _fail(key, '必须是整数，当前为「$text」');
          return;
        }
        _values[key] = value.toString();
        return;
      case SunshineFieldKind.decimal:
        final double? value = parseDoubleValue(text);
        if (value == null) {
          _fail(key, '必须是数字，当前为「$text」');
          return;
        }
        _values[key] = value.toString();
        return;
      case SunshineFieldKind.boolean:
        final bool? value = parseConfigBool(text);
        if (value == null) {
          _fail(key, '必须是 enabled 或 disabled，当前为「$text」');
          return;
        }
        _values[key] = formatConfigBool(value);
        return;
      case SunshineFieldKind.intList:
        final List<int>? values = parseIntList(text);
        if (values == null) {
          _fail(key, '必须是整数列表，例如 ${spec.placeholder ?? '[1,2]'}');
          return;
        }
        if (key == 'keybindings' && values.length.isOdd) {
          _fail(key, '必须是偶数个整数（成对的 from,to），当前有 ${values.length} 个');
          return;
        }
        _values[key] = key == 'keybindings' ? formatHexIntList(values) : formatIntList(values);
        return;
      case SunshineFieldKind.json:
        if (!_isJsonObject(text)) {
          _fail(key, '必须是合法的 JSON 对象');
          return;
        }
        _values[key] = text;
        return;
      case SunshineFieldKind.prepCommands:
        if (!_isJsonList(text)) {
          _fail(key, '必须是合法的命令 JSON 数组');
          return;
        }
        _values[key] = text;
        return;
      case SunshineFieldKind.stringList:
      case SunshineFieldKind.text:
      case SunshineFieldKind.choice:
        _values[key] = text;
        return;
    }
  }

  /// 布尔开关。
  void setBool(String key, bool value) {
    _fieldErrors.remove(key);
    _values[key] = formatConfigBool(value);
  }

  /// 枚举选项。
  void setChoice(String key, String? wire) {
    _fieldErrors.remove(key);
    final String text = wire == null ? '' : wire.trim();
    if (text.isEmpty) {
      _values.remove(key);
      return;
    }
    final SunshineFieldSpec? spec = sunshineFieldByKey(key);
    final bool unchanged = _normalize(_baseline[key]) == text;
    if (spec != null && spec.options.isNotEmpty) {
      final bool known = spec.options.any((ConfigEnum option) => option.wire == text);
      if (!known && !unchanged) {
        _fail(key, '不支持取值 $text（可能来自更新的 Sunshine 版本）');
        return;
      }
    } else if (spec != null && !unchanged && (spec.min != null || spec.max != null)) {
      // 数值型字段（例如 nvenc_preset）没有枚举选项，这里用取值范围兜底。
      final int? number = parseIntValue(text);
      if (number != null && !_inRange(number, spec.min, spec.max)) {
        _fail(key, '必须在 ${spec.min}..${spec.max} 之间，当前为 $number');
        return;
      }
    }
    _values[key] = text;
  }

  /// 可选枚举 wire 值：首项为空串表示「未设置」，末尾追加服务端的未知值。
  List<String> choiceWires(String key) {
    final SunshineFieldSpec? spec = sunshineFieldByKey(key);
    final List<String> wires = <String>[''];
    if (spec != null) {
      for (final ConfigEnum option in spec.options) {
        if (!wires.contains(option.wire)) wires.add(option.wire);
      }
    }
    final String current = choiceValue(key);
    if (current.isNotEmpty && !wires.contains(current)) wires.add(current);
    return wires;
  }

  /// 枚举 wire 值的中文标签。
  String choiceLabel(String key, String wire) {
    if (wire.isEmpty) return '（未设置）';
    final ConfigEnum? option = sunshineFieldByKey(key)?.optionForWire(wire);
    return option == null ? '$wire（未知值）' : option.label;
  }

  /// 全局准备命令列表。
  List<GlobalPrepCmd> prepCommands(String key) {
    final String raw = _values[key] ?? '';
    if (raw.trim().isEmpty) return <GlobalPrepCmd>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <GlobalPrepCmd>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(GlobalPrepCmd.fromJson)
          .toList();
    } on FormatException {
      return <GlobalPrepCmd>[];
    }
  }

  /// 写回全局准备命令列表。
  void setPrepCommands(String key, List<GlobalPrepCmd> commands) {
    _fieldErrors.remove(key);
    if (commands.isEmpty) {
      _values.remove(key);
      return;
    }
    _values[key] = jsonEncode(
      commands.map((GlobalPrepCmd command) => command.toJson()).toList(),
    );
  }

  static bool _inRange(num value, num? min, num? max) {
    if (min != null && value < min) return false;
    if (max != null && value > max) return false;
    return true;
  }

  void _fail(String key, String message) {
    final SunshineFieldSpec? spec = sunshineFieldByKey(key);
    final String label = spec == null ? key : spec.label;
    _fieldErrors[key] = '「$label」$message';
  }

  static bool _isJsonObject(String text) {
    try {
      return jsonDecode(text) is Map;
    } on FormatException {
      return false;
    }
  }

  static bool _isJsonList(String text) {
    try {
      return jsonDecode(text) is List;
    } on FormatException {
      return false;
    }
  }
}
