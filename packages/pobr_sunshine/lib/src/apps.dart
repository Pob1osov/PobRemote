import 'codec.dart';

/// 应用的一条准备/撤销命令（apps.json 里的 `prep-cmd` 元素）。
class SunshinePrepCmd {
  /// 构造一条准备命令。
  SunshinePrepCmd({this.doCommand = '', this.undoCommand = '', this.elevated});

  /// 启动应用前执行的命令（字段 `do`）。
  String doCommand;

  /// 应用退出后执行的撤销命令（字段 `undo`）。
  String undoCommand;

  /// 是否以管理员权限执行（字段 `elevated`）；`null` 表示不写该键。
  bool? elevated;

  /// 从 apps.json 解析，兼容旧格式里字符串形式的 `elevated`。
  factory SunshinePrepCmd.fromJson(Map<String, dynamic> json) => SunshinePrepCmd(
        doCommand: json['do']?.toString() ?? '',
        undoCommand: json['undo']?.toString() ?? '',
        elevated: parseConfigBool(json['elevated']),
      );

  /// 序列化为 apps.json 结构。
  Map<String, dynamic> toJson() => <String, dynamic>{
        'do': doCommand,
        'undo': undoCommand,
        if (elevated != null) 'elevated': elevated,
      };
}

/// 一个 Sunshine 应用（`apps.json` 里 `apps` 数组的元素）。
///
/// 键名与 Sunshine 完全一致（含连字符），见 confighttp.cpp:1240-1261 与
/// `normalize_optional_app_fields`（confighttp.cpp:1215-1232）。
class SunshineApp {
  /// 构造一个应用；[name] 是唯一必填字段。
  SunshineApp({
    this.name = '',
    this.cmd,
    this.output,
    this.excludeGlobalPrepCmd,
    this.elevated,
    this.autoDetach,
    this.waitAll,
    this.exitTimeout,
    this.prepCmd,
    this.detached,
    this.workingDir,
    this.imagePath,
  });

  /// 应用显示名（字段 `name`）。Sunshine 保存时会按 name 排序，因此 name 也用作更新时的身份标识。
  String name;

  /// 要执行的命令（字段 `cmd`）；为空表示这是“桌面”。
  String? cmd;

  /// 命令输出日志文件路径（字段 `output`）。
  String? output;

  /// 是否跳过全局准备命令（字段 `exclude-global-prep-cmd`）。
  bool? excludeGlobalPrepCmd;

  /// 是否以管理员权限启动（字段 `elevated`）。
  bool? elevated;

  /// 客户端断开后是否自动分离进程（字段 `auto-detach`）。
  bool? autoDetach;

  /// 是否等待所有命令结束（字段 `wait-all`）。
  bool? waitAll;

  /// 应用退出后等待多少秒再关闭串流（字段 `exit-timeout`，整数）。
  int? exitTimeout;

  /// 准备/撤销命令列表（字段 `prep-cmd`）。
  List<SunshinePrepCmd>? prepCmd;

  /// 独立启动、不参与等待的命令列表（字段 `detached`）。
  List<String>? detached;

  /// 工作目录（字段 `working-dir`）。
  String? workingDir;

  /// 封面图相对路径（字段 `image-path`），必须指向 apps 目录下的 png。
  String? imagePath;

  /// 未识别的自定义键，原样保留后再写回。
  final Map<String, dynamic> extra = <String, dynamic>{};

  /// name 是否为空（Sunshine 用 name 排序，空名字会导致排序异常）。
  bool get hasValidName => name.trim().isNotEmpty;

