import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:pobr_live/pobr_live.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 本机 Sunshine 的启动结果。
class SunshineStartResult {
  const SunshineStartResult({
    required this.ok,
    required this.alreadyRunning,
    this.executable,
    this.configDirectory,
    this.message = '',
    this.username,
    this.password,
    this.display,
  });

  final bool ok;

  /// true 表示启动前 Sunshine 已经在监听端口，本应用只是复用。
  final bool alreadyRunning;
  final String? executable;
  final String? configDirectory;
  final String message;

  /// 门户账号（本应用创建或从设置里读回），可用于自动登录 47990。
  final String? username;
  final String? password;

  /// G9 显示策略结果：只用当前主显示器，不允许副屏/虚拟屏/关闭主屏参与。
  final SunshineDisplayReport? display;

  bool get hasPortalCredential =>
      username != null && username!.isNotEmpty && password != null;

  /// 被控端是否已经锁定到单一显示器（配置已写入且日志未踩坑）。
  bool get usesSingleDisplay {
    final SunshineDisplayReport? report = display;
    if (report == null) {
      return false;
    }
    if (report.audit != null && report.audit!.hasKnownDisplayErrors) {
      return false;
    }
    final SunshineDisplayPlan? plan = report.plan;
    return plan != null && plan.primary != null;
  }

  @override
  String toString() =>
      'SunshineStartResult(ok: ' +
      ok.toString() +
      ', alreadyRunning: ' +
      alreadyRunning.toString() +
      ', executable: ' +
      executable.toString() +
      ', message: ' +
      message +
      ')';
}

/// 让 Windows 端 PobR 启动即成为可被控端：
/// 未运行则拉起本机 Sunshine；没有任何门户账号时用 Sunshine 自己的
/// --creds 命令创建一套并记住明文，供「添加被控端」页的 PIN 审批自动登录。
///
/// 查找顺序：环境变量 POBR_SUNSHINE_EXE → 应用目录下的 sunshine →
/// C:\Program Files\Sunshine → 开发机上的独立测试实例。
///
/// 注意：门户密码的存储形式由 Sunshine 自己决定（--creds 写入
/// sunshine_state.json 的 username/salt/password），本类不去猜它的哈希算法，
/// 只在真正缺少账号时调用它的 CLI，这样不会和不同分支的 Sunshine 打架。
class SunshineSupervisor {
  SunshineSupervisor({
    this.persistence,
    List<String>? executableCandidates,
    Future<bool> Function()? probe,
    this.controlPort = 47984,
    this.httpPort = 47989,
    this.portalPort = 47990,
    this.startTimeout = const Duration(seconds: 60),
    this.credsTimeout = const Duration(seconds: 30),
  }) : _candidates = executableCandidates ?? defaultCandidates(),
       _probe = probe;

  final SettingsPersistence? persistence;
  final List<String> _candidates;
  final Future<bool> Function()? _probe;
  final int controlPort;
  final int httpPort;
  final int portalPort;
  final Duration startTimeout;
  final Duration credsTimeout;

  SunshineStartResult? _last;
  SunshineStartResult? get lastResult => _last;

  /// 最近一次启动/复用结果，界面可订阅做提示。
  final ValueNotifier<SunshineStartResult?> state =
      ValueNotifier<SunshineStartResult?>(null);

  static List<String> defaultCandidates() {
    final String separator = Platform.pathSeparator;
    final List<String> list = <String>[];
    final String? override = Platform.environment['POBR_SUNSHINE_EXE'];
    if (override != null && override.isNotEmpty) {
      list.add(override);
    }
    try {
      final String appDir = File(Platform.resolvedExecutable).parent.path;
      list.add(appDir + separator + 'sunshine' + separator + 'sunshine.exe');
      list.add(appDir + separator + 'sunshine.exe');
    } catch (error) {
      debugPrint('定位应用目录失败：' + error.toString());
    }
    final String? programFiles = Platform.environment['ProgramFiles'];
    if (programFiles != null && programFiles.isNotEmpty) {
      list.add(
        programFiles + separator + 'Sunshine' + separator + 'Sunshine.exe',
      );
    }
    list.add(r'E:\POBR\_native\sunshine_official\Sunshine\sunshine.exe');
    return list;
  }

