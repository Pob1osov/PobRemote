/// 一个已配对（named cert）的客户端（`GET /api/clients/list`）。
class SunshineClientInfo {
  /// 构造一个已配对客户端。
  SunshineClientInfo({this.name = '', this.uuid = '', this.enabled = false});

  /// 客户端名称（字段 `name`），来自 Moonlight 客户端上报的设备名。
  String name;

  /// 客户端唯一标识（字段 `uuid`），解配对时需要它。
  String uuid;

  /// 是否允许该客户端连接（字段 `enabled`）。
  bool enabled;

  /// 从 nvhttp::get_all_clients() 的 JSON 解析（enabled 为 bool）。
  factory SunshineClientInfo.fromJson(Map<String, dynamic> json) =>
      SunshineClientInfo(
        name: json['name']?.toString() ?? '',
        uuid: json['uuid']?.toString() ?? '',
        enabled: json['enabled'] == true ||
            json['enabled']?.toString().toLowerCase() == 'true',
      );

  @override
  String toString() => 'SunshineClientInfo(name: ' + name + ', uuid: ' + uuid + ', enabled: ' + enabled.toString() + ')';
}

/// 一个等待确认的配对请求（`GET /api/pin`）。
class SunshinePendingPairing {
  /// 构造一个待确认配对。
  SunshinePendingPairing({this.id = '', this.name = '', this.address = ''});

  /// 配对会话 ID（字段 `id`），32 位十六进制，提交 PIN 时需要它。
  String id;

  /// 客户端名称（字段 `name`）。
  String name;

  /// 客户端来源地址（字段 `address`）。
  String address;

  /// 从响应 JSON 解析。
  factory SunshinePendingPairing.fromJson(Map<String, dynamic> json) =>
      SunshinePendingPairing(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        address: json['address']?.toString() ?? '',
      );

  @override
  String toString() => 'SunshinePendingPairing(id: ' + id + ', name: ' + name + ', address: ' + address + ')';
}

/// Sunshine 被控端的运行状态。
///
/// Sunshine 没有单独的“状态”端点，这里由 `GET /api/config`（版本、平台）
/// 与 `GET /api/clients/list`（已配对客户端）组合而成。
/// 只要这两个请求成功，就说明 Sunshine 正在运行且 Web UI/API 可达。
class SunshineState {
  /// 构造状态快照。
  SunshineState({
    required this.running,
    this.version,
    this.platform,
    List<SunshineClientInfo>? clients,
    DateTime? fetchedAt,
  })  : clients = clients ?? <SunshineClientInfo>[],
        fetchedAt = fetchedAt ?? DateTime.now();

  /// 是否已运行（能响应 API 即为 true）。
  final bool running;

  /// Sunshine 版本号，如 `v2026.1031.121458`。
  final String? version;

  /// 平台标识，如 `windows`。
  final String? platform;

  /// 已配对客户端列表。
  final List<SunshineClientInfo> clients;

  /// 本次状态采样的时间。
  final DateTime fetchedAt;

  @override
  String toString() =>
      'SunshineState(running: ' + running.toString() + ', version: ' + (version ?? '-') + ', platform: ' + (platform ?? '-') + ', clients: ' + clients.length.toString() + ')';
}
