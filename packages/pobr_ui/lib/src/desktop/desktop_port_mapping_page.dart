import 'package:material_ui/material_ui.dart';
import 'package:pobr_peer/pobr_peer.dart' as peer;

import '../background.dart';
import '../hand_drawn_icons.dart';
import '../lens/kit/lens_kit.dart';
import '../theme.dart';
import '../widgets.dart';
import 'desktop_common.dart';
import 'desktop_icons.dart';
import 'desktop_lens.dart';
import 'peer_connection.dart';

/// 端口映射页：通过路由器 UPnP 暴露被控端端口。
class PobrPortMappingPage extends StatefulWidget {
  const PobrPortMappingPage({super.key, this.client});

  /// 可注入的 UPnP 客户端（测试用）；为空时页面自建。
  final peer.UpnpClient? client;

  @override
  State<PobrPortMappingPage> createState() => _PobrPortMappingPageState();
}

class _PobrPortMappingPageState extends State<PobrPortMappingPage> {
  late final peer.UpnpClient _upnp = widget.client ?? peer.UpnpClient();

  peer.UpnpGatewayInfo? _gateway;
  String _externalIp = '';
  List<peer.UpnpPortMapping> _mappings = const <peer.UpnpPortMapping>[];
  bool _busy = false;
  bool _discovering = false;
  bool _discovered = false;
  String? _error;
  String _status = '';

