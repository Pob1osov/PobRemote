import 'package:material_ui/material_ui.dart';

import '../lens/kit/lens_kit.dart';
import '../theme.dart';
import '../widgets.dart';
import 'desktop_lens.dart';
import 'peer_connection.dart';

/// 被控端连接参数卡片：主机 / 端口 / 访问码，可一键套用本机被控服务。
///
/// v113：外层换成 lens 玻璃面板，按钮换成 lens 玻璃胶囊；字段与 key 不变。
class PeerConnectCard extends StatefulWidget {
  const PeerConnectCard({
    super.key,
    required this.controller,
    this.title = '连接被控端',
    this.subtitle = '填入被控端的地址、端口与 6 位访问码，连接后即可使用下面的功能。',
  });

  /// 连接控制器。
  final PeerConnectionController controller;

  /// 卡片标题。
  final String title;

  /// 卡片说明。
  final String subtitle;

  @override
  State<PeerConnectCard> createState() => _PeerConnectCardState();
}

class _PeerConnectCardState extends State<PeerConnectCard> {
  late final TextEditingController _host = TextEditingController(
    text: widget.controller.host,
  );
  late final TextEditingController _port = TextEditingController(
    text: widget.controller.port.toString(),
  );
  late final TextEditingController _token = TextEditingController(
    text: widget.controller.token,
  );

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _token.dispose();
    super.dispose();
  }

  void _applyHostSnapshot() {
    final PeerHostSnapshot snapshot = PeerHostRegistry.instance.snapshot;
    widget.controller.applyHostSnapshot(snapshot);
    if (snapshot.port != null) {
      _port.text = snapshot.port!.toString();
      _host.text = '127.0.0.1';
    }
    if (snapshot.token.isNotEmpty) {
      _token.text = snapshot.token;
    }
    setState(() {});
  }

  void _connect() {
    final int? port = int.tryParse(_port.text.trim());
    widget.controller.setParams(
      host: _host.text,
      port: port ?? 47995,
      token: _token.text,
    );
    widget.controller.connect();
  }

  void _disconnect() {
    widget.controller.disconnect();
    widget.controller.clearError();
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, Widget? child) {
        final bool connected = widget.controller.connected;
        final bool busy = widget.controller.busy;
        return LensPanel(
          label: '被控端连接参数',
          motion: LensPanelMotion.none,
          tokens: k,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.title,
                          style: context.type.bodyLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.subtitle,
                          style: context.type.bodySmall!
                              .copyWith(color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  PobrStatusChip(
                    label: connected
                        ? (widget.controller.peerName.isEmpty
                              ? '已连接'
                              : '已连接 · ' + widget.controller.peerName)
                        : '未连接',
                    color: connected ? PobrColors.online : palette.faint,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool wide = constraints.maxWidth > 560;
                  final Widget hostField = PobrTextField(
                    controller: _host,
                    label: '被控端地址',
                    hint: '192.168.1.20 或 127.0.0.1',
                    fieldKey: const ValueKey<String>('peer-host'),
                  );
                  final Widget portField = PobrTextField(
                    controller: _port,
                    label: '端口',
                    hint: '47995',
                    keyboardType: TextInputType.number,
                    fieldKey: const ValueKey<String>('peer-port'),
                  );
                  final Widget tokenField = PobrTextField(
                    controller: _token,
                    label: '访问码',
                    hint: '6 位数字',
                    keyboardType: TextInputType.number,
                    fieldKey: const ValueKey<String>('peer-token'),
                  );
                  if (!wide) {
                    return Column(
                      children: <Widget>[
                        hostField,
                        const SizedBox(height: 12),
                        portField,
                        const SizedBox(height: 12),
                        tokenField,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 4, child: hostField),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: portField),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: tokenField),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  LensButton(
                    label: busy ? '正在连接…' : '连接',
                    onPress: busy ? null : _connect,
                    disabled: busy,
                    tokens: k,
                  ),
                  LensButton(
                    label: '断开',
                    onPress: connected ? _disconnect : null,
                    disabled: !connected,
                    tokens: k,
                  ),
                  LensButton(
                    label: '套用本机被控服务',
                    icon: LensGlyph.home,
                    onPress: _applyHostSnapshot,
                    tokens: k,
                  ),
                ],
              ),
              if (widget.controller.error != null) ...<Widget>[
                const SizedBox(height: 12),
                LensNotification(
                  title: '连接失败',
                  description: widget.controller.error!,
                  tokens: k,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
