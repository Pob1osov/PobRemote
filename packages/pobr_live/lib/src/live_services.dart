import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pobr_core/pobr_core.dart';
import 'package:pobr_native/pobr_native.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:pobr_ui/pobr_ui.dart';

import 'crossdesk_session.dart';
import 'display_target.dart';
import 'live_exception.dart';
import 'live_pair_handle.dart';
import 'live_store.dart';
import 'live_stream.dart';

/// 真实服务实现：配对与串流走 pobr_core + pobr_native，被控端状态走 pobr_sunshine。
///
/// 持久化内容包括客户端身份（自签证书 + uniqueId）与设备列表；
/// 原生串流库只有 Windows (x64) 版本，非 Windows 平台在 connect() 里直接给中文提示。
class LiveServices implements PobrServices, PobrAudioControl {
  /// 构造服务实例。
  ///
  /// [nativeStreamingEnabled] 可强制覆盖“当前平台是否支持原生串流”的判断
  /// （测试里传 false 模拟 Android）；[onPairingFailed] 在后台配对失败时回调，
  /// 方便外壳弹提示。
  LiveServices({
    LiveStore? store,
    Directory? dataDirectory,
    this.deviceName = defaultDeviceName,
    this.nativeStreamingEnabled,
    this.onPairingFailed,
    this.width = defaultWidth,
    this.height = defaultHeight,
    this.fps = defaultFps,
    this.pinRandom,
    this.sunshineHttpPort = defaultPairingPort,
    this.sunshinePortalPort = defaultPortalPort,
    this.followRemoteResolution = false,
  }) : _store = store ?? LiveStore(rootDirectory: dataDirectory);

  /// 配对（HTTP）默认端口。
  static const int defaultPairingPort = 47989;

  /// 控制（HTTPS）默认端口。
  static const int defaultControlPort = 47984;

  /// Sunshine 网页门户（HTTPS）默认端口，等于配对端口加一。
  static const int defaultPortalPort = 47990;

  /// 起步分辨率宽度。
  static const int defaultWidth = 1280;

  /// 起步分辨率高度。
  static const int defaultHeight = 720;

  /// 起步帧率。
  static const int defaultFps = 60;

  /// 上报给被控端的设备名。
  static const String defaultDeviceName = 'PobRemote';

  /// 被控端存在重复客户端记录时的提示。
  ///
  /// Sunshine 每成功配对一次就往 named_devices 追加一条记录，同一张客户端证书
  /// 出现两次以上会让 TLS 层直接拒绝（HTTP 401），只能到网页端删掉旧记录。
  static const String duplicateClientMessage =
      '被控端存在重复的客户端记录，请在 Sunshine 网页端删除旧设备后重试。';

  final LiveStore _store;

  /// 上报给被控端的设备名。
  final String deviceName;

  /// 是否让被控端按它自己的桌面分辨率编码（Sunshine 的 mode=0x0x60）。
  ///
  /// 开启后串流帧就是被控端主显示器的真实画面，主控端「按被控端比例自动选
  /// 横屏/竖屏」才有依据；关闭时按 [width]/[height] 请求固定分辨率。
  final bool followRemoteResolution;

  /// 向被控端请求的编码宽度，0 表示跟随被控端桌面分辨率。
  int get requestWidth => followRemoteResolution ? 0 : width;

  /// 向被控端请求的编码高度，0 表示跟随被控端桌面分辨率。
  int get requestHeight => followRemoteResolution ? 0 : height;

  /// 强制覆盖“平台是否支持原生串流”；null 表示按当前平台判断。
  final bool? nativeStreamingEnabled;

  /// 本机 Sunshine 的配对（HTTP）端口；界面上的“端口”跟随它，而不是写死 47989。
  final int sunshineHttpPort;

  /// 本机 Sunshine 的网页门户端口；Sunshine 把它当作配对端口加一。
  final int sunshinePortalPort;

