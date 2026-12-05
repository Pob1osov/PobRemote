import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../desktop/desktop_common.dart';
import '../desktop/desktop_icons.dart';
import '../desktop/desktop_lens.dart';
import '../desktop/peer_host_section.dart';
import '../hand_drawn_icons.dart';
import '../lens/kit/lens_kit.dart';
import '../scope.dart';
import '../settings.dart';
import '../sunshine/sunshine_controller.dart';
import '../sunshine_ports.dart';
import '../sunshine_section.dart';
import '../theme.dart';
import '../widgets.dart';

/// Windows 设置页：顶部大标题 +「常规 / 安全 / 键盘 / 网络」四个 tab。
///
/// 结构对齐原版远控：每行 = 左图标 + 标题 + 副标题 + 右侧开关 / 控件；
/// 内容全部来自 PobR 自身设置与真实运行状态，不含账户、远程协助、剪贴板识别等服务项。
///
/// v113：tab 条换成 lens 分段玻璃（LensTabs），设置卡换成 LensPanel，
/// 选项换成 LensChoices，开关换成 LensSwitch，网络地址表换成 LensRecordsTable；
/// 分组顺序、文案、回调与 settings-tab-N / settings-dark-mode 等既有 key 全部保留。
class DesktopSettingsView extends StatefulWidget {
  const DesktopSettingsView({
    super.key,
    this.sunshineBuilder,
    this.sunshineController,
    this.revealPeerHost = false,
  });

  /// 可整体替换 Sunshine 区块（测试用）。
  final SunshineSectionBuilder? sunshineBuilder;

  /// 注入 Sunshine 控制器（测试用）。
  final SunshineController? sunshineController;

  /// 打开时把「被控服务」区块滚到可见位置（真实窗口截图用）。
  final bool revealPeerHost;

  @override
  State<DesktopSettingsView> createState() => _DesktopSettingsViewState();
}

class _DesktopSettingsViewState extends State<DesktopSettingsView> {
  int _tab = 0;

  static const List<String> _tabValues = <String>[
    'general',
    'security',
    'keyboard',
    'network',
  ];

  static const List<String> _tabLabels = <String>['常规', '安全', '键盘', '网络'];

  final GlobalKey _peerHostKey = GlobalKey();

  late final SunshineController _sunshine = widget.sunshineController ?? SunshineController.shared;

  List<String> _localAddresses = const <String>[];
  bool _networkLoading = false;
  String? _networkError;

