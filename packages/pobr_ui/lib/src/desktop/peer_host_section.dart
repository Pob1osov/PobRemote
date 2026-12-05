import 'package:material_ui/material_ui.dart';

import '../hand_drawn_icons.dart';
import '../smooth_rrect.dart';
import '../theme.dart';
import '../widgets.dart';
import 'desktop_common.dart';
import 'desktop_icons.dart';
import 'peer_connection.dart';

/// 设置页里的「被控服务（文件传输 / 终端）」分区。
///
/// 显示本机 PobR 被控服务（pobr_peer 的 PeerServer）的真实运行状态：
/// 监听端口、6 位访问码、共享根目录、当前连接数与终端会话数。
class PeerHostSection extends StatefulWidget {
  const PeerHostSection({super.key, this.controller});

  final PeerHostController? controller;

  @override
  State<PeerHostSection> createState() => _PeerHostSectionState();
}

class _PeerHostSectionState extends State<PeerHostSection> {
  late final PeerHostController _host = widget.controller ?? PeerHostRegistry.instance;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _host.addListener(_onChanged);
  }

  @override
  void dispose() {
    _host.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _editRoot(String current) async {
    final TextEditingController controller = TextEditingController(text: current);
    final String? value = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        final PobrPalette palette = PobrPalette.of(dialogContext);
        return Dialog(
          backgroundColor: Colors.transparent,
          child: SmoothPanel(
            width: 440,
            borderRadius: smoothBorderRadius(16),
            color: palette.glassTint,
            borderColor: palette.glassBorderTop,
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '修改共享根目录',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.text),
                ),
                const SizedBox(height: 6),
                Text(
                  '被控端只能访问这个目录及其子目录。',
                  style: TextStyle(fontSize: 12, color: palette.faint),
                ),
                const SizedBox(height: 14),
                PobrTextField(
                  controller: controller,
                  label: '共享根目录',
                  hint: 'C:\\Users\\me',
                  fieldKey: const ValueKey<String>('peer-host-root-field'),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    GlassButton(
                      label: '取消',
                      height: 40,
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                    const SizedBox(width: 10),
                    PrimaryButton(
                      label: '保存',
                      expand: false,
                      height: 40,
                      onPressed: controller.text.trim().isEmpty
                          ? null
                          : () => Navigator.of(dialogContext).pop(controller.text.trim()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (value == null || value.isEmpty) {
      return;
    }
    await _run(() => _host.updateSharedRoot(value));
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final PeerHostSnapshot snapshot = _host.snapshot;
    final bool running = snapshot.running;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PobrFlatCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              PobrDesktopRow(
                leading: PobrUiIcon(PobrGlyph.ports, size: 19, color: palette.muted),
                title: '被控服务（文件传输 / 终端）',
                subtitle: running
                    ? '已在本机监听，等待主控端连接'
                    : (snapshot.starting ? '正在启动…' : '未运行'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    PobrStatusChip(
                      key: const ValueKey<String>('peer-host-status'),
                      label: running ? '运行中' : '未运行',
                      color: running ? PobrColors.online : palette.faint,
                    ),
                    const SizedBox(width: 12),
                    _TextAction(
                      label: '刷新',
                      onTap: () => _host.refresh(),
                    ),
                  ],
                ),
                showDivider: true,
              ),
              PobrDesktopRow(
                leading: PobrUiIcon(PobrGlyph.info, size: 19, color: palette.muted),
                title: '监听端口',
                subtitle: '主控端用这个端口连接本机（默认 47995）',
                trailing: _Mono(
                  key: const ValueKey<String>('peer-host-port'),
                  text: running && snapshot.port != null ? snapshot.port.toString() : '—',
                ),
                showDivider: true,
              ),
              PobrDesktopRow(
                leading: PobrUiIcon(PobrGlyph.keyboard, size: 19, color: palette.muted),
                title: '访问码',
                subtitle: '主控端连接时输入的 6 位访问码',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _Mono(
                      key: const ValueKey<String>('peer-host-token'),
                      text: snapshot.token.isEmpty ? '—' : snapshot.token,
                    ),
                    const SizedBox(width: 14),
                    _TextAction(
                      key: const ValueKey<String>('peer-host-regen'),
                      label: '换一个',
                      onTap: _busy || !running
                          ? null
                          : () => _run(_host.regenerateAccessCode),
                    ),
                  ],
                ),
                showDivider: true,
              ),
              PobrDesktopRow(
                leading: PobrUiIcon(PobrGlyph.apps, size: 19, color: palette.muted),
                title: '共享根目录',
                subtitle: snapshot.root.isEmpty ? '尚未启动' : snapshot.root,
                trailing: _TextAction(
                  key: const ValueKey<String>('peer-host-root'),
                  label: '修改',
                  onTap: running
                      ? () => _editRoot(snapshot.root)
                      : null,
                ),
                showDivider: true,
              ),
              PobrDesktopRow(
                leading: PobrUiIcon(PobrGlyph.transfer, size: 19, color: palette.muted),
                title: '当前连接',
                subtitle: '同时连接的主控端数量与终端会话数',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _Mono(
                      key: const ValueKey<String>('peer-host-counts'),
                      text: snapshot.clients.toString() + ' 个连接 · ' + snapshot.terminals.toString() + ' 个终端',
                    ),
                    const SizedBox(width: 14),
                    _TextAction(
                      label: running ? '重启服务' : '启动服务',
                      onTap: _busy ? null : () => _run(_host.restart),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (snapshot.error != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            snapshot.error!,
            style: TextStyle(fontSize: 12.5, color: PobrColors.danger),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          '如果其他设备连不上本机，请在 Windows 防火墙中允许 PobR 的 47995 端口（专用网络）。',
          style: TextStyle(fontSize: 12, height: 1.6, color: palette.faint),
        ),
        const SizedBox(height: 8),
        Text(
          '主控端在「文件传输 / 终端」页填入本机地址、上面的端口与访问码即可连接；'
          '两台电脑都要装 PobR，调试时可直接用 127.0.0.1 连接自己。',
          style: TextStyle(fontSize: 12, height: 1.6, color: palette.faint),
        ),
      ],
    );
  }
}

class _Mono extends StatelessWidget {
  const _Mono({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return Text(
      text,
      style: PobrFonts.mono(
        context.type.bodyMedium!.copyWith(
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: onTap == null ? palette.faint : PobrDesktopColors.accent,
          ),
        ),
      ),
    );
  }
}
