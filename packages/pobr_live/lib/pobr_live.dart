/// PobR 真实服务层：把 GameStream 客户端（pobr_core）、原生解码层（pobr_native）
/// 与 Sunshine 配置客户端（pobr_sunshine）接到 pobr_ui 的 PobrServices 契约上。
library;

export 'src/crossdesk_session.dart';
export 'src/display_target.dart';
export 'src/live_exception.dart';
export 'src/live_pair_handle.dart';
export 'src/live_services.dart';
export 'src/live_store.dart';
export 'src/live_stream.dart';
