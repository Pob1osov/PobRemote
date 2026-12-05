import 'package:material_ui/material_ui.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';

import '../desktop/desktop_common.dart';
import '../desktop/desktop_lens.dart';
import '../lens/kit/lens_kit.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sunshine_config_map.dart';
import 'sunshine_config_schema.dart';
import 'sunshine_controller.dart';
import 'sunshine_fields.dart';

/// Sunshine 被控端设置面板。
///
/// 结构：未连接时只显示门户登录卡；连接后显示状态卡、配置分组导航、
/// 当前分组的全部配置键、保存条、配对审批、已配对设备与应用管理。
/// 这一套界面等价于 Sunshine 自己的网页门户，只是换了 PobR 的外观。
class SunshineSettingsPanel extends StatefulWidget {
  const SunshineSettingsPanel({super.key, this.controller});

  /// 测试可以注入自己的控制器；为空时使用全局共享实例。
  final SunshineController? controller;

  @override
  State<SunshineSettingsPanel> createState() => _SunshineSettingsPanelState();
}

class _SunshineSettingsPanelState extends State<SunshineSettingsPanel> {
  late final TextEditingController _userController;
  late final TextEditingController _passwordController;

  /// 每个待配对请求一个 PIN 输入框；配对消失后控制器随面板一起销毁。
  final Map<String, TextEditingController> _pins =
      <String, TextEditingController>{};

  bool _showAppForm = false;
  int? _editingAppIndex;
  bool _confirmRestart = false;

  SunshineController get _controller =>
      widget.controller ?? SunshineController.shared;

