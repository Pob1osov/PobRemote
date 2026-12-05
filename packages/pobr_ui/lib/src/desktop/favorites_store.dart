import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// 收藏设备：只存展示与连接需要的最小字段。
@immutable
class PobrFavoriteDevice {
  const PobrFavoriteDevice({
    required this.id,
    required this.name,
    required this.host,
    this.port = 47989,
    this.platform = 'pc',
    this.note = '',
  });

  /// 从 JSON 还原；字段不合法时返回 null（坏数据不阻塞整份收藏）。
  static PobrFavoriteDevice? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? name = raw['name'];
    final Object? host = raw['host'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String) return null;
    if (host is! String) return null;
    final Object? port = raw['port'];
    final Object? platform = raw['platform'];
    final Object? note = raw['note'];
    return PobrFavoriteDevice(
      id: id,
      name: name,
      host: host,
      port: port is int && port > 0 && port <= 65535 ? port : 47989,
      platform: platform is String && platform.isNotEmpty ? platform : 'pc',
      note: note is String ? note : '',
    );
  }

  /// 设备唯一 id（与 PobrDevice.id 对齐）。
  final String id;

  /// 展示名。
  final String name;

  /// 主机地址。
  final String host;

  /// 配对端口。
  final int port;

  /// 'pc' 或 'phone'（决定列表用什么平台图标）。
  final String platform;

  /// 备注/来源说明。
  final String note;

  /// host:port。
  String get endpoint => '$host:$port';

  /// 是否手机/平板。
  bool get isPhone => platform == 'phone';

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'host': host,
      'port': port,
      'platform': platform,
      'note': note,
    };
  }
}

/// 收藏设备本地持久化：%APPDATA%\\PobR\\favorites.json（不加三方依赖）。
///
/// 只负责收藏这一件事；读写失败不会抛给界面，错误放在 [error] 里。
class PobrFavoritesStore extends ChangeNotifier {
  PobrFavoritesStore({File? file}) : _file = file ?? defaultFile();

  static PobrFavoritesStore? _shared;

  /// 测试注入点：设成临时文件上的 store，测试结束置回 null。
  static PobrFavoritesStore? sharedOverride;

  /// 全应用共享的收藏实例（各页共用同一份内存状态）。
  static PobrFavoritesStore get shared =>
      sharedOverride ?? (_shared ??= PobrFavoritesStore()..load());

  /// 默认落盘位置：%APPDATA%\\PobR\\favorites.json。
  static File defaultFile() {
    final Map<String, String> env = Platform.environment;
    final String? appData = env['APPDATA'];
    final String? localAppData = env['LOCALAPPDATA'];
    final String? home = env['HOME'];
    final String base = appData ?? localAppData ?? home ?? Directory.systemTemp.path;
    return File('$base${Platform.pathSeparator}PobR${Platform.pathSeparator}favorites.json');
  }

  final File _file;

  List<PobrFavoriteDevice> _favorites = const <PobrFavoriteDevice>[];
  bool _loading = true;
  String? _error;

  /// 当前收藏（按添加顺序）。
  List<PobrFavoriteDevice> get favorites =>
      List<PobrFavoriteDevice>.unmodifiable(_favorites);

  /// 是否还在读盘。
  bool get isLoading => _loading;

  /// 最近一次读/写失败的中文提示。
  String? get error => _error;

  /// 落盘文件路径（测试与报告用）。
  String get filePath => _file.path;

  /// 从磁盘读取收藏。
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      if (await _file.exists()) {
        final String text = await _file.readAsString();
        final Object? decoded = text.trim().isEmpty ? null : jsonDecode(text);
        final Object? list = decoded is Map ? decoded['devices'] : decoded;
        if (list is List) {
          final List<PobrFavoriteDevice> parsed = <PobrFavoriteDevice>[];
          for (final Object? item in list) {
            final PobrFavoriteDevice? device = PobrFavoriteDevice.tryParse(item);
            if (device == null) continue;
            if (parsed.any((PobrFavoriteDevice existing) => existing.id == device.id)) {
              continue;
            }
            parsed.add(device);
          }
          _favorites = parsed;
        } else {
          _favorites = const <PobrFavoriteDevice>[];
        }
      } else {
        _favorites = const <PobrFavoriteDevice>[];
      }
    } catch (error) {
      _error = '读取收藏失败：$error';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// 是否已收藏。
  bool contains(String id) =>
      _favorites.any((PobrFavoriteDevice device) => device.id == id);

  /// 添加收藏（同一 id 视为覆盖）。
  Future<void> add(PobrFavoriteDevice device) async {
    _favorites = <PobrFavoriteDevice>[
      for (final PobrFavoriteDevice existing in _favorites)
        if (existing.id != device.id) existing,
      device,
    ];
    notifyListeners();
    await _save();
  }

  /// 移除收藏。
  Future<void> remove(String id) async {
    if (!contains(id)) return;
    _favorites = <PobrFavoriteDevice>[
      for (final PobrFavoriteDevice existing in _favorites)
        if (existing.id != id) existing,
    ];
    notifyListeners();
    await _save();
  }

  /// 收藏/取消收藏，返回操作后是否处于收藏状态。
  Future<bool> toggle(PobrFavoriteDevice device) async {
    if (contains(device.id)) {
      await remove(device.id);
      return false;
    }
    await add(device);
    return true;
  }

  Future<void> _save() async {
    try {
      await _file.parent.create(recursive: true);
      await _file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(<String, Object?>{
          'version': 1,
          'devices': <Object?>[
            for (final PobrFavoriteDevice device in _favorites) device.toJson(),
          ],
        }),
        flush: true,
      );
      _error = null;
    } catch (error) {
      _error = '保存收藏失败：$error';
      notifyListeners();
    }
  }
}
