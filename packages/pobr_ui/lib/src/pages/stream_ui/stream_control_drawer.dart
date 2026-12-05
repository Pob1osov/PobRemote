import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_hide_policy.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_input_mode.dart';
import 'package:pobr_ui/src/theme.dart';
import 'package:pobr_ui/src/uu/uu_assets.dart';
import 'package:pobr_ui/src/uu/uu_tokens.dart';

/// 「显示 → 分辨率」的可选项。
const List<(String, String)> kStreamResolutionOptions = <(String, String)>[
  ('follow', '跟随被控端'),
  ('1280x720', '1280×720'),
  ('1920x1080', '1920×1080'),
  ('2560x1440', '2560×1440'),
];

/// 「显示 → 帧率」：与 UU 真机 v4.49.0 的四档一致。
const List<(String, String)> kStreamFrameRateOptions = <(String, String)>[
  ('30', '30 帧'),
  ('60', '60 帧'),
  ('90', '90 帧'),
  ('144', '144 帧'),
];

/// UU「自动隐藏工具栏」三态；顺序固定为映射时 / 全局 / 不隐藏。
const List<(String, String)> kStreamVisibilityOptions = <(String, String)>[
  ('duringMapping', '按键映射启用时隐藏'),
  ('global', '全局隐藏'),
  ('always', '不隐藏'),
];

enum _DrawerPage { root, display, more, autoHide }

/// 右侧「操作」抽屉：按原版远控 v4.49.0 版式重绘。
///
/// 版式（真机 E:\POBR\_e2e\uu_rc\02_ops_panel.png ~ 17_advanced.png）：
/// 面板 #2E2E2E 半透明叠在画面上；分组卡片 #3C3C3C、圆角 16、间距 16；
/// 顶部横向可滚动快捷宫格（退出远控 / 旋转屏幕 / 声音 / 仅观看 / 操控指南）；
/// 「操作」分组：按键映射（未接入）、屏幕触控 / 鼠标指针二段式、仅观看开关；
/// 功能列表组：显示 / 更多（子页），安全 / 外设如实标注尚未接入。
class StreamControlDrawer extends StatefulWidget {
  const StreamControlDrawer({
    super.key,
    required this.visibility,
    required this.onVisibilityChanged,
    required this.resolution,
    required this.onResolutionChanged,
    required this.frameRate,
    required this.onFrameRateChanged,
    required this.bitrateMbps,
    required this.onBitrateChanged,
    required this.scalePercent,
    required this.onScaleChanged,
    required this.onResetScale,
    required this.orientationLabel,
    required this.onRotate,
    required this.onExit,
    required this.onClose,
    this.onGuide,
    this.inputMode = StreamInputMode.mouse,
    this.onInputModeChanged,
    this.watchOnly = false,
    this.onWatchOnlyChanged,
    this.muted = false,
    this.onMutedChanged,
    this.latencyMs,
    this.width,
    this.multiTouchAvailable = true,
    this.resolutionOptions = kStreamResolutionOptions,
    this.frameRateOptions = kStreamFrameRateOptions,
  });

  final StreamControlVisibility visibility;
  final ValueChanged<StreamControlVisibility> onVisibilityChanged;
  final String resolution;
  final ValueChanged<String> onResolutionChanged;
  final String frameRate;
  final ValueChanged<String> onFrameRateChanged;
  final double bitrateMbps;
  final ValueChanged<double> onBitrateChanged;
  final double scalePercent;
  final ValueChanged<double> onScaleChanged;
  final VoidCallback onResetScale;
  final String orientationLabel;
  final VoidCallback onRotate;
  final VoidCallback onExit;
  final VoidCallback onClose;
  final VoidCallback? onGuide;
  final StreamInputMode inputMode;
  final ValueChanged<StreamInputMode>? onInputModeChanged;
  final bool watchOnly;
  final ValueChanged<bool>? onWatchOnlyChanged;
  final bool muted;
  final ValueChanged<bool>? onMutedChanged;
  final int? latencyMs;
  final double? width;

  /// 当前传输链路是否支持多点触控（平板触控模式）。
  /// CrossDesk 链路只有单点指针，此时该值为 false，抽屉会如实标注。
  final bool multiTouchAvailable;
  final List<(String, String)> resolutionOptions;
  final List<(String, String)> frameRateOptions;

  @override
  State<StreamControlDrawer> createState() => _StreamControlDrawerState();
}

class _StreamControlDrawerState extends State<StreamControlDrawer> {
  _DrawerPage _page = _DrawerPage.root;

  @override
  Widget build(BuildContext context) =>
      Theme(data: PobrTheme.dark, child: _buildOnScrim(context));

