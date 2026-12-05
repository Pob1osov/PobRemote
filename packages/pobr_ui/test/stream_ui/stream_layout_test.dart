import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_layout.dart';

void main() {
  test('1600 宽画布保持 UU 原始 HUD/工具轨宽度', () {
    expect(streamHudWidthFor(1600), kStreamHudWidth);
    expect(streamToolRailWidthFor(1600), kStreamToolRailWidth);
    expect(streamDrawerRightGapFor(1600), kStreamDrawerRightGap);
  });

  test('2244 物理宽真机（1122 逻辑宽）按比例收窄控制层', () {
    final double hud = streamHudWidthFor(1122);
    final double rail = streamToolRailWidthFor(1122);
    expect(hud, lessThan(kStreamHudWidth));
    expect(hud, greaterThanOrEqualTo(124));
    expect(rail, lessThan(kStreamToolRailWidth));
    expect(rail, greaterThanOrEqualTo(72));
  });
}