  /// 从 apps.json 的单个对象解析。
  factory SunshineApp.fromJson(Map<String, dynamic> json) {
    final SunshineApp app = SunshineApp(
      name: json['name']?.toString() ?? '',
      cmd: json['cmd']?.toString(),
      output: json['output']?.toString(),
      excludeGlobalPrepCmd: parseConfigBool(json['exclude-global-prep-cmd']),
      elevated: parseConfigBool(json['elevated']),
      autoDetach: parseConfigBool(json['auto-detach']),
      waitAll: parseConfigBool(json['wait-all']),
      exitTimeout: parseIntValue(json['exit-timeout']),
      detached: _readStringList(json['detached']),
      workingDir: json['working-dir']?.toString(),
      imagePath: json['image-path']?.toString(),
    );
    final Object? prep = json['prep-cmd'];
    if (prep is List) {
      app.prepCmd = prep
          .whereType<Map<String, dynamic>>()
          .map(SunshinePrepCmd.fromJson)
          .toList();
    }
    const Set<String> known = <String>{
      'name',
      'cmd',
      'output',
      'exclude-global-prep-cmd',
      'elevated',
      'auto-detach',
      'wait-all',
      'exit-timeout',
      'prep-cmd',
      'detached',
      'working-dir',
      'image-path',
      'index',
    };
    json.forEach((String key, dynamic value) {
      if (!known.contains(key) && value != null) app.extra[key] = value;
    });
    return app;
  }

  static List<String>? _readStringList(Object? raw) {
    if (raw is! List) return null;
    return raw.map((dynamic e) => e.toString()).toList();
  }

  /// 序列化为 `POST /api/apps` 的请求体。
  ///
  /// 传 [index] 时写入 `index`：-1 表示新增，其它值表示替换该索引的应用。
  Map<String, dynamic> toJson({int? index}) => <String, dynamic>{
        'name': name,
        if (index != null) 'index': index,
        if (cmd != null && cmd!.isNotEmpty) 'cmd': cmd,
        if (output != null && output!.isNotEmpty) 'output': output,
        if (excludeGlobalPrepCmd != null)
          'exclude-global-prep-cmd': excludeGlobalPrepCmd,
        if (elevated != null) 'elevated': elevated,
        if (autoDetach != null) 'auto-detach': autoDetach,
        if (waitAll != null) 'wait-all': waitAll,
        if (exitTimeout != null) 'exit-timeout': exitTimeout,
        if (prepCmd != null && prepCmd!.isNotEmpty)
          'prep-cmd': prepCmd!.map((SunshinePrepCmd e) => e.toJson()).toList(),
        if (detached != null && detached!.isNotEmpty) 'detached': detached,
        if (workingDir != null && workingDir!.isNotEmpty)
          'working-dir': workingDir,
        if (imagePath != null && imagePath!.trim().isNotEmpty)
          'image-path': imagePath!.trim(),
        ...extra,
      };

  @override
  String toString() => 'SunshineApp(name: ' + name + ')';
}

/// `apps.json` 的完整内容。
///
/// Sunshine 的 `GET /api/apps` 返回整个文件（confighttp.cpp:1084-1135），
/// 顶层除了 `apps` 还有必须原样保留的 `env`。
class SunshineAppsFile {
  /// 构造一份应用清单。
  SunshineAppsFile({Map<String, dynamic>? env, List<SunshineApp>? apps})
      : env = env ?? <String, dynamic>{},
        apps = apps ?? <SunshineApp>[];

  /// 应用级环境变量（字段 `env`），必须原样保留。
  final Map<String, dynamic> env;

  /// 应用列表（字段 `apps`）。
  List<SunshineApp> apps;

  /// 从 `GET /api/apps` 的响应解析。
  factory SunshineAppsFile.fromJson(Map<String, dynamic> json) {
    final List<SunshineApp> list = <SunshineApp>[];
    final Object? apps = json['apps'];
    if (apps is List) {
      for (final Object? item in apps) {
        if (item is Map) {
          list.add(SunshineApp.fromJson(
              item.map((Object? k, Object? v) => MapEntry(k.toString(), v))));
        }
      }
    }
    final Map<String, dynamic> env = <String, dynamic>{};
    final Object? rawEnv = json['env'];
    if (rawEnv is Map) {
      rawEnv.forEach((Object? k, Object? v) => env[k.toString()] = v);
    }
    return SunshineAppsFile(env: env, apps: list);
  }

  /// 序列化为 apps.json 的结构。
  Map<String, dynamic> toJson() => <String, dynamic>{
        'env': env,
        'apps': apps.map((SunshineApp e) => e.toJson()).toList(),
      };
}
