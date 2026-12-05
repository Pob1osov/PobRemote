/// Windows 端左侧栏可切换的页面。
enum PobrDesktopSection {
  /// 我的设备（默认页）。
  devices,

  /// 全部设备。
  allDevices,

  /// 收藏设备。
  favorites,

  /// 设置。
  settings,
}

/// 左侧栏分组的文案与顺序（UU 版结构）。
abstract final class PobrSidebarLabels {
  /// 产品名（左上角 logo 文字）。
  static const String brand = 'PobR';

  /// 分组「我的设备」。
  static const String myDevices = '我的设备';

  /// 行「全部设备」。
  static const String allDevices = '全部设备';

  /// 行「收藏设备」。
  static const String favorites = '收藏设备';

  /// 底部行「设置」。
  static const String settings = '设置';
}
