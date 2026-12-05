import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';
import 'package:pobr_ui/src/theme.dart';

/// UU 原版的上下行吞吐徽标：右侧偏中的一个半透明黑色小胶囊，两行小字。
///
/// 下行用 StreamStats.bitrateMbps 换算（Mbps → KB/s，×125）；上行当前
/// 数据源没有，显示占位「—」（见 report.md 占位清单）。
class StreamStatsBadge extends StatelessWidget {
  const StreamStatsBadge({super.key, this.bitrateMbps, this.uploadKbps});

  /// 下行码率（Mbps），来自 StreamStats.bitrateMbps。
  final double? bitrateMbps;

  /// 上行吞吐（KB/s），当前数据源不提供。
  final double? uploadKbps;

  /// 把 Mbps 换算成 KB/s 文本；null 显示占位。
  static String formatDownload(double? mbps) {
    if (mbps == null || mbps <= 0) {
      return '—';
    }
    return '${(mbps * 125).toStringAsFixed(1)} KB/s';
  }

  /// 上行文本；null 显示占位。
  static String formatUpload(double? kbps) {
    if (kbps == null || kbps <= 0) {
      return '—';
    }
    return '${kbps.toStringAsFixed(1)} KB/s';
  }

  @override
  Widget build(BuildContext context) =>
      Theme(data: PobrTheme.dark, child: _buildOnScrim(context));

  // 串流控制层固定压在被控端画面上：一律使用深色 scrim 令牌，
  // 不跟随宿主 App 的浅/深主题（与 UU 远控页的 #2E2E2E 控制层一致）。
  Widget _buildOnScrim(BuildContext context) {
    const LensKitTokens tokens = LensKitTokens.dark();
    final TextStyle style =
        PobrFonts.mono(context.type.labelSmall ?? const TextStyle()).copyWith(
          color: tokens.muted,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        );
    return Semantics(
      container: true,
      label: '上下行吞吐',
      child: LensGlass(
        tokens: tokens,
        radius: LensKitTokens.radiusPill,
        blurSigma: 0,
        saturation: 1,
        tint: const Color(0x99000000),
        borderColor: Colors.transparent,
        borderWidth: 0,
        shadows: const <BoxShadow>[],
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          key: const ValueKey<String>('stream-stats-badge'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text('下行 ${formatDownload(bitrateMbps)}', style: style),
            Text('上行 ${formatUpload(uploadKbps)}', style: style),
          ],
        ),
      ),
    );
  }
}
