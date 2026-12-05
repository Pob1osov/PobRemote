import 'package:material_ui/material_ui.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart' as sunshine;

import '../scope.dart';
import '../services.dart';
import '../sunshine/sunshine_controller.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import '../validation.dart';
import '../widgets.dart';

/// 禁用态按钮的空回调（保持控件可点但不触发动作）。
void _noop() {}

/// 添加被控端页面（Android 独立路由 + Windows 内容区复用同一视图）。
class AddDevicePage extends StatelessWidget {
  const AddDevicePage({super.key, this.title = '添加设备'});

  final String title;

  @override
  Widget build(BuildContext context) {
    return UuPageScaffold(
      child: AddDeviceView(
        title: title,
        onBack: () => Navigator.of(context).maybePop(),
        onPaired: (_) => Navigator.of(context).maybePop(),
      ),
    );
  }
}

class AddDeviceView extends StatefulWidget {
  const AddDeviceView({
    super.key,
    this.title = '添加设备',
    this.onBack,
    this.onPaired,
  });

  final String title;
  final VoidCallback? onBack;
  final ValueChanged<PobrDevice>? onPaired;

  @override
  State<AddDeviceView> createState() => _AddDeviceViewState();
}

class _AddDeviceViewState extends State<AddDeviceView> {
  final TextEditingController _ipController = TextEditingController();
  final TextEditingController _portController = TextEditingController(
    text: '52888',
  );
  final TextEditingController _passwordController = TextEditingController();
  String? _ipError;
  String? _portError;
  String? _passwordError;
  bool _busy = false;
  bool _crossDesk = true;

  static const List<(String, String)> _modeOptions = <(String, String)>[
    ('crossdesk', 'CrossDesk 局域网'),
    ('sunshine', 'Sunshine 兼容'),
  ];

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final scope = PobrScope.of(context);
    final host = normalizeIp(_ipController.text);
    final port = int.tryParse(_portController.text.trim());
    final ipError = isValidIpLiteral(host) ? null : '请输入合法的 IPv4 或 IPv6 地址';
    final portError = isValidPort(port) ? null : '端口范围 1 - 65535';
    final String password = _passwordController.text.trim();
    final passwordError = !_crossDesk
        ? null
        : (RegExp(r'^[A-Za-z0-9]{6}$').hasMatch(password)
              ? null
              : '请输入被控端显示的 6 位字母或数字密码');
    setState(() {
      _ipError = ipError;
      _portError = portError;
      _passwordError = passwordError;
    });
    if (ipError != null || portError != null || passwordError != null) return;

