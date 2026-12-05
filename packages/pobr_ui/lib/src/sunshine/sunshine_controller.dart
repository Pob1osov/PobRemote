import 'package:flutter/foundation.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';

import 'sunshine_config_map.dart';
import 'sunshine_config_schema.dart';
import 'sunshine_error.dart';
import 'sunshine_gateway.dart';

/// 创建门户连接的方式，测试里替换成假实现。
typedef SunshineGatewayFactory = SunshineGateway Function(String username, String password);

/// 配对端点（`GET/POST /api/pin`）的访问接口。
///
/// 不同版本的 Sunshine 对 `/api/pin` 的实现不同：官方版本用 `GET` 列出待批
/// 请求，再用 `pairing_id` 批准；精简分支（本机实测的墨鱼版）只注册了
/// `POST`，`GET` 直接返回 444，提交时只认 `name` + `pin`。控制器需要先探测
/// 再决定界面形态，所以把这两个动作单独抽出来，测试里可以注入假实现。
abstract class SunshinePairingApi {
  /// 探测该实例的配对端点形态。
  Future<SunshinePinProbeResult> probe();

  /// 按「名称 + 4 位 PIN」提交配对（精简分支）。
  Future<void> submitByName(String name, String pin);

  /// 释放底层连接。
  void close();
}

/// 用 [SunshineClient] 实现的 [SunshinePairingApi]。
class SunshineHttpPairingApi implements SunshinePairingApi {
  /// 创建真实的配对接口客户端。
  SunshineHttpPairingApi({
    required String username,
    required String password,
    String host = '127.0.0.1',
    int port = 47990,
    Duration timeout = const Duration(seconds: 15),
  }) : _client = SunshineClient.local(
          username,
          password,
          host: host,
          port: port,
          requestTimeout: timeout,
        );

  final SunshineClient _client;

  @override
  Future<SunshinePinProbeResult> probe() => _client.probePinEndpoint();

  @override
  Future<void> submitByName(String name, String pin) =>
      _client.submitPinByName(name, pin);

  @override
  void close() => _client.close();
}

/// 创建配对接口客户端的方式，测试里替换成假实现。
typedef SunshinePairingApiFactory = SunshinePairingApi Function(
  String username,
  String password,
);

/// 连接状态。
enum SunshinePhase {
  /// 尚未连接。
  idle,

  /// 正在验证账号。
  connecting,

  /// 已连接，可以读写配置。
  connected,
}

/// Sunshine 被控端设置面板的状态与动作。
///
/// 登录态只保存在内存里（门户账号不落盘），面板关闭后重开仍在同一次运行内有效。
class SunshineController extends ChangeNotifier {
  /// 创建一个控制器。
  ///
  /// [portalPort] 是 Sunshine 网页门户（Web UI/API）端口，默认 47990；
  /// Sunshine 的 `port` 配置可以改成别的值，此时门户端口是它加一，这里要一起改。
  SunshineController({
    SunshineGatewayFactory? gatewayFactory,
    SunshinePairingApiFactory? pairingApiFactory,
    Future<bool> Function()? probe,
    this.portalPort = 47990,
    this.portalHost = '127.0.0.1',
  })  : _gatewayFactory = gatewayFactory,
        _pairingApiFactory = pairingApiFactory,
        _probe = probe;

  /// 设置页共享的全局实例。
  static final SunshineController shared = SunshineController();

  /// Sunshine 网页门户端口（默认 47990，等于 Sunshine 的 `port` 加一）。
  int portalPort;

  /// Sunshine 网页门户所在主机（默认本机；远程被控端可改成它的地址）。
  String portalHost;

  final SunshineGatewayFactory? _gatewayFactory;
  final SunshinePairingApiFactory? _pairingApiFactory;
  final Future<bool> Function()? _probe;

  SunshineGateway? _gateway;
  SunshinePairingApi? _pairingApi;
  SunshinePhase _phase = SunshinePhase.idle;

