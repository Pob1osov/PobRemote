import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart' as pkgffi;

/// 被控端的一块显示器（适配器 + 监视器）在 Windows 上的描述。
///
/// 数据来源：
/// - EnumDisplayDevicesW：适配器名（\\.\DISPLAY1）、监视器设备接口路径
///   （\\?\DISPLAY#VSC1B45#...）、监视器名称（VX24G81-2K）、是否接在桌面上；
/// - EnumDisplaySettingsW：当前分辨率（ENUM_CURRENT_SETTINGS）与刷新率。
class PobrDisplayDescriptor {
  const PobrDisplayDescriptor({
    required this.adapterName,
    required this.monitorDeviceId,
    required this.monitorName,
    required this.adapterDescription,
    required this.width,
    required this.height,
    required this.refreshHz,
    required this.primary,
    required this.attached,
  });

  /// 适配器显示名，形如 \\.\DISPLAY1。
  final String adapterName;

  /// 监视器设备接口路径，形如
  /// \\?\DISPLAY#VSC1B45#5&16ed8452&0&UID4357#{e6f07b5f-...}。
  /// Sunshine 的 output_name GUID 就按这条路径（EDID + 实例 ID）计算。
  final String monitorDeviceId;

  /// 监视器友好名，例如 VX24G81-2K、VDD by MTT。
  final String monitorName;

  /// 显卡名，例如 NVIDIA GeForce RTX 5070。
  final String adapterDescription;

  final int width;
  final int height;
  final int refreshHz;

  /// Windows 当前主显示器（DISPLAY_DEVICE_PRIMARY_DEVICE）。
  final bool primary;

  /// 接在桌面上（DISPLAY_DEVICE_ATTACHED_TO_DESKTOP）。
  final bool attached;

  double get aspectRatio => height <= 0 ? 0 : width / height;

  bool get isLandscape => width > height;

  /// 虚拟显示器启发式：VDD / IDD / Parsec / SpaceDesk 之类的间接显示驱动。
  bool get looksVirtual {
    final String haystack =
        ('$monitorName $monitorDeviceId $adapterDescription').toLowerCase();
    for (final String hint in virtualDisplayHints) {
      if (haystack.contains(hint)) {
        return true;
      }
    }
    return false;
  }

  /// 日志 / 界面用的可读标签。
  String get label {
    final StringBuffer buffer = StringBuffer();
    buffer.write(primary ? '主显示器 ' : '显示器 ');
    buffer.write(adapterName.isEmpty ? '?' : adapterName);
    if (monitorName.isNotEmpty) {
      buffer.write('（$monitorName）');
    }
    if (width > 0 && height > 0) {
      buffer.write(' ${width}x$height');
    }
    if (looksVirtual) {
      buffer.write(' [虚拟]');
    }
    return buffer.toString();
  }

  PobrDisplayDescriptor copyWith({
    int? width,
    int? height,
    int? refreshHz,
    bool? primary,
    bool? attached,
  }) {
    return PobrDisplayDescriptor(
      adapterName: adapterName,
      monitorDeviceId: monitorDeviceId,
      monitorName: monitorName,
      adapterDescription: adapterDescription,
      width: width ?? this.width,
      height: height ?? this.height,
      refreshHz: refreshHz ?? this.refreshHz,
      primary: primary ?? this.primary,
      attached: attached ?? this.attached,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'adapterName': adapterName,
    'monitorDeviceId': monitorDeviceId,
    'monitorName': monitorName,
    'adapterDescription': adapterDescription,
    'width': width,
    'height': height,
    'refreshHz': refreshHz,
    'primary': primary,
    'attached': attached,
  };

  static PobrDisplayDescriptor fromJson(Map<String, Object?> json) {
    int asInt(Object? value) => value is int ? value : 0;
    bool asBool(Object? value) => value == true;
    String asString(Object? value) => value is String ? value : '';
    return PobrDisplayDescriptor(
      adapterName: asString(json['adapterName']),
      monitorDeviceId: asString(json['monitorDeviceId']),
      monitorName: asString(json['monitorName']),
      adapterDescription: asString(json['adapterDescription']),
      width: asInt(json['width']),
      height: asInt(json['height']),
      refreshHz: asInt(json['refreshHz']),
      primary: asBool(json['primary']),
      attached: asBool(json['attached']),
    );
  }

  @override
  String toString() => 'PobrDisplayDescriptor($label)';
}

/// 命中即视为虚拟显示器的关键字（全部小写）。
const List<String> virtualDisplayHints = <String>[
  'vdd',
  'virtual',
  'idd',
  'indirect display',
  'parsec',
  'spacedesk',
  'usbmmidd',
  'meta display',
];

/// Sunshine 的 display_device_prep 取值。
class SunshineDisplayPrep {
  const SunshineDisplayPrep._(this.value);

