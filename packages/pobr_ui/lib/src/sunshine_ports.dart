/// 本机 Sunshine 被控服务的端口。
///
/// 端口来自 sunshine.conf 的 `port`：配对/网页（HTTP）用它，HTTPS 控制端口是它减五，
/// 网页门户是它加一。用户把 Sunshine 的端口改到别处（端口冲突、同机开多个实例）时，
/// 界面上的端口信息必须跟着变，不能写死 47989 / 47990。
///
/// 桌面端的 `main()` 在解析完环境变量后调用 [configure]；其他端不调用时就是默认值。
class PobrSunshinePorts {
  PobrSunshinePorts._();

  /// 配对与网页（HTTP）端口，默认 47989。
  static int http = 47989;

  /// HTTPS 控制端口，默认 47984。
  static int control = 47984;

  /// 网页门户端口，默认 47990。
  static int portal = 47990;

  /// 覆盖端口；传入非法值（<1 或 >65535）时保留原值。
  static void configure({int? http, int? control, int? portal}) {
    if (_valid(http)) PobrSunshinePorts.http = http!;
    if (_valid(control)) PobrSunshinePorts.control = control!;
    if (_valid(portal)) PobrSunshinePorts.portal = portal!;
  }

  /// 配对（HTTP）端口的显示文本。
  static String get httpText => http.toString();

  /// 网页门户端口的显示文本。
  static String get portalText => portal.toString();

  static bool _valid(int? value) =>
      value != null && value >= 1 && value <= 65535;
}