  @override
  void initState() {
    super.initState();
    _loadNetwork();
    if (widget.revealPeerHost) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) => _revealPeerHost());
    }
  }

  void _revealPeerHost() {
    final BuildContext? target = _peerHostKey.currentContext;
    if (target == null) {
      return;
    }
    Scrollable.ensureVisible(
      target,
      alignment: 0.02,
      duration: const Duration(milliseconds: 60),
    );
  }

  Future<void> _loadNetwork() async {
    setState(() {
      _networkLoading = true;
      _networkError = null;
    });
    try {
      final List<NetworkInterface> interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );
      final List<String> addresses = <String>[
        for (final NetworkInterface item in interfaces)
          for (final InternetAddress address in item.addresses) address.address,
      ];
      if (!mounted) return;
      setState(() {
        _localAddresses = addresses;
        _networkLoading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _networkError = error.toString();
        _networkLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final PobrSettingsController settings = PobrScope.settingsOf(context);
    final LensKitTokens k = pobrLensTokens(context);
    return AnimatedBuilder(
      animation: settings,
      builder: (BuildContext context, Widget? _) {
        return PobrDesktopBody(
          maxWidth: 980,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const PobrDesktopTitle(
                title: '设置',
                subtitle: 'PobR 客户端偏好，以及本机被控端（Sunshine）的完整门户设置',
              ),
              const SizedBox(height: 18),
              _buildTabs(context, k, settings),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTabs(
    BuildContext context,
    LensKitTokens k,
    PobrSettingsController settings,
  ) {
    final List<Widget> contents = <Widget>[
      _buildGeneralTab(context, settings),
      _buildSecurityTab(context),
      _buildKeyboardTab(context),
      _buildNetworkTab(context),
    ];
    return Stack(
      children: <Widget>[
        LensTabs(
          label: '设置分组',
          options: <LensTabOption>[
            for (int i = 0; i < _tabLabels.length; i++)
              LensTabOption(
                value: _tabValues[i],
                label: _tabLabels[i],
                content: contents[i],
              ),
          ],
          value: _tabValues[_tab],
          onChange: (String value) {
            final int index = _tabValues.indexOf(value);
            if (index >= 0) {
              setState(() => _tab = index);
            }
          },
          panelMinHeight: 0,
          tokens: k,
        ),
        // PobRemote_C 的既有 widget test 依赖 settings-tab-N 命中分段：
        // LensTabs 不支持按分段挂 key，这里用同位置的透明命中层转发到同一 setState，
        // 视觉与语义（分段文字、选中态、指示器）仍由 LensTabs 提供。
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < _tabLabels.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: _tab == i,
                      label: _tabLabels[i],
                      child: GestureDetector(
                        key: ValueKey<String>('settings-tab-' + i.toString()),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _tab = i),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- 常规

  Widget _buildGeneralTab(BuildContext context, PobrSettingsController settings) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SettingsCard(
          label: '基础设置',
          children: <Widget>[
            _SettingRow(
              uiGlyph: PobrGlyph.grid,
              title: '本机名称',
              subtitle: settings.deviceName.isEmpty ? '未设置' : settings.deviceName,
              trailing: _TextAction(
                label: '修改',
                onTap: () => _editDeviceName(context, settings),
              ),
              showDivider: true,
            ),
            _ChoiceRow<String>(
              uiGlyph: PobrGlyph.watch,
              title: '串流画质',
              subtitle: '主控端观看画面时使用的分辨率',
              options: PobrSettingsController.qualities,
              selected: settings.quality,
              labelOf: (String value) => value,
              onSelected: settings.setQuality,
              showDivider: true,
            ),
            _ChoiceRow<int>(
              uiGlyph: PobrGlyph.refresh,
              title: '串流帧率',
              subtitle: '画面每秒刷新次数，越高越流畅、带宽占用越大',
              options: PobrSettingsController.frameRates,
              selected: settings.fps,
              labelOf: (int value) => value.toString() + ' fps',
              onSelected: settings.setFps,
              showDivider: true,
            ),
            _SettingRow(
              uiGlyph: PobrGlyph.transfer,
              title: '显示被控端画面',
              subtitle: '串流时在本机显示远端画面',
              trailing: LensSwitch(
                label: '显示被控端画面',
                checked: settings.showDisplay,
                onChange: settings.setShowDisplay,
                showLabel: false,
                tokens: k,
              ),
              showDivider: true,
            ),
            _SettingRow(
              uiGlyph: PobrGlyph.apps,
              title: '声音',
              subtitle: '串流时播放远端音频',
              trailing: LensSwitch(
                label: '声音',
                checked: settings.audioEnabled,
                onChange: settings.setAudioEnabled,
                showLabel: false,
                tokens: k,
              ),
              showDivider: true,
            ),
            _SettingRow(
              uiGlyph: PobrGlyph.star,
              title: '深色模式',
              subtitle: '强制使用深色界面；关闭时跟随系统',
              trailing: KeyedSubtree(
                key: const Key('settings-dark-mode'),
                child: LensSwitch(
                  label: '深色模式',
                  checked: settings.darkMode,
                  onChange: settings.setDarkMode,
                  showLabel: false,
                  tokens: k,
                ),
              ),
              showDivider: true,
            ),
            _ChoiceRow<String>(
              uiGlyph: PobrGlyph.info,
              title: '语言',
              subtitle: '界面语言',
              options: PobrSettingsController.languages,
              selected: settings.language,
              labelOf: (String value) => value,
              onSelected: settings.setLanguage,
              showDivider: true,
            ),
            _SettingRow(
              uiGlyph: PobrGlyph.ports,
              title: '版本',
              subtitle: 'PobR · PobRemote',
              trailing: Text(
                PobrColors.versionLabel,
                style: context.type.bodySmall!.copyWith(color: palette.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        Text(
          '被控服务',
          style: context.type.titleSmall!.copyWith(color: palette.text),
        ),
        const SizedBox(height: 6),
        Text(
          '文件传输与终端走 PobR 自己的被控服务：本机监听端口，主控端用访问码连接。',
          style: context.type.bodySmall!.copyWith(height: 1.6, color: palette.faint),
        ),
        const SizedBox(height: 12),
        KeyedSubtree(key: _peerHostKey, child: const PeerHostSection()),
        const SizedBox(height: 26),
        Text(
          '本机被控端（Sunshine）',
          style: context.type.titleSmall!.copyWith(color: palette.text),
        ),
        const SizedBox(height: 6),
        Text(
          '完整的 Sunshine 门户：连接、配置键、配对审批与应用管理，全部原样保留在这里。',
          style: context.type.bodySmall!.copyWith(height: 1.6, color: palette.faint),
        ),
        const SizedBox(height: 12),
        SunshineSettingsSection(
          builder: widget.sunshineBuilder,
          controller: widget.sunshineController,
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Future<void> _editDeviceName(BuildContext context, PobrSettingsController settings) async {
    final TextEditingController controller = TextEditingController(text: settings.deviceName);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        final PobrPalette palette = PobrPalette.of(dialogContext);
        final LensKitTokens k = pobrLensTokens(dialogContext);
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: PobrFlatCard(
            width: 380,
            radius: 16,
            glassOpacity: Theme.of(context).brightness == Brightness.dark ? 0.94 : 0.97,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '修改本机名称',
                  style: dialogContext.type.titleSmall!.copyWith(color: palette.text),
                ),
                const SizedBox(height: 14),
                PobrTextField(
                  controller: controller,
                  label: '本机名称',
                  hint: '例如 POBCOMP',
                  fieldKey: const ValueKey<String>('settings-device-name'),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    LensButton(
                      label: '取消',
                      onPress: () => Navigator.of(dialogContext).pop(),
                      tokens: k,
                    ),
                    const SizedBox(width: 10),
                    LensButton(
                      label: '保存',
                      variant: LensButtonVariant.success,
                      onPress: () => Navigator.of(dialogContext).pop(controller.text.trim()),
                      tokens: k,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) settings.setDeviceName(name);
  }

  // ---------------------------------------------------------------- 安全

  Widget _buildSecurityTab(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return AnimatedBuilder(
      animation: _sunshine,
      builder: (BuildContext context, Widget? _) {
        final bool connected = _sunshine.isConnected;
        final clients = _sunshine.clients;
        final pairings = _sunshine.pairings;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _SettingsCard(
              label: 'Sunshine 门户连接',
              children: <Widget>[
                _SettingRow(
                  uiGlyph: PobrGlyph.info,
                  title: 'Sunshine 门户连接',
                  subtitle: connected ? _sunshine.serverLabel : '尚未连接本机 Sunshine 门户',
                  trailing: PobrStatusChip(
                    label: connected ? '已连接' : '未连接',
                    color: connected ? palette.online : palette.faint,
                  ),
                  showDivider: true,
                ),
                _SettingRow(
                  uiGlyph: PobrGlyph.refresh,
                  title: '刷新配对与客户端',
                  subtitle: '重新读取本机 Sunshine 的客户端列表与待审批配对请求',
                  trailing: _TextAction(
                    label: _sunshine.isProbing ? '刷新中…' : '刷新',
                    onTap: () async {
                      await _sunshine.reloadClients();
                      await _sunshine.reloadPairings();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              '已配对的主控端 ' + clients.length.toString(),
              style: context.type.bodyLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 8),
            if (!connected)
              const _HintPanel(text: '连接「常规 → 本机被控端（Sunshine）」后，这里会列出所有已配对主控端，可逐个启用或移除。')
            else if (clients.isEmpty)
              const _HintPanel(text: '还没有已配对的主控端。主控端在配对界面输入本机 PIN 后会出现在这里。')
            else
              _SettingsCard(
                label: '已配对的主控端',
                children: <Widget>[
                  for (int i = 0; i < clients.length; i++)
                    _SettingRow(
                      handGlyph: PobrGlyph.monitor,
                      title: clients[i].name.isEmpty ? '未命名客户端' : clients[i].name,
                      subtitle: clients[i].uuid,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          LensSwitch(
                            label: clients[i].name.isEmpty ? '未命名客户端' : clients[i].name,
                            checked: clients[i].enabled,
                            onChange: (bool value) => _sunshine.setClientEnabled(clients[i], value),
                            showLabel: false,
                            tokens: k,
                          ),
                          const SizedBox(width: 8),
                          _TextAction(
                            label: '移除',
                            danger: true,
                            onTap: () => _sunshine.unpairClient(clients[i]),
                          ),
                        ],
                      ),
                      showDivider: i != clients.length - 1,
                    ),
                ],
              ),
            const SizedBox(height: 20),
            Text(
              '待审批的配对请求 ' + pairings.length.toString(),
              style: context.type.bodyLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 8),
            if (pairings.isEmpty)
              const _HintPanel(text: '当前没有被控端配对请求。主控端发起配对后，到「添加被控端 → 连接主控端 / 输入 PIN 码」输入 PIN 即可批准。')
            else
              _SettingsCard(
                label: '待审批的配对请求',
                children: <Widget>[
                  for (int i = 0; i < pairings.length; i++)
                    _SettingRow(
                      handGlyph: PobrGlyph.phone,
                      title: pairings[i].name.isEmpty ? '配对请求' : pairings[i].name,
                      subtitle: pairings[i].address,
                      trailing: const PobrStatusChip(label: '待输入 PIN', color: PobrColors.warning),
                      showDivider: i != pairings.length - 1,
                    ),
                ],
              ),
            const SizedBox(height: 20),
            Text(
              '网络与端口',
              style: context.type.bodyLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 8),
            _SettingsCard(
              label: '网络与端口',
              children: <Widget>[
                _SettingRow(
                  uiGlyph: PobrGlyph.ports,
                  title: '串流端口',
                  subtitle: 'Moonlight 兼容的 HTTPS 串流入口',
                  trailing: _MonoText(PobrSunshinePorts.httpText),
                  showDivider: true,
                ),
                _SettingRow(
                  uiGlyph: PobrGlyph.ports,
                  title: '管理端口',
                  subtitle: 'Sunshine 网页配置门户',
                  trailing: _MonoText(PobrSunshinePorts.portalText),
                  showDivider: true,
                ),
                _SettingRow(
                  uiGlyph: PobrGlyph.info,
                  title: '凭据保存',
                  subtitle: 'Sunshine 门户账号密码只保存在本机 Sunshine 服务中，PobR 不落盘保存你的凭据。',
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------- 键盘

  Widget _buildKeyboardTab(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SettingsCard(
          label: '输入与串流',
          children: <Widget>[
            _SettingRow(
              handGlyph: PobrGlyph.keyboard,
              title: '键盘与鼠标注入',
              subtitle: '串流会话中通过 Sunshine 输入通道把键鼠事件注入被控端',
              trailing: const PobrStatusChip(label: '已启用', color: PobrColors.online),
              showDivider: true,
            ),
            _SettingRow(
              handGlyph: PobrGlyph.mouse,
              title: '手柄与指针直通',
              subtitle: '手柄与鼠标按 Moonlight 兼容通道直通被控端',
              trailing: PobrStatusChip(label: '随串流启用', color: palette.faint),
              showDivider: true,
            ),
            _SettingRow(
              uiGlyph: PobrGlyph.transfer,
              title: '剪贴板',
              subtitle: '当前版本只同步纯文本；不会识别剪贴板内容，也不会上传任何数据到第三方服务。',
              trailing: PobrStatusChip(label: '纯文本', color: palette.faint),
              showDivider: true,
            ),
            _SettingRow(
              handGlyph: PobrGlyph.disconnect,
              title: '退出串流',
              subtitle: '在串流页使用右上角的退出按钮，或直接关闭串流窗口',
            ),
          ],
        ),
        const SizedBox(height: 18),
        const _HintPanel(text: '键鼠注入由被控端 Sunshine 服务实现，PobR 不自建额外的输入通道。'),
      ],
    );
  }

  // ---------------------------------------------------------------- 网络

  Widget _buildNetworkTab(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '本机 IPv4 地址',
                style: context.type.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
            ),
            _TextAction(
              label: _networkLoading ? '刷新中…' : '刷新',
              onTap: _networkLoading ? null : _loadNetwork,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_networkLoading)
          const _HintPanel(text: '正在读取本机网络地址…')
        else if (_networkError != null)
          _HintPanel(text: '读取网络地址失败：' + _networkError!)
        else if (_localAddresses.isEmpty)
          const _HintPanel(text: '没有检测到可用的 IPv4 局域网地址，请检查网络连接。')
        else
          LensRecordsTable(
            label: '本机 IPv4 地址列表',
            records: <LensRecord>[
              for (final String address in _localAddresses)
                LensRecord(
                  id: address,
                  title: address,
                  category: '局域网',
                  date: 'IPv4',
                  duration: '可直连',
                  icon: LensGlyph.wifi,
                ),
            ],
            searchPlaceholder: '搜索本机地址',
            emptyLabel: '没有匹配地址',
            insight: '局域网内主控端可以直接连接这些地址。',
            tokens: k,
          ),
        const SizedBox(height: 20),
        Text(
          '端口',
          style: context.type.bodyLarge!.copyWith(
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 8),
        _SettingsCard(
          label: '端口',
          children: <Widget>[
            _SettingRow(
              uiGlyph: PobrGlyph.ports,
              title: '串流端口',
              subtitle: '主控端连接被控端时使用的端口',
              trailing: _MonoText(PobrSunshinePorts.httpText),
              showDivider: true,
            ),
            _SettingRow(
              uiGlyph: PobrGlyph.ports,
              title: '管理端口',
              subtitle: 'Sunshine 网页门户端口',
              trailing: _MonoText(PobrSunshinePorts.portalText),
              showDivider: true,
            ),
            _SettingRow(
              uiGlyph: PobrGlyph.ports,
              title: 'UPnP / 端口映射',
              subtitle: '外网访问需要路由器端口映射，可在「端口映射」页新增规则',
              trailing: PobrStatusChip(label: '手动配置', color: PobrColors.warning),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const _HintPanel(text: 'PobR 只使用上述本地端口，连接只发生在你自己的设备之间，不经过任何中转服务器。'),
      ],
    );
  }
}

/// 设置页的玻璃面板容器（lens 面板：圆角 34、内嵌行间细分隔线）。
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LensPanel(
      label: label,
      motion: LensPanelMotion.none,
      padding: EdgeInsets.zero,
      tokens: pobrLensTokens(context),
      child: Column(children: children),
    );
  }
}

/// 行：左图标 + 标题 + 副标题 + 右侧控件。
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    this.handGlyph,
    this.uiGlyph,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showDivider = false,
  }) : assert(handGlyph != null || uiGlyph != null, '至少给一个图标');

  final PobrGlyph? handGlyph;
  final PobrGlyph? uiGlyph;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final Widget leading = handGlyph != null
        ? HandDrawnIcon(handGlyph!, size: 20, color: palette.muted, strokeWidth: 1.8)
        : PobrUiIcon(uiGlyph!, size: 18, color: palette.muted);
    return PobrDesktopRow(
      title: title,
      subtitle: subtitle,
      leading: leading,
      trailing: trailing,
      showDivider: showDivider,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    );
  }
}

/// 行：左图标 + 标题 + 副标题 + 下方选项胶囊（画质 / 帧率 / 语言）。
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    this.handGlyph,
    this.uiGlyph,
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.showDivider = false,
  }) : assert(handGlyph != null || uiGlyph != null, '至少给一个图标');

  final PobrGlyph? handGlyph;
  final PobrGlyph? uiGlyph;
  final String title;
  final String subtitle;
  final List<T> options;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    final Widget leading = handGlyph != null
        ? HandDrawnIcon(handGlyph!, size: 20, color: palette.muted, strokeWidth: 1.8)
        : PobrUiIcon(uiGlyph!, size: 18, color: palette.muted);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(width: 30, height: 30, child: Center(child: leading)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: context.type.bodyLarge!.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.faint),
                    ),
                    const SizedBox(height: 10),
                    LensChoices(
                      label: title,
                      options: <LensChoiceOption>[
                        for (final T option in options)
                          LensChoiceOption(value: labelOf(option), label: labelOf(option)),
                      ],
                      value: <String>{labelOf(selected)},
                      onChange: (Set<String> next) {
                        final String? picked =
                            pobrPickedChoice(next, labelOf(selected));
                        if (picked == null) {
                          return;
                        }
                        for (final T option in options) {
                          if (labelOf(option) == picked) {
                            onSelected(option);
                            return;
                          }
                        }
                      },
                      tokens: k,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            thickness: 1,
            indent: 62,
            endIndent: 18,
            color: palette.glassBorderTop.withValues(alpha: 0.75),
          ),
      ],
    );
  }
}

/// 行右侧的文字按钮（UU 的右侧控件位置）。
class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onTap, this.danger = false});

  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final Color color = danger ? palette.danger : PobrColors.primaryDeep;
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            label,
            style: context.type.labelLarge!.copyWith(
              fontWeight: FontWeight.w600,
              color: onTap == null ? palette.faint : color,
            ),
          ),
        ),
      ),
    );
  }
}

/// 等宽小字（端口号）。
class _MonoText extends StatelessWidget {
  const _MonoText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Text(
      text,
      style: PobrFonts.mono(
        context.type.bodyMedium!.copyWith(color: palette.muted),
      ),
    );
  }
}

/// 说明面板（空状态 / 提示）：lens 玻璃面板 + 弱化说明文字。
class _HintPanel extends StatelessWidget {
  const _HintPanel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return LensPanel(
      label: '提示',
      motion: LensPanelMotion.none,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      tokens: pobrLensTokens(context),
      child: Text(
        text,
        style: context.type.bodySmall!.copyWith(height: 1.6, color: palette.faint),
      ),
    );
  }
}
