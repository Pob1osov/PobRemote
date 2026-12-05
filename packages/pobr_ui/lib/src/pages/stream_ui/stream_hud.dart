import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_layout.dart';
import 'package:pobr_ui/src/theme.dart';
import 'package:pobr_ui/src/uu/uu_tokens.dart';

/// HUD 的一行。
class StreamHudRow {
  const StreamHudRow({
    required this.key,
    required this.label,
    required this.value,
    required this.isPlaceholder,
  });

  /// 稳定的行标识（测试与截图都用它）。
  final String key;

  /// 中文标签。
  final String label;

  /// 右侧数值（等宽）。
  final String value;

  /// 当前数据源拿不到真值，显示占位「—」。
  final bool isPlaceholder;
}

/// 左侧性能 HUD 的数据来源。
///
/// 只有 [StreamStats] 里确实存在的字段才允许非空，其余一律 [isPlaceholder]。
class StreamHudData {
  const StreamHudData({
    required this.sessionElapsed,
    this.fps,
    this.latencyMs,
    this.bitrateMbps,
  });

  /// 本次会话时长（本页计时器维护）。
  final Duration sessionElapsed;

  /// [StreamStats.fps]。
  final int? fps;

  /// [StreamStats.latencyMs]。
  final int? latencyMs;

  /// [StreamStats.bitrateMbps]。
  final double? bitrateMbps;
}

/// 占位符：数据源没有这一项。
const String kStreamHudPlaceholder = '—';

/// 把会话时长格式化成 HH:MM:SS。
String formatSessionElapsed(Duration elapsed) {
  final int total = elapsed.inSeconds < 0 ? 0 : elapsed.inSeconds;
  final String hours = (total ~/ 3600).toString().padLeft(2, '0');
  final String minutes = ((total % 3600) ~/ 60).toString().padLeft(2, '0');
  final String seconds = (total % 60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}

/// UU 远控页左侧的 9 行性能信息。
///
/// 行序与 UU report.md 一致：会话计时 / 传输 / 帧率 / 下行码率 / 网络往返 /
/// 帧延迟 / 丢包 / 码率上限 / 链路。
List<StreamHudRow> buildStreamHudRows(StreamHudData data) {
  const String dash = kStreamHudPlaceholder;
  final int? fps = data.fps;
  final int? latency = data.latencyMs;
  final double? bitrate = data.bitrateMbps;
  return <StreamHudRow>[
    StreamHudRow(
      key: 'session',
      label: '时长',
      value: formatSessionElapsed(data.sessionElapsed),
      isPlaceholder: false,
    ),
    const StreamHudRow(
      key: 'transport',
      label: '传输',
      value: dash,
      isPlaceholder: true,
    ),
    StreamHudRow(
      key: 'fps',
      label: '帧率',
      value: fps == null ? dash : '$fps fps',
      isPlaceholder: fps == null,
    ),
    StreamHudRow(
      key: 'bitrate',
      label: '码率',
      value: bitrate == null ? dash : '${bitrate.toStringAsFixed(1)} Mbps',
      isPlaceholder: bitrate == null,
    ),
    StreamHudRow(
      key: 'latency',
      label: '延迟',
      value: latency == null ? dash : '$latency ms',
      isPlaceholder: latency == null,
    ),
    const StreamHudRow(
      key: 'frame-latency',
      label: '帧延',
      value: dash,
      isPlaceholder: true,
    ),
    const StreamHudRow(
      key: 'loss',
      label: '丢包',
      value: dash,
      isPlaceholder: true,
    ),
    const StreamHudRow(
      key: 'bitrate-cap',
      label: '上限',
      value: dash,
      isPlaceholder: true,
    ),
    const StreamHudRow(
      key: 'link',
      label: '链路',
      value: dash,
      isPlaceholder: true,
    ),
  ];
}

/// 左侧常驻性能 HUD：渐变暗化、无边框重装饰、不可点击。
class StreamHud extends StatelessWidget {
  const StreamHud({
    super.key,
    required this.data,
    this.width = kStreamHudWidth,
    this.height,
  });

  final StreamHudData data;
  final double width;

  /// 限高（键盘浮层打开时只露出画面上方的条带，超出部分裁掉）。
  final double? height;

  @override
  Widget build(BuildContext context) =>
      Theme(data: PobrTheme.dark, child: _buildOnScrim(context));

  // 串流控制层固定压在被控端画面上：一律使用深色 scrim 令牌，
  // 不跟随宿主 App 的浅/深主题（与 UU 远控页的 #2E2E2E 控制层一致）。
  Widget _buildOnScrim(BuildContext context) {
    final TextTheme type = context.type;
    final bool compact = width < 160;
    final List<StreamHudRow> rows = buildStreamHudRows(data);
    return IgnorePointer(
      child: Semantics(
        container: true,
        label: '串流性能信息',
        child: Container(
          width: width,
          height: height,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[UuTokens.scrimEdge, Color(0x00000000)],
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            compact ? 10 : 16,
            compact ? 18 : 36,
            compact ? 6 : 12,
            compact ? 12 : 20,
          ),
          // 限高时裁掉超出的行（UU 键盘态 HUD 只露前 7 行），不报溢出。
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final StreamHudRow row in rows)
                  SizedBox(
                    key: ValueKey<String>('stream-hud-row-${row.key}'),
                    height: 27,
                    child: Row(
                      children: <Widget>[
                        Text(
                          row.label,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: type.labelSmall?.copyWith(
                            color: UuTokens.scrimMuted,
                            fontSize: compact ? 10 : null,
                          ),
                        ),
                        SizedBox(width: compact ? 3 : 6),
                        Expanded(
                          child: Text(
                            row.value,
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.clip,
                            style:
                                PobrFonts.mono(
                                  type.titleMedium ?? const TextStyle(),
                                ).copyWith(
                                  color: UuTokens.scrimText,
                                  fontSize: compact ? 13 : null,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
