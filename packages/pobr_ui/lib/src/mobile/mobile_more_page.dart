import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../pages/stream_page.dart';
import '../services.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import 'mobile_files_page.dart';
import 'mobile_peer_auth.dart';
import 'mobile_peer_gateway.dart';
import 'mobile_terminal_page.dart';
import 'mobile_tool_order.dart';

/// 「更多工具」页（按原版远控 v4.49.0 版式重绘）。
///
/// 顶部「< + 居中标题 更多工具 + 右上调整顺序」；列表按 UU 顺序：
/// 文件传输 / 观看模式 / 终端 / 远程开机（禁用）/ 重启 / 关机。
/// 调整顺序用拖拽实现，并把顺序存进本机偏好（宿主 app 注入读写实现）。
class MobileMorePage extends StatefulWidget {
  const MobileMorePage({super.key, required this.device});

  final PobrDevice device;

  @override
  State<MobileMorePage> createState() => _MobileMorePageState();
}

class _MobileMorePageState extends State<MobileMorePage> {
  late final MobilePeerGateway _gateway = mobilePeerGatewayFor(widget.device);
  List<String> _order = List<String>.of(kMobileMoreToolIds);
  bool _editing = false;
  bool _sending = false;

  bool get _channelAvailable => mobilePeerChannelAvailable(_gateway);

  @override
  void initState() {
    super.initState();
    unawaited(_loadOrder());
  }

  Future<void> _loadOrder() async {
    final List<String> order = await loadMobileMoreOrder();
    if (!mounted) {
      return;
    }
    setState(() {
      _order = order;
    });
  }

