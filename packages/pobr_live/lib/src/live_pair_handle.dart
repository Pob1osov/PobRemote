import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// LiveServices 的配对句柄：UI 只读 PIN、等待 completed、按需 cancel。
///
/// 配对失败时 completed 保持未完成（PairHandle 的契约同样允许“不再完成”），
/// 失败原因放在 [failure] 里，避免 UI 的 PairingDialog 因为没有错误处理而抛
/// 未捕获的异步异常。
class LivePairHandle implements PairHandle {
  /// 构造一个配对句柄。
  LivePairHandle({required this.pin, required this.host, required this.port});

  @override
  final String pin;

  /// 被控端地址。
  final String host;

  /// 被控端 HTTP 端口（配对走这个端口）。
  final int port;

  /// 当前阶段文案，可直接显示在配对对话框里。
  final ValueNotifier<String> status = ValueNotifier<String>('正在请求配对…');

  /// 失败原因（中文）；成功后保持 null。
  final ValueNotifier<String?> failure = ValueNotifier<String?>(null);

  /// 配对协议日志，排查问题时用。
  final ValueNotifier<String?> lastLog = ValueNotifier<String?>(null);

  final Completer<PobrDevice> _completer = Completer<PobrDevice>();
  bool _cancelled = false;

  /// 是否已被取消。
  bool get isCancelled => _cancelled;

  /// completed 是否已经有结果。
  bool get isCompleted => _completer.isCompleted;

  @override
  Future<PobrDevice> get completed => _completer.future;

  /// 配对成功：把设备交给 UI（取消之后调用会被忽略）。
  void completeDevice(PobrDevice device) {
    if (_cancelled || _completer.isCompleted) return;
    _completer.complete(device);
  }

  /// 配对失败：只记录原因，不结束 completed。
  void failWith(String message) {
    if (_cancelled) return;
    failure.value = message;
    status.value = message;
  }

  @override
  Future<void> cancel() async {
    if (_cancelled) return;
    _cancelled = true;
    status.value = '已取消配对';
    // 按 PairHandle 的契约，取消后 completed 不再完成。
  }
}
