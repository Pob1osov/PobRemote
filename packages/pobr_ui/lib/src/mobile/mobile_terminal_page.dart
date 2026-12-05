import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import '../uu/uu_tokens.dart';
import 'mobile_ansi.dart';
import 'mobile_peer_auth.dart';
import 'mobile_peer_gateway.dart';

/// 终端页：真实的被控端 shell（PobR 对等服务的 WebSocket 终端）。
///
/// 输出区是 UU 风格卡片里的深色终端底（等宽字体走 [PobrFonts.mono]）；命令输入行、
/// 会话状态与错误提示都放在 UuCard / UuListRow / UuNote 里。断线后提示「终端已断开，点重连」。
class MobileTerminalPage extends StatefulWidget {
  const MobileTerminalPage({required this.device, super.key});

  final PobrDevice device;

  @override
  State<MobileTerminalPage> createState() => _MobileTerminalPageState();
}

class _MobileTerminalPageState extends State<MobileTerminalPage> {
  static const String _prompt = '> ';

  late final MobilePeerGateway _gateway = mobilePeerGatewayFor(widget.device);
  final ScrollController _scroll = ScrollController();
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();

  MobilePeerAuth? _auth;
  MobilePeerTerminal? _term;
  StreamSubscription<String>? _subscription;
  final List<MobileAnsiSegment> _segments = <MobileAnsiSegment>[];
  bool _connecting = false;
  String? _error;
  int? _exitCode;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _auth = MobilePeerCredentialsStore.of(widget.device);
    if (_auth != null) {
      unawaited(_connect());
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    final MobilePeerTerminal? term = _term;
    if (term != null) {
      unawaited(term.close());
    }
    _scroll.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _promptAuth({String? errorText}) async {
    final MobilePeerAuth? auth = await showMobilePeerAuthDialog(
      context,
      device: widget.device,
      initial: _auth,
      errorText: errorText,
    );
    if (auth == null || !mounted) {
      return;
    }
    MobilePeerCredentialsStore.save(widget.device, auth);
    setState(() => _auth = auth);
    await _connect();
  }

  Future<void> _connect() async {
    final MobilePeerAuth? auth = _auth;
    if (auth == null) {
      await _promptAuth();
      return;
    }
    setState(() {
      _connecting = true;
      _error = null;
      _exitCode = null;
      _closed = false;
      _segments.clear();
    });
    try {
      final MobilePeerTerminal term = await _gateway.openTerminal(
        auth,
        cols: 100,
        rows: 30,
      );
      _subscription = term.output.listen(
        _receive,
        onError: (Object error) => _appendSystem('终端输出错误：${error.toString()}'),
      );
      unawaited(term.closed.then((int? code) => _onClosed(code)));
      if (!mounted) {
        unawaited(term.close());
        return;
      }
      setState(() {
        _term = term;
        _connecting = false;
      });
      _focus.requestFocus();
    } catch (error) {
      _handleFailure(error);
    }
  }

  void _onClosed(int? code) {
    if (!mounted) {
      return;
    }
    setState(() {
      _term = null;
      _closed = true;
      _exitCode = code;
    });
    _appendSystem(
      '终端已断开${code == null ? '' : '（退出码 ${code.toString()}）'}，点「重连」重新连接',
    );
  }

  void _handleFailure(Object error) {
    if (!mounted) {
      return;
    }
    final MobilePeerException? peer = error is MobilePeerException
        ? error
        : null;
    setState(() {
      _connecting = false;
      _error = peer?.message ?? '终端连接失败：${error.toString()}';
      _closed = true;
    });
    if (peer != null && peer.kind == MobilePeerErrorKind.auth) {
      MobilePeerCredentialsStore.forget(widget.device);
      unawaited(_promptAuth(errorText: peer.message));
    }
  }

  void _receive(String chunk) {
    bool cleared = false;
    final List<MobileAnsiSegment> parsed = parseAnsi(
      chunk,
      clearScreen: () => cleared = true,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      if (cleared) {
        _segments.clear();
      }
      _segments.addAll(parsed);
    });
    _scrollToEnd();
  }

