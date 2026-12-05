/// 串流控制层的显示策略。
///
/// 对应 UU 远控「更多 → 自动隐藏工具栏」里的三个单选（见
/// E:\\POBR\\_e2e\\uu_rc\\16_autohide.png）——它不是一个秒数，而是三态开关：
/// 「按键映射启用时隐藏」/「全局隐藏」/「不隐藏」。
///
/// v113 起串流页不再有 3600ms 硬编码自动隐藏，默认「常驻」。
enum StreamControlVisibility {
  /// 常驻：控制层一直显示（默认）。
  always('常驻'),

  /// 按键映射启用时隐藏：映射功能尚未接入，所以当前等同于常驻。
  duringMapping('按键映射时隐藏'),

  /// 全局隐藏：整个控制层收起，长按画面可以再次唤出。
  global('全局隐藏');

  const StreamControlVisibility(this.label);

  /// 抽屉里显示的中文标签。
  final String label;

  /// 这一策略下控制层此刻是否可见。
  ///
  /// [revealed] 只在 [global] 下有意义：全局隐藏时由长按画面把它打开。
  bool shows({bool revealed = false}) {
    switch (this) {
      case StreamControlVisibility.always:
      case StreamControlVisibility.duringMapping:
        return true;
      case StreamControlVisibility.global:
        return revealed;
    }
  }

  /// 从枚举名还原（抽屉里的 LensChoices 用字符串值）。
  static StreamControlVisibility fromValue(String value) {
    for (final StreamControlVisibility item in values) {
      if (item.name == value) {
        return item;
      }
    }
    return StreamControlVisibility.always;
  }
}
