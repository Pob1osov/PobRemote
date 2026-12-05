import 'package:material_ui/material_ui.dart';

import 'device_store.dart';
import 'pages/desktop_shell_page.dart';
import 'pages/mobile_home_page.dart';
import 'scope.dart';
import 'services.dart';
import 'settings.dart';
import 'sunshine_section.dart';
import 'theme.dart';

/// Android 主控 App：入口只负责注入依赖，页面全部来自 pobr_ui。
class PobrMobileApp extends StatelessWidget {
  const PobrMobileApp({
    super.key,
    this.services,
    this.settings,
    this.homeBuilder,
  });

  /// 未注入时使用 [DemoServices]。
  final PobrServices? services;
  final PobrSettingsController? settings;
  final WidgetBuilder? homeBuilder;

  @override
  Widget build(BuildContext context) {
    return _PobrAppFrame(
      services: services,
      settings: settings,
      homeBuilder: homeBuilder ?? (_) => const MobileHomePage(),
    );
  }
}

/// Windows 主控 / 被控 App：可注入真实 Sunshine 设置界面。
class PobrDesktopApp extends StatelessWidget {
  const PobrDesktopApp({
    super.key,
    this.services,
    this.settings,
    this.sunshineBuilder,
    this.homeBuilder,
  });

  final PobrServices? services;
  final PobrSettingsController? settings;
  final SunshineSectionBuilder? sunshineBuilder;
  final WidgetBuilder? homeBuilder;

  @override
  Widget build(BuildContext context) {
    return _PobrAppFrame(
      services: services,
      settings: settings,
      homeBuilder: homeBuilder ??
          (_) => DesktopShellPage(sunshineBuilder: sunshineBuilder),
    );
  }
}

class _PobrAppFrame extends StatefulWidget {
  const _PobrAppFrame({
    required this.homeBuilder,
    this.services,
    this.settings,
  });

  final WidgetBuilder homeBuilder;
  final PobrServices? services;
  final PobrSettingsController? settings;

  @override
  State<_PobrAppFrame> createState() => _PobrAppFrameState();
}

class _PobrAppFrameState extends State<_PobrAppFrame> {
  late final PobrServices _services = widget.services ?? DemoServices();
  late final PobrSettingsController _settings =
      widget.settings ?? PobrSettingsController();
  late final PobrDeviceStore _devices = PobrDeviceStore(_services);

  @override
  void initState() {
    super.initState();
    _devices.load();
  }

  @override
  void dispose() {
    if (widget.settings == null) _settings.dispose();
    _devices.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        return MaterialApp(
          title: 'PobR',
          debugShowCheckedModeBanner: false,
          theme: PobrTheme.light,
          darkTheme: PobrTheme.dark,
          themeMode: _settings.themeMode,
          builder: (BuildContext context, Widget? child) {
            return PobrScope(
              services: _services,
              settings: _settings,
              devices: _devices,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: Builder(builder: widget.homeBuilder),
        );
      },
    );
  }
}