  @override
  void initState() {
    super.initState();
    _userController = TextEditingController(text: _controller.username ?? '');
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _userController.dispose();
    _passwordController.dispose();
    for (final TextEditingController controller in _pins.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _pinController(String pairingId) =>
      _pins.putIfAbsent(pairingId, () => TextEditingController());

  Future<void> _connect() async {
    FocusScope.of(context).unfocus();
    final bool ok = await _controller.connect(
      _userController.text,
      _passwordController.text,
    );
    if (!mounted) return;
    if (ok) _passwordController.clear();
  }

  Future<void> _retry() async {
    if (_controller.isConnected) {
      await _controller.refreshAll();
      return;
    }
    await _connect();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    await _controller.save();
    if (mounted) setState(() {});
  }

  Future<void> _approve(SunshinePendingPairing pairing) async {
    final TextEditingController pin = _pinController(pairing.id);
    final bool ok = await _controller.approvePairing(pairing, pin.text.trim());
    if (!mounted) return;
    if (ok) {
      pin.clear();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, Widget? child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!_controller.isConnected) ..._buildConnectView(context),
            if (_controller.isConnected) ..._buildConnectedView(context),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------
  // 未连接：门户登录
  // ---------------------------------------------------------------------

  List<Widget> _buildConnectView(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    final bool busy = _controller.isConnecting || _controller.isBusy;
    return <Widget>[
      _SunshineCard(
        title: '连接 Sunshine 门户',
        subtitle: '使用 Sunshine 网页门户的账号登录本机 127.0.0.1:47990。'
            '凭据只保存在内存里，不会写入磁盘。',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PobrTextField(
              controller: _userController,
              label: '用户名',
              hint: 'Sunshine 门户用户名',
              fieldKey: const ValueKey<String>('sunshine-username'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            PobrTextField(
              controller: _passwordController,
              label: '密码',
              hint: 'Sunshine 门户密码',
              obscureText: true,
              fieldKey: const ValueKey<String>('sunshine-password'),
              textInputAction: TextInputAction.done,
              onSubmitted: (String value) {
                if (!busy) _connect();
              },
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                LensButton(
                  label: busy ? '正在连接…' : '连接',
                  icon: LensGlyph.spark,
                  onPress: busy ? null : _connect,
                  tokens: k,
                ),
                LensButton(
                  label: _controller.isProbing ? '正在检查…' : '检查 Sunshine 是否在运行',
                  onPress: _controller.isProbing
                      ? null
                      : () {
                          _controller.checkRunning();
                        },
                  tokens: k,
                ),
                if (_controller.runningKnown)
                  PobrStatusChip(
                    label: _controller.running ? 'Sunshine 正在运行' : 'Sunshine 未运行',
                    color: _controller.running ? palette.online : palette.danger,
                  ),
              ],
            ),
            if (_controller.statusMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              _MessageBanner(
                message: _controller.statusMessage!,
                tone: palette.online,
              ),
            ],
            if (_controller.errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              _MessageBanner(
                message: _controller.errorMessage!,
                tone: palette.danger,
                onRetry: _retry,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      _SunshineCard(
        title: '第一次使用？',
        subtitle: 'Sunshine 必须先在它自己的网页门户里创建用户名和密码，'
            '否则这里登录会被服务端重定向到初始化页面。',
        child: Text(
          '如果还没初始化：打开 https://127.0.0.1:47990/ ，按提示设置用户名和密码，'
          '然后回到这里用同一组账号连接。',
          style: context.type.bodyMedium!.copyWith(height: 1.5, color: palette.muted),
        ),
      ),
    ];
  }

  // ---------------------------------------------------------------------
  // 已连接：全部设置
  // ---------------------------------------------------------------------

  List<Widget> _buildConnectedView(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final SunshineConfigDraft? draft = _controller.draft;
    if (draft == null) {
      return <Widget>[
        _SunshineCard(
          title: 'Sunshine 门户',
          subtitle: '已连接，但还没有读到配置。',
          child: GlassButton(label: '重新读取', onPressed: _controller.refreshAll),
        ),
      ];
    }
    return <Widget>[
      _buildStatusCard(context, palette, draft),
      if (_controller.errorMessage != null) ...<Widget>[
        const SizedBox(height: 12),
        _MessageBanner(
          message: _controller.errorMessage!,
          tone: palette.danger,
          onRetry: _retry,
        ),
      ],
      if (_controller.statusMessage != null) ...<Widget>[
        const SizedBox(height: 12),
        _MessageBanner(
          message: _controller.statusMessage!,
          tone: palette.online,
        ),
      ],
      const SizedBox(height: 12),
      _buildGroupNavCard(context, palette),
      const SizedBox(height: 12),
      _buildGroupFieldsCard(context, palette, draft),
      const SizedBox(height: 12),
      _buildSaveCard(context, palette, draft),
      const SizedBox(height: 12),
      _buildPairingCard(context, palette),
      const SizedBox(height: 12),
      _buildClientsCard(context, palette),
      const SizedBox(height: 12),
      _buildAppsCard(context, palette),
    ];
  }

  Widget _buildStatusCard(
    BuildContext context,
    PobrPalette palette,
    SunshineConfigDraft draft,
  ) {
    final LensKitTokens k = pobrLensTokens(context);
    final bool busy = _controller.isBusy;
    return _SunshineCard(
      title: 'Sunshine 门户',
      subtitle: _controller.serverLabel,
      trailing: PobrStatusChip(label: '已连接', color: palette.online),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              LensButton(
                label: '刷新全部',
                icon: LensGlyph.reset,
                onPress: busy ? null : _controller.refreshAll,
                tokens: k,
              ),
              LensButton(
                label: _controller.isProbing ? '正在检查…' : '检查是否在运行',
                onPress:
                    _controller.isProbing ? null : () => _controller.checkRunning(),
                tokens: k,
              ),
              if (_confirmRestart) ...<Widget>[
                LensButton(
                  label: '确认重启',
                  icon: LensGlyph.spark,
                  onPress: busy
                      ? null
                      : () async {
                          setState(() => _confirmRestart = false);
                          await _controller.restart();
                        },
                  tokens: k,
                ),
                LensButton(
                  label: '取消重启',
                  onPress: () => setState(() => _confirmRestart = false),
                  tokens: k,
                ),
              ] else
                LensButton(
                  label: '重启 Sunshine',
                  icon: LensGlyph.spark,
                  onPress: busy || _controller.hasChanges
                      ? null
                      : () => setState(() => _confirmRestart = true),
                  tokens: k,
                ),
              LensButton(
                label: '断开连接',
                icon: LensGlyph.close,
                onPress: busy ? null : _controller.disconnect,
                tokens: k,
              ),
            ],
          ),
          if (_confirmRestart) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '重启会中断正在进行的串流，未保存的改动会丢失。确认要重启吗？',
              style: context.type.bodySmall!.copyWith(height: 1.4, color: PobrColors.warning),
            ),
          ],
          if (_controller.hasChanges) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '有未保存的改动：保存前无法重启或刷新，避免把改动丢掉。',
              style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.muted),
            ),
          ],
          if (draft.preservedExtraCount > 0) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '服务端还有 ${draft.preservedExtraCount} 个本界面不认识的键，保存时会原样写回。',
              style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupNavCard(BuildContext context, PobrPalette palette) {
    final int totalKeys = sunshineAllFields.length;
    return _SunshineCard(
      title: '设置分组',
      subtitle: '覆盖 Sunshine 全部 $totalKeys 个配置键，按官方分组整理；旧版遗留键会标注当前版本不生效。',
      child: LensChoices(
        label: '设置分组',
        options: <LensChoiceOption>[
          for (final SunshineConfigGroup group in sunshineConfigGroups)
            LensChoiceOption(
              value: group.id,
              label: '${group.title}（${group.fields.length}）',
            ),
        ],
        value: <String>{_controller.selectedGroupId},
        onChange: (Set<String> next) {
          final String? picked =
              pobrPickedChoice(next, _controller.selectedGroupId);
          if (picked == null) return;
          _controller.selectGroup(picked);
        },
        tokens: pobrLensTokens(context),
      ),
    );
  }

  Widget _buildGroupFieldsCard(
    BuildContext context,
    PobrPalette palette,
    SunshineConfigDraft draft,
  ) {
    final SunshineConfigGroup group = _controller.selectedGroup;
    return _SunshineCard(
      title: group.title,
      subtitle: '${group.description}（本组 ${group.fields.length} 项）',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int index = 0; index < group.fields.length; index++) ...<Widget>[
            if (index > 0)
              Divider(
                height: 18,
                thickness: 1,
                color: palette.glassBorderTop.withValues(alpha: 0.6),
              ),
            SunshineFieldEditor(
              key: ValueKey<String>(
                'sunshine-editor-${group.fields[index].key}',
              ),
              spec: group.fields[index],
              draft: draft,
              onChanged: _controller.notifyDraftChanged,
              enabled: !_controller.isBusy,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSaveCard(
    BuildContext context,
    PobrPalette palette,
    SunshineConfigDraft draft,
  ) {
    final LensKitTokens k = pobrLensTokens(context);
    final bool busy = _controller.isBusy;
    final List<String> changed = draft.changedKeys;
    final String changedLabels = <String>[
      for (final String key in changed.take(8))
        (sunshineFieldByKey(key)?.label ?? key),
    ].join('、');
    final bool canSave = changed.isNotEmpty && !busy && !draft.hasFieldErrors;
    return _SunshineCard(
      title: '保存设置',
      subtitle: 'Sunshine 的保存接口是整体覆盖写：这里会把全部配置键连同未知键一起提交。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              LensButton(
                label: busy ? '正在保存…' : '保存到 Sunshine',
                variant: LensButtonVariant.success,
                onPress: canSave ? _save : null,
                tokens: k,
              ),
              LensButton(
                label: '放弃改动',
                onPress: changed.isNotEmpty && !busy
                    ? () {
                        _controller.discardChanges();
                        setState(() {});
                      }
                    : null,
                tokens: k,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            changed.isEmpty
                ? '没有未保存的改动。'
                : '已修改 ${changed.length} 项：$changedLabels'
                    '${changed.length > 8 ? ' 等' : ''}',
            style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.muted),
          ),
          if (draft.hasFieldErrors) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '有输入格式不正确，先修正下面的字段再保存。',
              style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.danger),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPairingCard(BuildContext context, PobrPalette palette) {
    final LensKitTokens k = pobrLensTokens(context);
    final List<SunshinePendingPairing> pairings = _controller.pairings;
    return _SunshineCard(
      title: '配对审批',
      subtitle: '客户端第一次连接时会出现在这里，输入它屏幕上显示的 4 位 PIN 批准。',
      trailing: LensButton(
        label: '刷新',
        icon: LensGlyph.reset,
        onPress:
            _controller.isBusy ? null : () => _controller.reloadPairings(),
        tokens: k,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_controller.pairingsError != null)
            _MessageBanner(
              message: _controller.pairingsError!,
              tone: palette.danger,
              onRetry: () => _controller.reloadPairings(),
            )
          else if (pairings.isEmpty)
            Text(
              '当前没有等待批准的配对请求。',
              style: context.type.bodySmall!.copyWith(color: palette.muted),
            )
          else
            for (int index = 0; index < pairings.length; index++) ...<Widget>[
              if (index > 0) const SizedBox(height: 12),
              _buildPairingRow(context, palette, pairings[index]),
            ],
        ],
      ),
    );
  }

  Widget _buildPairingRow(
    BuildContext context,
    PobrPalette palette,
    SunshinePendingPairing pairing,
  ) {
    final LensKitTokens k = pobrLensTokens(context);
    final TextEditingController pin = _pinController(pairing.id);
    final bool busy = _controller.isBusy;
    return PobrFlatCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            pairing.name.isEmpty ? '未命名客户端' : pairing.name,
            style: context.type.bodyLarge!.copyWith(
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${pairing.address.isEmpty ? '地址未知' : pairing.address} · ${pairing.id}',
            style: context.type.bodySmall!.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 150,
                child: PobrTextField(
                  controller: pin,
                  label: 'PIN',
                  hint: '4 位数字',
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  fieldKey: ValueKey<String>('sunshine-pin-${pairing.id}'),
                  onChanged: (String value) => setState(() {}),
                ),
              ),
              // 既有单测按 widget 类型取 onPressed 断言（PIN 不足 4 位时不可用），
              // 所以批准按钮保留 PrimaryButton；其余按钮统一 lens 玻璃胶囊。
              PrimaryButton(
                label: '批准配对',
                expand: false,
                height: 44,
                onPressed: busy || pin.text.trim().length != 4
                    ? null
                    : () => _approve(pairing),
              ),
              LensButton(
                label: '取消',
                onPress: busy
                    ? null
                    : () => _controller.cancelPairing(pairing),
                tokens: k,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClientsCard(BuildContext context, PobrPalette palette) {
    final LensKitTokens k = pobrLensTokens(context);
    final List<SunshineClientInfo> clients = _controller.clients;
    final bool busy = _controller.isBusy;
    return _SunshineCard(
      title: '已配对设备',
      subtitle: '解除配对后，那台设备需要重新配对才能串流。',
      trailing: LensButton(
        label: '刷新',
        icon: LensGlyph.reset,
        onPress: busy ? null : () => _controller.reloadClients(),
        tokens: k,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_controller.clientsError != null)
            _MessageBanner(
              message: _controller.clientsError!,
              tone: palette.danger,
              onRetry: () => _controller.reloadClients(),
            )
          else if (clients.isEmpty)
            Text(
              '还没有已配对的设备。',
              style: context.type.bodySmall!.copyWith(color: palette.muted),
            )
          else
            for (int index = 0; index < clients.length; index++) ...<Widget>[
              if (index > 0)
                Divider(
                  height: 14,
                  thickness: 1,
                  color: palette.glassBorderTop.withValues(alpha: 0.6),
                ),
              PobrSettingRow(
                title: clients[index].name.isEmpty ? '未命名设备' : clients[index].name,
                subtitle: clients[index].uuid,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    LensSwitch(
                      label: clients[index].name.isEmpty
                          ? '未命名设备'
                          : clients[index].name,
                      checked: clients[index].enabled,
                      onChange: (bool value) => _controller.setClientEnabled(
                        clients[index],
                        value,
                      ),
                      disabled: busy,
                      showLabel: false,
                      tokens: k,
                    ),
                    const SizedBox(width: 12),
                    LensButton(
                      label: '解除配对',
                      onPress: busy
                          ? null
                          : () => _controller.unpairClient(clients[index]),
                      tokens: k,
                    ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildAppsCard(BuildContext context, PobrPalette palette) {
    final LensKitTokens k = pobrLensTokens(context);
    final List<SunshineApp> apps = _controller.apps;
    final bool busy = _controller.isBusy;
    return _SunshineCard(
      title: '应用管理',
      subtitle: '这些是 Sunshine 应用列表（apps.json）里的条目，顺序与门户一致。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              LensButton(
                label: '刷新列表',
                icon: LensGlyph.reset,
                onPress: busy ? null : () => _controller.reloadApps(),
                tokens: k,
              ),
              LensButton(
                label: '关闭正在运行的应用',
                onPress: busy ? null : () => _controller.closeRunningApp(),
                tokens: k,
              ),
              LensButton(
                label: _showAppForm && _editingAppIndex == null ? '取消新增' : '新增应用',
                icon: LensGlyph.plus,
                onPress: busy
                    ? null
                    : () => setState(() {
                          _showAppForm = !_showAppForm;
                          _editingAppIndex = null;
                        }),
                tokens: k,
              ),
            ],
          ),
          if (_controller.appsError != null) ...<Widget>[
            const SizedBox(height: 12),
            _MessageBanner(
              message: _controller.appsError!,
              tone: palette.danger,
              onRetry: () => _controller.reloadApps(),
            ),
          ],
          if (_showAppForm) ...<Widget>[
            const SizedBox(height: 12),
            _AppEditor(
              key: const ValueKey<String>('sunshine-app-form'),
              initial: _editingAppIndex == null ? null : apps[_editingAppIndex!],
              enabled: !busy,
              onCancel: () => setState(() {
                _showAppForm = false;
                _editingAppIndex = null;
              }),
              onSave: (SunshineApp app) async {
                final int? editing = _editingAppIndex;
                final bool ok = editing == null
                    ? await _controller.addApp(app)
                    : await _controller.updateApp(editing, app);
                if (!mounted) return;
                if (ok) {
                  setState(() {
                    _showAppForm = false;
                    _editingAppIndex = null;
                  });
                }
              },
            ),
          ],
          if (apps.isEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '还没有添加应用。桌面串流时客户端会从这个列表里选择要启动的程序。',
              style: context.type.bodySmall!.copyWith(color: palette.muted),
            ),
          ] else
            for (int index = 0; index < apps.length; index++) ...<Widget>[
              const SizedBox(height: 8),
              _buildAppRow(context, palette, apps[index], index, busy),
            ],
        ],
      ),
    );
  }

  Widget _buildAppRow(
    BuildContext context,
    PobrPalette palette,
    SunshineApp app,
    int index,
    bool busy,
  ) {
    final LensKitTokens k = pobrLensTokens(context);
    return PobrFlatCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  app.name.isEmpty ? '未命名应用' : app.name,
                  style: context.type.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  (app.cmd == null || app.cmd!.isEmpty) ? '没有设置启动命令' : app.cmd!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodySmall!.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          LensButton(
            label: '编辑',
            onPress: busy
                ? null
                : () => setState(() {
                      _showAppForm = true;
                      _editingAppIndex = index;
                    }),
            tokens: k,
          ),
          const SizedBox(width: 8),
          LensButton(
            label: '删除',
            onPress: busy ? null : () => _controller.deleteAppAt(index),
            tokens: k,
          ),
        ],
      ),
    );
  }
}