  void _appendSystem(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _segments.add(
        MobileAnsiSegment(
          '$message\r\n',
          const MobileAnsiStyle(color: 0xFFE3A03C),
        ),
      );
    });
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) {
        return;
      }
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _send() {
    final String text = _input.text;
    if (text.trim().isEmpty) {
      return;
    }
    final MobilePeerTerminal? term = _term;
    if (term == null) {
      showUuToast(context, '终端未连接：点「连接」输入访问码');
      return;
    }
    _input.clear();
    term.write('$text\r\n');
  }

  void _clear() {
    setState(_segments.clear);
  }

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final bool connected = _term != null;
    final String status = connected
        ? '已连接'
        : (_connecting ? '连接中…' : '未连接');
    return UuPageScaffold(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: UuPageHeader(
              title: '终端',
              onBack: () => Navigator.of(context).maybePop(),
              trailingText: '清屏',
              onTrailing: _clear,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double h = UuSurfaces.pagePadding(constraints.maxWidth);
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: UuSurfaces.maxContentWidth,
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(h, 4, h, 12),
                      child: Column(
                        children: <Widget>[
                          UuCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Row(
                              children: <Widget>[
                                UuAssetIcon(
                                  UuAssets.toolTerminal,
                                  size: 15,
                                  color: surfaces.muted,
                                  invert: surfaces.isDark,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${widget.device.name} · '
                                    '${_auth?.endpoint ?? widget.device.endpoint}',
                                    style: context.type.bodySmall?.copyWith(
                                      color: surfaces.muted,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  status,
                                  style: context.type.bodySmall?.copyWith(
                                    color: connected
                                        ? surfaces.online
                                        : surfaces.note,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: UuTokens.cardGap),
                          Expanded(
                            child: UuCard(
                              padding: const EdgeInsets.all(10),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  UuTokens.cardRadius - 10,
                                ),
                                child: ColoredBox(
                                  color: UuTokens.darkPage,
                                  child: SizedBox(
                                    width: double.infinity,
                                    height: double.infinity,
                                    child: _TerminalViewport(
                                      segments: _segments,
                                      scroll: _scroll,
                                      baseColor: const Color(0xFFD7E6E4),
                                      placeholder: _error != null
                                          ? _error!
                                          : (_auth == null
                                                ? '需要访问码：点下方「连接」输入被控端访问码'
                                                : (_connecting
                                                      ? '正在打开终端…'
                                                      : '')),
                                      showReconnect:
                                          _closed &&
                                          _auth != null &&
                                          _error == null,
                                      onReconnect: _connect,
                                      onConnect: _connect,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: UuTokens.cardGap),
                          UuCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              children: <Widget>[
                                Text(
                                  _prompt,
                                  style: PobrFonts.mono(
                                    TextStyle(
                                      fontSize: 13,
                                      color: surfaces.note,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Container(
                                    height: 40,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: surfaces.subtle,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    alignment: Alignment.center,
                                    child: TextField(
                                      controller: _input,
                                      focusNode: _focus,
                                      autofocus: true,
                                      maxLines: 1,
                                      style: context.type.bodyMedium?.copyWith(
                                        color: surfaces.text,
                                      ),
                                      decoration: InputDecoration(
                                        isCollapsed: true,
                                        border: InputBorder.none,
                                        hintText: connected
                                            ? '输入命令后回车'
                                            : '未连接',
                                        hintStyle: context.type.bodyMedium
                                            ?.copyWith(color: surfaces.note),
                                      ),
                                      textInputAction: TextInputAction.send,
                                      onSubmitted: (_) => _send(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _TerminalActionButton(
                                  label: '发送',
                                  enabled: connected,
                                  onTap: _send,
                                ),
                              ],
                            ),
                          ),
                          UuNote(
                            _exitCode == null
                                ? '终端来自被控端的 PobR 对等服务；每条命令都会在对方机器上真实执行。'
                                : '上一会话退出码 ${_exitCode.toString()}。',
                            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                          ),
                          if (_closed && _auth != null) ...<Widget>[
                            const SizedBox(height: 10),
                            _TerminalActionButton(
                              label: '重连',
                              onTap: _connect,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 终端页里的小动作按钮（清屏 / 发送 / 连接 / 重连）。
class _TerminalActionButton extends StatelessWidget {
  const _TerminalActionButton({
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled ? surfaces.brand : surfaces.subtle,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: context.type.bodyMedium?.copyWith(
              color: enabled ? Colors.white : surfaces.disabled,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _TerminalViewport extends StatelessWidget {
  const _TerminalViewport({
    required this.segments,
    required this.scroll,
    required this.baseColor,
    required this.placeholder,
    required this.showReconnect,
    required this.onReconnect,
    required this.onConnect,
  });

  final List<MobileAnsiSegment> segments;
  final ScrollController scroll;
  final Color baseColor;
  final String placeholder;
  final bool showReconnect;
  final VoidCallback onReconnect;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              placeholder.isEmpty ? '等待终端输出…' : placeholder,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, height: 1.5, color: baseColor),
            ),
            const SizedBox(height: 12),
            _TerminalActionButton(
              label: showReconnect ? '重连' : '连接',
              onTap: showReconnect ? onReconnect : onConnect,
            ),
          ],
        ),
      );
    }
    return Scrollbar(
      controller: scroll,
      child: SingleChildScrollView(
        controller: scroll,
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              for (final MobileAnsiSegment segment in segments)
                TextSpan(
                  text: segment.text,
                  style: PobrFonts.mono(
                    TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: segment.style.color == null
                          ? baseColor
                          : Color(segment.style.color!),
                      fontWeight: segment.style.bold
                          ? FontWeight.w700
                          : FontWeight.w400,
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
