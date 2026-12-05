/// Sunshine 配对端点的形态。
///
/// 上游官方 Sunshine 与部分下游/精简分支对 `/api/pin` 的实现不同：
/// * 官方版本 `GET /api/pin` 返回待确认配对请求列表，`POST /api/pin` 用
///   `pairing_id` + PIN 批准其中一条；
/// * 精简分支（例如本机墨鱼版 v2026.1031.121458）只注册了 `POST /api/pin`，
///   `GET` 直接返回 444/404/405 等状态，`POST` 只需要 `name` + `pin`。
///
/// 探测一次后按 (host, portalPort) 缓存，UI 据此在「列表批准」与
/// 「名称 + PIN 提交」两种交互之间切换。
enum SunshinePinEndpointMode {
  /// 该实例提供配对请求列表（`GET /api/pin` 可读）。
  pendingList,

  /// 该实例没有可用的配对请求列表端点，只能按「名称 + PIN」提交。
  submitForm,
}

/// `GET /api/pin` 的探测结果。
class SunshinePinProbeResult {
  /// 列表模式。
  const SunshinePinProbeResult.pendingList()
      : mode = SunshinePinEndpointMode.pendingList,
        reason = null,
        statusCode = null;

  /// 提交表单模式；[reason] 是给人看的中文说明（为什么判定没有列表端点），
  /// [statusCode] 是触发判定的 HTTP 状态码（响应无法解析时仍为 200）。
  const SunshinePinProbeResult.submitForm({
    required String this.reason,
    this.statusCode,
  }) : mode = SunshinePinEndpointMode.submitForm;

  /// 判定出的端点形态。
  final SunshinePinEndpointMode mode;

  /// 判定为提交表单模式的原因（中文，可直接展示给用户）。
  final String? reason;

  /// 触发判定的 HTTP 状态码。
  final int? statusCode;

  /// 是否应该显示「名称 + 4 位 PIN」提交表单。
  bool get isSubmitForm => mode == SunshinePinEndpointMode.submitForm;

  /// 是否应该显示待配对请求列表。
  bool get isPendingList => mode == SunshinePinEndpointMode.pendingList;

  @override
  String toString() => 'SunshinePinProbeResult(' +
      mode.name +
      (statusCode == null ? '' : ', HTTP ' + statusCode.toString()) +
      (reason == null ? '' : ', ' + reason!) +
      ')';
}