  @override
  void initState() {
    super.initState();
    // 打开页面就开始找网关：找不到也能立刻看到真实原因，不用再点一次按钮。
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        _discover();
      }
    });
  }

  @override
  void dispose() {
    if (widget.client == null) {
      _upnp.close();
    }
    super.dispose();
  }

  Future<void> _discover() async {
    setState(() {
      _discovering = true;
      _error = null;
      _status = '';
    });
    try {
      final peer.UpnpGatewayInfo? gateway = await _upnp.discover(
        timeout: const Duration(seconds: 3),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _gateway = gateway;
        _discovered = true;
        _discovering = false;
        if (gateway == null) {
          _error = '路由器不支持或未开启 UPnP，无法自动做端口映射。可以手动在路由器里转发端口。';
        }
      });
      if (gateway != null) {
        await _refresh();
      }
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
        _discovering = false;
        _discovered = true;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'UPnP 发现失败：' + error.toString();
        _discovering = false;
        _discovered = true;
      });
    }
  }

  Future<void> _refresh() async {
    if (_gateway == null) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final String ip = await _upnp.getExternalIp();
      final List<peer.UpnpPortMapping> mappings = await _upnp.listMappings(
        limit: 32,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _externalIp = ip;
        _mappings = mappings;
        _busy = false;
      });
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
        _busy = false;
      });
    }
  }

  Future<void> _addMapping() async {
    final peer.UpnpPortMapping? draft = await showDialog<peer.UpnpPortMapping>(
      context: context,
      builder: (BuildContext context) => const _AddMappingDialog(),
    );
    if (draft == null || _gateway == null) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _status = '';
    });
    try {
      await _upnp.addPortMapping(
        internalPort: draft.internalPort,
        externalPort: draft.externalPort,
        protocol: draft.protocol,
        description: draft.description.isEmpty ? 'PobR peer' : draft.description,
        leaseDuration: draft.leaseSeconds,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _status =
            '已添加映射：' +
            draft.protocol +
            ' 外网 ' +
            draft.externalPort.toString() +
            ' → 内网 ' +
            draft.internalPort.toString();
      });
      await _refresh();
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
        _busy = false;
      });
    }
  }

  Future<void> _removeMapping(peer.UpnpPortMapping mapping) async {
    setState(() {
      _busy = true;
      _error = null;
      _status = '';
    });
    try {
      await _upnp.deletePortMapping(
        externalPort: mapping.externalPort,
        protocol: mapping.protocol,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _status =
            '已删除映射：' + mapping.protocol + ' ' + mapping.externalPort.toString();
      });
      await _refresh();
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PobrBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              PobrPageHeader(
                title: '端口映射',
                onBack: () => Navigator.of(context).maybePop(),
                trailing: PobrStatusChip(
                  label: _gateway == null
                      ? (_discovered ? '无 UPnP 网关' : '未检测')
                      : 'UPnP 可用',
                  color: _gateway == null ? palette.faint : PobrColors.online,
                ),
              ),
              Expanded(
                child: PobrDesktopBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      PobrDesktopTitle(
                        title: 'UPnP 端口映射',
                        subtitle: '把被控端端口转发到路由器外网，出门在外也能连回这台电脑。',
                      ),
                      const SizedBox(height: 16),
                      LensPanel(
                        label: 'UPnP 网关状态',
                        motion: LensPanelMotion.none,
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
                        tokens: k,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const PobrPlatformBadge(
                                  glyph: PobrGlyph.ports,
                                  size: 36,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        _gateway == null
                                            ? '尚未发现 UPnP 网关'
                                            : (_gateway!.friendlyName ??
                                                  'UPnP 网关'),
                                        style: context.type.bodyLarge!.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: palette.text,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        _gateway == null
                                            ? '点右侧按钮开始发现路由器'
                                            : '外部地址 ' +
                                                  (_externalIp.isEmpty
                                                      ? '读取中…'
                                                      : _externalIp),
                                        style: context.type.bodySmall!
                                            .copyWith(color: palette.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                LensButton(
                                  label: _discovering ? '正在发现…' : '发现网关',
                                  onPress: _discovering ? null : _discover,
                                  disabled: _discovering,
                                  tokens: k,
                                ),
                                const SizedBox(width: 8),
                                LensIconButton(
                                  label: '刷新映射',
                                  icon: LensGlyph.reset,
                                  onPress: _busy || _gateway == null
                                      ? null
                                      : _refresh,
                                  disabled: _busy || _gateway == null,
                                  tokens: k,
                                ),
                              ],
                            ),
                            if (_error != null) ...<Widget>[
                              const SizedBox(height: 12),
                              LensNotification(
                                title: '端口映射操作失败',
                                description: _error!,
                                tokens: k,
                              ),
                            ],
                            if (_status.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 12),
                              LensNotification(
                                title: '操作完成',
                                description: _status,
                                tokens: k,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: <Widget>[
                          Text(
                            '当前映射',
                            style: context.type.bodyMedium!.copyWith(
                              fontWeight: FontWeight.w600,
                              color: palette.text,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _mappings.length.toString() + ' 条',
                            style: context.type.bodySmall!
                                .copyWith(color: palette.faint),
                          ),
                          const Spacer(),
                          LensButton(
                            label: '新增映射',
                            icon: LensGlyph.plus,
                            onPress: _gateway == null || _busy
                                ? null
                                : _addMapping,
                            disabled: _gateway == null || _busy,
                            tokens: k,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_mappings.isEmpty)
                        LensPanel(
                          label: '端口映射列表为空',
                          motion: LensPanelMotion.none,
                          padding: const EdgeInsets.all(24),
                          tokens: k,
                          child: Text(
                            _gateway == null
                                ? '发现 UPnP 网关后，这里会列出路由器上的映射条目。'
                                : '暂无端口映射。',
                            style: context.type.bodyMedium!
                                .copyWith(color: palette.muted),
                          ),
                        )
                      else
                        LensPanel(
                          label: '端口映射列表',
                          motion: LensPanelMotion.none,
                          padding: EdgeInsets.zero,
                          tokens: k,
                          child: Column(
                            children: <Widget>[
                              for (int index = 0;
                                  index < _mappings.length;
                                  index++)
                                PobrDesktopRow(
                                  title:
                                      _mappings[index].protocol +
                                      ' ' +
                                      _mappings[index].externalPort.toString() +
                                      ' → ' +
                                      _mappings[index].internalPort.toString(),
                                  subtitle:
                                      (_mappings[index].description.isEmpty
                                          ? '无描述'
                                          : _mappings[index].description) +
                                      ' · ' +
                                      (_mappings[index].internalClient.isEmpty
                                          ? '本机'
                                          : _mappings[index].internalClient),
                                  leading: const PobrUiIcon(
                                    PobrGlyph.ports,
                                    size: 20,
                                  ),
                                  trailing: LensIconButton(
                                    label: '删除映射',
                                    icon: LensGlyph.close,
                                    onPress: _busy
                                        ? null
                                        : () =>
                                              _removeMapping(_mappings[index]),
                                    disabled: _busy,
                                    tokens: k,
                                  ),
                                  showDivider: index < _mappings.length - 1,
                                ),
                            ],
                          ),
                        ),
                    ],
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

class _AddMappingDialog extends StatefulWidget {
  const _AddMappingDialog();

  @override
  State<_AddMappingDialog> createState() => _AddMappingDialogState();
}

class _AddMappingDialogState extends State<_AddMappingDialog> {
  final TextEditingController _internal = TextEditingController(text: '47995');
  final TextEditingController _external = TextEditingController(text: '47995');
  final TextEditingController _description = TextEditingController(
    text: 'PobR peer',
  );
  String _protocol = 'TCP';
  String? _error;

  @override
  void dispose() {
    _internal.dispose();
    _external.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final int? internal = int.tryParse(_internal.text.trim());
    final int? external = int.tryParse(_external.text.trim());
    if (internal == null || internal <= 0 || internal > 65535) {
      setState(() {
        _error = '内网端口需在 1 - 65535 之间。';
      });
      return;
    }
    if (external == null || external <= 0 || external > 65535) {
      setState(() {
        _error = '外网端口需在 1 - 65535 之间。';
      });
      return;
    }
    Navigator.of(context).pop(
      peer.UpnpPortMapping(
        externalPort: external,
        internalPort: internal,
        protocol: _protocol,
        internalClient: '',
        description: _description.text.trim(),
        enabled: true,
        leaseSeconds: 0,
        remoteHost: '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: PobrFlatCard(
        width: 420,
        radius: 16,
        glassOpacity: Theme.of(context).brightness == Brightness.dark ? 0.94 : 0.97,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '新增端口映射',
              style: context.type.titleMedium!.copyWith(color: palette.text),
            ),
            const SizedBox(height: 6),
            Text(
              '在路由器上把外网端口转发到本机端口。',
              style: context.type.bodySmall!.copyWith(color: palette.muted),
            ),
            const SizedBox(height: 16),
            PobrTextField(
              controller: _internal,
              label: '内网端口',
              hint: '47995',
              keyboardType: TextInputType.number,
              fieldKey: const ValueKey<String>('port-mapping-internal'),
            ),
            const SizedBox(height: 12),
            PobrTextField(
              controller: _external,
              label: '外网端口',
              hint: '47995',
              keyboardType: TextInputType.number,
              fieldKey: const ValueKey<String>('port-mapping-external'),
            ),
            const SizedBox(height: 12),
            PobrTextField(
              controller: _description,
              label: '描述',
              hint: 'PobR peer',
              fieldKey: const ValueKey<String>('port-mapping-description'),
            ),
            const SizedBox(height: 14),
            LensChoices(
              label: '协议',
              options: const <LensChoiceOption>[
                LensChoiceOption(value: 'TCP', label: 'TCP'),
                LensChoiceOption(value: 'UDP', label: 'UDP'),
              ],
              value: <String>{_protocol},
              onChange: (Set<String> next) {
                final String? picked = pobrPickedChoice(next, _protocol);
                if (picked == null) {
                  return;
                }
                setState(() {
                  _protocol = picked;
                });
              },
              tokens: k,
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: pobrPanelErrorStyle(context),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                const Spacer(),
                LensButton(
                  label: '取消',
                  onPress: () => Navigator.of(context).pop(),
                  tokens: k,
                ),
                const SizedBox(width: 10),
                LensButton(
                  label: '保存',
                  variant: LensButtonVariant.success,
                  onPress: _submit,
                  tokens: k,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