  final String value;

  static const SunshineDisplayPrep noOperation = SunshineDisplayPrep._(
    'no_operation',
  );
  static const SunshineDisplayPrep ensureActive = SunshineDisplayPrep._(
    'ensure_active',
  );
  static const SunshineDisplayPrep ensurePrimary = SunshineDisplayPrep._(
    'ensure_primary',
  );
  static const SunshineDisplayPrep ensureOnlyDisplay = SunshineDisplayPrep._(
    'ensure_only_display',
  );

  /// 本版固定策略：串流期间只保留这一块显示器，副屏与虚拟屏一律不参与。
  static const SunshineDisplayPrep policy = ensureOnlyDisplay;
}

/// 当前平台是否支持枚举显示器。
bool get displaysSupported => Platform.isWindows;

/// 枚举本机所有显示适配器（含未接桌面的），主显示器排在前面。
///
/// 非 Windows 平台返回空列表；FFI 只在该平台加载。
List<PobrDisplayDescriptor> queryLocalDisplays() {
  if (!displaysSupported) {
    return const <PobrDisplayDescriptor>[];
  }
  final List<PobrDisplayDescriptor> displays = _WindowsDisplayQuery.query();
  displays.sort((PobrDisplayDescriptor a, PobrDisplayDescriptor b) {
    if (a.primary != b.primary) {
      return a.primary ? -1 : 1;
    }
    return a.adapterName.compareTo(b.adapterName);
  });
  return displays;
}

/// 纯函数：在一组显示器里挑出「当前主显示器」，并优先排掉虚拟显示器。
///
/// 规则（与 G9 一致）：
/// 1. 只在接在桌面上的显示器里挑；一个都没有时退回全部；
/// 2. 有 primary 标记的优先，其中非虚拟的再优先；
/// 3. 没有 primary 标记时，取第一个非虚拟的，仍没有就取第一个。
PobrDisplayDescriptor? selectPrimaryDisplay(
  List<PobrDisplayDescriptor> displays,
) {
  if (displays.isEmpty) {
    return null;
  }
  final List<PobrDisplayDescriptor> attached = displays
      .where((PobrDisplayDescriptor d) => d.attached)
      .toList();
  final List<PobrDisplayDescriptor> pool = attached.isNotEmpty
      ? attached
      : displays;
  final List<PobrDisplayDescriptor> primary = pool
      .where((PobrDisplayDescriptor d) => d.primary)
      .toList();
  if (primary.isNotEmpty) {
    final List<PobrDisplayDescriptor> physical = primary
        .where((PobrDisplayDescriptor d) => !d.looksVirtual)
        .toList();
    return physical.isNotEmpty ? physical.first : primary.first;
  }
  final List<PobrDisplayDescriptor> physical = pool
      .where((PobrDisplayDescriptor d) => !d.looksVirtual)
      .toList();
  if (physical.isNotEmpty) {
    return physical.first;
  }
  return pool.first;
}

/// 收集「不该参与串流」的显示器（虚拟屏、非主屏），用于日志与告警。
List<PobrDisplayDescriptor> excludedDisplays(
  List<PobrDisplayDescriptor> displays,
  PobrDisplayDescriptor? primary,
) {
  if (primary == null) {
    return const <PobrDisplayDescriptor>[];
  }
  return displays
      .where(
        (PobrDisplayDescriptor d) =>
            d.monitorDeviceId != primary.monitorDeviceId &&
            (d.looksVirtual || !d.primary),
      )
      .toList();
}

final RegExp _createdDeviceIdPattern = RegExp(
  r'Created device id:\s*(\S+)\s*->\s*\{([0-9a-fA-F\-]{36})\}',
);

/// 把 monitor 设备接口路径规范化，用于跨日志 / FFI 的比较。
String normalizeMonitorDeviceId(String value) {
  return value.trim().replaceAll('/', '\\').toUpperCase();
}

/// 从 Sunshine 日志里解析 "Created device id: <设备路径> -> {GUID}" 行。
///
/// 返回 key 为规范化后的设备路径，value 为带花括号的小写 GUID（即
/// output_name 的原样形态）。同一设备出现多次时以最后一次为准。
Map<String, String> parseSunshineDeviceIds(String logText) {
  final Map<String, String> ids = <String, String>{};
  for (final RegExpMatch match in _createdDeviceIdPattern.allMatches(logText)) {
    final String path = match.group(1) ?? '';
    final String guid = (match.group(2) ?? '').toLowerCase();
    if (path.isEmpty || guid.isEmpty) {
      continue;
    }
    ids[normalizeMonitorDeviceId(path)] = '{$guid}';
  }
  return ids;
}

/// 查某块监视器在 Sunshine 里的 output_name 值；没有记录时返回 null。
String? sunshineDeviceIdFor(
  String monitorDeviceId,
  Map<String, String> deviceIds,
) {
  if (monitorDeviceId.isEmpty) {
    return null;
  }
  return deviceIds[normalizeMonitorDeviceId(monitorDeviceId)];
}

/// 读 Sunshine conf 里的某个 key（忽略大小写，去掉首尾空白）。
String? readSunshineConfValue(String confText, String key) {
  final String wanted = key.toLowerCase();
  for (final String rawLine in confText.split(RegExp(r'\r?\n'))) {
    final String line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) {
      continue;
    }
    final int index = line.indexOf('=');
    if (index <= 0) {
      continue;
    }
    if (line.substring(0, index).trim().toLowerCase() == wanted) {
      return line.substring(index + 1).trim();
    }
  }
  return null;
}

