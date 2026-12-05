import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_layout.dart';
import 'package:pobr_ui/src/theme.dart';
import 'package:pobr_ui/src/uu/uu_assets.dart';
import 'package:pobr_ui/src/uu/uu_tokens.dart';

/// 右侧纵向工具轨的 4 个入口（UU：操作 / 键盘 / 显示桌面 / 显示所有窗口）。
enum StreamToolRailAction {
  controls('操作', UuAssets.toolbarControlCenter),
  keyboard('键盘', UuAssets.toolbarKeyboard),
  showDesktop('显示桌面', UuAssets.toolbarDesktop),
  allWindows('显示所有窗口', UuAssets.toolbarExpandWindows);

  const StreamToolRailAction(this.label, this.asset);

  final String label;

  /// APK 原版贴图（`assets/composeRes/app/drawable/ic_toolbar_*.png`）。
  final String asset;
}

/// 右侧常驻工具轨：图标在上、文字在下。
///
/// UU 实测：x 1490..1600（宽 110），4 项中心 y 90 / 257 / 439 / 606，
/// 图标约 34px，文字 12-13px；整条轨直接压在画面上、无独立面板底色。
/// 本实现用 spaceEvenly 分布，高度随窗口自适应；图标换成 APK 原版贴图。
class StreamToolRail extends StatelessWidget {
  const StreamToolRail({
    super.key,
    required this.onAction,
    this.controlsOpen = false,
    this.keyboardOpen = false,
    this.width = kStreamToolRailWidth,
  });

  final ValueChanged<StreamToolRailAction> onAction;
  final bool controlsOpen;
  final bool keyboardOpen;
  final double width;

  @override
  Widget build(BuildContext context) =>
      Theme(data: PobrTheme.dark, child: _buildOnScrim(context));

  // 串流控制层固定压在被控端画面上：一律使用深色 scrim 令牌，
  // 不跟随宿主 App 的浅/深主题（与 UU 远控页的 #2E2E2E 控制层一致）。
  Widget _buildOnScrim(BuildContext context) {
    return Container(
      width: width,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[Color(0x00000000), UuTokens.scrimEdge],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: <Widget>[
            // 4 项均分可用高度。真机横屏逻辑高度可能只有 360，
            // 固定 96 会把底部溢出 64px；Expanded 同时适配手机与桌面窗口。
            for (final StreamToolRailAction action
                in StreamToolRailAction.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: _RailItem(
                    action: action,
                    active: switch (action) {
                      StreamToolRailAction.controls => controlsOpen,
                      StreamToolRailAction.keyboard => keyboardOpen,
                      StreamToolRailAction.showDesktop => false,
                      StreamToolRailAction.allWindows => false,
                    },
                    onTap: () => onAction(action),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.action,
    required this.active,
    required this.onTap,
  });

  final StreamToolRailAction action;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: action.label,
      child: GestureDetector(
        key: ValueKey<String>('stream-rail-${action.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              UuAssetIcon(
                action.asset,
                size: 26,
                color: active ? UuTokens.brand : UuTokens.scrimText,
              ),
              const SizedBox(height: 5),
              // 轨宽在真机上只有 72（DPR=3），「显示所有窗口」按原字号放不下会折成两行；
              // 等比缩小保证 UU 的完整标签始终单行可读。
              SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    action.label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: context.type.labelSmall?.copyWith(
                      color: active
                          ? UuTokens.scrimText
                          : UuTokens.scrimMuted,
                      fontSize: 10,
                      height: 1.05,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
