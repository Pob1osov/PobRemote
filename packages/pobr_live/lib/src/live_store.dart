import 'dart:convert';
import 'dart:io';

import 'package:pobr_core/pobr_core.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 持久化下来的客户端身份：证书、私钥、uniqueId 与设备名。
///
/// 证书签名参与配对握手，所以必须长期复用同一份，不能每次启动重新生成。
class LiveIdentityRecord {
  /// 构造一份身份记录。
  const LiveIdentityRecord({
    required this.identity,
    required this.uniqueId,
    required this.deviceName,
  });

  /// 客户端身份（自签 RSA 证书 + 私钥）。
  final ClientIdentity identity;

  /// 配对时上报的 uniqueId（大写 UUID）。
  final String uniqueId;

  /// 被控端客户端列表里显示的名字。
  final String deviceName;

  /// 复制一份并替换指定字段。
  LiveIdentityRecord copyWith({String? uniqueId, String? deviceName}) {
    return LiveIdentityRecord(
      identity: identity,
      uniqueId: uniqueId ?? this.uniqueId,
      deviceName: deviceName ?? this.deviceName,
    );
  }

  /// 序列化成 identity.json 的内容。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'version': 1,
      'uniqueId': uniqueId,
      'deviceName': deviceName,
      'privateKeyPem': identity.privateKeyPem,
      'certificatePem': identity.certificatePem,
    };
  }

  @override
  String toString() => 'LiveIdentityRecord($deviceName, $uniqueId)';
}

/// LiveServices 的本地持久化：身份文件与设备列表都是 JSON。
///
/// Windows 放在 %APPDATA%\\PobR\\；Android 的文件系统只允许写应用私有目录，
/// 由上层（移动端 main.dart 用 path_provider 取到后）通过 [rootDirectory] 注入。
/// 目录不存在时自动创建；文件损坏时按“没有数据”处理，避免应用起不来。
///
/// 这个包刻意不依赖 path_provider：只要依赖里出现 Flutter 插件，Windows 构建就会
/// 要求符号链接（Developer Mode），而本服务层在 Windows 上完全用不到它。
class LiveStore {
  /// [rootDirectory] 可选：测试或移动端注入数据目录；不传时按平台默认推导。
  LiveStore({Directory? rootDirectory}) : _rootOverride = rootDirectory;

  /// 数据目录名。
  static const String folderName = 'PobR';

  /// 身份文件名。
  static const String identityFileName = 'identity.json';

  /// 设备列表文件名。
  static const String devicesFileName = 'devices.json';

  final Directory? _rootOverride;
  Directory? _cachedRoot;

  /// 数据目录；首次调用时创建。
  Future<Directory> rootDirectory() async {
    final Directory? cached = _cachedRoot;
    if (cached != null) return cached;
    final Directory? override = _rootOverride;
    final Directory dir;
    if (override != null) {
      dir = override;
    } else if (Platform.isWindows) {
      final String? appData = Platform.environment['APPDATA'];
      final String root = (appData == null || appData.isEmpty)
          ? Directory.systemTemp.path
          : appData;
      dir = Directory(root + Platform.pathSeparator + folderName);
    } else {
      // Android 等移动端应由上层注入私有目录；这里只是兜底，保证不会因为取不到目录直接崩。
      final String home =
          Platform.environment['HOME'] ??
          Platform.environment['XDG_DATA_HOME'] ??
          Directory.systemTemp.path;
      dir = Directory(home + Platform.pathSeparator + folderName);
    }
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedRoot = dir;
    return dir;
  }

  /// 读取身份文件；不存在时生成新的 RSA 身份并落盘。
  Future<LiveIdentityRecord> loadOrCreateIdentity({
    String deviceName = 'PobRemote',
  }) async {
    final File file = await _file(identityFileName);
    final Map<String, Object?>? stored = await _readJson(file);
    if (stored != null) {
      final ClientIdentity? identity = _identityOf(stored);
      if (identity != null) {
        return LiveIdentityRecord(
          identity: identity,
          uniqueId:
              _asString(stored['uniqueId']) ?? GameStreamPairing.newUniqueId(),
          deviceName: _asString(stored['deviceName']) ?? deviceName,
        );
      }
    }
    final LiveIdentityRecord record = LiveIdentityRecord(
      identity: ClientIdentity.generate(),
      uniqueId: GameStreamPairing.newUniqueId(),
      deviceName: deviceName,
    );
    await saveIdentity(record);
    return record;
  }