/// 写 Sunshine conf 的某个 key：已有就原位替换（保留其它行与注释），没有就追加。
///
/// 纯函数，返回新的 conf 文本；[value] 传 null 表示删除该行。
String writeSunshineConfValue(String confText, String key, String? value) {
  final String wanted = key.toLowerCase();
  final List<String> lines = confText.split(RegExp(r'\r?\n'));
  final List<String> result = <String>[];
  bool replaced = false;
  for (final String rawLine in lines) {
    final String line = rawLine.trim();
    final int index = line.indexOf('=');
    final bool isKeyLine =
        line.isNotEmpty &&
        !line.startsWith('#') &&
        index > 0 &&
        line.substring(0, index).trim().toLowerCase() == wanted;
    if (isKeyLine) {
      if (value == null) {
        continue;
      }
      if (!replaced) {
        result.add('$key = $value');
        replaced = true;
      }
      continue;
    }
    result.add(rawLine);
  }
  if (!replaced && value != null) {
    while (result.isNotEmpty && result.last.trim().isEmpty) {
      result.removeLast();
    }
    result.add('$key = $value');
  }
  final String joined = result.join('\n');
  return confText.endsWith('\n') ? '$joined\n' : joined;
}

/// Sunshine hostname 里承载「被控端主显示器分辨率」的标记前缀。
///
/// Moonlight 协议里编码分辨率由客户端在 RTSP 握手时声明，`/serverinfo` 与
/// `/launch` 的响应都不带被控端分辨率，所以由被控端把主显示器尺寸写进
/// Sunshine 的 hostname（形如 `POBCOMP-POBR-2560x1440`）；主控端从
/// `/serverinfo` 的 `<hostname>` 解析回来，再用同样的宽高发起 launch，
/// 编码器按该尺寸出帧，帧宽高比才等于被控端桌面比例。
const String sunshineDisplayTagPrefix = '-POBR-';

final RegExp _sunshineDisplayTagPattern = RegExp(r'-POBR-(\d{2,5})x(\d{2,5})$');

/// 生成 hostname 标记，例如 `-POBR-2560x1440`。
String sunshineDisplayHostnameTag(int width, int height) =>
    sunshineDisplayTagPrefix + width.toString() + 'x' + height.toString();

/// 把 [base] 里可能已有的标记去掉后追加新的标记；空名字用 `PobR` 兜底。
String applySunshineHostnameTag(String base, int width, int height) {
  final String head = base
      .trim()
      .replaceAll(_sunshineDisplayTagPattern, '')
      .trim();
  final String safe = head.isEmpty ? 'PobR' : head;
  return safe + sunshineDisplayHostnameTag(width, height);
}

