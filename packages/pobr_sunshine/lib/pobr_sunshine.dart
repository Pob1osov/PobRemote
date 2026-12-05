/// Sunshine（被控端）网页控制台 HTTP API 的 Dart 封装。
///
/// 主要入口是 [SunshineClient]；配置模型是 [SunshineConfig]，它覆盖
/// `sunshine.conf` 的全部配置键（键名与 Sunshine 源码 config.cpp 完全一致）。
library;

export 'src/apps.dart';
export 'src/client.dart';
export 'src/codec.dart';
export 'src/config.dart';
export 'src/errors.dart';
export 'src/pin_endpoint.dart';
export 'src/state.dart';