  /// 后台配对失败时的回调。
  final void Function(String message)? onPairingFailed;

  /// 串流宽度。
  final int width;

  /// 串流高度。
  final int height;

  /// 串流帧率。
  final int fps;

  /// PIN 随机源（测试注入固定种子）。
  final math.Random? pinRandom;

  LiveIdentityRecord? _identity;
  Future<LiveIdentityRecord>? _identityLoad;
  PobrStreamSession? _session;
  CrossDeskSession? _crossDesk;
  NvHttpClient? _nvClient;
  PobrFrameSource? _frameSource;
  PobrInputSink? _inputSink;
  LivePairHandle? _activePair;
  bool _connecting = false;
  final ValueNotifier<String?> _lastError = ValueNotifier<String?>(null);

  /// 最近一次失败的中文说明（配对、串流都写这里），便于外壳提示。
  ValueListenable<String?> get lastError => _lastError;

  /// 当前平台是否具备原生串流能力。
  ///
  /// Windows 走 pobr_stream.dll（行为与之前一致，不做额外探测）；
  /// Android 需要 APK 里打进了 libpobr_stream.so，加载不到时保持不支持。
  bool get supported {
    final bool? forced = nativeStreamingEnabled;
    if (forced != null) return forced;
    if (Platform.isWindows) return true;
    if (Platform.isAndroid) return PobrStreamBindings.available;
    return false;
  }

  @override
  PobrFrameSource? get frameSource => _frameSource;

  @override
  PobrInputSink? get inputSink => _inputSink;

  @override
  bool get muted => _crossDesk?.audioEnabled.value == false;

  @override
  Future<void> setMuted(bool value) async {
    final CrossDeskSession? session = _crossDesk;
    if (session == null) return;
    await session.mute(value);
  }

  /// 生成 4 位数字 PIN（1000-9999，不会出现前导 0）。
  static String generatePin({math.Random? random}) {
    final math.Random source = random ?? math.Random.secure();
    return (source.nextInt(9000) + 1000).toString();
  }

  /// 自动化联调用的固定 PIN 环境变量名。
  static const String debugPinEnvironmentKey = 'POBR_DEBUG_PIN';

  /// 读取 [debugPinEnvironmentKey] 里的固定 PIN；没有或不是 4 位数字时返回 null。
  ///
  /// 仅用于自动化联调（被控端跑 PIN_STDIN 模式时，让客户端使用已知 PIN 完成真实配对），
  /// 生产环境不设置这个变量就不会生效。
  static String? debugPinFromEnvironment([Map<String, String>? environment]) {
    final Map<String, String> source = environment ?? Platform.environment;
    final String raw = (source[debugPinEnvironmentKey] ?? '').trim();
    if (!_fourDigits.hasMatch(raw)) return null;
    return raw;
  }

  static final RegExp _fourDigits = RegExp(r'^[0-9]{4}$');

  /// 由配对端口换算控制端口：47989 对应 47984，其余按 -5 处理。
  static int controlPortFor(int pairingPort) {
    if (pairingPort == defaultPairingPort) return defaultControlPort;
    if (pairingPort > 5) return pairingPort - 5;
    return pairingPort;
  }

  /// 配对阶段的中文文案。
  static String describeStage(PairingStage stage) {
    switch (stage) {
      case PairingStage.requestCertificate:
        return '正在等待被控端确认 PIN…';
      case PairingStage.clientChallenge:
        return '正在校验被控端证书…';
      case PairingStage.serverChallengeResponse:
        return '正在校验被控端签名…';
      case PairingStage.clientPairingSecret:
        return '正在交换配对密钥…';
      case PairingStage.finalize:
        return '正在保存配对信息…';
      case PairingStage.completed:
        return '配对完成';
    }
  }