/// 解析 hostname 里的分辨率标记；没有标记或数值明显无效时返回 null。
({int width, int height})? parseSunshineHostnameTag(String hostname) {
  final RegExpMatch? match = _sunshineDisplayTagPattern.firstMatch(
    hostname.trim(),
  );
  if (match == null) {
    return null;
  }
  final int? width = int.tryParse(match.group(1) ?? '');
  final int? height = int.tryParse(match.group(2) ?? '');
  if (width == null || height == null) {
    return null;
  }
  if (width < 240 || height < 240 || width > 16384 || height > 16384) {
    return null;
  }
  return (width: width, height: height);
}

/// Sunshine 显示器策略的计算结果（纯函数产出，便于单测）。
class SunshineDisplayPlan {
  const SunshineDisplayPlan({
    required this.confText,
    required this.changed,
    required this.primary,
    required this.outputName,
    required this.prep,
    required this.notes,
  });

  final String confText;
  final bool changed;
  final PobrDisplayDescriptor? primary;

  /// 选中的 output_name（{guid}）；为空表示还没拿到该显示器的 Sunshine GUID。
  final String? outputName;
  final SunshineDisplayPrep prep;
  final List<String> notes;
}

/// 计算新的 Sunshine conf：display_device_prep=ensure_only_display，
/// 并把 output_name 指向当前主显示器的 Sunshine 设备 GUID。
///
/// Sunshine 的设备 GUID 由「EDID + 实例 ID」生成，只能从它自己的日志
/// （"Created device id: <设备路径> -> {guid}"）里读到，所以这里需要日志文本。
/// 日志里还没有主显示器时，不覆盖原有 output_name，只在 notes 里说明。
SunshineDisplayPlan planSunshineDisplayPolicy({
  required String confText,
  required List<PobrDisplayDescriptor> displays,
  required String sunshineLogText,
}) {
  final List<String> notes = <String>[];
  final PobrDisplayDescriptor? primary = selectPrimaryDisplay(displays);
  final String? outputName = primary == null
      ? null
      : sunshineDeviceIdFor(
          primary.monitorDeviceId,
          parseSunshineDeviceIds(sunshineLogText),
        );

  String text = confText;
  text = writeSunshineConfValue(
    text,
    'display_device_prep',
    SunshineDisplayPrep.policy.value,
  );
  if (outputName != null) {
    text = writeSunshineConfValue(text, 'output_name', outputName);
  }

  if (primary == null) {
    notes.add('没有枚举到任何显示器，保留原有 output_name 不动。');
  } else if (primary.looksVirtual) {
    notes.add('当前主显示器 ${primary.label} 看起来是虚拟显示器，请检查 Windows 显示设置。');
  }
  if (primary != null && outputName == null) {
    notes.add(
      'Sunshine 日志里还没有主显示器 ${primary.monitorDeviceId} 的设备 GUID，本次先只改 display_device_prep，启动后再补 output_name。',
    );
  }
  if (primary != null && outputName != null) {
    notes.add('output_name 指向主显示器 ${primary.label}（$outputName）。');
  }
  for (final PobrDisplayDescriptor display in excludedDisplays(
    displays,
    primary,
  )) {
    notes.add('串流时不使用 ${display.label}。');
  }
  return SunshineDisplayPlan(
    confText: text,
    changed: text != confText,
    primary: primary,
    outputName: outputName,
    prep: SunshineDisplayPrep.policy,
    notes: notes,
  );
}

/// Sunshine 日志审计：串流是否只用了主显示器，有没有踩到已知的坑。
class SunshineLogAudit {
  const SunshineLogAudit({
    required this.deviceIds,
    required this.selectedDevices,
    required this.errors,
    required this.warnings,
    required this.duplicateOutputErrors,
    required this.noDisplaysAfterReenumeration,
    this.prepDisabled = false,
  });

  final Map<String, String> deviceIds;

  /// Sunshine 加入编码源列表的设备（日志里的 source data list 行）。
  final List<String> selectedDevices;
  final List<String> errors;
  final List<String> warnings;
  final int duplicateOutputErrors;
  final int noDisplaysAfterReenumeration;

  /// Sunshine 是否因为不是服务/管理员进程而禁用了显示设备准备能力。
  /// 这种情况下游只能采当前桌面显示器本身，不能由它切换或关闭显示器。
  final bool prepDisabled;

