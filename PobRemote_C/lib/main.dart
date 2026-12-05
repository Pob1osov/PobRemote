import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_live/pobr_live.dart';
import 'package:pobr_ui/pobr_ui.dart';

import 'pair_notice_banner.dart';
import 'peer_host.dart';
import 'sunshine_supervisor.dart';

/// PobR Windows 主控 / 被控入口。
///
/// 启动顺序：
/// 1. 读取本机设置（%APPDATA%\\PobR\\preferences.json，缺失则用默认值）。
/// 2. 确保本机 Sunshine 被控服务在运行（未运行则拉起，缺门户账号则先生成）。
/// 3. 用该门户账号自动登录，这样「添加被控端」页里的 PIN 输入区能直接列出配对请求。
/// 4. 真实服务层：配对、串流、统计、被控端探测全部走 [LiveServices]。
///
/// 仅用于截图 / 同机联调的环境变量（正常启动时全部无效）：
/// - POBR_DARK_MODE=1|0：强制浅色 / 深色主题（覆盖本机设置）。
/// - POBR_START_SECTION=settings|allDevices|favorites：指定首屏分组。
/// - POBR_START_PAGE=addDevice|transfer|terminal|portMapping：启动后直接进入该页。
/// - POBR_SETTINGS_REVEAL=peerHost：设置页打开时把「被控服务」区块滚到可见。
/// - POBR_AUTOCONNECT=1：把本机被控服务的端口与访问码套进连接参数并连接。
/// - POBR_NO_SUNSHINE=1：本次启动不自动拉起 Sunshine。
/// - POBR_SUNSHINE_HTTP_PORT / POBR_SUNSHINE_CONTROL_PORT / POBR_SUNSHINE_PORTAL_PORT：
///   指定被控服务与网页门户端口（默认 47989 / 47984 / 47990），同机隔离联调时用。
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final Map<String, String> env = Platform.environment;
  final FileSettingsPersistence? persistence =
      FileSettingsPersistence.defaultForDesktop();
  final bool? darkOverride = env['POBR_DARK_MODE'] == null
      ? null
      : env['POBR_DARK_MODE'] == '1';
  final PobrSettingsController settings = PobrSettingsController(
    darkMode: darkOverride,
    persistence: persistence,
  );
  final int sunshineHttpPort = _envPort(env['POBR_SUNSHINE_HTTP_PORT'], 47989);
  final int sunshineControlPort =
      _envPort(env['POBR_SUNSHINE_CONTROL_PORT'], 47984);
  final int sunshinePortalPort =
      _envPort(env['POBR_SUNSHINE_PORTAL_PORT'], 47990);
  // 本机被控服务的端口跟随实际实例，界面上的“端口”与网页门户探测都不会写死 47989/47990。
  final LiveServices services = LiveServices(
    sunshineHttpPort: sunshineHttpPort,
    sunshinePortalPort: sunshinePortalPort,
    // 让被控端按它自己的桌面分辨率编码，串流帧才会带上被控端主显示器的
    // 真实宽高比，进入串流时才能按比例自动选横屏/竖屏。
    followRemoteResolution: true,
  );
  final SunshineSupervisor supervisor = SunshineSupervisor(
    persistence: persistence,
    httpPort: sunshineHttpPort,
    controlPort: sunshineControlPort,
    portalPort: sunshinePortalPort,
  );
  SunshineController.shared.portalPort = sunshinePortalPort;
  PobrSunshinePorts.configure(
    http: sunshineHttpPort,
    control: sunshineControlPort,
    portal: sunshinePortalPort,
  );
  if (env['POBR_NO_SUNSHINE'] != '1') {
    unawaited(_bootstrapControlled(_SupervisorHolder(supervisor), settings));
  }
  runApp(
    PobrDesktopApp(
      services: services,
      settings: settings,
      homeBuilder: (BuildContext context) => PeerHostScope(
        child: _AutoConnect(
          enabled: env['POBR_AUTOCONNECT'] == '1',
          child: _StartPage(
            page: _pageFrom(env['POBR_START_PAGE']),
            child: PairNoticeBanner(
              services: services,
              child: _SunshineStartupNotice(
                supervisor: supervisor,
                child: DesktopShellPage(
                  initialSection: _sectionFrom(env['POBR_START_SECTION']),
                  revealSettingsPeerHost:
                      env['POBR_SETTINGS_REVEAL'] == 'peerHost',
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 读取端口类环境变量，非法值退回默认端口。
int _envPort(String? value, int fallback) {
  final int? parsed = value == null ? null : int.tryParse(value.trim());
  if (parsed == null || parsed < 1 || parsed > 65535) {
    return fallback;
  }
  return parsed;
}

class _SupervisorHolder {
  const _SupervisorHolder(this.supervisor);

  final SunshineSupervisor supervisor;
}

/// 拉起本机 Sunshine，并把门户账号交给设置与 Sunshine 控制器。
Future<void> _bootstrapControlled(
  _SupervisorHolder holder,
  PobrSettingsController settings,
) async {
  final SunshineStartResult result = await holder.supervisor.ensureRunning();
  // 应用启动时 Sunshine 可能刚被拉起，让「我的设备」页重新探测一次。
  ControlledStatusBus.bump();
  final String? username = result.username ?? settings.sunshineUsername;
  final String? password = result.password ?? settings.sunshinePassword;
  if (username == null || password == null) {
    return;
  }
  settings.setSunshineCredentials(username, password);
  try {
    final bool connected =
        await SunshineController.shared.connect(username, password);
    debugPrint('[sunshine] 门户自动登录：' + (connected ? '成功' : '失败'));
  } catch (error) {
    debugPrint('[sunshine] 门户自动登录失败：' + error.toString());
  }
}

/// 启动本机被控服务时在窗口顶部给一条可关闭的提示。
class _SunshineStartupNotice extends StatefulWidget {
  const _SunshineStartupNotice({
    required this.supervisor,
    required this.child,
  });

  final SunshineSupervisor supervisor;
  final Widget child;

  @override
  State<_SunshineStartupNotice> createState() => _SunshineStartupNoticeState();
}

class _SunshineStartupNoticeState extends State<_SunshineStartupNotice> {
  SunshineStartResult? _result;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _result = widget.supervisor.state.value;
    widget.supervisor.state.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.supervisor.state.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {
      _result = widget.supervisor.state.value;
      _dismissed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final SunshineStartResult? result = _result;
    final bool visible =
        !_dismissed && result != null && result.message.isNotEmpty;
    if (!visible) {
      return widget.child;
    }
    final PobrPalette palette = PobrPalette.of(context);
    return Stack(
      children: <Widget>[
        widget.child,
        Positioned(
          bottom: 22,
          left: 0,
          right: 0,
          child: Center(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => setState(() => _dismissed = true),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: SmoothPanel(
                    borderRadius: smoothBorderRadius(18),
                    color: palette.glassTint,
                    borderColor: result.ok ? palette.online : palette.danger,
                    borderWidth: 1.2,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        result.ok ? Icons.check_circle : Icons.error_outline,
                        size: 18,
                        color: result.ok ? palette.online : palette.danger,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          result.message,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.text,
                          ),
                        ),
                      ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

PobrDesktopSection _sectionFrom(String? value) {
  switch (value) {
    case 'settings':
      return PobrDesktopSection.settings;
    case 'allDevices':
      return PobrDesktopSection.allDevices;
    case 'favorites':
      return PobrDesktopSection.favorites;
    default:
      return PobrDesktopSection.devices;
  }
}

Widget? _pageFrom(String? value) {
  switch (value) {
    case 'addDevice':
      return const AddDevicePage(title: '添加被控端');
    case 'transfer':
      return const PobrFileTransferPage();
    case 'terminal':
      return const PobrTerminalPage();
    case 'portMapping':
      return const PobrPortMappingPage();
    default:
      return null;
  }
}

/// 截图 / 联调用：启动后把指定页面压到导航栈上。
class _StartPage extends StatefulWidget {
  const _StartPage({required this.page, required this.child});

  final Widget? page;
  final Widget child;

  @override
  State<_StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<_StartPage> {
  @override
  void initState() {
    super.initState();
    final Widget? page = widget.page;
    if (page == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (BuildContext _) => page),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 截图 / 联调用：等本机被控服务起来后，把端口与访问码填进连接参数并连接。
class _AutoConnect extends StatefulWidget {
  const _AutoConnect({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  State<_AutoConnect> createState() => _AutoConnectState();
}

class _AutoConnectState extends State<_AutoConnect> {
  @override
  void initState() {
    super.initState();
    if (widget.enabled) {
      unawaited(_run());
    }
  }

  Future<void> _run() async {
    for (int attempt = 0; attempt < 80 && mounted; attempt++) {
      final PeerHostSnapshot snapshot = PeerHostRegistry.instance.snapshot;
      if (snapshot.available) {
        PeerConnectionController.shared.setParams(
          host: '127.0.0.1',
          port: snapshot.port,
          token: snapshot.token,
        );
        await PeerConnectionController.shared.connect();
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}