  File? findExecutable() {
    for (final String candidate in _candidates) {
      try {
        final File file = File(candidate);
        if (file.existsSync()) {
          return file;
        }
      } catch (error) {
        debugPrint('检查 Sunshine 路径失败（' + candidate + '）：' + error.toString());
      }
    }
    return null;
  }

  Future<bool> isRunning() {
    final Future<bool> Function()? custom = _probe;
    if (custom != null) {
      return custom();
    }
    return _probePorts();
  }

  /// 确保本机 Sunshine 在运行；返回结果里带上门户账号，便于自动登录。
  Future<SunshineStartResult> ensureRunning() async {
    final Map<String, Object?> stored =
        persistence?.load() ?? const <String, Object?>{};
    final String? storedUser = _nonEmpty(stored['sunshineUsername']);
    final String? storedPass = _nonEmpty(stored['sunshinePassword']);

    if (await isRunning()) {
      final File? running = findExecutable();
      final SunshineDisplayReport? display = running == null
          ? null
          : _prepareDisplay(running, write: false);
      final String note = _displayMessage(display, dryRun: true);
      final SunshineStartResult result = SunshineStartResult(
        ok: true,
        alreadyRunning: true,
        executable: running?.path,
        message: 'Sunshine 已在运行，直接复用。' + note,
        username: storedUser,
        password: storedPass,
        display: display,
      );
      _publish(result);
      return result;
    }

    final File? executable = findExecutable();
    if (executable == null) {
      final SunshineStartResult result = SunshineStartResult(
        ok: false,
        alreadyRunning: false,
        message: '没有找到 sunshine.exe，被控端功能不可用。'
            '请安装 Sunshine，或用环境变量 POBR_SUNSHINE_EXE 指定路径。',
      );
      _publish(result);
      return result;
    }

    final Directory configDirectory = Directory(
      executable.parent.path + Platform.pathSeparator + 'config',
    );
    // G9：先把显示策略落盘（只用当前主显示器），再拉起 Sunshine，
    // 否则它会沿用旧配置去准备显示器，出现副屏/虚拟屏或找不到显示器。
    final SunshineDisplayReport? display = _prepareDisplay(
      executable,
      write: true,
    );
    final _PortalOutcome portal = await _ensurePortalAccount(
      executable,
      configDirectory,
      storedUser: storedUser,
      storedPass: storedPass,
    );

    try {
      await Process.start(
        executable.path,
        const <String>[],
        workingDirectory: executable.parent.path,
        mode: ProcessStartMode.detached,
      );
    } catch (error) {
      final SunshineStartResult result = SunshineStartResult(
        ok: false,
        alreadyRunning: false,
        executable: executable.path,
        configDirectory: configDirectory.path,
        message: '启动 Sunshine 失败：' + error.toString(),
      );
      _publish(result);
      return result;
    }

    final bool up = await _waitUntilRunning();
    final String base = up
        ? '已启动本机 Sunshine 被控服务。'
        : 'Sunshine 已拉起，但端口在超时前没有就绪，请查看 Sunshine 日志。';
    // 拉起后再读一次日志，确认它确实只选了一个显示器（没有 DuplicateOutput
    // / 重新枚举后无显示器 / 客户端指定显示器这些坑）。
    final SunshineLogAudit? audit = _auditDisplayLog(executable);
    final SunshineStartResult result = SunshineStartResult(
      ok: up,
      alreadyRunning: false,
      executable: executable.path,
      configDirectory: configDirectory.path,
      message:
          base +
          portal.note +
          _displayMessage(display, dryRun: false) +
          _auditMessage(audit),
      username: portal.credential?.username,
      password: portal.credential?.password,
      display: display,
    );
    _publish(result);
    return result;
  }

