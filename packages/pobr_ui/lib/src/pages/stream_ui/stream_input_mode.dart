/// 远控的四种输入模式。
///
/// 语义与原版远控 v4.49.0 对齐，取证来自 APK 解包：
/// - `string/touch_mode` = 「屏幕触控」、`string/pointer_mode` = 「鼠标指针」
///   （`g9.EnumC2469w` 枚举 `TOUCH_MODE` / `POINTER_MODE`，`ScreenGestureFragment.u()` 取值）；
/// - `string/multi_touch_mode` = 「平板触控模式」，`string/init_multi_touch` =
///   「已开启平板触控模式」，`string/open_multi_touch_mode_tip` =
///   「支持多点触控，建议玩原神、杀戮尖塔等游戏触屏版时开启。」
///   （`com.remote.proto.MultiTouchEvent`，被控端需支持平板触控）；
/// - `string/virtual_mouse` = 「虚拟鼠标」（`com.remote.proto.VirtualMouseSwitchReq`）。
///
/// 传输能力限制（如实标注，不造假）：
/// - 屏幕触控 / 鼠标指针 / 虚拟鼠标：CrossDesk 与 Sunshine 两条链路都支持，
///   走绝对定位 + 左右键 + 滚轮。
/// - 平板触控：需要被控端接受多点触控。Sunshine 链路通过
///   `LiSendTouchEvent` 下发真实多点触控；CrossDesk 链路目前只支持单点指针，
///   因此在 CrossDesk 会话里选择该模式时界面会如实提示「当前传输不支持」。
enum StreamInputMode {
  /// 屏幕触控：手指落点直接作为被控端绝对坐标，按住拖动等同左键拖动。
  touch('屏幕触控', '手指落点直接映射到被控端，按住拖动等同左键拖动'),

  /// 鼠标指针：绝对定位 + 长按转右键。
  mouse('鼠标指针', '绝对定位；长按画面约 0.6 秒后松开可发送右键'),

  /// 平板触控：把每根手指作为独立触点下发给被控端（多点触控）。
  tablet('平板触控', '多指独立触点，适合触屏版游戏；需被控端支持平板触控'),

  /// 虚拟鼠标：屏幕上的鼠标指针 + 左键/滚轮/右键三键浮条。
  virtualMouse('虚拟鼠标', '屏幕显示鼠标指针，配左键 / 滚轮 / 右键浮条'),

  ;

  const StreamInputMode(this.label, this.description);

  final String label;
  final String description;

  /// 抽屉里分段控件用到的取值名。
  String get value => name;

  static StreamInputMode fromValue(String value) {
    for (final StreamInputMode mode in values) {
      if (mode.name == value) return mode;
    }
    return StreamInputMode.mouse;
  }
}

/// 模式切换时界面给出的说明（与 APK 文案一致的部分直接引用）。
String streamInputModeNotice(StreamInputMode mode) {
  return switch (mode) {
    StreamInputMode.touch => '已切换为屏幕触控：手指落点直接映射',
    StreamInputMode.mouse => '已切换为鼠标指针：长按约 0.6 秒后松开为右键',
    StreamInputMode.tablet => '已开启平板触控模式',
    StreamInputMode.virtualMouse => '已切换为虚拟鼠标：屏幕显示指针与左键 / 滚轮 / 右键',
  };
}

/// 该模式是否需要被控端的多点触控能力。
bool streamInputModeNeedsMultiTouch(StreamInputMode mode) =>
    mode == StreamInputMode.tablet;

/// 平板触控不可用时的提示（APK `string/multi_touch_unavailable`）。
const String kStreamMultiTouchUnavailable = '被控端系统平板模式功能不可用。';