  /// 平台不支持原生串流时的统一说明。
  static String nativeUnavailableMessage() {
    if (Platform.isAndroid) {
      return '当前设备没有可用的原生串流库（libpobr_stream.so 未能加载），'
          '请确认安装的 APK 与设备 ABI 匹配。';
    }
    return '当前平台不支持原生串流：pobr_stream 只有 Windows (x64) 与 Android 版本，'
        '请在 Windows 或 Android 主控端发起串流。';
  }

  // ---------------------------------------------------------------------
  // 身份与设备持久化
  // ---------------------------------------------------------------------

  Future<LiveIdentityRecord> _ensureIdentity() {
    final LiveIdentityRecord? existing = _identity;
    if (existing != null) return Future<LiveIdentityRecord>.value(existing);
    final Future<LiveIdentityRecord>? pending = _identityLoad;
    if (pending != null) return pending;
    final Future<LiveIdentityRecord> load = _loadIdentity();
    _identityLoad = load;
    return load;
  }

  Future<LiveIdentityRecord> _loadIdentity() async {
    try {
      final LiveIdentityRecord record = await _store.loadOrCreateIdentity(
        deviceName: deviceName,
      );
      _identity = record;
      return record;
    } finally {
      _identityLoad = null;
    }
  }

  @override
  Future<List<PobrDevice>> loadDevices() => _store.loadDevices();

  @override
  Future<void> saveDevices(List<PobrDevice> devices) =>
      _store.saveDevices(devices);

  // ---------------------------------------------------------------------
  // 配对
  // ---------------------------------------------------------------------

  @override
  Future<PairHandle> beginPairing(String host, int port) async {
    final LivePairHandle handle = LivePairHandle(
      // 自动化联调可以用 POBR_DEBUG_PIN 固定 PIN；没设置时随机生成。
      pin: debugPinFromEnvironment() ?? generatePin(random: pinRandom),
      host: host,
      port: port,
    );
    final LivePairHandle? previous = _activePair;
    _activePair = handle;
    if (previous != null) {
      unawaited(previous.cancel());
    }
    // 后台跑配对：所有异常都必须在 _runPairing 内部收口，不能冒成未捕获异常。
    unawaited(_runPairing(handle));
    return handle;
  }

  Future<void> _runPairing(LivePairHandle handle) async {
    try {
      final LiveIdentityRecord record = await _ensureIdentity();
      if (handle.isCancelled) return;
      handle.status.value = '请在被控端输入 PIN ${handle.pin}';
      final PobHttpClient transport = PobHttpClient.pairing(
        handle.host,
        port: handle.port,
      );
      final GameStreamPairing pairing = GameStreamPairing(
        identity: record.identity,
        httpGet: transport.getBody,
        deviceName: deviceName,
        uniqueId: record.uniqueId,
        logger: (String message) {
          handle.lastLog.value = message;
        },
      );
      final PairingResult result = await pairing.pair(
        pin: handle.pin,
        onStage: (PairingStage stage) {
          handle.status.value = describeStage(stage);
        },
      );
      if (handle.isCancelled) return;
      final PobrDevice device = await _rememberPairedDevice(
        handle,
        record,
        result,
      );
      if (handle.isCancelled) return;
      handle.status.value = '配对完成';
      handle.completeDevice(device);
    } on PairingException catch (error) {
      _pairingFailed(handle, error.message);
    } catch (error) {
      _pairingFailed(handle, '配对失败：$error');
    }
  }

