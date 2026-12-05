import 'package:material_ui/material_ui.dart';

import '../scope.dart';
import '../settings.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import '../widgets.dart';

/// 独立的设置页：按原版远控 v4.49.0 设置页版式重绘。
///
/// 顶部「<」+ 居中标题「设置」；三个标签（常规 / 串流 / 外观）；
/// 卡片内每行 = 左图标 + 标题 + 灰色副标题 + 右侧控件。
/// 本版没有账号体系，因此没有退出登录；也没有云服务项。
class MobileSettingsPage extends StatelessWidget {
  const MobileSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return UuPageScaffold(
      child: Column(
        children: <Widget>[
          UuPageHeader(
            title: '设置',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          const Expanded(child: MobileSettingsView()),
        ],
      ),
    );
  }
}

/// 设置内容本身（不含 Scaffold），便于单独渲染与截图。
class MobileSettingsView extends StatefulWidget {
  const MobileSettingsView({super.key});

  @override
  State<MobileSettingsView> createState() => _MobileSettingsViewState();
}

class _MobileSettingsViewState extends State<MobileSettingsView> {
  /// 本版没有持久化后端：两个新增开关只保存在页面状态里，重新进入页面回到默认关闭。
  bool _wakeOnLan = false;
  bool _shareScreen = false;
  String _tab = 'general';

  static const List<(String, String)> _tabOptions = <(String, String)>[
    ('general', '常规'),
    ('stream', '串流'),
    ('appearance', '外观'),
  ];