  /// 保存身份文件（配对成功换过 uniqueId 时也要回写）。
  Future<void> saveIdentity(LiveIdentityRecord record) async {
    final File file = await _file(identityFileName);
    await _writeJson(file, record.toJson());
  }

  /// 读取设备列表；文件缺失或损坏时返回空列表。
  Future<List<PobrDevice>> loadDevices() async {
    final File file = await _file(devicesFileName);
    final Map<String, Object?>? stored = await _readJson(file);
    if (stored == null) return const <PobrDevice>[];
    return decodeDevices(stored);
  }

  /// 覆盖保存设备列表。
  Future<void> saveDevices(List<PobrDevice> devices) async {
    final File file = await _file(devicesFileName);
    await _writeJson(file, <String, Object?>{
      'version': 1,
      'devices': devices.map(deviceToJson).toList(growable: false),
    });
  }

  /// 单台设备转 JSON。
  static Map<String, Object?> deviceToJson(PobrDevice device) {
    return <String, Object?>{
      'id': device.id,
      'name': device.name,
      'host': device.host,
      'port': device.port,
      'online': device.online,
      if (device.password.isNotEmpty) 'password': device.password,
      if (device.isCrossDesk) 'transport': device.transport,
    };
  }

  /// 从 JSON 读一台设备；字段缺失或类型不对时返回 null。
  static PobrDevice? deviceFromJson(Object? raw) {
    if (raw is! Map) return null;
    final String? id = _asString(raw['id']);
    final String? host = _asString(raw['host']);
    if (id == null || id.isEmpty || host == null || host.isEmpty) return null;
    final int port = _asInt(raw['port']) ?? 47989;
    final String? name = _asString(raw['name']);
    final String transport = _asString(raw['transport']) == 'crossdesk'
        ? 'crossdesk'
        : 'sunshine';
    return PobrDevice(
      id: id,
      name: (name == null || name.isEmpty) ? host : name,
      host: host,
      port: (port >= 1 && port <= 65535) ? port : 47989,
      online: raw['online'] == true || _asString(raw['online']) == 'true',
      password: _asString(raw['password']) ?? '',
      transport: transport,
    );
  }

  /// 从 devices.json 的内容读设备列表，顺带去掉重复 id。
  static List<PobrDevice> decodeDevices(Object? raw) {
    final Object? list = raw is Map ? raw['devices'] : raw;
    if (list is! List) return const <PobrDevice>[];
    final List<PobrDevice> devices = <PobrDevice>[];
    final Set<String> seen = <String>{};
    for (final Object? item in list) {
      final PobrDevice? device = deviceFromJson(item);
      if (device == null || !seen.add(device.id)) continue;
      devices.add(device);
    }
    return devices;
  }

  /// 设备列表转 JSON（供测试与上层复用）。
  static List<Map<String, Object?>> encodeDevices(List<PobrDevice> devices) {
    return devices.map(deviceToJson).toList(growable: false);
  }

  static ClientIdentity? _identityOf(Map<String, Object?> stored) {
    final String? privateKeyPem = _asString(stored['privateKeyPem']);
    final String? certificatePem = _asString(stored['certificatePem']);
    if (privateKeyPem == null ||
        certificatePem == null ||
        privateKeyPem.isEmpty ||
        certificatePem.isEmpty) {
      return null;
    }
    try {
      return ClientIdentity.fromPems(
        privateKeyPem: privateKeyPem,
        certificatePem: certificatePem,
      );
    } catch (_) {
      // PEM 被改坏时当作没有身份：重新生成否则永远配不上对。
      return null;
    }
  }

  Future<File> _file(String name) async {
    final Directory dir = await rootDirectory();
    return File(dir.path + Platform.pathSeparator + name);
  }

  Future<Map<String, Object?>?> _readJson(File file) async {
    if (!await file.exists()) return null;
    try {
      final String text = await file.readAsString();
      if (text.trim().isEmpty) return null;
      final Object? decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      return decoded.map((Object? key, Object? value) {
        return MapEntry<String, Object?>(key.toString(), value);
      });
    } catch (_) {
      // 文件损坏时按“没有数据”处理，不阻塞启动。
      return null;
    }
  }

  Future<void> _writeJson(File file, Map<String, Object?> json) async {
    final String text = const JsonEncoder.withIndent('  ').convert(json);
    final File temp = File('${file.path}.tmp');
    await temp.writeAsString(text, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await temp.rename(file.path);
  }

  static String? _asString(Object? value) {
    if (value == null) return null;
    if (value is String) return value;
    return value.toString();
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
