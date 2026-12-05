import 'package:material_ui/material_ui.dart';

import 'hand_drawn_icons.dart';
import 'lens/kit/lens_kit_tokens.dart';
import 'lens/dock_lens.dart';
import 'lens/lens_geometry.dart';
import 'lens/lens_press_scale.dart';
import 'lens/lens_tokens.dart';
import 'lens/plus_mark.dart';
import 'liquid_glass.dart';
import 'smooth_rrect.dart';
import 'theme.dart';

enum PobrDockSection { devices, addDevice, settings }

// 槽位与镜片几何（逻辑像素）。来源：lens 设计系统 tokens
// radius.chrome 14 / radius.lens 60 / 44px 可达尺寸，按 PobR 的 52px 图标底盘放大。
//   主尺寸 52 / 56 / 52，横轴统一 56，间距 10 -> 内容 180 x 56。
//   透镜 72 x 72：与载体共用 [LensGeometry.dockBorderRadius]（60% 平滑圆角），
//   相对载体 76 高四周留 2px 内缩，所以透镜轮廓与 Dock 外框曲率同源、不是 RRect 近似。
const double _kSlotIcon = 52;
const double _kSlotAdd = 56;
const double _kSlotCross = 56;
const double _kSlotGap = 10;
const double _kLensMain = 72;
const double _kLensCross = 72;

/// 载体圆角定义见 [LensGeometry]：横向 32 / 纵向 30，平滑因子 0.6。
/// 透镜必须引用同一个定义，测试会断言两者的 SmoothBorderRadius 完全相等。

/// 悬浮 Dock。移动端为底部横向，桌面端为左侧纵向；不含任何文字标签。
///
/// 载体是液态玻璃（模糊 + 饱和度 + 渐变描边 + 内高光 + 外阴影），
/// 上层浮着一枚可拖动的透镜（见 [LensDock]），默认停在选中项上。
class PobrDock extends StatelessWidget {
  const PobrDock({
    super.key,
    required this.selected,
    required this.onSelected,
    this.vertical = false,
    this.devicesGlyph = PobrGlyph.monitor,
    this.material = LensMaterial.thick,
    this.selectOnSnap = true,
    this.lensEnabled = true,
  });

  /// 当前选中项。透镜默认停在这个槽位。
  final PobrDockSection selected;

  /// 点击槽位或把透镜拖到别的槽位后回调。
  final ValueChanged<PobrDockSection> onSelected;

  /// 纵向（Windows 左侧）排列。
  final bool vertical;

  /// 设备槽位图标。
  final PobrGlyph devicesGlyph;

  /// 透镜材质：clear / soft / thick（默认厚玻璃，与设计系统一致）。
  final LensMaterial material;

  /// 透镜松手吸附后是否同步切换选中项。
  final bool selectOnSnap;

  /// 是否显示可拖动的透镜。
  final bool lensEnabled;

  static const List<Key> _slotKeys = <Key>[
    ValueKey<String>('pobr-dock-devices'),
    ValueKey<String>('pobr-dock-add'),
    ValueKey<String>('pobr-dock-settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);

    return LiquidGlass(
      borderRadius: LensGeometry.dockBorderRadius(vertical: vertical),
      padding: EdgeInsets.symmetric(
        horizontal: vertical ? 10 : 12,
        vertical: vertical ? 12 : 10,
      ),
      tint: Color.alphaBlend(
        palette.glassTint.withValues(alpha: palette.isDark ? 0.16 : 0.30),
        palette.glassTint,
      ),
      opacity: palette.isDark ? 0.50 : 0.40,
      blur: 26,
      child: LensDock(
        vertical: vertical,
        selectedIndex: selected.index,
        slotMainExtents: const <double>[_kSlotIcon, _kSlotAdd, _kSlotIcon],
        slotCrossExtent: _kSlotCross,
        slotGap: _kSlotGap,
        slotKeys: _slotKeys,
        material: material,
        lensMainExtent: _kLensMain,
        lensCrossExtent: _kLensCross,
        selectOnSnap: selectOnSnap,
        lensEnabled: lensEnabled,
        onSlotSelected: (int index) => onSelected(PobrDockSection.values[index]),
        slotBuilder: _buildSlot,
      ),
    );
  }

  Widget _buildSlot(BuildContext context, int index, bool selected) {
    switch (PobrDockSection.values[index]) {
      case PobrDockSection.devices:
        return _DockIconButton(
          glyph: devicesGlyph,
          selected: selected,
          semanticLabel: '我的设备',
          pressKey: const ValueKey<String>('pobr-dock-devices-scale'),
          onTap: () => onSelected(PobrDockSection.devices),
        );
      case PobrDockSection.addDevice:
        return _AddDeviceButton(
          selected: selected,
          pressKey: const ValueKey<String>('pobr-dock-add-scale'),
          onTap: () => onSelected(PobrDockSection.addDevice),
        );
      case PobrDockSection.settings:
        return _DockIconButton(
          glyph: PobrGlyph.gear,
          selected: selected,
          semanticLabel: '设置',
          pressKey: const ValueKey<String>('pobr-dock-settings-scale'),
          onTap: () => onSelected(PobrDockSection.settings),
        );
    }
  }
}

/// 52x52 图标底盘：选中时浮起一块柔和高亮 + 底部 2px 圆点（被透镜放大后仍有层次）。
class _DockIconButton extends StatelessWidget {
  const _DockIconButton({
    required this.glyph,
    required this.selected,
    required this.onTap,
    required this.semanticLabel,
    required this.pressKey,
  });