  Future<PobrDevice> _rememberPairedDevice(
    LivePairHandle handle,
    LiveIdentityRecord record,
    PairingResult result,
  ) async {
    // 409 重试时 uniqueId 可能被换掉，回写文件保证下次启动还能被认出来。
    LiveIdentityRecord current = record;
    if (result.uniqueId.isNotEmpty && result.uniqueId != record.uniqueId) {
      current = record.copyWith(uniqueId: result.uniqueId);
      _identity = current;
      try {
        await _store.saveIdentity(current);
      } catch (error) {
        debugPrint('保存 uniqueId 失败: $error');
      }
    }
    // 配对成功不代表马上能连：同一张证书的重复记录会被被控端直接 401。
    final _HostProbe probe = await _probeHost(handle, current);
    if (probe.unauthorized) {
      _lastError.value = duplicateClientMessage;
      handle.status.value = duplicateClientMessage;
    }
    final String name = probe.hostname ?? '被控端 ${handle.host}';
    final PobrDevice device = PobrDevice(
      id: 'live-${handle.host}',
      name: name,
      host: handle.host,
      port: handle.port,
      online: true,
    );
    // 设备列表写失败不应该让已经成功的配对失败，所以单独收口。
    try {
      final List<PobrDevice> devices = await loadDevices();
      await saveDevices(<PobrDevice>[
        for (final PobrDevice item in devices)
          if (item.id != device.id) item,
        device,
      ]);
    } catch (error) {
      debugPrint('保存设备列表失败: $error');
    }
    return device;
  }

  /// 带客户端证书探测一次 serverinfo：拿到主机名，并识别 401（重复记录）。
  Future<_HostProbe> _probeHost(
    LivePairHandle handle,
    LiveIdentityRecord record,
  ) async {
    try {
      final NvHttpClient client = NvHttpClient(
        host: handle.host,
        identity: record.identity,
        uniqueId: record.uniqueId,
        httpsPort: controlPortFor(handle.port),
        httpPort: handle.port,
      );
      final HostInfo info = await client.serverInfo();
      final String hostname = info.hostname.trim();
      return _HostProbe(hostname: hostname.isEmpty ? null : hostname);
    } on PairingException catch (error) {
      if (error.statusCode == 401) {
        return const _HostProbe(unauthorized: true);
      }
      debugPrint('读取被控端主机名失败: $error');
    } catch (error) {
      debugPrint('读取被控端主机名失败: $error');
    }
    return const _HostProbe();
  }

  void _pairingFailed(LivePairHandle handle, String message) {
    final String text = message.trim().isEmpty ? '配对失败，请重试。' : message.trim();
    handle.failWith(text);
    _lastError.value = text;
    final void Function(String message)? callback = onPairingFailed;
    if (callback != null) {
      callback(text);
    }
  }

  // ---------------------------------------------------------------------
  // 串流
  // ---------------------------------------------------------------------