  Widget _buildOnScrim(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: SizedBox(
        width: widget.width,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 1, end: 0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double t, Widget? child) {
            return FractionalTranslation(
              translation: Offset(t, 0),
              child: child,
            );
          },
          child: Container(
            color: UuTokens.scrimPanel,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context),
                const SizedBox(height: 10),
                Expanded(
                  child: Scrollbar(
                    child: ListView(
                      key: ValueKey<String>('stream-drawer-page-${_page.name}'),
                      padding: const EdgeInsets.only(bottom: 20),
                      children: switch (_page) {
                        _DrawerPage.root => _rootPage(context),
                        _DrawerPage.display => _displayPage(context),
                        _DrawerPage.more => _morePage(context),
                        _DrawerPage.autoHide => _autoHidePage(context),
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final String title = switch (_page) {
      _DrawerPage.root => '操作',
      _DrawerPage.display => '显示',
      _DrawerPage.more => '更多',
      _DrawerPage.autoHide => '自动隐藏工具栏',
    };
    return SizedBox(
      height: 44,
      child: Row(
        children: <Widget>[
          if (_page != _DrawerPage.root)
            _BackButton(
              onTap: () => setState(() {
                _page = _page == _DrawerPage.autoHide
                    ? _DrawerPage.more
                    : _DrawerPage.root;
              }),
            )
          else
            const SizedBox(width: 44),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: context.type.titleMedium?.copyWith(
                color: UuTokens.scrimText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: '收起操作面板',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onClose,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: UuAssetIcon(
                    UuAssets.closeGrey,
                    size: 18,
                    color: UuTokens.scrimText,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _rootPage(BuildContext context) {
    return <Widget>[
      _quickActions(),
      const SizedBox(height: 16),
      _sectionLabel(context, '操作'),
      const SizedBox(height: 8),
      _ScrimCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DisabledRow(
              asset: UuAssets.toolbarVkMode,
              title: '按键映射',
              trailing: '后续接入',
            ),
            const SizedBox(height: 12),
            _ScrimSegmented(
              options: <(String, String)>[
                for (final StreamInputMode mode in StreamInputMode.values)
                  (mode.name, mode.label),
              ],
              value: widget.inputMode.name,
              onChanged: (String next) {
                widget.onInputModeChanged?.call(
                  StreamInputMode.fromValue(next),
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              widget.inputMode.description,
              style: context.type.bodySmall?.copyWith(
                color: UuTokens.scrimNote,
              ),
            ),
            if (streamInputModeNeedsMultiTouch(widget.inputMode) &&
                !widget.multiTouchAvailable) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                kStreamMultiTouchUnavailable,
                style: context.type.bodySmall?.copyWith(
                  color: UuTokens.warning,
                ),
              ),
            ],
            const SizedBox(height: 12),
            _SwitchRow(
              title: '仅观看',
              subtitle: '关闭触控与键盘注入，但仍接收画面。',
              checked: widget.watchOnly,
              onChanged: widget.onWatchOnlyChanged,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _ScrimCard(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          children: <Widget>[
            _NavRow(
              key: const ValueKey<String>('stream-nav-display'),
              asset: UuAssets.toolbarDisplay,
              title: '显示',
              subtitle: '分辨率、帧率、码率与缩放',
              onTap: () => setState(() => _page = _DrawerPage.display),
            ),
            _NavRow(
              key: const ValueKey<String>('stream-nav-more'),
              asset: UuAssets.toolbarMore,
              title: '更多',
              subtitle: '网络状态、自动隐藏、操控指南',
              onTap: () => setState(() => _page = _DrawerPage.more),
            ),
            const _DisabledRow(
              asset: UuAssets.toolbarSafety,
              title: '安全',
              trailing: '尚未接入',
            ),
            const _DisabledRow(
              asset: UuAssets.toolbarAttachment,
              title: '外设',
              trailing: '尚未接入',
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(
        '屏幕方向：${widget.orientationLabel}',
        style: context.type.bodySmall?.copyWith(color: UuTokens.scrimNote),
      ),
    ];
  }

  Widget _quickActions() {
    return SizedBox(
      height: 62,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          _QuickAction(
            key: const ValueKey<String>('stream-quick-exit'),
            asset: UuAssets.toolbarExitRemote,
            label: '退出远控',
            onTap: widget.onExit,
          ),
          const SizedBox(width: UuTokens.quickTileGap),
          _QuickAction(
            key: const ValueKey<String>('stream-quick-rotate'),
            asset: UuAssets.toolbarRotation,
            label: '旋转屏幕',
            onTap: widget.onRotate,
          ),
          if (widget.onMutedChanged != null) ...<Widget>[
            const SizedBox(width: UuTokens.quickTileGap),
            _QuickAction(
              key: const ValueKey<String>('stream-quick-mute'),
              asset: widget.muted
                  ? UuAssets.toolbarAudioOff
                  : UuAssets.toolbarAudioOn,
              label: widget.muted ? '已静音' : '静音',
              active: widget.muted,
              onTap: () => widget.onMutedChanged?.call(!widget.muted),
            ),
          ],
          const SizedBox(width: UuTokens.quickTileGap),
          _QuickAction(
            key: const ValueKey<String>('stream-quick-watch'),
            asset: UuAssets.toolbarViewOnly,
            label: '仅观看',
            active: widget.watchOnly,
            onTap: () => widget.onWatchOnlyChanged?.call(!widget.watchOnly),
          ),
          if (widget.onGuide != null) ...<Widget>[
            const SizedBox(width: UuTokens.quickTileGap),
            _QuickAction(
              key: const ValueKey<String>('stream-quick-guide'),
              asset: UuAssets.toolbarGestureGuide,
              label: '操控指南',
              onTap: widget.onGuide,
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _displayPage(BuildContext context) {
    return <Widget>[
      _sectionLabel(context, '帧率与画面'),
      const SizedBox(height: 8),
      _ScrimCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const _FieldLabel('帧率'),
            _ScrimSegmented(
              options: widget.frameRateOptions,
              value: widget.frameRate,
              onChanged: widget.onFrameRateChanged,
            ),
            const SizedBox(height: 14),
            const _FieldLabel('分辨率'),
            _ScrimSegmented(
              options: widget.resolutionOptions,
              value: widget.resolution,
              onChanged: widget.onResolutionChanged,
            ),
            const SizedBox(height: 14),
            _BitrateSlider(
              value: widget.bitrateMbps,
              onChanged: widget.onBitrateChanged,
            ),
            const SizedBox(height: 8),
            Text(
              '分辨率、帧率与码率本版保存为会话偏好，尚未下发到串流服务。',
              style: context.type.bodySmall?.copyWith(
                color: UuTokens.scrimNote,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _ScrimCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const _FieldLabel('画面缩放'),
            _ScaleSlider(
              value: widget.scalePercent,
              onChanged: widget.onScaleChanged,
            ),
            const SizedBox(height: 10),
            _ScrimButton(label: '重置缩放', onTap: widget.onResetScale),
          ],
        ),
      ),
    ];
  }

  List<Widget> _morePage(BuildContext context) {
    return <Widget>[
      _ScrimCard(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          children: <Widget>[
            _NavRow(
              asset: UuAssets.toolbarNetwork,
              title: '网络状态',
              subtitle: widget.latencyMs == null
                  ? '等待首个统计样本'
                  : '${widget.latencyMs} ms（当前统计值）',
            ),
            _NavRow(
              key: const ValueKey<String>('stream-nav-autohide'),
              asset: UuAssets.toolbarHideToolbar,
              title: '自动隐藏工具栏',
              subtitle: widget.visibility.label,
              onTap: () => setState(() => _page = _DrawerPage.autoHide),
            ),
            _NavRow(
              key: const ValueKey<String>('stream-nav-guide'),
              asset: UuAssets.toolbarGestureGuide,
              title: '操控指南',
              subtitle: '手势、右键与按键映射说明',
              onTap: widget.onGuide,
            ),
            const _DisabledRow(
              asset: UuAssets.toolbarAdvanced,
              title: '高级选项',
              trailing: '尚未接入',
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _autoHidePage(BuildContext context) {
    return <Widget>[
      Text(
        '选择控制层的显示策略。PobR 不使用按秒自动隐藏，避免与 UU 原版语义混淆。',
        style: context.type.bodySmall?.copyWith(color: UuTokens.scrimNote),
      ),
      const SizedBox(height: 12),
      _ScrimCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (String value, String label)
                in kStreamVisibilityOptions)
              _RadioRow(
                label: label,
                selected: widget.visibility.name == value,
                onTap: () => widget.onVisibilityChanged(
                  StreamControlVisibility.fromValue(value),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              widget.visibility == StreamControlVisibility.global
                  ? '全局隐藏后，轻点画面任意位置可再次唤出控制层。'
                  : '按键映射尚未接入；选择「按键映射启用时隐藏」时当前等同不隐藏。',
              style: context.type.bodySmall?.copyWith(
                color: UuTokens.scrimNote,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: context.type.titleSmall?.copyWith(
          color: UuTokens.scrimText,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 抽屉内的分组卡片（#3C3C3C、圆角 16）。
class _ScrimCard extends StatelessWidget {
  const _ScrimCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: UuTokens.scrimCard,
        borderRadius: BorderRadius.circular(UuTokens.cardRadius),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// 抽屉内的分段控件（选中段品牌蓝）。
class _ScrimSegmented extends StatelessWidget {
  const _ScrimSegmented({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: UuTokens.scrimCardAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          for (final (String optionValue, String label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: optionValue == value,
                label: label,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(optionValue),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: optionValue == value
                          ? UuTokens.brand
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyMedium?.copyWith(
                        color: optionValue == value
                            ? UuTokens.scrimText
                            : UuTokens.scrimMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 快捷宫格单格（UU：118x88 @1600 宽 → 逻辑 59x44，圆角 16）。
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    super.key,
    required this.asset,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final String asset;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: UuTokens.quickTileWidth,
          decoration: BoxDecoration(
            color: active ? UuTokens.brand : UuTokens.scrimCardAlt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // 贴图是黑色线性图标：抽屉固定深色 scrim，所以统一染成白。
              UuAssetIcon(
                asset,
                size: 22,
                color: UuTokens.scrimText,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.labelSmall?.copyWith(
                  color: UuTokens.scrimText,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    super.key,
    required this.asset,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final String asset;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            UuAssetIcon(asset, size: 24, color: UuTokens.scrimText),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: context.type.bodyLarge?.copyWith(
                      color: UuTokens.scrimText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      style: context.type.bodySmall?.copyWith(
                        color: UuTokens.scrimMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            UuAssetIcon(
              UuAssets.arrowRight,
              size: 16,
              color: UuTokens.scrimMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _DisabledRow extends StatelessWidget {
  const _DisabledRow({
    required this.asset,
    required this.title,
    required this.trailing,
  });

  final String asset;
  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          UuAssetIcon(asset, size: 24, color: UuTokens.scrimNote),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: context.type.bodyLarge?.copyWith(
                color: UuTokens.scrimNote,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            trailing,
            style: context.type.labelSmall?.copyWith(
              color: UuTokens.scrimNote,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.checked,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool checked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onChanged != null;
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: context.type.bodyLarge?.copyWith(
                  color: UuTokens.scrimText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: context.type.bodySmall?.copyWith(
                  color: UuTokens.scrimMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _ScrimSwitch(
          label: title,
          checked: checked,
          enabled: enabled,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ScrimSwitch extends StatelessWidget {
  const _ScrimSwitch({
    required this.label,
    required this.checked,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final bool checked;
  final bool enabled;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: checked,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged?.call(!checked) : null,
        child: SizedBox(
          width: 44,
          height: 24,
          child: Stack(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  color: checked
                      ? UuTokens.brand
                      : const Color(0xFF6E6E6E),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                alignment: checked
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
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

class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? UuTokens.brand : UuTokens.scrimCardAlt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: context.type.bodyMedium?.copyWith(
                    color: UuTokens.scrimText,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected)
                const Icon(Icons.check, size: 18, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _BitrateSlider extends StatelessWidget {
  const _BitrateSlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '码率上限',
              style: context.type.bodyMedium?.copyWith(
                color: UuTokens.scrimText,
              ),
            ),
            const Spacer(),
            Text(
              '${value.toStringAsFixed(0)} Mbps',
              style: PobrFonts.mono(
                context.type.bodyMedium ?? const TextStyle(),
              ).copyWith(color: UuTokens.scrimMuted),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: UuTokens.brand,
            inactiveTrackColor: UuTokens.scrimCardAlt,
            thumbColor: Colors.white,
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
          ),
          child: Slider(
            value: value.clamp(1, 50),
            min: 1,
            max: 50,
            divisions: 49,
            onChanged: onChanged,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              '极致省流',
              style: context.type.bodySmall?.copyWith(
                color: UuTokens.scrimMuted,
              ),
            ),
            Text(
              '超清画质',
              style: context.type.bodySmall?.copyWith(
                color: UuTokens.scrimMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ScaleSlider extends StatelessWidget {
  const _ScaleSlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '当前缩放',
              style: context.type.bodyMedium?.copyWith(
                color: UuTokens.scrimText,
              ),
            ),
            const Spacer(),
            Text(
              '${value.toStringAsFixed(0)}%',
              style: PobrFonts.mono(
                context.type.bodyMedium ?? const TextStyle(),
              ).copyWith(color: UuTokens.scrimMuted),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: UuTokens.brand,
            inactiveTrackColor: UuTokens.scrimCardAlt,
            thumbColor: Colors.white,
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
          ),
          child: Slider(
            value: value.clamp(100, 400),
            min: 100,
            max: 400,
            divisions: 60,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _ScrimButton extends StatelessWidget {
  const _ScrimButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: UuTokens.scrimCardAlt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: context.type.bodyMedium?.copyWith(
              color: UuTokens.scrimText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '返回操作面板',
      child: GestureDetector(
        key: const ValueKey<String>('stream-drawer-back'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Text(
              '‹',
              style: TextStyle(fontSize: 34, height: 1, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: context.type.labelMedium?.copyWith(
            color: UuTokens.scrimMuted,
          ),
        ),
      ),
    );
  }
}
