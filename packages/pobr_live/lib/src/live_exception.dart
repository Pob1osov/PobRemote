/// LiveServices 抛出的、可以直接展示给用户的中文异常。
///
/// toString() 只返回消息本身，因为串流页会把 error.toString() 直接显示在界面上。
class LiveServiceException implements Exception {
  /// 构造一个带中文说明的异常。
  LiveServiceException(this.message, {this.cause});

  /// 面向用户的说明。
  final String message;

  /// 原始异常，便于排查。
  final Object? cause;

  @override
  String toString() => message;
}
