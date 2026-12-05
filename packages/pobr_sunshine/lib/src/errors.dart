/// pobr_sunshine 抛出的所有异常的基类。
class SunshineException implements Exception {
  /// 构造一个异常。
  SunshineException(this.message, {this.statusCode, this.error});

  /// 面向用户的中文说明。
  final String message;

  /// HTTP 状态码（网络层失败时为 `null`）。
  final int? statusCode;

  /// 服务端返回的 `error` 字段原文（如有）。
  final String? error;

  @override
  String toString() {
    final StringBuffer buffer = StringBuffer('SunshineException: ')..write(message);
    if (statusCode != null) buffer.write(' [HTTP ' + statusCode.toString() + ']');
    if (error != null && error!.isNotEmpty) buffer.write(' — ' + error!);
    return buffer.toString();
  }
}

/// 鉴权失败：用户名/密码错误，或来源 IP 不被允许（HTTP 401/403）。
class SunshineAuthException extends SunshineException {
  /// 构造鉴权异常。
  SunshineAuthException(super.message, {super.statusCode, super.error});
}

/// Sunshine 还没设置账号：未配置用户名时会 302 跳转到 `/welcome`。
class SunshineNotConfiguredException extends SunshineAuthException {
  /// 构造“尚未设置账号”异常。
  SunshineNotConfiguredException(super.message);
}

/// 服务端明确返回错误（HTTP 4xx/5xx，或 JSON 里 `status:false`）。
class SunshineApiException extends SunshineException {
  /// 构造 API 异常。
  SunshineApiException(super.message, {super.statusCode, super.error});
}

/// 提交「名称 + 4 位 PIN」时服务端明确回答没有匹配的待配对请求。
///
/// 精简分支（只注册 `POST /api/pin`）在没有匹配的配对会话时返回
/// `{"status":false}`，既可能是 PIN 错了，也可能是主控端还没发起配对，
/// 所以文案同时覆盖这两种可能，并给出下一步动作。
class SunshinePinRejectedException extends SunshineApiException {
  /// 构造「没有匹配的配对请求」异常。
  SunshinePinRejectedException({String? error})
      : super(
          '没有匹配的待配对请求，或 PIN 不正确，请让主控端重新发起配对',
          error: error,
        );
}

/// 网络层失败：连接被拒、TLS 握手失败、超时等。
class SunshineNetworkException extends SunshineException {
  /// 构造网络异常，[cause] 保留原始异常便于排查。
  SunshineNetworkException(super.message, {this.cause});

  /// 原始异常对象。
  final Object? cause;
}

/// 保存前的本地校验失败，[issues] 是全部不合法项（中文）。
class SunshineValidationException extends SunshineException {
  /// 构造校验异常。
  SunshineValidationException(this.issues)
      : super('配置校验未通过:' + issues.map((String e) => '\n· ' + e).join(''));

  /// 全部校验失败项。
  final List<String> issues;
}
