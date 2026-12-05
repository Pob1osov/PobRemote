/// PobR 对等服务的错误模型。
///
/// 所有错误都带一个稳定的 [PeerException.code]（见 [PeerErrorCode]），
/// HTTP 服务端把它写进 JSON：`{"error":{"code":"...","message":"...","status":404}}`。
library;

/// 协议错误码。字符串值是协议的一部分，不要随意改名。
abstract final class PeerErrorCode {
  /// 缺少 token（HTTP 401）。
  static const String authRequired = 'AUTH_REQUIRED';

  /// token 错误（HTTP 401）。
  static const String authInvalid = 'AUTH_INVALID';

  /// 参数缺失或非法（HTTP 400）。
  static const String badRequest = 'BAD_REQUEST';

  /// 路径规范化后逃出共享根目录（HTTP 403）。
  static const String forbiddenPath = 'FORBIDDEN_PATH';

  /// 路径不存在（HTTP 404）。
  static const String notFound = 'NOT_FOUND';

  /// 目标已存在且不允许覆盖（HTTP 409）。
  static const String alreadyExists = 'ALREADY_EXISTS';

  /// 目录非空且未指定 recursive（HTTP 409）。
  static const String directoryNotEmpty = 'DIRECTORY_NOT_EMPTY';

  /// 期望文件却拿到目录（HTTP 409）。
  static const String isADirectory = 'IS_A_DIRECTORY';

  /// 期望目录却拿到文件（HTTP 400）。
  static const String notADirectory = 'NOT_A_DIRECTORY';

  /// 上传超过 maxUploadBytes（HTTP 413）。
  static const String payloadTooLarge = 'PAYLOAD_TOO_LARGE';

  /// 功能不支持，例如对非图片请求缩略图（HTTP 415）。
  static const String unsupported = 'UNSUPPORTED';

  /// HTTP 方法不对（HTTP 405）。
  static const String methodNotAllowed = 'METHOD_NOT_ALLOWED';

  /// 路由不存在（HTTP 404）。
  static const String routeNotFound = 'ROUTE_NOT_FOUND';

  /// 服务端内部错误（HTTP 500）。
  static const String internal = 'INTERNAL';

  /// 服务端忙或暂时不可用（HTTP 503）。
  static const String unavailable = 'UNAVAILABLE';

  /// 客户端主动取消传输（不落到 HTTP 状态码，客户端本地抛）。
  static const String cancelled = 'CANCELLED';

  /// 客户端连不上服务端（HTTP 状态码 0）。
  static const String connectionFailed = 'CONNECTION_FAILED';

  /// 服务端返回了无法解析的响应。
  static const String protocol = 'PROTOCOL';

  /// 终端子进程启动失败。
  static const String terminalStartFailed = 'TERMINAL_START_FAILED';

  /// 终端会话已关闭。
  static const String terminalClosed = 'TERMINAL_CLOSED';

  /// 终端会话空闲超时（心跳丢失）。
  static const String terminalTimeout = 'TERMINAL_TIMEOUT';

  /// UPnP：没有发现 IGD。
  static const String upnpNoGateway = 'UPNP_NO_GATEWAY';

  /// UPnP：设备描述里没有 WANIPConnection/WANPPPConnection 服务。
  static const String upnpNoService = 'UPNP_NO_SERVICE';

  /// UPnP：网关拒绝操作（无权限，UPnP 错误码 606/501 等）。
  static const String upnpNoPermission = 'UPNP_NO_PERMISSION';

  /// UPnP：端口映射冲突（UPnP 错误码 718）。
  static const String upnpConflict = 'UPNP_CONFLICT';

  /// UPnP：映射不存在（UPnP 错误码 714）。
  static const String upnpMappingNotFound = 'UPNP_MAPPING_NOT_FOUND';

  /// UPnP：HTTP 层失败（设备描述、SOAP 请求）。
  static const String upnpHttp = 'UPNP_HTTP';

  /// UPnP：XML/SOAP 解析失败。
  static const String upnpParse = 'UPNP_PARSE';

  /// UPnP：SOAP Fault（带 [UpnpException.upnpErrorCode]）。
  static const String upnpSoap = 'UPNP_SOAP';
}

/// 把错误码映射成 HTTP 状态码（客户端解析不到 status 时兜底用）。
int httpStatusForErrorCode(String code) {
  switch (code) {
    case PeerErrorCode.authRequired:
    case PeerErrorCode.authInvalid:
      return 401;
    case PeerErrorCode.badRequest:
    case PeerErrorCode.notADirectory:
      return 400;
    case PeerErrorCode.forbiddenPath:
      return 403;
    case PeerErrorCode.notFound:
    case PeerErrorCode.routeNotFound:
      return 404;
    case PeerErrorCode.methodNotAllowed:
      return 405;
    case PeerErrorCode.alreadyExists:
    case PeerErrorCode.directoryNotEmpty:
    case PeerErrorCode.isADirectory:
      return 409;
    case PeerErrorCode.payloadTooLarge:
      return 413;
    case PeerErrorCode.unsupported:
      return 415;
    case PeerErrorCode.unavailable:
      return 503;
    case PeerErrorCode.cancelled:
      return 499;
    case PeerErrorCode.connectionFailed:
    case PeerErrorCode.protocol:
      return 0;
    case PeerErrorCode.internal:
    default:
      return 500;
  }
}