  @override
  Future<StreamLaunch> connect(
    String host,
    int port, {
    required int appId,
    String password = '',
    String transport = 'sunshine',
  }) async {
    if (_connecting) {
      throw LiveServiceException('上一次连接还在进行，请稍候。');
    }
    _connecting = true;
    try {
      // 先清理可能残留的旧会话，保证同一时刻只有一条串流。
      await _teardownStreaming();
      if (transport == 'crossdesk' || port == 52888) {
        return _connectCrossDesk(host, port, password);
      }
      if (!supported) {
        throw LiveServiceException(nativeUnavailableMessage());
      }
      final LiveIdentityRecord record = await _ensureIdentity();
      NvHttpClient client = NvHttpClient(
        host: host,
        identity: record.identity,
        uniqueId: record.uniqueId,
        httpsPort: controlPortFor(port),
        httpPort: port,
      );
      final HostInfo info = await _readHostInfo(client, host);
      // 被控端（PobRemote_C）启动 Sunshine 时会把主显示器尺寸写进 hostname。
      // Moonlight 的编码分辨率由客户端在 RTSP 握手时声明，只有请求值等于被控端
      // 桌面尺寸，帧的宽高比才等于被控端画面比例（G9/G11 都依赖这一点）。
      final ({int width, int height})? remoteDisplay = parseSunshineHostnameTag(
        info.hostname,
      );
      final int launchWidth = remoteDisplay?.width ?? requestWidth;
      final int launchHeight = remoteDisplay?.height ?? requestHeight;
      debugPrint(
        remoteDisplay == null
            ? '被控端未上报主显示器尺寸（hostname=' +
                  info.hostname +
                  '），按 ' +
                  launchWidth.toString() +
                  ' x ' +
                  launchHeight.toString() +
                  ' 请求编码'
            : '被控端主显示器 ' +
                  remoteDisplay.width.toString() +
                  'x' +
                  remoteDisplay.height.toString() +
                  '（来自 hostname 标记），按同尺寸请求编码',
      );
      if (info.httpsPort > 0 && info.httpsPort != controlPortFor(port)) {
        client = NvHttpClient(
          host: host,
          identity: record.identity,
          uniqueId: record.uniqueId,
          httpsPort: info.httpsPort,
          httpPort: port,
        );
      }
      final List<GsApp> apps = await _readApps(client, host);
      if (apps.isEmpty) {
        throw LiveServiceException('被控端没有可启动的应用，请先在 Sunshine 配置里添加应用。');
      }
      // 界面固定传 appId: 1，但真实应用 id 是配置生成的，找不到就退回第一个。
      GsApp target = apps.first;
      for (final GsApp app in apps) {
        if (app.id == appId) {
          target = app;
          break;
        }
      }
      final String title = target.title.trim().isEmpty
          ? '应用'
          : target.title.trim();

      // 先把原生解码器准备好，避免拉起串流后才发现没有 DLL。
      final PobrStreamSession session = _createSession(host);
      // Sunshine 只允许一个应用在跑，先取消可能残留的会话（错误直接吞掉）。
      try {
        await client.quit();
      } catch (error) {
        debugPrint('结束被控端旧会话失败（可忽略）: $error');
      }
      final StreamSession launched = await _launch(
        client,
        target.id,
        title,
        session,
        width: launchWidth,
        height: launchHeight,
      );
      // 被控端用自己看到的客户端源地址来生成 sessionUrl0；经过 NAT / 端口转发
      // （MuMu 模拟器、跨网段）时它会得到 127.0.0.1，客户端照着连就指向自己。
      // 统一改写成本次实际拨号成功的主机名。
      final String rtspUrl = rewriteSessionUrlHost(launched.sessionUrl, host);
      try {
        session.start(
          host: host,
          rtspSessionUrl: rtspUrl,
          // 原生库要求非零尺寸做解码器初始提示；真正上屏的尺寸由码流决定。
          width: launchWidth > 0 ? launchWidth : defaultWidth,
          height: launchHeight > 0 ? launchHeight : defaultHeight,
          fps: fps,
          riKey: launched.riKey,
          riKeyIv: launched.riKeyIv,
          appVersion: info.appVersion,
          serverCodecModeSupport: info.serverCodecModeSupport,
        );
      } catch (error) {
        session.dispose();
        try {
          await client.quit();
        } catch (quitError) {
          debugPrint('启动失败后结束会话失败: $quitError');
        }
        throw LiveServiceException('启动串流解码失败：$error', cause: error);
      }

      _session = session;
      _nvClient = client;
      _frameSource = LiveFrameSource(session);
      _inputSink = LiveInputSink(session);
      _lastError.value = null;
      return StreamLaunch(
        sessionId: 'live-$host-${DateTime.now().millisecondsSinceEpoch}',
        width: launchWidth,
        height: launchHeight,
        fps: fps,
      );
    } finally {
      _connecting = false;
    }
  }