  bool get hasKnownDisplayErrors =>
      duplicateOutputErrors > 0 || noDisplaysAfterReenumeration > 0;

  /// 只用了一块显示器：只选了一个设备，且没有已知错误。
  bool get usesSingleDisplay =>
      selectedDevices.length == 1 && !hasKnownDisplayErrors;

  String get summary {
    final StringBuffer buffer = StringBuffer();
    buffer.write(
      'selected=${selectedDevices.isEmpty ? '无' : selectedDevices.join(',')}',
    );
    buffer.write('，deviceIds=${deviceIds.length}');
    if (errors.isNotEmpty) {
      buffer.write('，errors=${errors.length}');
    }
    if (warnings.isNotEmpty) {
      buffer.write('，warnings=${warnings.length}');
    }
    if (prepDisabled) {
      buffer.write('，displayPrep=disabled');
    }
    return buffer.toString();
  }
}

final RegExp _sourceAddedPattern = RegExp(
  r'Device \{([0-9a-fA-F\-]{36})\} \(active: \d+\) at index \d+ added to the source data list',
);

/// 审计一段 Sunshine 日志（纯函数，便于用真实日志片段做单测）。
///
/// 关注的已知坑（官方新版日志原文）：
/// - DuplicateOutput() test failed
/// - No displays were found after reenumeration
/// - Failed to create display for:
/// - Unable to find display or encoder during startup
/// - Using client-specified display:（客户端指定了显示器，说明被控端没锁住）
SunshineLogAudit auditSunshineLog(String logText) {
  final List<String> errors = <String>[];
  final List<String> warnings = <String>[];
  final List<String> selected = <String>[];
  int duplicateOutput = 0;
  int noDisplays = 0;
  bool prepDisabled = false;
  for (final String rawLine in logText.split(RegExp(r'\r?\n'))) {
    final String line = rawLine.trim();
    if (line.isEmpty) {
      continue;
    }
    if (line.contains('DuplicateOutput() test failed')) {
      duplicateOutput++;
      errors.add(line);
    } else if (line.contains('No displays were found after reenumeration')) {
      noDisplays++;
      errors.add(line);
    } else if (line.contains('Failed to create display for:')) {
      errors.add(line);
    } else if (line.contains(
      'Unable to find display or encoder during startup',
    )) {
      errors.add(line);
    } else if (line.contains('Failed to set display mode(-s) completely')) {
      errors.add(line);
    } else if (line.contains('Using client-specified display:')) {
      warnings.add(line);
    } else if (line.contains('Display device configuration is disabled')) {
      // Sunshine 非服务/非管理员运行时自己禁用了切换显示器的能力。
      prepDisabled = true;
    }
  }
  for (final RegExpMatch match in _sourceAddedPattern.allMatches(logText)) {
    final String guid = '{${(match.group(1) ?? '').toLowerCase()}}';
    if (!selected.contains(guid)) {
      selected.add(guid);
    }
  }
  return SunshineLogAudit(
    deviceIds: parseSunshineDeviceIds(logText),
    selectedDevices: selected,
    errors: errors,
    warnings: warnings,
    duplicateOutputErrors: duplicateOutput,
    noDisplaysAfterReenumeration: noDisplays,
    prepDisabled: prepDisabled,
  );
}

/// 策略执行结果，供启动结果与日志展示。
class SunshineDisplayReport {
  const SunshineDisplayReport({
    required this.supported,
    required this.confPath,
    required this.plan,
    required this.applied,
    this.dryRun = false,
    this.error,
    this.audit,
  });

  final bool supported;
  final String confPath;
  final SunshineDisplayPlan? plan;

  /// 是否真的写入了配置文件；[dryRun] 为 true 时永远为 false。
  final bool applied;

  /// true 表示只读检查（Sunshine 已在运行时用，不改对方的文件）。
  final bool dryRun;
  final String? error;

  /// 附带解析到的日志审计结果（可选）。
  final SunshineLogAudit? audit;