/// PobR 对等服务的基础异常。所有具体异常都继承它。
class PeerException implements Exception {
  PeerException(
    this.code,
    this.message, {
    int? statusCode,
    this.path,
    this.cause,
  }) : statusCode = statusCode ?? httpStatusForErrorCode(code);

  /// 稳定错误码，见 [PeerErrorCode]。
  final String code;

  /// 给人看的说明（中文，可直接显示在 UI）。
  final String message;

  /// HTTP 状态码；纯客户端错误为 0。
  final int statusCode;

  /// 相关路径（如果适用），用于 UI 定位。
  final String? path;

  /// 原始异常，便于日志。
  final Object? cause;

  /// 协议里的错误 JSON。
  Map<String, Object?> toJson() => <String, Object?>{
    'error': <String, Object?>{
      'code': code,
      'message': message,
      'status': statusCode,
      if (path != null) 'path': path,
    },
  };

  @override
  String toString() {
    final String suffix = path == null ? '' : ' path=$path';
    return 'PeerException($code, $message$suffix)';
  }
}

/// 401：缺少或错误的访问码。
class PeerAuthException extends PeerException {
  PeerAuthException([
    String message = '访问码无效或未提供',
    String code = PeerErrorCode.authInvalid,
  ]) : super(code, message);
}

/// 400：请求参数不合法。
class PeerBadRequestException extends PeerException {
  PeerBadRequestException(String message, {String? path})
    : super(PeerErrorCode.badRequest, message, path: path);
}

/// 403：路径逃出了共享根目录。
class PeerPathException extends PeerException {
  PeerPathException(String message, {String? path, Object? cause})
    : super(
        PeerErrorCode.forbiddenPath,
        message,
        path: path,
        cause: cause,
      );
}

/// 404：路径不存在。
class PeerNotFoundException extends PeerException {
  PeerNotFoundException([String message = '路径不存在', String? path])
    : super(PeerErrorCode.notFound, message, path: path);
}

/// 409：目标已存在，或目录非空。
class PeerConflictException extends PeerException {
  PeerConflictException(
    String message, {
    String code = PeerErrorCode.alreadyExists,
    String? path,
  }) : super(code, message, path: path);
}

/// 413：上传体太大。
class PeerPayloadTooLargeException extends PeerException {
  PeerPayloadTooLargeException(String message, {String? path})
    : super(PeerErrorCode.payloadTooLarge, message, path: path);
}

/// 415：功能不支持。
class PeerUnsupportedException extends PeerException {
  PeerUnsupportedException(String message, {String? path})
    : super(PeerErrorCode.unsupported, message, path: path);
}

/// 客户端连不上服务端。
class PeerConnectionException extends PeerException {
  PeerConnectionException(String message, {Object? cause, String? path})
    : super(
        PeerErrorCode.connectionFailed,
        message,
        path: path,
        cause: cause,
      );
}

/// 客户端解析响应失败，或服务端返回了非协议内容。
class PeerProtocolException extends PeerException {
  PeerProtocolException(String message, {Object? cause})
    : super(PeerErrorCode.protocol, message, cause: cause);
}

/// 服务端返回的非 2xx 响应（未映射到更具体的类型时）。
class PeerHttpException extends PeerException {
  PeerHttpException(
    super.code,
    super.message, {
    required int super.statusCode,
    super.path,
  });
}

/// 客户端主动取消传输。
class TransferCancelledException extends PeerException {
  TransferCancelledException([String message = '传输已取消'])
    : super(PeerErrorCode.cancelled, message);
}

/// 终端相关错误。
class TerminalException extends PeerException {
  TerminalException(
    String super.code,
    super.message, {
    super.statusCode,
    super.cause,
  });
}

/// UPnP 相关错误。
class UpnpException extends PeerException {
  UpnpException(
    String super.code,
    super.message, {
    this.upnpErrorCode,
    this.soapAction,
    super.cause,
  });

  /// UPnP 设备的原始 errorCode（例如 718 = ConflictInMappingEntry）。
  final int? upnpErrorCode;

  /// 出错时执行的 SOAP action 名（不含 serviceType）。
  final String? soapAction;

  /// 设备错误码的中文解释（如果认识）。
  String get upnpReason {
    switch (upnpErrorCode) {
      case 501:
        return '网关不支持该操作';
      case 606:
        return '没有权限执行该操作';
      case 713:
        return '映射列表下标不存在';
      case 714:
        return '指定的端口映射不存在';
      case 718:
        return '外部端口已被占用或与现有映射冲突';
      case 724:
        return '同一端口不能同时映射两种协议';
      case 725:
        return '只允许保留端口（可能被运营商限制）';
      default:
        return '网关返回错误';
    }
  }

  @override
  String toString() {
    final String extra = upnpErrorCode == null
        ? ''
        : ' upnp=$upnpErrorCode($upnpReason)';
    return 'UpnpException($code,$message$extra)';
  }
}