  /// 配对端点探测结果缓存，键是 host:port（同一控制器生命周期内复用）。
  final Map<String, SunshinePinProbeResult> _pinProbeCache =
      <String, SunshinePinProbeResult>{};
  SunshinePinProbeResult? _pinProbe;
  String? _pinProbeError;
  bool _probingPin = false;
  SunshineConfigDraft? _draft;
  List<SunshineClientInfo> _clients = <SunshineClientInfo>[];
  List<SunshinePendingPairing> _pairings = <SunshinePendingPairing>[];
  List<SunshineApp> _apps = <SunshineApp>[];

  String? _errorMessage;
  String? _statusMessage;
  String? _clientsError;
  String? _pairingsError;
  String? _appsError;
  String _selectedGroupId = sunshineConfigGroups.first.id;
  String? _username;
  bool _busy = false;
  bool _probing = false;
  bool _runningKnown = false;
  bool _running = false;

  /// 当前连接状态。
  SunshinePhase get phase => _phase;

  /// 是否已连接。
  bool get isConnected => _phase == SunshinePhase.connected;

  /// 是否正在连接。
  bool get isConnecting => _phase == SunshinePhase.connecting;

  /// 是否有正在进行的操作（按钮应禁用）。
  bool get isBusy => _busy;

  /// 是否正在探测 Sunshine 是否在运行。
  bool get isProbing => _probing;

  /// 已连接时的门户账号名（内存保存）。
  String? get username => _username;

  /// 当前草稿（未连接时为 null）。
  SunshineConfigDraft? get draft => _draft;

  /// 已配对客户端。
  List<SunshineClientInfo> get clients => List<SunshineClientInfo>.unmodifiable(_clients);

  /// 待审批的配对请求。
  List<SunshinePendingPairing> get pairings => List<SunshinePendingPairing>.unmodifiable(_pairings);

  /// 最近一次配对端点探测结果（未探测时为 null）。
  SunshinePinProbeResult? get pinProbe => _pinProbe;

  /// 当前实例是否没有配对请求列表端点，需要显示「名称 + PIN」表单。
  bool get pairingsUseSubmitForm => _pinProbe?.isSubmitForm ?? false;

  /// 是否正在探测配对端点。
  bool get isProbingPinMode => _probingPin;

  /// 探测配对端点本身失败时的中文原因（与“没有列表端点”区分）。
  String? get pinProbeError => _pinProbeError;

  /// 配对相关的网页门户地址，提示用户手动批准时用。
  String get pairingsPortalUrl => 'https://$portalHost:$portalPort/';

  /// 应用列表。
  List<SunshineApp> get apps => List<SunshineApp>.unmodifiable(_apps);

  /// 最近一次失败的中文提示。
  String? get errorMessage => _errorMessage;

  /// 最近一次成功的操作提示。
  String? get statusMessage => _statusMessage;

  /// 拉取客户端列表失败时的中文提示。
  String? get clientsError => _clientsError;

  /// 拉取配对请求失败时的中文提示。
  String? get pairingsError => _pairingsError;

  /// 拉取应用列表失败时的中文提示。
  String? get appsError => _appsError;

  /// 当前选中的配置分组 id。
  String get selectedGroupId => _selectedGroupId;

  /// 当前选中的配置分组。
  SunshineConfigGroup get selectedGroup {
    for (final SunshineConfigGroup group in sunshineConfigGroups) {
      if (group.id == _selectedGroupId) return group;
    }
    return sunshineConfigGroups.first;
  }

  /// 是否知道 Sunshine 的运行状态。
  bool get runningKnown => _runningKnown;

  /// 最近一次探测到的运行状态。
  bool get running => _running;

  /// 服务端版本与平台的中文描述。
  String get serverLabel {
    final String? version = _draft?.version;
    final String? platform = _draft?.platform;
    if (version == null || version.isEmpty) {
      return platform == null || platform.isEmpty ? 'Sunshine' : 'Sunshine / $platform';
    }
    return platform == null || platform.isEmpty
        ? 'Sunshine $version'
        : 'Sunshine $version / $platform';
  }