  final PobrGlyph glyph;
  final bool selected;
  final VoidCallback onTap;
  final String semanticLabel;

  /// 按压弹簧的状态 key，供测试按槽位取 [LensPressScaleState]。
  final Key pressKey;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final bool isDark = palette.isDark;
    final Color highlight = isDark
        ? const Color(0xFFFFFFFF).withValues(alpha: 0.14)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.62);

    return Center(
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticLabel,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          // 按下缩到 0.90、松手弹回（选中项 1.06），由弹簧驱动而非硬切。
          child: LensPressScale(
            key: pressKey,
            baseScale: selected ? LensMotion.selectedScale : 1,
            onTap: onTap,
            child: SizedBox(
              width: _kSlotIcon,
              height: _kSlotIcon,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _SelectedPlate(
                        selected: selected,
                        isDark: isDark,
                        highlight: highlight,
                      ),
                    ),
                  ),
                  HandDrawnIcon(
                    glyph,
                    size: 25,
                    color: palette.text.withValues(
                      alpha: selected ? 0.96 : 0.48,
                    ),
                  ),
                  Positioned(
                    bottom: 7,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        opacity: selected ? 1 : 0,
                        child: Center(
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: const BoxDecoration(
                              color: PobrColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 选中底盘：60% 平滑圆角（18px）+ 玻璃填充 + 1px 白描边 + 品牌色外发光。
class _SelectedPlate extends StatelessWidget {
  const _SelectedPlate({
    required this.selected,
    required this.isDark,
    required this.highlight,
  });

  final bool selected;
  final bool isDark;
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    // 选中底盘与 lens kit 的 Dock 指示器同源：圆角取 [LensKitTokens.radiusDockIndicator]，
    // 仍走 60% 平滑圆角，外形与透镜、载体保持同一曲率族。
    const double plateRadius = LensKitTokens.radiusDockIndicator;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      opacity: selected ? 1.0 : 0.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(plateRadius),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: PobrColors.primary.withValues(
                alpha: isDark ? 0.22 : 0.18,
              ),
              blurRadius: 16,
              spreadRadius: -2,
            ),
          ],
        ),
        child: ClipPath(
          clipper: SmoothRRectClipper(
            borderRadius: smoothBorderRadius(plateRadius),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: highlight,
              border: Border.all(
                color: const Color(0xFFFFFFFF).withValues(
                  alpha: isDark ? 0.16 : 0.55,
                ),
                width: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 添加设备：唯一的实心按钮，60% 平滑圆角方块，底色 #00C8C8，中央白色加号。
class _AddDeviceButton extends StatelessWidget {
  const _AddDeviceButton({
    required this.onTap,
    required this.pressKey,
    this.selected = false,
  });

  final VoidCallback onTap;
  final bool selected;

  /// 按压弹簧的状态 key（加号常驻 1.0，点击时只有一次脉冲）。
  final Key pressKey;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        button: true,
        selected: selected,
        label: '添加设备',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          // 加号是“添加”入口而不是选中态：稳定缩放保持 1.0，只有按压脉冲。
          child: LensPressScale(
            key: pressKey,
            onTap: onTap,
            child: SmoothPanel(
              width: _kSlotAdd,
              height: _kSlotAdd,
              borderRadius: smoothBorderRadius(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xFF35E2E2),
                  PobrColors.primary,
                  Color(0xFF00AFAF),
                ],
                stops: <double>[0.0, 0.55, 1.0],
              ),
              borderGradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0x99FFFFFF), Color(0x00FFFFFF)],
              ),
              borderWidth: 1,
              innerHighlight: true,
              shadows: <BoxShadow>[
                BoxShadow(
                  color: PobrColors.primary.withValues(
                    alpha: selected ? 0.55 : 0.45,
                  ),
                  blurRadius: selected ? 28 : 24,
                  spreadRadius: -4,
                  offset: const Offset(0, 8),
                ),
              ],
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  // 顶部玻璃反光。
                  Positioned(
                    top: 5,
                    left: 8,
                    right: 8,
                    height: 18,
                    child: IgnorePointer(
                      child: ClipPath(
                        clipper: SmoothRRectClipper(
                          borderRadius: smoothBorderRadius(10),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                const Color(0xFFFFFFFF).withValues(alpha: 0.42),
                                const Color(0x00FFFFFF),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 加号：26x26 正方形画布 + 自绘两条圆头线，几何中心与按钮中心严格重合。
                  // 旧实现用 HandDrawnIcon(PobrGlyph.plus)，符号网格偏左上，这里不再使用。
                  // 注意必须用 Center 包住：Stack 在松约束下会缩到子尺寸，
                  // 直接放 SizedBox 会被 Padding 顶到左上角（正是 15px 偏移的来源）。
                  const Center(
                    child: SizedBox(
                      key: ValueKey<String>('pobr-dock-add-plus'),
                      width: 26,
                      height: 26,
                      child: LensPlusMark(
                        size: 26,
                        color: Color(0xFFFFFFFF),
                        strokeWidth: 2.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
