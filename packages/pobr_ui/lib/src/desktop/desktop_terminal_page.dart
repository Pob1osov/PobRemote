import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pobr_peer/pobr_peer.dart' as peer;

import '../background.dart';
import '../lens/kit/lens_kit.dart';
import '../theme.dart';
import '../widgets.dart';
import 'desktop_common.dart';
import 'desktop_lens.dart';
import 'peer_connect_card.dart';
import 'peer_connection.dart';

/// 终端页：连接对端 shell（PTY），显示输出并支持逐行命令。
///
/// v113：按钮换成 lens 玻璃胶囊、错误换成 lens 通知、输出区保留深色玻璃底，
/// 等宽字体改走 PobrFonts.mono（不再写死 Consolas），页面结构不变。
class PobrTerminalPage extends StatefulWidget {
  const PobrTerminalPage({super.key});

  @override
  State<PobrTerminalPage> createState() => _PobrTerminalPageState();
}

class _PobrTerminalPageState extends State<PobrTerminalPage> {
  final PeerConnectionController _connection = PeerConnectionController.shared;
  final TextEditingController _command = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final peer.AnsiParser _ansi = peer.AnsiParser();
  final StringBuffer _buffer = StringBuffer();

  peer.PeerTerminalSession? _session;
  StreamSubscription<String>? _outputSub;
  bool _connecting = false;
  String? _error;
  int? _exitCode;

  @override
  void initState() {
    super.initState();
    _connection.addListener(_onConnectionChanged);
    _syncBuffer();
    // 已经连上被控端时直接开会话，省一次点击。
    if (_connection.connected) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted && _session == null && !_connecting) {
          _startTerminal();
        }
      });
    }
  }

  @override
  void dispose() {
    _connection.removeListener(_onConnectionChanged);
    _outputSub?.cancel();
    _session?.close();
    _command.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onConnectionChanged() {
    if (!_connection.connected) {
      _stopTerminalSession();
    }
    if (mounted) {
      setState(() {});
    }
    // 连接晚于本页建立时（例如自动连接、或用户先开页面再连），也自动开会话。
    if (_connection.connected && _session == null && !_connecting) {
      unawaited(_startTerminal());
    }
  }

  void _syncBuffer() {
    _buffer.clear();
    _exitCode = null;
  }

  Future<void> _startTerminal() async {
    final PeerClientHolder? holder = _connection.holder;
    if (holder == null) {
      setState(() {
        _error = '请先连接被控端。';
      });
      return;
    }
    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final peer.PeerTerminalSession session = await holder.client.openTerminal(
        shell: peer.PeerShell.powerShell,
        cols: 120,
        rows: 30,
      );
      _session = session;
      _syncBuffer();
      _outputSub = session.output.listen((String chunk) {
        final List<peer.AnsiSpan> spans = _ansi.feed(chunk);
        for (final peer.AnsiSpan span in spans) {
          _buffer.write(span.text);
        }
        _trimBuffer();
        if (mounted) {
          setState(() {});
          _scrollToEnd();
        }
      });
      session.closed.then((int? code) {
        if (!mounted) {
          return;
        }
        setState(() {
          _exitCode = code;
          _session = null;
        });
      });
      setState(() {
        _connecting = false;
      });
    } on peer.PeerException catch (error) {
      setState(() {
        _error = peerErrorText(error);
        _connecting = false;
      });
    } on Object catch (error) {
      setState(() {
        _error = '终端连接失败：' + error.toString();
        _connecting = false;
      });
    }
  }

  void _trimBuffer() {
    if (_buffer.length <= 200000) {
      return;
    }
    final String text = _buffer.toString();
    _buffer
      ..clear()
      ..write(text.substring(text.length - 120000));
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) {
        return;
      }
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _stopTerminalSession() {
    _outputSub?.cancel();
    _outputSub = null;
    _session?.close();
    _session = null;
  }

  void _send() {
    final String text = _command.text.trim();
    if (text.isEmpty || _session == null) {
      return;
    }
    _session!.write(text + '\r\n');
    _command.clear();
  }

  Future<void> _stopTerminal() async {
    await _session?.close();
    setState(() {
      _session = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    final bool sessionReady = _session != null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PobrBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              PobrPageHeader(
                title: '终端',
                onBack: () => Navigator.of(context).maybePop(),
                trailing: PobrStatusChip(
                  label: sessionReady
                      ? '会话进行中'
                      : (_exitCode != null ? '已退出' : '未连接'),
                  color: sessionReady ? PobrColors.online : palette.faint,
                ),
              ),
              Expanded(
                child: PobrDesktopBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      PobrDesktopTitle(
                        title: '被控端终端',
                        subtitle: '在被控端的共享目录里执行命令，输出为 UTF-8 文本。',
                      ),
                      const SizedBox(height: 16),
                      PeerConnectCard(controller: _connection),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: <Widget>[
                          LensButton(
                            label: _connecting ? '正在连接…' : '打开终端',
                            onPress: _connecting || !_connection.connected
                                ? null
                                : _startTerminal,
                            disabled: _connecting || !_connection.connected,
                            tokens: k,
                          ),
                          LensButton(
                            label: '关闭会话',
                            onPress: sessionReady ? _stopTerminal : null,
                            disabled: !sessionReady,
                            tokens: k,
                          ),
                        ],
                      ),
                      if (_error != null) ...<Widget>[
                        const SizedBox(height: 12),
                        LensNotification(
                          title: '终端连接失败',
                          description: _error!,
                          tokens: k,
                        ),
                      ],
                      const SizedBox(height: 16),
                      PobrFlatCard(
                        padding: const EdgeInsets.all(12),
                        color: const Color(0xFF0B1517),
                        borderColor: const Color(0xFF16292C),
                        child: SizedBox(
                          height: 340,
                          width: double.infinity,
                          child: SingleChildScrollView(
                            controller: _scroll,
                            child: SelectableText(
                              _buffer.isEmpty
                                  ? '连接后终端输出会显示在这里。'
                                  : _buffer.toString(),
                              style: PobrFonts.mono(
                                context.type.bodySmall!.copyWith(
                                  height: 1.45,
                                  color: _buffer.isEmpty
                                      ? const Color(0xFF6B8A8E)
                                      : const Color(0xFFD8F1EF),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Expanded(
                            child: PobrTextField(
                              controller: _command,
                              label: '命令',
                              hint: '例如 echo pobr-ok',
                              fieldKey: const ValueKey<String>(
                                'terminal-command',
                              ),
                              onSubmitted: (_) => _send(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          LensButton(
                            label: '发送',
                            onPress: sessionReady ? _send : null,
                            disabled: !sessionReady,
                            tokens: k,
                          ),
                        ],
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