  /// 是否有未保存的改动。
  bool get hasChanges => _draft?.hasChanges ?? false;

  /// 切换配置分组。
  void selectGroup(String groupId) {
    if (_selectedGroupId == groupId) return;
    _selectedGroupId = groupId;
    notifyListeners();
  }

  /// 草稿被就地修改后刷新界面。
  void notifyDraftChanged() {
    notifyListeners();
  }

  /// 用门户账号连接本机 Sunshine。
  Future<bool> connect(String username, String password) async {
    if (_busy || _phase == SunshinePhase.connecting) return false;
    final String user = username.trim();
    if (user.isEmpty || password.isEmpty) {
      _errorMessage =
          '请填写 Sunshine 门户的用户名和密码（首次使用请先在 https://127.0.0.1:$portalPort/ 创建）。';
      _statusMessage = null;
      notifyListeners();
      return false;
    }
    _busy = true;
    _phase = SunshinePhase.connecting;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    SunshineGateway? gateway;
    try {
      gateway = _gatewayFactory?.call(user, password) ??
          SunshineHttpGateway(
            username: user,
            password: password,
            host: portalHost,
            port: portalPort,
          );
      final SunshineConfig config = await gateway.getConfig();
      _gateway?.close();
      _gateway = gateway;
      // 配对接口用独立连接：它需要先探测 GET /api/pin 是否存在。
      // 注入假 gateway 的测试场景不创建真实连接，按列表模式处理。
      _pairingApi?.close();
      _pairingApi = _pairingApiFactory?.call(user, password) ??
          (_gatewayFactory == null
              ? SunshineHttpPairingApi(
                  username: user,
                  password: password,
                  host: portalHost,
                  port: portalPort,
                )
              : null);
      _pinProbe = null;
      _pinProbeError = null;
      _username = user;
      _draft = SunshineConfigDraft.fromConfig(config);
      _phase = SunshinePhase.connected;
      _runningKnown = true;
      _running = true;
      _busy = false;
      _statusMessage = '已连接 $serverLabel，可以开始修改设置。';
      notifyListeners();
      await Future.wait<void>(<Future<void>>[
        _loadClients(),
        _loadPairings(),
        _loadApps(),
      ]);
      notifyListeners();
      return true;
    } catch (error) {
      gateway?.close();
      _gateway = null;
      _pairingApi?.close();
      _pairingApi = null;
      _draft = null;
      _phase = SunshinePhase.idle;
      _busy = false;
      _errorMessage = _describeError(error);
      _statusMessage = null;
      notifyListeners();
      return false;
    }
  }

  /// 断开连接（清掉内存里的账号）。
  void disconnect() {
    _gateway?.close();
    _gateway = null;
    _pairingApi?.close();
    _pairingApi = null;
    _pinProbe = null;
    _pinProbeError = null;
    _probingPin = false;
    _phase = SunshinePhase.idle;
    _draft = null;
    _username = null;
    _clients = <SunshineClientInfo>[];
    _pairings = <SunshinePendingPairing>[];
    _apps = <SunshineApp>[];
    _clientsError = null;
    _pairingsError = null;
    _appsError = null;
    _errorMessage = null;
    _statusMessage = '已断开 Sunshine 门户，账号没有保存到磁盘。';
    notifyListeners();
  }

  /// 探测 Sunshine 是否在运行。
  Future<bool> checkRunning() async {
    if (_probing) return _running;
    _probing = true;
    notifyListeners();
    bool running = false;
    try {
      running = await (_probe?.call() ?? probeSunshineRunning(port: portalPort));
    } catch (error) {
      _errorMessage = _describeError(error);
    }
    _probing = false;
    _runningKnown = true;
    _running = running;
    if (running) {
      _errorMessage = null;
      _statusMessage = 'Sunshine 正在运行（$portalPort 端口有响应）。';
    } else {
      _errorMessage ??= '没有检测到 Sunshine 在运行：$portalPort 端口没有响应，请先启动 Sunshine。';
    }
    notifyListeners();
    return running;
  }

