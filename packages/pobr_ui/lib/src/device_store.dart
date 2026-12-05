import 'package:flutter/foundation.dart';

import 'services.dart';

/// 设备列表状态。
class PobrDeviceStore extends ChangeNotifier {
  PobrDeviceStore(this._services);

  final PobrServices _services;
  List<PobrDevice> _devices = const <PobrDevice>[];
  bool _loading = true;
  Object? _error;

  List<PobrDevice> get devices => _devices;
  bool get isLoading => _loading;
  Object? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final loaded = await _services.loadDevices();
      _devices = loaded;
    } catch (error) {
      _error = error;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> add(PobrDevice device) async {
    final next = <PobrDevice>[
      for (final existing in _devices)
        if (existing.id != device.id) existing,
      device,
    ];
    _devices = next;
    notifyListeners();
    await _services.saveDevices(next);
  }

  Future<void> remove(String id) async {
    final next = <PobrDevice>[
      for (final existing in _devices)
        if (existing.id != id) existing,
    ];
    _devices = next;
    notifyListeners();
    await _services.saveDevices(next);
  }
}