  /// CrossDesk / MiniRTC 直连：不经过 Sunshine 的配对、RTSP 或 Moonlight 栈。
  Future<StreamLaunch> _connectCrossDesk(
    String host,
    int port,
    String password,
  ) async {
    if (!_sixCharacterPassword.hasMatch(password)) {
      throw LiveServiceException('CrossDesk 直连密码必须是 6 位字母或数字。');
    }
    final String endpoint = formatDirectEndpoint(host, port);
    CrossDeskSession? session;
    try {
      session = await CrossDeskSession.connect(
        endpoint: endpoint,
        password: password,
      );
      // 等首帧尺寸，避免 UI 刚显示“已连接”就停在等待画面。
      for (int i = 0; i < 200; i++) {
        final ui.Size? size = session.size;
        if (size != null) {
          _crossDesk = session;
          _frameSource = CrossDeskFrameSource(session);
          _inputSink = CrossDeskInputSink(session);
          _lastError.value = null;
          return StreamLaunch(
            sessionId:
                'crossdesk-$endpoint-${DateTime.now().millisecondsSinceEpoch}',
            width: size.width.round(),
            height: size.height.round(),
            fps: 60,
          );
        }
        final String state = session.status.value;
        if (state.contains('错误') ||
            state.contains('失败') ||
            state.contains('断开') ||
            state.contains('超时')) {
          throw LiveServiceException(state);
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      throw LiveServiceException('CrossDesk 已建立连接，但 20 秒内没有收到画面。');
    } catch (error) {
      await session?.close();
      final String message = error is LiveServiceException
          ? error.message
          : 'CrossDesk 直连失败：$error';
      _lastError.value = message;
      throw LiveServiceException(message, cause: error);
    }
  }

  /// IPv6 直连地址必须加方括号，IPv4/域名保持 `host:port`。
  static String formatDirectEndpoint(String host, int port) {
    final String value = host.trim();
    if (value.contains(':') &&
        !(value.startsWith('[') && value.endsWith(']'))) {
      return '[$value]:$port';
    }
    return '$value:$port';
  }

  static final RegExp _sixCharacterPassword = RegExp(r'^[A-Za-z0-9]{6}$');

  /// 证书被拒时的中文说明：先建议配对，再提示可能的重复记录。
  static const String _unauthorizedMessage =
      '被控端拒绝了本机证书（HTTP 401）：请先在「添加设备」里完成配对。'
      '若刚刚配对成功仍然报这个错，说明被控端存在重复的客户端记录，'
      '请在 Sunshine 网页端删除旧设备后重试。';

  Future<HostInfo> _readHostInfo(NvHttpClient client, String host) async {
    try {
      return await client.serverInfo();
    } on PairingException catch (error) {
      if (error.statusCode == 401) {
        throw LiveServiceException(_unauthorizedMessage, cause: error);
      }
      throw LiveServiceException('读取被控端信息失败：${error.message}', cause: error);
    } catch (error) {
      throw LiveServiceException('读取被控端信息失败（$host）：$error', cause: error);
    }
  }

  Future<List<GsApp>> _readApps(NvHttpClient client, String host) async {
    try {
      return await client.appList();
    } on PairingException catch (error) {
      if (error.statusCode == 401) {
        throw LiveServiceException(_unauthorizedMessage, cause: error);
      }
      throw LiveServiceException('读取应用列表失败：${error.message}', cause: error);
    } catch (error) {
      throw LiveServiceException('读取应用列表失败（$host）：$error', cause: error);
    }
  }

  /// 把 RTSP 会话地址里的主机名换成本次连接被控端时真正可用的地址。
  ///
  /// Sunshine 的 sessionUrl0 用 `localIP` 拼出来，而 `localIP` 是它从 TCP 连接里
  /// 看到的客户端源地址反推的；客户端在 NAT 后面（MuMu 模拟器、端口转发）时
  /// 会得到 127.0.0.1，客户端再去连就指向自己。端口与路径保持不变。
  @visibleForTesting
  static String rewriteSessionUrlHost(String sessionUrl, String host) {
    final Uri? uri = Uri.tryParse(sessionUrl);
    if (uri == null || uri.host.isEmpty) {
      return sessionUrl;
    }
    if (uri.host == host) {
      return sessionUrl;
    }
    final String rewritten = uri.replace(host: host).toString();
    debugPrint('串流地址主机名改写: $sessionUrl -> $rewritten');
    return rewritten;
  }

  PobrStreamSession _createSession(String host) {
    try {
      return PobrStreamSession();
    } catch (error) {
      throw LiveServiceException('原生串流库不可用：$error', cause: error);
    }
  }

  Future<StreamSession> _launch(
    NvHttpClient client,
    int appId,
    String title,
    PobrStreamSession session, {
    required int width,
    required int height,
  }) async {
    try {
      debugPrint(
        '串流分辨率请求: ' +
            width.toString() +
            'x' +
            height.toString() +
            (followRemoteResolution ? '（跟随被控端桌面）' : ''),
      );
      return await client.launch(appId, width: width, height: height, fps: fps);
    } catch (error) {
      session.dispose();
      if (error is PairingException) {
        throw LiveServiceException(
          '启动 $title 失败：${error.message}',
          cause: error,
        );
      }
      throw LiveServiceException('启动 $title 失败：$error', cause: error);
    }
  }

  @override
  Future<StreamStats> stats() async {
    final CrossDeskSession? cross = _crossDesk;
    if (cross != null) return cross.stats.value;
    final PobrStreamSession? session = _session;
    if (session == null) return const StreamStats();
    return streamStatsFromSession(session);
  }

  @override
  Future<void> disconnect() async {
    await _teardownStreaming(quitHost: true);
  }

  Future<void> _teardownStreaming({bool quitHost = false}) async {
    final PobrStreamSession? session = _session;
    final CrossDeskSession? cross = _crossDesk;
    final PobrFrameSource? source = _frameSource;
    final NvHttpClient? client = _nvClient;
    _session = null;
    _crossDesk = null;
    _frameSource = null;
    _inputSink = null;
    _nvClient = null;
    // 通知器不销毁：串流页可能在断开之后才 removeListener，销毁会触发断言。
    if (source is LiveFrameSource) source.detach();
    if (cross != null) {
      try {
        await cross.close();
      } catch (error) {
        debugPrint('关闭 CrossDesk 会话失败: $error');
      }
    }
    if (session != null) {
      try {
        session.stop();
      } catch (error) {
        debugPrint('停止原生串流失败: $error');
      }
    }
    if (quitHost && client != null) {
      try {
        await client.quit();
      } catch (error) {
        debugPrint('通知被控端结束会话失败: $error');
      }
    }
  }

  // ---------------------------------------------------------------------
  // 被控端状态
  // ---------------------------------------------------------------------

  @override
  Future<ControlledStatus> loadControlledStatus() async {
    final ControlledStatus fallback = ControlledStatus(
      sunshineRunning: false,
      port: sunshineHttpPort,
      pairedClients: 0,
    );
    if (!Platform.isWindows) return fallback;
    SunshineClient? client;
    try {
      // 本机没有门户口令时不能假设能登录：只用不需要鉴权的探测端点判断是否在运行。
      client = SunshineClient.local(
        '',
        '',
        port: sunshinePortalPort,
        requestTimeout: const Duration(seconds: 3),
      );
      final bool running = await client.isRunning();
      if (!running) return fallback;
      String version = '';
      try {
        final SunshineConfig config = await client.getConfig();
        version = config.version ?? '';
      } catch (error) {
        // 401/未设置账号都正常：拿不到版本就留空。
        debugPrint('读取 Sunshine 版本失败: $error');
      }
      return ControlledStatus(
        sunshineRunning: true,
        port: sunshineHttpPort,
        pairedClients: 0,
        version: version,
      );
    } catch (error) {
      debugPrint('探测 Sunshine 状态失败: $error');
      return fallback;
    } finally {
      client?.close();
    }
  }

  /// 释放原生会话与监听；应用退出前调用。
  void dispose() {
    unawaited(_teardownStreaming(quitHost: true));
    _lastError.dispose();
  }
}

/// serverinfo 探测结果。
class _HostProbe {
  const _HostProbe({this.hostname, this.unauthorized = false});

  /// 被控端主机名，拿不到时为 null。
  final String? hostname;

  /// 被控端以 401 拒绝了本机证书。
  final bool unauthorized;
}