  /// 重新从服务端读取全部数据。
  Future<void> refreshAll() async {
    if (!isConnected || _busy) return;
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final SunshineConfig config = await _gateway!.getConfig();
      if (_draft == null || !_draft!.hasChanges) {
        _draft = SunshineConfigDraft.fromConfig(config);
      }
      await Future.wait<void>(<Future<void>>[
        _loadClients(),
        _loadPairings(),
        _loadApps(),
      ]);
      _runningKnown = true;
      _running = true;
      _statusMessage = '已从 Sunshine 重新读取设置。';
    } catch (error) {
      _errorMessage = _describeError(error);
      _statusMessage = null;
    }
    _busy = false;
    notifyListeners();
  }

  /// 保存配置：先本地校验，再整体覆盖写入。
  Future<bool> save() async {
    if (!isConnected || _draft == null) {
      _errorMessage = '还没有连接 Sunshine 门户，无法保存设置。';
      notifyListeners();
      return false;
    }
    if (_busy) return false;
    final List<String> issues = _draft!.validate();
    if (issues.isNotEmpty) {
      _errorMessage = '配置校验未通过，请先修正：\n· ${issues.join('\n· ')}';
      _statusMessage = null;
      notifyListeners();
      return false;
    }
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _gateway!.saveConfig(_draft!.toConfig());
      final SunshineConfig config = await _gateway!.getConfig();
      _draft = SunshineConfigDraft.fromConfig(config);
      _statusMessage = '设置已保存到 Sunshine。';
      _busy = false;
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _describeError(error);
      _statusMessage = null;
      _busy = false;
      notifyListeners();
      return false;
    }
  }

  /// 丢弃未保存的改动。
  void discardChanges() {
    _draft?.discardChanges();
    _statusMessage = '已撤销未保存的改动。';
    _errorMessage = null;
    notifyListeners();
  }

  /// 请求重启 Sunshine。
  Future<bool> restart() async {
    final bool ok = await _perform(
      () => _gateway!.restart(),
      success: '已请求重启 Sunshine，服务恢复后请点「刷新」重新读取。',
    );
    if (ok) {
      _runningKnown = false;
      _statusMessage = '已请求重启 Sunshine，服务恢复后请点「刷新」重新读取。';
      notifyListeners();
    }
    return ok;
  }

  /// 拉取应用列表（供重试按钮调用）。
  Future<void> reloadApps() async {
    if (!isConnected) return;
    _appsError = null;
    notifyListeners();
    await _loadApps();
    notifyListeners();
  }

  /// 拉取待审批的配对请求（列表模式才有内容）。
  Future<void> reloadPairings() async {
    if (!isConnected) return;
    _pairingsError = null;
    notifyListeners();
    await _loadPairings();
    notifyListeners();
  }

  /// 重新探测配对端点（用户点「重新探测」时调用）。
  Future<void> reprobePinEndpoint() async {
    if (!isConnected) return;
    _pinProbeCache.remove(_pinProbeCacheKey);
    _pinProbe = null;
    _pinProbeError = null;
    _pairingsError = null;
    _pairings = <SunshinePendingPairing>[];
    notifyListeners();
    await _loadPairings();
    notifyListeners();
  }

  /// 按「名称 + 4 位 PIN」提交配对（精简分支没有列表端点时使用）。
  ///
  /// [deviceName] 是主控端要显示在 Sunshine 设备列表里的名字（默认 PobRemote），
  /// [pin] 是主控端显示的 4 位数字。服务端 `{"status":"false"}` 时提示
  /// 「没有匹配的待配对请求，或 PIN 不正确」。
  Future<bool> approvePairingByName({
    required String deviceName,
    required String pin,
  }) async {
    final String name = deviceName.trim();
    if (name.isEmpty) {
      _errorMessage = '请填写主控端名称，它会显示在 Sunshine 的设备列表里（默认 PobRemote）。';
      _statusMessage = null;
      notifyListeners();
      return false;
    }
    final String cleanPin = pin.trim();
    if (!RegExp(r'^[0-9]{4}$').hasMatch(cleanPin)) {
      _errorMessage = 'PIN 必须是 4 位数字，例如 1234。';
      _statusMessage = null;
      notifyListeners();
      return false;
    }
    final SunshinePairingApi? api = _pairingApi;
    if (api == null) {
      _errorMessage = '当前连接方式不支持按「名称 + PIN」提交配对，请改用列表里的 PIN 批准。';
      _statusMessage = null;
      notifyListeners();
      return false;
    }
    return _perform(
      () => api.submitByName(name, cleanPin),
      success: '已批准 $name 的配对请求',
      clients: true,
    );
  }

  /// 拉取已配对客户端。
  Future<void> reloadClients() async {
    if (!isConnected) return;
    _clientsError = null;
    notifyListeners();
    await _loadClients();
    notifyListeners();
  }

  /// 用 4 位 PIN 批准一个配对请求。
  Future<bool> approvePairing(SunshinePendingPairing pairing, String pin) async {
    final String cleanPin = pin.trim();
    if (!RegExp(r'^[0-9]{4}$').hasMatch(cleanPin)) {
      _errorMessage = 'PIN 必须是 4 位数字，例如 1234。';
      _statusMessage = null;
      notifyListeners();
      return false;
    }
    final String deviceName = _deviceNameFor(pairing);
    final bool ok = await _perform(
      () => _gateway!.submitPin(pairing.id, cleanPin, deviceName),
      success: '已批准配对请求：$deviceName',
      pairings: true,
      clients: true,
    );
    return ok;
  }

  /// 取消一个配对请求。
  Future<bool> cancelPairing(SunshinePendingPairing pairing) {
    return _perform(
      () => _gateway!.cancelPairing(pairing.id),
      success: '已取消配对请求：${_deviceNameFor(pairing)}',
      pairings: true,
    );
  }

  /// 解除某个已配对客户端。
  Future<bool> unpairClient(SunshineClientInfo client) {
    return _perform(
      () => _gateway!.deleteClient(client.uuid),
      success: '已解除配对：${client.name.isEmpty ? client.uuid : client.name}',
      clients: true,
    );
  }

  /// 启用/停用某个已配对客户端。
  Future<bool> setClientEnabled(SunshineClientInfo client, bool enabled) {
    return _perform(
      () => _gateway!.updateClient(client.uuid, enabled),
      clients: true,
    );
  }

  /// 新增应用。
  Future<bool> addApp(SunshineApp app) {
    return _perform(
      () => _gateway!.saveApp(app, index: -1),
      success: '已添加应用：${app.name}',
      apps: true,
    );
  }

  /// 修改已有应用（index 是它在服务端数组里的下标）。
  Future<bool> updateApp(int index, SunshineApp app) {
    return _perform(
      () => _gateway!.saveApp(app, index: index),
      success: '已保存应用：${app.name}',
      apps: true,
    );
  }

  /// 删除应用。
  Future<bool> deleteAppAt(int index) {
    return _perform(
      () => _gateway!.deleteApp(index),
      success: '已删除应用。',
      apps: true,
    );
  }

  /// 关闭当前正在串流的应用。
  Future<bool> closeRunningApp() {
    return _perform(
      () => _gateway!.closeApp(),
      success: '已请求关闭正在运行的应用。',
      apps: true,
    );
  }

  /// 清掉提示信息。
  void clearMessages() {
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
  }

  Future<void> _loadClients() async {
    _clientsError = null;
    try {
      _clients = await _gateway!.getClients();
    } catch (error) {
      _clientsError = _describeError(error);
    }
  }

  Future<void> _loadPairings() async {
    _pairingsError = null;
    // 先确认这个实例有没有列表端点：精简分支的 GET /api/pin 返回 444，
    // 直接请求只会得到一条 HTTP 状态错误，对用户毫无意义。
    final SunshinePinProbeResult? probe = await _resolvePinMode();
    if (probe == null) {
      // 探测本身失败（连不上等），原因放在 pinProbeError，由界面单独提示。
      _pairings = <SunshinePendingPairing>[];
      return;
    }
    if (probe.isSubmitForm) {
      _pairings = <SunshinePendingPairing>[];
      return;
    }
    try {
      _pairings = await _gateway!.getPendingPairings();
    } catch (error) {
      _pairings = <SunshinePendingPairing>[];
      _pairingsError = _describeError(error);
    }
  }

  String get _pinProbeCacheKey => '$portalHost:$portalPort';

  /// 解析配对端点形态：命中缓存就直接用，否则用独立连接探测一次。
  ///
  /// 探测失败（网络不可达等）返回 null 并写 [pinProbeError]，与“端点不存在”
  /// 区分开；没有注入配对接口（纯假 gateway 的测试）时按列表模式处理。
  Future<SunshinePinProbeResult?> _resolvePinMode({bool force = false}) async {
    final String key = _pinProbeCacheKey;
    if (!force) {
      final SunshinePinProbeResult? cached = _pinProbeCache[key];
      if (cached != null) {
        _pinProbe = cached;
        _pinProbeError = null;
        return cached;
      }
    }
    final SunshinePairingApi? api = _pairingApi;
    if (api == null) {
      _pinProbe = const SunshinePinProbeResult.pendingList();
      _pinProbeError = null;
      return _pinProbe;
    }
    if (_probingPin) return _pinProbe;
    _probingPin = true;
    _pinProbeError = null;
    notifyListeners();
    try {
      final SunshinePinProbeResult probe = await api.probe();
      _pinProbeCache[key] = probe;
      _pinProbe = probe;
      return probe;
    } catch (error) {
      _pinProbe = null;
      _pinProbeError = _describeError(error);
      return null;
    } finally {
      _probingPin = false;
      notifyListeners();
    }
  }

  /// 统一的错误文案：能直接展示的中文就原样展示，避免“Sunshine 返回错误：”
  /// 这类二次前缀把真正原因挤到后面。
  String _describeError(Object error) {
    if (error is SunshinePinRejectedException) return error.message;
    if (error is SunshineApiException && error.message.startsWith('Sunshine ')) {
      return error.message;
    }
    return describeSunshineError(error);
  }

  Future<void> _loadApps() async {
    _appsError = null;
    try {
      _apps = await _gateway!.getApps();
    } catch (error) {
      _appsError = _describeError(error);
    }
  }

  Future<bool> _perform(
    Future<void> Function() action, {
    String? success,
    bool apps = false,
    bool clients = false,
    bool pairings = false,
  }) async {
    if (!isConnected) {
      _errorMessage = '还没有连接 Sunshine 门户，无法执行该操作。';
      notifyListeners();
      return false;
    }
    if (_busy) return false;
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await action();
      if (pairings) await _loadPairings();
      if (clients) await _loadClients();
      if (apps) await _loadApps();
      if (success != null) _statusMessage = success;
      _busy = false;
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _describeError(error);
      _statusMessage = null;
      _busy = false;
      notifyListeners();
      return false;
    }
  }

  /// 配对时提交给服务端的设备名：优先用请求里的名字，其次地址。
  String _deviceNameFor(SunshinePendingPairing pairing) {
    final String name = pairing.name.trim();
    if (name.isNotEmpty) return name;
    final String address = pairing.address.trim();
    if (address.isNotEmpty) return address;
    return 'PobR 客户端';
  }
}