  /// 读现状：已有门户账号就复用，没有就让 Sunshine 自己创建一套。
  Future<_PortalOutcome> _ensurePortalAccount(
    File executable,
    Directory configDirectory, {
    String? storedUser,
    String? storedPass,
  }) async {
    final String currentUser = _readStateUsername(configDirectory) ?? '';
    if (currentUser.isNotEmpty) {
      if (storedUser == currentUser && storedPass != null) {
        return _PortalOutcome(_PortalCredential(storedUser!, storedPass));
      }
      debugPrint('Sunshine 已有门户账号（' + currentUser + '），本应用没有保存对应密码。');
      return const _PortalOutcome(
        null,
        note: '门户账号沿用已有账号，请在「设置 → 连接 Sunshine 门户」里填写密码后再用 PIN 审批。',
      );
    }

    final String username = storedUser ?? 'pobr';
    final String password = storedPass ?? _randomToken(12);
    final bool created = await _runCreds(executable, username, password);
    if (!created) {
      return const _PortalOutcome(
        null,
        note: '未能自动创建 Sunshine 门户账号，请在门户里初始化后再用 PIN 审批。',
      );
    }
    _rememberCredential(username, password);
    return _PortalOutcome(
      _PortalCredential(username, password),
      note: '已为本机 Sunshine 创建门户账号 ' + username + '。',
    );
  }

  /// 调用 Sunshine 自己的 --creds，让它按自己的算法写状态文件。
  Future<bool> _runCreds(File executable, String username, String password) async {
    try {
      final ProcessResult result = await Process.run(
        executable.path,
        <String>['--creds', username, password],
        workingDirectory: executable.parent.path,
      ).timeout(credsTimeout);
      if (result.exitCode != 0) {
        debugPrint(
          'sunshine --creds 退出码 ' + result.exitCode.toString() + '：' +
              result.stdout.toString() + result.stderr.toString(),
        );
        return false;
      }
      return _readStateUsername(
            Directory(executable.parent.path + Platform.pathSeparator + 'config'),
          ) ==
          username;
    } on TimeoutException {
      debugPrint('sunshine --creds 超时（' + credsTimeout.inSeconds.toString() + ' 秒）。');
      return false;
    } catch (error) {
      debugPrint('调用 sunshine --creds 失败：' + error.toString());
      return false;
    }
  }

