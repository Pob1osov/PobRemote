import 'dart:io';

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
import 'peer_connect_card.dart';
import 'peer_connection.dart';

/// 文件传输页：浏览被控端共享目录，上传、下载、新建与删除。
///
/// v113：两张卡片换成 lens 玻璃面板，进度换成 lens 液体进度，
/// 按钮与行内图标按钮换成 lens 部件；字段、key、业务逻辑不变。
class PobrFileTransferPage extends StatefulWidget {
  const PobrFileTransferPage({super.key});

  @override
  State<PobrFileTransferPage> createState() => _PobrFileTransferPageState();
}

class _PobrFileTransferPageState extends State<PobrFileTransferPage> {
  final PeerConnectionController _connection = PeerConnectionController.shared;
  final TextEditingController _localDir = TextEditingController();
  final TextEditingController _saveDir = TextEditingController();
  final TextEditingController _remotePath = TextEditingController(text: '/');

  List<peer.FileEntry> _entries = const <peer.FileEntry>[];
  String _listingPath = '/';
  bool _loading = false;
  bool _uploading = false;
  String? _error;
  String _status = '';
  double? _progress;
  peer.CancelToken? _cancel;

  @override
  void initState() {
    super.initState();
    _saveDir.text = _defaultLocalDir();
    _connection.addListener(_onConnectionChanged);
    if (_connection.connected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
  }

  @override
  void dispose() {
    _connection.removeListener(_onConnectionChanged);
    _cancel?.cancel();
    _localDir.dispose();
    _saveDir.dispose();
    _remotePath.dispose();
    super.dispose();
  }

  String _defaultLocalDir() {
    final Map<String, String> env = Platform.environment;
    final String? userProfile = env['USERPROFILE'];
    if (userProfile == null || userProfile.isEmpty) {
      return '';
    }
    final Directory downloads = Directory(userProfile + '\\Downloads');
    if (downloads.existsSync()) {
      return downloads.path;
    }
    return userProfile;
  }

  void _onConnectionChanged() {
    if (!_connection.connected) {
      setState(() {
        _entries = const <peer.FileEntry>[];
      });
    } else {
      _refresh();
    }
    if (mounted) {
      setState(() {});
    }
  }

  peer.PeerClient? get _client => _connection.holder?.client;

  Future<void> _refresh() async {
    final peer.PeerClient? client = _client;
    if (client == null) {
      return;
    }
    final String path = _remotePath.text.trim().isEmpty
        ? '/'
        : _remotePath.text.trim();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final peer.DirectoryListing listing = await client.list(path);
      if (!mounted) {
        return;
      }
      setState(() {
        _entries = listing.entries;
        _listingPath = listing.path.isEmpty ? '/' : listing.path;
        _remotePath.text = _listingPath;
        _loading = false;
      });
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
        _loading = false;
      });
    }
  }

  Future<void> _openEntry(peer.FileEntry entry) async {
    if (!entry.isDirectory) {
      await _download(entry);
      return;
    }
    _remotePath.text = entry.path;
    await _refresh();
  }

  Future<void> _goUp() async {
    final String path = _listingPath;
    if (path == '/' || path.isEmpty) {
      return;
    }
    final List<String> parts = path
        .split('/')
        .where((String p) => p.isNotEmpty)
        .toList();
    parts.removeLast();
    _remotePath.text = parts.isEmpty ? '/' : '/' + parts.join('/');
    await _refresh();
  }

  Future<void> _download(peer.FileEntry entry) async {
    final peer.PeerClient? client = _client;
    if (client == null) {
      return;
    }
    final String dir = _saveDir.text.trim();
    if (dir.isEmpty) {
      setState(() {
        _error = '先填写下载保存目录。';
      });
      return;
    }
    final String target = dir.replaceAll('\\', '/') + '/' + entry.name;
    try {
      Directory(dir).createSync(recursive: true);
    } on Object catch (error) {
      setState(() {
        _error = '保存目录不可用：' + error.toString();
      });
      return;
    }
    final peer.CancelToken cancel = peer.CancelToken();
    setState(() {
      _cancel = cancel;
      _uploading = true;
      _progress = null;
      _error = null;
      _status = '正在下载 ' + entry.name;
    });
    try {
      final peer.TransferResult result = await client.download(
        remotePath: entry.path,
        localPath: target,
        overwrite: true,
        cancelToken: cancel,
        onProgress: (peer.TransferProgress progress) {
          if (!mounted) {
            return;
          }
          setState(() {
            _progress = progress.fraction;
          });
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _status = '已下载 ' + result.path + '（' + _bytes(result.bytes) + '）';
        _uploading = false;
        _progress = null;
      });
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
        _uploading = false;
        _progress = null;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = '下载失败：' + error.toString();
        _uploading = false;
        _progress = null;
      });
    }
  }

  Future<void> _upload() async {
    final peer.PeerClient? client = _client;
    if (client == null) {
      return;
    }
    final String localPath = _localDir.text.trim();
    if (localPath.isEmpty) {
      setState(() {
        _error = '先填写本机文件路径。';
      });
      return;
    }
    final File file = File(localPath);
    if (!file.existsSync()) {
      setState(() {
        _error = '本机文件不存在：' + localPath;
      });
      return;
    }
    final peer.CancelToken cancel = peer.CancelToken();
    setState(() {
      _cancel = cancel;
      _uploading = true;
      _progress = null;
      _error = null;
      _status = '正在发送 ' + file.uri.pathSegments.last;
    });
    try {
      final peer.TransferResult result = await client.upload(
        remoteDir: _listingPath,
        localPath: localPath,
        overwrite: true,
        cancelToken: cancel,
        onProgress: (peer.TransferProgress progress) {
          if (!mounted) {
            return;
          }
          setState(() {
            _progress = progress.fraction;
          });
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _status = '已发送 ' + result.path + '（' + _bytes(result.bytes) + '）';
        _uploading = false;
        _progress = null;
      });
      await _refresh();
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
        _uploading = false;
        _progress = null;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = '发送失败：' + error.toString();
        _uploading = false;
        _progress = null;
      });
    }
  }

  void _cancelTransfer() {
    _cancel?.cancel();
    setState(() {
      _status = '传输已取消';
      _uploading = false;
      _progress = null;
    });
  }

  Future<void> _delete(peer.FileEntry entry) async {
    final peer.PeerClient? client = _client;
    if (client == null) {
      return;
    }
    try {
      await client.delete(entry.path, recursive: entry.isDirectory);
      if (!mounted) {
        return;
      }
      setState(() {
        _status = '已删除 ' + entry.name;
      });
      await _refresh();
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
      });
    }
  }

  Future<void> _mkdir() async {
    final peer.PeerClient? client = _client;
    if (client == null) {
      return;
    }
    final TextEditingController name = TextEditingController();
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => _NameDialog(
        title: '新建文件夹',
        hint: '新建文件夹名称',
        controller: name,
      ),
    );
    if (result == null || result.trim().isEmpty) {
      return;
    }
    try {
      await client.mkdir(parent: _listingPath, name: result.trim());
      if (!mounted) {
        return;
      }
      setState(() {
        _status = '已新建文件夹 ' + result.trim();
      });
      await _refresh();
    } on peer.PeerException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = peerErrorText(error);
      });
    }
  }

  String _bytes(int value) {
    if (value < 1024) {
      return value.toString() + ' B';
    }
    if (value < 1024 * 1024) {
      return (value / 1024).toStringAsFixed(1) + ' KB';
    }
    if (value < 1024 * 1024 * 1024) {
      return (value / (1024 * 1024)).toStringAsFixed(1) + ' MB';
    }
    return (value / (1024 * 1024 * 1024)).toStringAsFixed(2) + ' GB';
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    final bool connected = _connection.connected;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PobrBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              PobrPageHeader(
                title: '文件传输',
                onBack: () => Navigator.of(context).maybePop(),
                trailing: PobrStatusChip(
                  label: connected ? '对端已连接' : '对端未连接',
                  color: connected ? PobrColors.online : palette.faint,
                ),
              ),
              Expanded(
                child: PobrDesktopBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      PobrDesktopTitle(
                        title: '在本机与被控端之间传文件',
                        subtitle: '连接被控端后，可以浏览它的共享目录、上传与下载文件。',
                      ),
                      const SizedBox(height: 16),
                      PeerConnectCard(controller: _connection),
                      const SizedBox(height: 16),
                      LensPanel(
                        label: '本机文件',
                        motion: LensPanelMotion.none,
                        tokens: k,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '本机文件',
                              style: context.type.bodyLarge!.copyWith(
                                fontWeight: FontWeight.w600,
                                color: palette.text,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '上传填本机文件路径；下载保存到下面这个目录。',
                              style: context.type.bodySmall!
                                  .copyWith(color: palette.muted),
                            ),
                            const SizedBox(height: 12),
                            PobrTextField(
                              controller: _localDir,
                              label: '本机文件路径（发送用）',
                              hint: 'C:\\Users\\me\\Downloads\\report.pdf',
                              fieldKey: const ValueKey<String>(
                                'transfer-local-path',
                              ),
                            ),
                            const SizedBox(height: 12),
                            PobrTextField(
                              controller: _saveDir,
                              label: '下载保存目录',
                              hint: 'C:\\Users\\me\\Downloads',
                              fieldKey: const ValueKey<String>(
                                'transfer-save-path',
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                _QuickChip(
                                  label: '下载目录',
                                  onTap: () => _setSave('Downloads'),
                                ),
                                _QuickChip(
                                  label: '桌面',
                                  onTap: () => _setSave('Desktop'),
                                ),
                                _QuickChip(
                                  label: '文档',
                                  onTap: () => _setSave('Documents'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: <Widget>[
                                LensButton(
                                  label: '发送到被控端',
                                  icon: LensGlyph.arrowRight,
                                  onPress: connected && !_uploading
                                      ? _upload
                                      : null,
                                  disabled: !(connected && !_uploading),
                                  tokens: k,
                                ),
                                LensButton(
                                  label: '取消传输',
                                  onPress: _uploading ? _cancelTransfer : null,
                                  disabled: !_uploading,
                                  tokens: k,
                                ),
                              ],
                            ),
                            if (_progress != null) ...<Widget>[
                              const SizedBox(height: 12),
                              LensProgress(
                                label: '传输进度',
                                value: _progress! * 100,
                                wave: false,
                                completionColor: PobrColors.online,
                                tokens: k,
                              ),
                            ],
                            if (_status.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 10),
                              Text(
                                _status,
                                style: pobrPanelSuccessStyle(context),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      LensPanel(
                        label: '被控端目录',
                        motion: LensPanelMotion.none,
                        tokens: k,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text(
                                  '被控端目录',
                                  style: context.type.bodyLarge!.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.text,
                                  ),
                                ),
                                const Spacer(),
                                _TextAction(
                                  label: '上一级',
                                  onTap: connected ? _goUp : null,
                                ),
                                const SizedBox(width: 14),
                                _TextAction(
                                  label: '刷新',
                                  onTap: connected && !_loading ? _refresh : null,
                                ),
                                const SizedBox(width: 14),
                                _TextAction(
                                  label: '新建文件夹',
                                  onTap: connected ? _mkdir : null,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            PobrTextField(
                              controller: _remotePath,
                              label: '当前目录',
                              hint: '/',
                              fieldKey: const ValueKey<String>(
                                'transfer-remote-path',
                              ),
                              onSubmitted: (_) => _refresh(),
                            ),
                            if (_error != null) ...<Widget>[
                              const SizedBox(height: 10),
                              LensNotification(
                                title: '文件传输失败',
                                description: _error!,
                                tokens: k,
                              ),
                            ],
                            const SizedBox(height: 8),
                            if (!connected)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: Text(
                                  '连接被控端后，这里会列出它的共享目录。',
                                  style: context.type.bodyMedium!
                                      .copyWith(color: palette.muted),
                                ),
                              )
                            else if (_loading)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: Text(
                                  '正在读取目录…',
                                  style: context.type.bodyMedium!
                                      .copyWith(color: palette.muted),
                                ),
                              )
                            else if (_entries.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: Text(
                                  '这个目录是空的。',
                                  style: context.type.bodyMedium!
                                      .copyWith(color: palette.muted),
                                ),
                              )
                            else
                              for (
                                int index = 0;
                                index < _entries.length;
                                index++
                              )
                                PobrDesktopRow(
                                  onTap: () => _openEntry(_entries[index]),
                                  title: _entries[index].name,
                                  subtitle: _entries[index].isDirectory
                                      ? '文件夹'
                                      : _bytes(_entries[index].size),
                                  leading: PobrUiIcon(
                                    _entries[index].isDirectory
                                        ? PobrGlyph.apps
                                        : PobrGlyph.transfer,
                                    size: 19,
                                    color: palette.muted,
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      LensIconButton(
                                        label: _entries[index].isDirectory
                                            ? '进入文件夹'
                                            : '下载到本机',
                                        icon: _entries[index].isDirectory
                                            ? LensGlyph.arrowRight
                                            : LensGlyph.check,
                                        onPress: () =>
                                            _openEntry(_entries[index]),
                                        tokens: k,
                                      ),
                                      LensIconButton(
                                        label: '删除',
                                        icon: LensGlyph.close,
                                        onPress: () =>
                                            _delete(_entries[index]),
                                        tokens: k,
                                      ),
                                    ],
                                  ),
                                  showDivider: index < _entries.length - 1,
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

  void _setSave(String folder) {
    final String? profile = Platform.environment['USERPROFILE'];
    if (profile == null) {
      return;
    }
    setState(() {
      _saveDir.text = profile + '\\' + folder;
    });
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: palette.chipTint,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: context.type.bodySmall!.copyWith(color: palette.muted),
          ),
        ),
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    return MouseRegion(
      cursor: onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Text(
          label,
          style: context.type.bodySmall!.copyWith(
            fontWeight: FontWeight.w600,
            color: onTap == null ? palette.faint : PobrDesktopColors.accent,
          ),
        ),
      ),
    );
  }
}

class _NameDialog extends StatelessWidget {
  const _NameDialog({
    required this.title,
    required this.hint,
    required this.controller,
  });

  final String title;
  final String hint;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: PobrFlatCard(
        width: 380,
        radius: 16,
        glassOpacity: Theme.of(context).brightness == Brightness.dark ? 0.94 : 0.97,
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: context.type.titleSmall!.copyWith(color: palette.text),
            ),
            const SizedBox(height: 14),
            PobrTextField(controller: controller, label: '名称', hint: hint),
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
                  label: '确定',
                  variant: LensButtonVariant.success,
                  onPress: () => Navigator.of(context).pop(controller.text),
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