  String get summary {
    if (!supported) {
      return '当前平台不支持显示器枚举，跳过显示策略。';
    }
    final String prefix = dryRun ? '显示策略（只读检查，未写入）：' : '显示策略：';
    final SunshineDisplayPlan? current = plan;
    if (current == null) {
      final String reason = error ?? '未知原因';
      return '$prefix未执行：$reason';
    }
    final String primary = current.primary == null
        ? '未找到主显示器'
        : current.primary!.label;
    final String state = dryRun
        ? (current.changed ? '需要写入但未写' : '配置已符合要求')
        : (current.changed ? '已写入配置' : '配置无需改动');
    return '$prefix$state，display_device_prep=${current.prep.value}，output_name=${current.outputName ?? '保持原值'}，$primary';
  }
}

/// 读日志尾部（日志可能有几十 MB，只取最后一段足够解析设备映射）。
String readTextTail(File file, {int maxBytes = 2 * 1024 * 1024}) {
  if (!file.existsSync()) {
    return '';
  }
  try {
    final int length = file.lengthSync();
    final RandomAccessFile handle = file.openSync(mode: FileMode.read);
    try {
      if (length > maxBytes) {
        handle.setPositionSync(length - maxBytes);
      }
      final List<int> bytes = handle.readSync(maxBytes);
      return utf8.decode(bytes, allowMalformed: true);
    } finally {
      handle.closeSync();
    }
  } catch (error) {
    return '';
  }
}

/// 把显示策略落到 Sunshine 的 config/sunshine.conf 上。
class SunshineDisplayPolicyFile {
  SunshineDisplayPolicyFile({
    required this.executablePath,
    String? configDirectory,
  }) : configDirectory =
           configDirectory ??
           ('${File(executablePath).parent.path}${Platform.pathSeparator}config');

  final String executablePath;
  final String configDirectory;

  File get confFile =>
      File('$configDirectory${Platform.pathSeparator}sunshine.conf');

  File get logFile =>
      File('$configDirectory${Platform.pathSeparator}sunshine.log');

  /// 把主显示器分辨率写进 Sunshine 的显示名（标记形如 `-POBR-2560x1440`），
  /// 让主控端能从 `/serverinfo` 的 `<hostname>` 读回被控端真实画面尺寸。
  ///
  /// `/serverinfo` 的 `<hostname>` 取自 Sunshine 的显示名（配置键
  /// `sunshine_name`），不是 `hostname` 键，所以标记必须写进 `sunshine_name`。
  ///
  /// 只在本应用确实要拉起 Sunshine 时调用；复用用户自己安装的服务时绝不写它的
  /// 配置。返回写入前的显示名基础名，配置不可用时返回 null。
  String? applyHostnameTag({
    required int width,
    required int height,
    String? machineName,
  }) {
    if (!displaysSupported || width <= 0 || height <= 0) {
      return null;
    }
    final File file = confFile;
    if (!file.existsSync()) {
      return null;
    }
    final String text = file.readAsStringSync();
    final String base =
        readSunshineConfValue(text, 'sunshine_name') ??
        readSunshineConfValue(text, 'hostname') ??
        machineName ??
        Platform.localHostname;
    final String next = applySunshineHostnameTag(base, width, height);
    final String updated = writeSunshineConfValue(text, 'sunshine_name', next);
    if (updated != text) {
      file.writeAsStringSync(updated);
    }
    return base;
  }

  /// 执行策略并写回配置（只在内容变化时写，避免无谓改动对方文件）。
  SunshineDisplayReport apply({List<PobrDisplayDescriptor>? displays}) {
    final SunshineDisplayReport report = _evaluate(displays);
    final SunshineDisplayPlan? plan = report.plan;
    if (!report.supported || plan == null) {
      return report;
    }
    try {
      Directory(configDirectory).createSync(recursive: true);
      if (plan.changed) {
        confFile.writeAsStringSync(plan.confText);
      }
      return SunshineDisplayReport(
        supported: true,
        confPath: confFile.path,
        plan: plan,
        applied: plan.changed,
        audit: report.audit,
      );
    } catch (error) {
      return SunshineDisplayReport(
        supported: true,
        confPath: confFile.path,
        plan: plan,
        applied: false,
        error: error.toString(),
        audit: report.audit,
      );
    }
  }

  /// 只读检查：算出应该是什么配置、日志里是否踩了显示器的坑，
  /// 但绝不写盘。用于 Sunshine 已在运行（含用户自己装的服务）的情况。
  SunshineDisplayReport inspect({List<PobrDisplayDescriptor>? displays}) {
    final SunshineDisplayReport report = _evaluate(displays);
    return SunshineDisplayReport(
      supported: report.supported,
      confPath: report.confPath,
      plan: report.plan,
      applied: false,
      dryRun: true,
      error: report.error,
      audit: report.audit,
    );
  }