  Future<void> _editDeviceName(PobrSettingsController settings) async {
    final TextEditingController controller = TextEditingController(
      text: settings.deviceName,
    );
    final String? name = await showDialog<String>(
      context: context,
      barrierColor: const Color(0x8C000000),
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: const Color(0x00000000),
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: UuSheet(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '修改设备名',
                  style: context.type.titleSmall?.copyWith(
                    color: UuSurfaces.of(dialogContext).text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                PobrTextField(
                  controller: controller,
                  label: '设备名',
                  hint: 'PobR 设备',
                  autofocus: true,
                  maxLength: 24,
                  onSubmitted: (String value) {
                    Navigator.of(dialogContext).pop(value);
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: UuTextButton(
                        label: '取消',
                        onTap: () => Navigator.of(dialogContext).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: UuTextButton(
                        label: '保存',
                        filled: true,
                        onTap: () {
                          Navigator.of(dialogContext).pop(controller.text);
                        },
                      ),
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
    final String trimmed = (name ?? '').trim();
    if (trimmed.isNotEmpty) {
      settings.setDeviceName(trimmed);
    }
  }

  Future<void> _showAbout() {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x8C000000),
      builder: (BuildContext dialogContext) {
        final UuSurfaces surfaces = UuSurfaces.of(dialogContext);
        return Dialog(
          backgroundColor: const Color(0x00000000),
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: UuSheet(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'PobR 远程串流',
                  style: context.type.titleSmall?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  PobrColors.versionLabel,
                  style: context.type.bodyMedium?.copyWith(
                    color: surfaces.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '移动端仅作主控：添加被控端后即可串流桌面。'
                  '仓库名称 ${PobrColors.repositoryLabel}。',
                  style: context.type.bodyMedium?.copyWith(
                    color: surfaces.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                UuTextButton(
                  label: '关闭',
                  filled: true,
                  onTap: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _icon(String asset, {double size = 22}) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuAssetIcon(
      asset,
      size: size,
      color: surfaces.muted,
      invert: surfaces.isDark,
    );
  }

  Widget _switchRow({
    required String label,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required String icon,
    bool showDivider = false,
  }) {
    return UuSwitchRow(
      label: label,
      subtitle: subtitle,
      checked: value,
      onChanged: onChanged,
      leading: _icon(icon),
      showDivider: showDivider,
    );
  }

  Widget _singleChoices({
    required String label,
    required List<String> values,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    return UuSegmented(
      options: <(String, String)>[
        for (final String value in values) (value, value),
      ],
      value: selected,
      onChanged: onSelected,
    );
  }

  Widget _generalTab(PobrSettingsController settings) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UuCard(
          child: Column(
            children: <Widget>[
              _switchRow(
                label: '远程开机支持 Wake On LAN',
                subtitle: '开启后，本机可辅助唤醒同一局域网内已关机的被控端（需被控端网卡支持）',
                value: _wakeOnLan,
                onChanged: (bool value) => setState(() => _wakeOnLan = value),
                icon: UuAssets.toolWakeOnLan,
                showDivider: true,
              ),
              _switchRow(
                label: '允许本机共享屏幕',
                subtitle: '允许其他 PobR 设备连接并观看本机画面',
                value: _shareScreen,
                onChanged: (bool value) =>
                    setState(() => _shareScreen = value),
                icon: UuAssets.toolbarFullscreen,
              ),
            ],
          ),
        ),
        const UuNote(
          '本版仅在本机保存该开关状态：远程开机能力尚未接入，'
          '开启后也不会真正发送唤醒包。为保证远程开机可用，'
          '请让被控端始终保持连接电源。',
        ),
        const SizedBox(height: 16),
        UuCard(
          child: UuListRow(
            label: '设备名',
            subtitle: '在局域网中显示的本机名称',
            showDivider: false,
            leading: _icon(UuAssets.deviceAndroid),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: Text(
                    settings.deviceName,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyMedium?.copyWith(
                      color: surfaces.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 56,
                  child: UuTextButton(
                    label: '修改',
                    onTap: () => _editDeviceName(settings),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        UuCard(
          child: UuListRow(
            label: '关于',
            subtitle: '版本与项目信息',
            showDivider: false,
            leading: _icon(UuAssets.info),
            onTap: _showAbout,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  PobrColors.versionLabel,
                  style: context.type.bodyMedium?.copyWith(
                    color: surfaces.muted,
                  ),
                ),
                const SizedBox(width: 6),
                UuChevron(color: surfaces.disabled, size: 15),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _streamTab(PobrSettingsController settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UuCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const UuSectionTitle(
                label: '画质 · 串流分辨率',
                padding: EdgeInsets.only(bottom: 10),
              ),
              _singleChoices(
                label: '画质',
                values: PobrSettingsController.qualities,
                selected: settings.quality,
                onSelected: settings.setQuality,
              ),
              const SizedBox(height: 18),
              const UuSectionTitle(
                label: '帧率 · 每秒刷新次数',
                padding: EdgeInsets.only(bottom: 10),
              ),
              UuSegmented(
                options: <(String, String)>[
                  for (final int value in PobrSettingsController.frameRates)
                    ('$value', '$value fps'),
                ],
                value: settings.fps.toString(),
                onChanged: (String next) {
                  final int? parsed = int.tryParse(next);
                  if (parsed != null) {
                    settings.setFps(parsed);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        UuCard(
          child: Column(
            children: <Widget>[
              UuSwitchRow(
                label: '显示画面',
                subtitle: '进入串流时请求视频画面',
                checked: settings.showDisplay,
                onChanged: settings.setShowDisplay,
                leading: _icon(UuAssets.toolbarDisplay),
                showDivider: true,
              ),
              UuSwitchRow(
                label: '声音',
                subtitle: '播放被控端音频',
                checked: settings.audioEnabled,
                onChanged: settings.setAudioEnabled,
                leading: _icon(UuAssets.toolbarAudioOn),
                showDivider: true,
              ),
              UuSwitchRow(
                label: '深色模式',
                subtitle: '跟随此开关切换浅色 / 深色界面',
                checked: settings.darkMode,
                onChanged: settings.setDarkMode,
                leading: _icon(UuAssets.toolbarHideToolbar),
              ),
            ],
          ),
        ),
        const UuNote('画质与帧率会写入本机设置，下次串流时生效。'),
      ],
    );
  }

  Widget _appearanceTab(PobrSettingsController settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UuCard(
          child: UuSwitchRow(
            label: '深色模式',
            subtitle: '跟随此开关切换浅色 / 深色界面',
            checked: settings.darkMode,
            onChanged: settings.setDarkMode,
            leading: _icon(UuAssets.toolbarHideToolbar),
          ),
        ),
        const UuNote('切换后立即生效，并写入本机设置。'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final PobrSettingsController settings = PobrScope.settingsOf(context);
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (BuildContext context, Widget? _) {
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double h = UuSurfaces.pagePadding(constraints.maxWidth);
            return ListView(
              padding: EdgeInsets.fromLTRB(h, 8, h, 28),
              children: <Widget>[
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: UuSurfaces.maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _TabBar(
                          options: _tabOptions,
                          value: _tab,
                          onChanged: (String value) =>
                              setState(() => _tab = value),
                        ),
                        const SizedBox(height: 16),
                        switch (_tab) {
                          'general' => _generalTab(settings),
                          'stream' => _streamTab(settings),
                          _ => _appearanceTab(settings),
                        },
                        const SizedBox(height: 20),
                        Text(
                          'PobR · ${PobrColors.repositoryLabel} · 移动端仅主控',
                          textAlign: TextAlign.center,
                          style: context.type.bodySmall?.copyWith(
                            color: surfaces.disabled,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// 设置页顶部的标签条（UU 式下划线标签）。
class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Row(
      children: <Widget>[
        for (final (String optionValue, String label) in options)
          Expanded(
            child: Semantics(
              button: true,
              selected: optionValue == value,
              label: label,
              child: InkWell(
                onTap: () => onChanged(optionValue),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: optionValue == value
                            ? surfaces.brand
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    label,
                    style: context.type.bodyLarge?.copyWith(
                      color: optionValue == value
                          ? surfaces.brand
                          : surfaces.muted,
                      fontWeight: optionValue == value
                          ? FontWeight.w600
                          : FontWeight.w400,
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