    setState(() => _busy = true);
    try {
      if (_crossDesk) {
        final PobrDevice device = PobrDevice(
          id: 'lan-$host:$port',
          name: 'CrossDesk $host',
          host: host,
          port: port!,
          online: true,
          password: password,
          transport: 'crossdesk',
        );
        await scope.devices.add(device);
        if (!mounted) return;
        showUuToast(context, '已添加 ${device.name}');
        widget.onPaired?.call(device);
        return;
      }
      final handle = await scope.services.beginPairing(host, port!);
      if (!mounted) {
        await handle.cancel();
        return;
      }
      final device = await showPairingDialog(
        context: context,
        handle: handle,
        host: host,
        port: port,
      );
      if (device == null || !mounted) return;
      await scope.devices.add(device);
      if (!mounted) return;
      showUuToast(context, '已添加 ${device.name}');
      widget.onPaired?.call(device);
    } catch (error) {
      if (!mounted) return;
      setState(() => _ipError = '添加失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _switchMode(String next) {
    final bool cross = next == 'crossdesk';
    if (cross == _crossDesk) return;
    setState(() {
      _crossDesk = cross;
      _portController.text = cross ? '52888' : '47989';
      _passwordError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Column(
      children: <Widget>[
        UuPageHeader(title: widget.title, onBack: widget.onBack),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double horizontalPadding = UuSurfaces.pagePadding(
                constraints.maxWidth,
              );
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  4,
                  horizontalPadding,
                  36,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: UuSurfaces.maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        UuCard(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: <Widget>[
                              UuAssetIcon(
                                UuAssets.deviceWin,
                                size: 28,
                                color: surfaces.brand,
                                invert: surfaces.isDark,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  _crossDesk
                                      ? 'CrossDesk 局域网直连，支持 IPv4 与 IPv6；输入电脑端显示的 6 位密码。'
                                      : 'Sunshine 兼容配对；输入 IP 后生成 4 位 PIN 码。',
                                  style: context.type.bodySmall?.copyWith(
                                    height: 1.5,
                                    color: surfaces.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const UuSectionTitle(label: '连接方式'),
                        UuSegmented(
                          options: _modeOptions,
                          value: _crossDesk ? 'crossdesk' : 'sunshine',
                          onChanged: _switchMode,
                        ),
                        const UuSectionTitle(label: '被控端连接信息'),
                        UuCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              PobrTextField(
                                label: '被控端 IP / IPv6 地址',
                                hint: _crossDesk
                                    ? '例如 192.168.1.20 或 2408:...'
                                    : '例如 192.168.1.20',
                                controller: _ipController,
                                keyboardType: TextInputType.url,
                                errorText: _ipError,
                                fieldKey: const ValueKey<String>(
                                  'add-device-ip',
                                ),
                                onChanged: (_) {
                                  if (_ipError != null) {
                                    setState(() => _ipError = null);
                                  }
                                },
                              ),
                              const SizedBox(height: 16),
                              PobrTextField(
                                label: '端口',
                                hint: _crossDesk ? '52888' : '47989',
                                controller: _portController,
                                keyboardType: TextInputType.number,
                                errorText: _portError,
                                fieldKey: const ValueKey<String>(
                                  'add-device-port',
                                ),
                                onChanged: (_) {
                                  if (_portError != null) {
                                    setState(() => _portError = null);
                                  }
                                },
                              ),
                              if (_crossDesk) ...<Widget>[
                                const SizedBox(height: 16),
                                PobrTextField(
                                  label: '局域网直连密码',
                                  hint: '电脑端显示的 6 位密码',
                                  controller: _passwordController,
                                  keyboardType: TextInputType.visiblePassword,
                                  obscureText: true,
                                  maxLength: 6,
                                  errorText: _passwordError,
                                  fieldKey: const ValueKey<String>(
                                    'add-device-password',
                                  ),
                                  onChanged: (_) {
                                    if (_passwordError != null) {
                                      setState(() => _passwordError = null);
                                    }
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Opacity(
                          opacity: _busy ? 0.5 : 1,
                          child: UuTextButton(
                            label: _busy
                                ? '正在添加…'
                                : (_crossDesk ? '添加局域网设备' : '确认并生成 PIN'),
                            filled: true,
                            onTap: _busy ? _noop : _submit,
                          ),
                        ),
                        UuNote(
                          _crossDesk
                              ? 'CrossDesk 直连不经过云端信令；同一局域网或可用 IPv6 即可。'
                              : '确认后请在被控端的配对界面输入 4 位 PIN 码。',
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                        ),
                        if (!_crossDesk) ...<Widget>[
                          const SizedBox(height: 24),
                          const ControllerPairingSection(),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 不可外部关闭的 PIN 配对对话框。
Future<PobrDevice?> showPairingDialog({
  required BuildContext context,
  required PairHandle handle,
  required String host,
  required int port,
}) {
  return showDialog<PobrDevice>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x8C061214),
    builder: (dialogContext) {
      return PairingDialog(handle: handle, host: host, port: port);
    },
  );
}

class PairingDialog extends StatefulWidget {
  const PairingDialog({
    super.key,
    required this.handle,
    required this.host,
    required this.port,
  });

  final PairHandle handle;
  final String host;
  final int port;

  @override
  State<PairingDialog> createState() => _PairingDialogState();
}

class _PairingDialogState extends State<PairingDialog> {
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    widget.handle.completed.then((device) {
      if (!mounted) return;
      Navigator.of(context).pop(device);
    });
  }

  @override
  void dispose() {
    widget.handle.cancel();
    super.dispose();
  }

  Future<void> _cancel() async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    await widget.handle.cancel();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: const Color(0x00000000),
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: UuSheet(
          key: const ValueKey<String>('pairing-pin-dialog'),
          width: 340,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                '使用以下PIN码连接被控端：',
                textAlign: TextAlign.center,
                style: context.type.bodyMedium?.copyWith(
                  color: surfaces.text,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.handle.pin,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  letterSpacing: 10,
                  color: surfaces.brand,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${widget.host}:${widget.port}',
                textAlign: TextAlign.center,
                style: context.type.bodySmall?.copyWith(
                  color: surfaces.note,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 24),
              Opacity(
                opacity: _cancelling ? 0.5 : 1,
                child: UuTextButton(
                  label: '取消',
                  onTap: _cancelling ? _noop : _cancel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「连接主控端 / 输入 PIN 码」区域（C10）。
///
/// 本机作为被控端时，主控端在 Sunshine 里发起的配对请求会出现在这里；
/// 在此输入主控端显示的 4 位 PIN 即可批准，不必再打开 Sunshine 网页。
class ControllerPairingSection extends StatefulWidget {
  const ControllerPairingSection({super.key, this.controller});

  /// 注入控制器（测试用），默认 [SunshineController.shared]。
  final SunshineController? controller;

  @override
  State<ControllerPairingSection> createState() =>
      _ControllerPairingSectionState();
}

class _ControllerPairingSectionState extends State<ControllerPairingSection> {
  late final SunshineController _controller =
      widget.controller ?? SunshineController.shared;
  final Map<String, TextEditingController> _pins =
      <String, TextEditingController>{};

  /// 「名称 + PIN」回退表单：名称默认 PobRemote（与主控端默认名一致）。
  final TextEditingController _manualName = TextEditingController(
    text: 'PobRemote',
  );
  final TextEditingController _manualPin = TextEditingController();
  bool _manualBusy = false;
  bool _loading = false;
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    _reload();
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    for (final TextEditingController item in _pins.values) {
      item.dispose();
    }
    _manualName.dispose();
    _manualPin.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  TextEditingController _pinFor(String id) {
    return _pins.putIfAbsent(id, () => TextEditingController());
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    await _controller.reloadPairings();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit(sunshine.SunshinePendingPairing pairing) async {
    final String code = _pinFor(pairing.id).text.trim();
    if (!RegExp(r'^[0-9]{4}$').hasMatch(code)) {
      setState(() {
        _error = '请输入 4 位数字 PIN 码。';
        _status = null;
      });
      return;
    }
    setState(() {
      _error = null;
      _status = null;
    });
    final bool ok = await _controller.approvePairing(pairing, code);
    if (!mounted) return;
    setState(() {
      if (ok) {
        _status = _controller.statusMessage ?? '已提交 PIN 码。';
        _pinFor(pairing.id).clear();
      } else {
        _error = _controller.errorMessage ?? '提交失败，请确认 PIN 码是否正确。';
      }
    });
    await _reload();
  }

  Future<void> _cancel(sunshine.SunshinePendingPairing pairing) async {
    final bool ok = await _controller.cancelPairing(pairing);
    if (!mounted) return;
    setState(() {
      _status = ok ? (_controller.statusMessage ?? '已取消该配对请求。') : null;
      _error = ok ? null : (_controller.errorMessage ?? '取消失败，请稍后重试。');
    });
    await _reload();
  }

  /// 重新探测配对接口（用户换过 Sunshine 版本、或改了门户端口时用）。
  Future<void> _reprobe() async {
    setState(() {
      _loading = true;
      _error = null;
      _status = null;
    });
    await _controller.reprobePinEndpoint();
    if (mounted) setState(() => _loading = false);
  }

  /// 列表模式不可用时，按「主控端名称 + 4 位 PIN」提交配对。
  Future<void> _submitManual() async {
    final String name = _manualName.text.trim();
    final String code = _manualPin.text.trim();
    if (!RegExp(r'^[0-9]{4}$').hasMatch(code)) {
      setState(() {
        _error = '请输入主控端显示的 4 位数字 PIN 码。';
        _status = null;
      });
      return;
    }
    setState(() {
      _manualBusy = true;
      _error = null;
      _status = null;
    });
    final bool ok = await _controller.approvePairingByName(
      deviceName: name,
      pin: code,
    );
    if (!mounted) return;
    setState(() {
      _manualBusy = false;
      if (ok) {
        _status = _controller.statusMessage ?? '已提交配对请求。';
        _manualPin.clear();
      } else {
        _error = _controller.errorMessage ?? '提交失败，请确认主控端正在配对，且 PIN 码正确。';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final List<sunshine.SunshinePendingPairing> pairings = _controller.pairings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: UuSectionTitle(
                label: '连接主控端 / 输入 PIN 码',
                padding: EdgeInsets.zero,
              ),
            ),
            if (_controller.isConnected) ...<Widget>[
              SizedBox(
                width: 96,
                child: _actionButton(
                  key: const ValueKey<String>('controller-pin-reprobe'),
                  label: '重新探测',
                  enabled: !_loading,
                  onTap: _reprobe,
                ),
              ),
              const SizedBox(width: 8),
            ],
            SizedBox(
              width: 108,
              child: _actionButton(
                key: const ValueKey<String>('controller-pin-refresh'),
                label: _loading ? '正在读取…' : '刷新请求',
                enabled: !_loading,
                onTap: _reload,
              ),
            ),
          ],
        ),
        UuNote(
          _controller.pairingsUseSubmitForm
              ? '这个 Sunshine 版本没有配对请求列表，改为按「主控端名称 + 4 位 PIN」提交，'
                    'PIN 码显示在主控端发起配对时的界面上。'
              : '当主控端向本机发起配对时，Sunshine 网页会显示一条配对请求。'
                    '在这里输入主控端显示的 4 位 PIN 码即可完成配对，不用再打开网页。',
        ),
        const SizedBox(height: 12),
        if (!_controller.isConnected)
          _hintPanel(
            message:
                '还没有连上 Sunshine 门户，因此读不到配对请求。'
                '请先在「设置 → 连接 Sunshine 门户」登录本机门户，再回来刷新。',
            messageKey: const ValueKey<String>('controller-pin-not-connected'),
            danger: true,
          )
        else if (_controller.pinProbeError != null)
          _hintPanel(
            message:
                '配对接口探测失败：${_controller.pinProbeError}\n请确认 Sunshine 正在运行、${_controller.pairingsPortalUrl} 能打开，然后点右上角「重新探测」。',
            messageKey: const ValueKey<String>('controller-pin-probe-error'),
            danger: true,
          )
        else if (_controller.isProbingPinMode)
          _hintPanel(
            message: '正在探测这个 Sunshine 支持哪种配对方式…',
            messageKey: const ValueKey<String>('controller-pin-probing'),
          )
        else if (_controller.pairingsUseSubmitForm)
          _manualPanel()
        else if (pairings.isEmpty)
          _hintPanel(
            message: '当前没有被控端配对请求',
            messageKey: const ValueKey<String>('controller-pin-empty'),
          )
        else
          for (final sunshine.SunshinePendingPairing pairing in pairings)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: UuCard(
                key: ValueKey<String>('controller-pairing-${pairing.id}'),
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    UuListRow(
                      label: pairing.name.isEmpty ? '未知设备' : pairing.name,
                      subtitle: pairing.address,
                      showDivider: false,
                      leading: UuAssetIcon(
                        UuAssets.deviceWin,
                        size: 24,
                        color: surfaces.text,
                        invert: surfaces.isDark,
                      ),
                      trailing: const SizedBox.shrink(),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Expanded(
                            child: PobrTextField(
                              controller: _pinFor(pairing.id),
                              label: '4 位 PIN 码',
                              hint: '例如 1234',
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              fieldKey: ValueKey<String>(
                                'controller-pin-${pairing.id}',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 96,
                            child: _actionButton(
                              label: '提交 PIN',
                              onTap: () => _submit(pairing),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 96,
                            child: _actionButton(
                              label: '取消请求',
                              onTap: () => _cancel(pairing),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 10),
          _noticeCard(title: '配对失败', description: _error!, danger: true),
        ],
        if (_status != null) ...<Widget>[
          const SizedBox(height: 10),
          _noticeCard(title: '已提交', description: _status!),
        ],
        if (_controller.pairingsError != null) ...<Widget>[
          const SizedBox(height: 10),
          _noticeCard(
            title: '读取配对请求失败',
            description: _controller.pairingsError.toString(),
            danger: true,
          ),
        ],
      ],
    );
  }

  /// 固定宽度的小动作按钮；禁用时半透明且不触发动作。
  Widget _actionButton({
    Key? key,
    required String label,
    required VoidCallback onTap,
    bool enabled = true,
    bool filled = false,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: UuTextButton(
        key: key,
        label: label,
        filled: filled,
        onTap: enabled ? onTap : _noop,
      ),
    );
  }

  /// 单行提示面板（未连接 / 探测失败 / 探测中 / 没有请求共用）。
  Widget _hintPanel({
    required String message,
    required Key messageKey,
    bool danger = false,
  }) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          UuAssetIcon(
            danger ? UuAssets.warnRed : UuAssets.info,
            size: 20,
            color: danger ? surfaces.danger : surfaces.muted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              key: messageKey,
              style: context.type.bodySmall?.copyWith(
                height: 1.5,
                color: danger ? surfaces.danger : surfaces.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 结果 / 失败提示卡（标题 + 描述）。
  Widget _noticeCard({
    required String title,
    required String description,
    bool danger = false,
  }) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            title,
            style: context.type.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: danger ? surfaces.danger : surfaces.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: context.type.bodySmall?.copyWith(
              height: 1.5,
              color: danger ? surfaces.danger : surfaces.muted,
            ),
          ),
        ],
      ),
    );
  }

  /// 「名称 + 4 位 PIN」回退表单：Sunshine 没有 GET /api/pin 列表时使用。
  Widget _manualPanel() {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final String reason =
        _controller.pinProbe?.reason ?? '这个 Sunshine 没有配对请求列表接口。';
    final String portal = _controller.pairingsPortalUrl;
    return UuCard(
      key: const ValueKey<String>('controller-pin-manual'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              UuAssetIcon(
                UuAssets.toolbarKeyboard,
                size: 20,
                color: surfaces.muted,
                invert: surfaces.isDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '这个 Sunshine 版本没有配对请求列表，改用「名称 + PIN」提交',
                  style: context.type.bodyMedium?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          UuNote(
            '$reason\n也可以打开 $portal 网页门户手动批准。',
            key: const ValueKey<String>('controller-pin-manual-reason'),
          ),
          const SizedBox(height: 12),
          PobrTextField(
            controller: _manualName,
            label: '主控端名称',
            hint: '默认 PobRemote',
            maxLength: 128,
            fieldKey: const ValueKey<String>('controller-pin-manual-name'),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: PobrTextField(
                  controller: _manualPin,
                  label: '4 位 PIN 码',
                  hint: '例如 1234',
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  fieldKey: const ValueKey<String>('controller-pin-manual-pin'),
                  onSubmitted: (_) {
                    if (!_manualBusy) _submitManual();
                  },
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 104,
                child: _actionButton(
                  label: _manualBusy ? '提交中…' : '提交配对',
                  enabled: !_manualBusy,
                  onTap: _submitManual,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
