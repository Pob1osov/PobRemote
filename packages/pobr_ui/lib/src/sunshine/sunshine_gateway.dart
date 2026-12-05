import 'package:pobr_sunshine/pobr_sunshine.dart';

/// Sunshine 门户接口的最小抽象：界面只依赖这一层，测试里可以换成假实现。
abstract class SunshineGateway {
  /// 探测门户是否在运行（不需要账号）。
  Future<bool> isRunning();

  /// 读取全部配置。
  Future<SunshineConfig> getConfig();

  /// 整体覆盖保存配置。
  Future<void> saveConfig(SunshineConfig config);

  /// 已配对客户端列表。
  Future<List<SunshineClientInfo>> getClients();

  /// 解除某个客户端的配对。
  Future<void> deleteClient(String uuid);

  /// 启用/停用某个已配对客户端。
  Future<void> updateClient(String uuid, bool enabled);

  /// 待审批的配对请求。
  Future<List<SunshinePendingPairing>> getPendingPairings();

  /// 用 PIN 批准一个配对请求。
  Future<void> submitPin(String pairingId, String pin, String deviceName);

  /// 取消一个配对请求。
  Future<void> cancelPairing(String pairingId);

  /// 应用列表。
  Future<List<SunshineApp>> getApps();

  /// 新增或覆盖一个应用（index 为 -1 表示新增）。
  Future<void> saveApp(SunshineApp app, {int index = -1});

  /// 删除指定下标的应用。
  Future<void> deleteApp(int index);

  /// 关闭当前正在串流的应用。
  Future<void> closeApp();

  /// 请求重启 Sunshine 服务。
  Future<void> restart();

  /// 释放底层 HTTP 连接。
  void close();
}

/// 真实实现：转发到 pobr_sunshine 的 [SunshineClient]。
class SunshineHttpGateway implements SunshineGateway {
  /// 用门户账号创建一个指向本机 47990 的门户客户端。
  SunshineHttpGateway({
    required String username,
    required String password,
    String host = '127.0.0.1',
    int port = 47990,
    Duration requestTimeout = const Duration(seconds: 20),
  }) : _client = SunshineClient.local(
          username,
          password,
          host: host,
          port: port,
          requestTimeout: requestTimeout,
        );

  final SunshineClient _client;
  bool _closed = false;

  /// 是否已经释放连接。
  bool get isClosed => _closed;

  @override
  Future<bool> isRunning() => _client.isRunning();

  @override
  Future<SunshineConfig> getConfig() => _client.getConfig();

  @override
  Future<void> saveConfig(SunshineConfig config) => _client.saveConfig(config);

  @override
  Future<List<SunshineClientInfo>> getClients() => _client.getClients();

  @override
  Future<void> deleteClient(String uuid) => _client.deleteClient(uuid);

  @override
  Future<void> updateClient(String uuid, bool enabled) => _client.updateClient(uuid, enabled);

  @override
  Future<List<SunshinePendingPairing>> getPendingPairings() => _client.getPendingPairings();

  @override
  Future<void> submitPin(String pairingId, String pin, String deviceName) =>
      _client.submitPin(pairingId, pin, deviceName);

  @override
  Future<void> cancelPairing(String pairingId) => _client.cancelPairing(pairingId);

  @override
  Future<List<SunshineApp>> getApps() => _client.getApps();

  @override
  Future<void> saveApp(SunshineApp app, {int index = -1}) =>
      _client.saveApp(app, index: index);

  @override
  Future<void> deleteApp(int index) => _client.deleteApp(index);

  @override
  Future<void> closeApp() => _client.closeApp();

  @override
  Future<void> restart() => _client.restart();

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _client.close();
  }
}

/// 不需要账号的存活探测：访问门户的 /api/configLocale。
Future<bool> probeSunshineRunning({
  String host = '127.0.0.1',
  int port = 47990,
  Duration timeout = const Duration(seconds: 3),
}) async {
  final SunshineClient client = SunshineClient.local(
    '',
    '',
    host: host,
    port: port,
    requestTimeout: timeout,
  );
  try {
    return await client.isRunning();
  } finally {
    client.close();
  }
}