  String? _readStateUsername(Directory configDirectory) {
    final File stateFile = File(
      configDirectory.path + Platform.pathSeparator + 'sunshine_state.json',
    );
    if (!stateFile.existsSync()) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(stateFile.readAsStringSync());
      if (decoded is Map) {
        return _nonEmpty(decoded['username']);
      }
    } catch (error) {
      debugPrint('读取 sunshine_state.json 失败：' + error.toString());
    }
    return null;
  }

  void _rememberCredential(String username, String password) {
    final SettingsPersistence? store = persistence;
    if (store == null) {
      return;
    }
    final Map<String, Object?> data = store.load();
    data['sunshineUsername'] = username;
    data['sunshinePassword'] = password;
    store.save(data);
  }

  /// G9：显示策略。真的由本应用拉起 Sunshine 时才写配置；复用已在运行
  /// 的服务（可能是用户自己装的）时只读检查，绝不改动它的文件。
  SunshineDisplayReport? _prepareDisplay(
    File executable, {
    required bool write,
  }) {
    try {
      final SunshineDisplayPolicyFile policy = SunshineDisplayPolicyFile(
        executablePath: executable.path,
      );
      final SunshineDisplayReport report = write
          ? policy.apply()
          : policy.inspect();
      debugPrint('[sunshine] display ${report.summary}');
      final SunshineDisplayPlan? plan = report.plan;
      if (plan != null) {
        for (final String note in plan.notes) {
          debugPrint('[sunshine] display note: $note');
        }
      }
      // 主显示器尺寸顺带写进 hostname：主控端从 /serverinfo 读回后用它
      // 发起 launch，编码器才会按被控端桌面尺寸出帧（帧比例才正确）。
      if (write && plan != null && plan.primary != null) {
        _writeHostnameTag(policy, plan.primary!);
      }
      return report;
    } catch (error) {
      debugPrint('[sunshine] display failed: $error');
      return null;
    }
  }

  /// 把主显示器分辨率写进 Sunshine 的 hostname（形如 `<主机名>-POBR-2560x1440`）。
  void _writeHostnameTag(
    SunshineDisplayPolicyFile policy,
    PobrDisplayDescriptor primary,
  ) {
    try {
      final String? base = policy.applyHostnameTag(
        width: primary.width,
        height: primary.height,
      );
      final String tag = sunshineDisplayHostnameTag(
        primary.width,
        primary.height,
      );
      debugPrint(
        '[sunshine] hostname tag ' +
            tag +
            ' 已写入（原 hostname: ' +
            (base ?? '未知') +
            '）',
      );
    } catch (error) {
      debugPrint('[sunshine] hostname tag failed: $error');
    }
  }

  /// 读日志确认只用一个显示器，并把已知的坑翻译成一句提示。
  SunshineLogAudit? _auditDisplayLog(File executable) {
    try {
      final SunshineDisplayPolicyFile policy = SunshineDisplayPolicyFile(
        executablePath: executable.path,
      );
      final SunshineLogAudit audit = auditSunshineLog(
        readTextTail(policy.logFile),
      );
      debugPrint('[sunshine] display audit ${audit.summary}');
      return audit;
    } catch (error) {
      debugPrint('[sunshine] display audit failed: $error');
      return null;
    }
  }

  String _displayMessage(
    SunshineDisplayReport? report, {
    required bool dryRun,
  }) {
    if (report == null) {
      return '（显示器信息不可用，未检查显示策略）';
    }
    final SunshineDisplayPlan? plan = report.plan;
    if (!report.supported || plan == null) {
      return '（${report.summary}）';
    }
    final String target = plan.primary == null
        ? '（未找到主显示器）'
        : '（${plan.primary!.label}）';
    if (dryRun) {
      return plan.changed
          ? '（显示配置不是「只用主显示器」，重启 Sunshine 后生效）$target'
          : '（显示器已锁定主显示器）$target';
    }
    return plan.changed ? '（显示配置已写入）$target' : '（显示配置无需改动）$target';
  }

  String _auditMessage(SunshineLogAudit? audit) {
    if (audit == null) {
      return '';
    }
    final List<String> parts = <String>[];
    if (audit.hasKnownDisplayErrors) {
      parts.add('串流显示有错误：' + audit.errors.first);
    } else if (audit.usesSingleDisplay) {
      parts.add('日志确认只使用一个显示器');
    }
    if (audit.prepDisabled) {
      parts.add('Sunshine 未以服务方式运行，切换/关闭显示器被系统禁用，本版只采当前桌面显示器');
    }
    if (parts.isEmpty) {
      return '';
    }
    return '；' + parts.join('；');
  }

  Future<bool> _waitUntilRunning() async {
    final DateTime deadline = DateTime.now().add(startTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (await isRunning()) {
        return true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return false;
  }

  Future<bool> _probePorts() async {
    final bool http = await _portOpen(httpPort);
    if (!http) {
      return false;
    }
    return _portOpen(controlPort);
  }

  Future<bool> _portOpen(int port) async {
    try {
      final Socket socket = await Socket.connect(
        '127.0.0.1',
        port,
        timeout: const Duration(milliseconds: 800),
      );
      socket.destroy();
      return true;
    } catch (error) {
      return false;
    }
  }

  void _publish(SunshineStartResult result) {
    _last = result;
    state.value = result;
    debugPrint('[sunshine] ' + result.message);
  }

  static String _randomToken(int length) {
    const String alphabet =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
    final Random random = Random.secure();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < length; i++) {
      buffer.write(alphabet[random.nextInt(alphabet.length)]);
    }
    return buffer.toString();
  }

  static String? _nonEmpty(Object? value) {
    if (value is String && value.isNotEmpty) {
      return value;
    }
    return null;
  }
}

class _PortalCredential {
  const _PortalCredential(this.username, this.password);

  final String username;
  final String password;
}

class _PortalOutcome {
  const _PortalOutcome(this.credential, {this.note = ''});

  final _PortalCredential? credential;
  final String note;
}