  SunshineDisplayReport _evaluate(List<PobrDisplayDescriptor>? displays) {
    if (!displaysSupported) {
      return SunshineDisplayReport(
        supported: false,
        confPath: confFile.path,
        plan: null,
        applied: false,
      );
    }
    try {
      final String logText = readTextTail(logFile);
      final String confText = confFile.existsSync()
          ? confFile.readAsStringSync()
          : '';
      final List<PobrDisplayDescriptor> current =
          displays ?? queryLocalDisplays();
      final SunshineDisplayPlan plan = planSunshineDisplayPolicy(
        confText: confText,
        displays: current,
        sunshineLogText: logText,
      );
      return SunshineDisplayReport(
        supported: true,
        confPath: confFile.path,
        plan: plan,
        applied: false,
        audit: auditSunshineLog(logText),
      );
    } catch (error) {
      return SunshineDisplayReport(
        supported: true,
        confPath: confFile.path,
        plan: null,
        applied: false,
        error: error.toString(),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Windows FFI 实现
// ---------------------------------------------------------------------------

typedef _EnumDisplayDevicesNative = Int32 Function(
  Pointer<pkgffi.Utf16> lpDevice,
  Uint32 iDevNum,
  Pointer<_DisplayDeviceW> lpDisplayDevice,
  Uint32 dwFlags,
);
typedef _EnumDisplayDevicesDart = int Function(
  Pointer<pkgffi.Utf16> lpDevice,
  int iDevNum,
  Pointer<_DisplayDeviceW> lpDisplayDevice,
  int dwFlags,
);

typedef _EnumDisplaySettingsNative = Int32 Function(
  Pointer<pkgffi.Utf16> lpszDeviceName,
  Uint32 iModeNum,
  Pointer<_DevModeW> lpDevMode,
);
typedef _EnumDisplaySettingsDart = int Function(
  Pointer<pkgffi.Utf16> lpszDeviceName,
  int iModeNum,
  Pointer<_DevModeW> lpDevMode,
);

const int _eddGetDeviceInterfaceName = 0x00000001;
const int _displayDeviceAttachedToDesktop = 0x00000001;
const int _displayDevicePrimaryDevice = 0x00000004;
const int _enumCurrentSettings = 0xFFFFFFFF;

/// DISPLAY_DEVICEW：cb 4 + DeviceName[32] 64 + DeviceString[128] 256 +
/// StateFlags 4 + DeviceID[128] 256 + DeviceKey[128] 256 = 840 字节。
final class _DisplayDeviceW extends Struct {
  @Uint32()
  external int cb;

  @Array(32)
  external Array<Uint16> deviceName;

  @Array(128)
  external Array<Uint16> deviceString;

  @Uint32()
  external int stateFlags;

  @Array(128)
  external Array<Uint16> deviceId;

  @Array(128)
  external Array<Uint16> deviceKey;
}

/// DEVMODEW 共 220 字节；这里只关心 dmPelsWidth / dmPelsHeight /
/// dmDisplayFrequency，但字段顺序必须完整，否则偏移会错。
final class _DevModeW extends Struct {
  @Array(32)
  external Array<Uint16> dmDeviceName;

  @Uint16()
  external int dmSpecVersion;

  @Uint16()
  external int dmDriverVersion;

  @Uint16()
  external int dmSize;

  @Uint16()
  external int dmDriverExtra;

  @Uint32()
  external int dmFields;

  /// union { 8 个 short 打印字段 | POINTL dmPosition + 2 个 DWORD } 共 16 字节。
  @Array(8)
  external Array<Uint16> dmUnion;

  @Uint16()
  external int dmColor;

  @Uint16()
  external int dmDuplex;

  @Uint16()
  external int dmYResolution;

  @Uint16()
  external int dmTTOption;

  @Uint16()
  external int dmCollate;

  @Array(32)
  external Array<Uint16> dmFormName;

  @Uint16()
  external int dmLogPixels;

  @Uint32()
  external int dmBitsPerPel;

  @Uint32()
  external int dmPelsWidth;

  @Uint32()
  external int dmPelsHeight;

  @Uint32()
  external int dmDisplayFlags;

  @Uint32()
  external int dmDisplayFrequency;

  @Uint32()
  external int dmICMMethod;

  @Uint32()
  external int dmICMIntent;

  @Uint32()
  external int dmMediaType;

  @Uint32()
  external int dmDitherType;

  @Uint32()
  external int dmReserved1;

  @Uint32()
  external int dmReserved2;

  @Uint32()
  external int dmPanningWidth;

  @Uint32()
  external int dmPanningHeight;
}

class _WindowsDisplayQuery {
  static DynamicLibrary? _user32;

  static DynamicLibrary _library() {
    return _user32 ??= DynamicLibrary.open('user32.dll');
  }

  /// 读定宽宽字符数组到第一个 0；[maxLen] 是字段的字符数。
  static String _wideToString(Array<Uint16> chars, int maxLen) {
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < maxLen; i++) {
      final int code = chars[i];
      if (code == 0) {
        break;
      }
      buffer.writeCharCode(code);
    }
    return buffer.toString();
  }

  static List<PobrDisplayDescriptor> query() {
    final DynamicLibrary user32 = _library();
    final _EnumDisplayDevicesDart enumDevices = user32
        .lookupFunction<_EnumDisplayDevicesNative, _EnumDisplayDevicesDart>(
          'EnumDisplayDevicesW',
        );
    final _EnumDisplaySettingsDart enumSettings = user32
        .lookupFunction<_EnumDisplaySettingsNative, _EnumDisplaySettingsDart>(
          'EnumDisplaySettingsW',
        );

    final List<PobrDisplayDescriptor> result = <PobrDisplayDescriptor>[];
    final Pointer<_DisplayDeviceW> device = pkgffi.calloc<_DisplayDeviceW>();
    final Pointer<_DisplayDeviceW> monitor = pkgffi.calloc<_DisplayDeviceW>();
    final Pointer<_DevModeW> mode = pkgffi.calloc<_DevModeW>();
    try {
      for (int index = 0; index < 64; index++) {
        device.ref.cb = sizeOf<_DisplayDeviceW>();
        if (enumDevices(nullptr, index, device, 0) == 0) {
          break;
        }
        final String adapterName = _wideToString(device.ref.deviceName, 32);
        final String adapterDescription = _wideToString(
          device.ref.deviceString,
          128,
        );
        final int adapterFlags = device.ref.stateFlags;
        if (adapterName.isEmpty) {
          continue;
        }
        // 第二层：拿监视器设备接口路径（EDD_GET_DEVICE_INTERFACE_NAME）
        // 与监视器友好名。Sunshine 的 output_name GUID 就按这条路径计算。
        String monitorId = '';
        String monitorName = '';
        final Pointer<pkgffi.Utf16> adapterPtr = adapterName.toNativeUtf16();
        try {
          monitor.ref.cb = sizeOf<_DisplayDeviceW>();
          if (enumDevices(adapterPtr, 0, monitor, _eddGetDeviceInterfaceName) !=
              0) {
            monitorId = _wideToString(monitor.ref.deviceId, 128);
            monitorName = _wideToString(monitor.ref.deviceString, 128);
          }
        } finally {
          pkgffi.calloc.free(adapterPtr);
        }
        int width = 0;
        int height = 0;
        int refreshHz = 0;
        final Pointer<pkgffi.Utf16> modePtr = adapterName.toNativeUtf16();
        try {
          mode.ref.dmSize = sizeOf<_DevModeW>();
          if (enumSettings(modePtr, _enumCurrentSettings, mode) != 0) {
            width = mode.ref.dmPelsWidth;
            height = mode.ref.dmPelsHeight;
            refreshHz = mode.ref.dmDisplayFrequency;
          }
        } finally {
          pkgffi.calloc.free(modePtr);
        }
        result.add(
          PobrDisplayDescriptor(
            adapterName: adapterName,
            monitorDeviceId: monitorId,
            monitorName: monitorName,
            adapterDescription: adapterDescription,
            width: width,
            height: height,
            refreshHz: refreshHz,
            primary: adapterFlags & _displayDevicePrimaryDevice != 0,
            attached: adapterFlags & _displayDeviceAttachedToDesktop != 0,
          ),
        );
      }
    } finally {
      pkgffi.calloc.free(device);
      pkgffi.calloc.free(monitor);
      pkgffi.calloc.free(mode);
    }
    return result;
  }
}
