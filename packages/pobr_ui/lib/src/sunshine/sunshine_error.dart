import 'package:pobr_sunshine/pobr_sunshine.dart';

/// 把任意异常翻译成可以直接展示给用户的中文提示。
String describeSunshineError(Object error) {
  if (error is SunshineNotConfiguredException) {
    return 'Sunshine 还没有设置门户账号：请先在浏览器打开 https://127.0.0.1:47990/ 完成初始设置，再回到这里登录。';
  }
  if (error is SunshineAuthException) {
    if (error.statusCode == 403) {
      return 'Sunshine 拒绝了这次访问：门户只允许本机访问，请确认你正在这台电脑上操作。';
    }
    return '门户登录失败：用户名或密码不正确。请填写 Sunshine 网页门户的账号。';
  }
  if (error is SunshineValidationException) {
    if (error.issues.isEmpty) return '配置校验未通过，请检查输入。';
    return '配置校验未通过：${error.issues.join('；')}';
  }
  if (error is SunshineNetworkException) {
    return '连不上 Sunshine 门户：请确认 Sunshine 正在运行，并且 47990 端口没有被其它程序占用。';
  }
  if (error is SunshineApiException) {
    final String raw = error.error ?? '';
    if (raw.isNotEmpty) return 'Sunshine 返回错误：$raw';
    return 'Sunshine 返回错误：${error.message}';
  }
  if (error is SunshineException) {
    return error.message.isEmpty ? 'Sunshine 操作失败。' : error.message;
  }
  if (error is FormatException) {
    return '数据格式不正确：${error.message}';
  }
  return '操作失败：$error';
}

/// 判断异常是不是鉴权/未配置类错误（这类错误应该退回登录界面）。
bool sunshineErrorIsAuth(Object error) => error is SunshineAuthException;

/// 判断异常是不是网络层错误（Sunshine 没运行或端口不通）。
bool sunshineErrorIsOffline(Object error) => error is SunshineNetworkException;

/// 连接状态的中文描述。
String describeSunshinePhase(bool connected, bool connecting) {
  if (connected) return '已连接 Sunshine 门户';
  if (connecting) return '正在连接 Sunshine 门户…';
  return '尚未连接 Sunshine 门户';
}