/// 应用新增/编辑表单。
class _AppEditor extends StatefulWidget {
  const _AppEditor({
    super.key,
    this.initial,
    required this.onSave,
    required this.onCancel,
    this.enabled = true,
  });

  final SunshineApp? initial;
  final ValueChanged<SunshineApp> onSave;
  final VoidCallback onCancel;
  final bool enabled;

  @override
  State<_AppEditor> createState() => _AppEditorState();
}

class _AppEditorState extends State<_AppEditor> {
  late final TextEditingController _nameController;
  late final TextEditingController _cmdController;
  late final TextEditingController _workingDirController;
  String? _error;

  @override
  void initState() {
    super.initState();
    final SunshineApp? initial = widget.initial;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _cmdController = TextEditingController(text: initial?.cmd ?? '');
    _workingDirController =
        TextEditingController(text: initial?.workingDir ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cmdController.dispose();
    _workingDirController.dispose();
    super.dispose();
  }

  void _submit() {
    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '应用名称不能为空。');
      return;
    }
    final String cmd = _cmdController.text.trim();
    final String workingDir = _workingDirController.text.trim();
    setState(() => _error = null);
    widget.onSave(
      SunshineApp(
        name: name,
        cmd: cmd.isEmpty ? null : cmd,
        workingDir: workingDir.isEmpty ? null : workingDir,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return PobrFlatCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PobrTextField(
            controller: _nameController,
            label: '应用名称',
            hint: '例如：桌面',
            fieldKey: const ValueKey<String>('sunshine-app-name'),
          ),
          const SizedBox(height: 10),
          PobrTextField(
            controller: _cmdController,
            label: '启动命令（可留空）',
            hint: '留空表示只串流桌面',
            fieldKey: const ValueKey<String>('sunshine-app-cmd'),
          ),
          const SizedBox(height: 10),
          PobrTextField(
            controller: _workingDirController,
            label: '工作目录（可留空）',
            fieldKey: const ValueKey<String>('sunshine-app-workdir'),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: context.type.bodySmall!.copyWith(color: palette.danger),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              LensButton(
                label: '保存应用',
                variant: LensButtonVariant.success,
                onPress: widget.enabled ? _submit : null,
                tokens: k,
              ),
              LensButton(
                label: '取消',
                onPress: widget.enabled ? widget.onCancel : null,
                tokens: k,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 统一的中文提示条：错误带重试按钮，成功用在线绿。
class _MessageBanner extends StatelessWidget {
  const _MessageBanner({
    required this.message,
    required this.tone,
    this.onRetry,
  });

  final String message;
  final Color tone;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return PobrFlatCard(
      radius: 18,
      color: tone.withValues(alpha: 0.10),
      borderColor: tone.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              message,
              style: context.type.bodySmall!.copyWith(height: 1.4, color: palette.text),
            ),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(width: 12),
            LensButton(
              label: '重试',
              onPress: onRetry,
              tokens: pobrLensTokens(context),
            ),
          ],
        ],
      ),
    );
  }
}

/// Sunshine 设置卡：lens 玻璃面板 + 标题/副标题/右侧控件。
///
/// 对应旧 [PobrSectionCard] 的位置与层级，只换材质与字阶；
/// 标题、副标题、trailing 与子内容的顺序保持原样。
class _SunshineCard extends StatelessWidget {
  const _SunshineCard({
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return LensPanel(
      label: title,
      motion: LensPanelMotion.none,
      tokens: pobrLensTokens(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: context.type.titleSmall!.copyWith(color: palette.text),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: context.type.bodySmall!.copyWith(
                          height: 1.55,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: trailing!,
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