  Future<void> _toggleEditing() async {
    final bool next = !_editing;
    setState(() {
      _editing = next;
    });
    if (!next) {
      await saveMobileMoreOrder(_order);
    }
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final String moved = _order.removeAt(oldIndex);
      _order.insert(newIndex, moved);
    });
    unawaited(saveMobileMoreOrder(_order));
  }

  void _openFiles() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            MobileFilesPage(device: widget.device),
      ),
    );
  }

  void _openView() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => StreamPage(device: widget.device),
      ),
    );
  }

  void _openTerminal() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            MobileTerminalPage(device: widget.device),
      ),
    );
  }

  Future<void> _confirmPowerAction({required bool restart}) async {
    if (!_channelAvailable) {
      showUuToast(context, '本机尚未接入 peer 通道，无法发送系统命令');
      return;
    }
    final String command = restart ? 'shutdown /r /t 60' : 'shutdown /s /t 60';
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x8C061214),
      builder: (BuildContext dialogContext) {
        final TextStyle commandStyle = PobrFonts.mono(
          dialogContext.type.bodyMedium?.copyWith(color: surfaces.text) ??
              TextStyle(fontSize: 14, color: surfaces.text),
        );
        return Dialog(
          backgroundColor: const Color(0x00000000),
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: UuSheet(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  restart ? '重启被控端' : '关闭被控端',
                  style: dialogContext.type.titleSmall?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '被控端会收到 60 秒后执行的${restart ? '重启' : '关机'}'
                  '指令，可在被控端执行 shutdown /a 取消。',
                  style: dialogContext.type.bodyMedium?.copyWith(
                    height: 1.55,
                    color: surfaces.muted,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: surfaces.subtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: surfaces.divider),
                  ),
                  child: Text(command, style: commandStyle),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: UuTextButton(
                        label: '取消',
                        onTap: () => Navigator.of(dialogContext).pop(false),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: UuTextButton(
                        label: restart ? '确认重启' : '确认关机',
                        filled: true,
                        onTap: () => Navigator.of(dialogContext).pop(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _sendPowerCommand(restart: restart, command: command);
  }

  /// 通过 peer 终端通道发送 Windows 系统命令（不改 pobr_peer 协议）。
  Future<void> _sendPowerCommand({
    required bool restart,
    required String command,
  }) async {
    MobilePeerAuth? auth = MobilePeerCredentialsStore.of(widget.device);
    if (auth == null) {
      auth = await showMobilePeerAuthDialog(context, device: widget.device);
      if (auth == null || !mounted) {
        return;
      }
      MobilePeerCredentialsStore.save(widget.device, auth);
    }
    final MobilePeerAuth resolved = auth;
    setState(() {
      _sending = true;
    });
    MobilePeerTerminal? terminal;
    try {
      terminal = await _gateway.openTerminal(resolved);
      terminal.write('$command\r\n');
      // 给远端 shell 一点时间把命令送进系统，再关闭会话。
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) {
        return;
      }
      showUuToast(
        context,
        '已发送：$command（60 秒后执行，可在被控端 shutdown /a 取消）',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      final String message = error is MobilePeerException
          ? error.message
          : '发送失败：${error.toString()}';
      showUuToast(context, message);
    } finally {
      if (terminal != null) {
        unawaited(terminal.close());
      }
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  /// 行首图标：APK 原版工具贴图，禁用态用 disabled 色。
  Widget _leadingFor(String asset, {bool enabled = true}) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuAssetIcon(
      asset,
      size: 22,
      color: enabled ? surfaces.text : surfaces.disabled,
      invert: surfaces.isDark && enabled,
    );
  }

  Widget _rowFor(String id) {
    final String label = kMobileMoreToolLabels[id] ?? id;
    final bool last = _order.isNotEmpty && _order.last == id;
    final Widget? dragHandle = _trailingFor(id);
    switch (id) {
      case 'files':
        return UuListRow(
          key: const ValueKey<String>('more-row-files'),
          label: label,
          leading: _leadingFor(UuAssets.toolFileTransfer),
          onTap: _openFiles,
          trailing: dragHandle,
          showDivider: !last,
        );
      case 'view':
        return UuListRow(
          key: const ValueKey<String>('more-row-view'),
          label: label,
          leading: _leadingFor(UuAssets.toolViewMode),
          onTap: _openView,
          trailing: dragHandle,
          showDivider: !last,
        );
      case 'terminal':
        return UuListRow(
          key: const ValueKey<String>('more-row-terminal'),
          label: label,
          leading: _leadingFor(UuAssets.toolTerminal),
          onTap: _openTerminal,
          trailing: dragHandle,
          showDivider: !last,
        );
      case 'wake':
        return UuListRow(
          key: const ValueKey<String>('more-row-wake'),
          label: label,
          subtitle: '需被控端支持（本版仅设置里保留 WOL 开关）',
          leading: _leadingFor(UuAssets.toolWakeOnLan, enabled: false),
          enabled: false,
          onTap: null,
          trailing: const SizedBox.shrink(),
          showDivider: !last,
        );
      case 'restart':
        return UuListRow(
          key: const ValueKey<String>('more-row-restart'),
          label: label,
          subtitle: _channelAvailable
              ? '60 秒后重启，可 shutdown /a 取消'
              : '需先在主控 app 接入 peer 通道',
          leading: _leadingFor(UuAssets.toolReboot),
          onTap: _channelAvailable
              ? () => _confirmPowerAction(restart: true)
              : null,
          trailing: const SizedBox.shrink(),
          showDivider: !last,
        );
      case 'shutdown':
        return UuListRow(
          key: const ValueKey<String>('more-row-shutdown'),
          label: label,
          subtitle: _channelAvailable
              ? '60 秒后关机，可 shutdown /a 取消'
              : '需先在主控 app 接入 peer 通道',
          leading: _leadingFor(UuAssets.toolShutdown),
          onTap: _channelAvailable
              ? () => _confirmPowerAction(restart: false)
              : null,
          trailing: const SizedBox.shrink(),
          showDivider: !last,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget? _trailingFor(String id) {
    if (!_editing) {
      return null;
    }
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final int index = _order.indexOf(id);
    return ReorderableDragStartListener(
      index: index,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: UuAssetIcon(
          UuAssets.moreVertical,
          size: 18,
          color: surfaces.disabled,
          invert: surfaces.isDark,
        ),
      ),
    );
  }

  Widget _buildList() {
    if (!_editing) {
      return Semantics(
        container: true,
        label: '工具列表',
        child: UuCard(
          child: Column(
            children: <Widget>[
              for (int i = 0; i < _order.length; i += 1)
                KeyedSubtree(
                  key: ValueKey<String>('more-item-${_order[i]}'),
                  child: _rowFor(_order[i]),
                ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const UuNote(
          '拖动右侧手柄调整顺序，顺序会保存在本机',
          padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
        ),
        Semantics(
          container: true,
          label: '可排序的工具列表',
          child: UuCard(
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: _order.length,
              // Flutter 3.50 用 onReorderItem 取代 onReorder（新 API 会改写 newIndex
              // 语义，本轮只换外观，保持既有排序行为）。
              // ignore: deprecated_member_use
              onReorder: _onReorder,
              itemBuilder: (BuildContext context, int index) {
                final String id = _order[index];
                return KeyedSubtree(
                  key: ValueKey<String>('more-item-$id'),
                  child: _rowFor(id),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuPageScaffold(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: UuPageHeader(
              title: '更多工具',
              onBack: () => Navigator.of(context).maybePop(),
              trailingText: _editing ? '完成' : '调整顺序',
              onTrailing: _toggleEditing,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double h = UuSurfaces.pagePadding(constraints.maxWidth);
                return ListView(
                  padding: EdgeInsets.fromLTRB(h, 10, h, 28),
                  children: <Widget>[
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: UuSurfaces.maxContentWidth,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildList(),
                            const SizedBox(height: 16),
                            const UuNote(
                              '重启与关机会通过已连接的对端终端执行 Windows 系统命令，'
                              '被控端需为 Windows；命令带 60 秒延迟，可在被控端执行 shutdown /a 取消。',
                            ),
                            if (_sending) ...<Widget>[
                              const SizedBox(height: 12),
                              Row(
                                children: <Widget>[
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: surfaces.brand,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '正在通过终端发送系统命令…',
                                    style: context.type.bodySmall?.copyWith(
                                      color: surfaces.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              PobrColors.versionLabel,
                              style: context.type.bodySmall?.copyWith(
                                color: surfaces.note,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
