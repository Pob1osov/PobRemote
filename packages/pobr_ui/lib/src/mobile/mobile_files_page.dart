import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../services.dart';
import '../theme.dart';
import '../uu/uu_assets.dart';
import '../uu/uu_kit.dart';
import 'mobile_peer_auth.dart';
import 'mobile_peer_gateway.dart';

/// 「发送照片 & 视频」认可的扩展名。
const Set<String> _kMediaExtensions = <String>{
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'heic',
  'heif',
  'mp4',
  'mov',
  'm4v',
  'mkv',
  'avi',
  '3gp',
  'webm',
};

/// 文件类型贴图：按扩展名挑一张原版类型图标。
String _fileTypeAsset(String name) {
  switch (_MobileFilesPageState._extensionOf(name)) {
    case 'doc':
    case 'docx':
    case 'dot':
    case 'dotx':
    case 'rtf':
    case 'wps':
      return UuAssets.iconWord;
    case 'xls':
    case 'xlsx':
    case 'xlsm':
    case 'csv':
    case 'et':
      return UuAssets.iconExcel;
    case 'ppt':
    case 'pptx':
    case 'pps':
    case 'ppsx':
    case 'dps':
      return UuAssets.iconPpt;
    case 'pdf':
      return UuAssets.iconPdf;
    case 'txt':
    case 'md':
    case 'log':
    case 'json':
    case 'xml':
    case 'yaml':
    case 'yml':
    case 'ini':
    case 'cfg':
      return UuAssets.iconText;
    case 'jpg':
    case 'jpeg':
    case 'png':
    case 'gif':
    case 'webp':
    case 'bmp':
    case 'heic':
    case 'heif':
    case 'svg':
    case 'ico':
    case 'tif':
    case 'tiff':
      return UuAssets.iconPic;
    case 'mp4':
    case 'mov':
    case 'm4v':
    case 'mkv':
    case 'avi':
    case '3gp':
    case 'webm':
    case 'flv':
    case 'wmv':
    case 'mpg':
    case 'mpeg':
      return UuAssets.iconVideo;
    case 'lnk':
    case 'url':
    case 'desktop':
      return UuAssets.iconShortcut;
    default:
      return UuAssets.iconOther;
  }
}

/// 文件传输页。
///
/// 顶部「<」+ 居中设备名；三个入口（发送照片&视频 / 发送文件 /
/// 从电脑下载文件到手机）；「传输中 / 已接收 / 已发送」三段按真实任务归类；
/// 底部说明本机接收目录。
///
/// 真实能力仍走 [MobilePeerGateway]（宿主 app 注入的 pobr_peer PeerClient）：
/// 上传读本机接收目录，下载写回同一目录。
class MobileFilesPage extends StatefulWidget {
  const MobileFilesPage({super.key, required this.device});

  final PobrDevice device;

  @override
  State<MobileFilesPage> createState() => _MobileFilesPageState();
}

enum _TransferDirection { sent, received }

enum _TransferStatus { running, done, failed }

class _TransferTask {
  _TransferTask({
    required this.id,
    required this.direction,
    required this.name,
    required this.sizeBytes,
    required this.targetLabel,
  });

  final int id;
  final _TransferDirection direction;
  final String name;
  final int sizeBytes;
  final String targetLabel;
  double progress = 0;
  _TransferStatus status = _TransferStatus.running;
  String? detail;
}

class _MobileFilesPageState extends State<MobileFilesPage> {
  late final MobilePeerGateway _gateway = mobilePeerGatewayFor(widget.device);
  final List<_TransferTask> _tasks = <_TransferTask>[];
  MobilePeerAuth? _auth;
  MobilePeerHome? _home;
  String? _localRoot;
  String? _error;
  bool _busy = false;
  int _nextTaskId = 1;

  bool get _channelAvailable => mobilePeerChannelAvailable(_gateway);

  @override
  void initState() {
    super.initState();
    _auth = MobilePeerCredentialsStore.of(widget.device);
    unawaited(_resolveLocalRoot());
    final MobilePeerAuth? auth = _auth;
    if (auth != null) {
      unawaited(_probe(auth));
    }
  }

  Future<void> _resolveLocalRoot() async {
    final String? dir = await _localDirectory();
    if (!mounted) {
      return;
    }
    setState(() {
      _localRoot = dir;
    });
  }

  Future<String?> _localDirectory() async {
    final MobilePeerLocalDirectory? provider = mobilePeerLocalDirectory;
    if (provider != null) {
      try {
        final String? dir = await provider();
        if (dir != null && dir.isNotEmpty) {
          return dir;
        }
      } catch (error) {
        debugPrint('解析本机接收目录失败：' + error.toString());
      }
    }
    return Directory.systemTemp.path;
  }

  String _messageOf(Object error) {
    if (error is MobilePeerException) {
      return error.message;
    }
    return '操作失败：' + error.toString();
  }

  Future<MobilePeerAuth?> _promptAuth({String? errorText}) async {
    final MobilePeerAuth? entered = await showMobilePeerAuthDialog(
      context,
      device: widget.device,
      initial: _auth,
      errorText: errorText,
    );
    if (entered == null || !mounted) {
      return null;
    }
    MobilePeerCredentialsStore.save(widget.device, entered);
    setState(() {
      _auth = entered;
      _error = null;
    });
    final bool ok = await _probe(entered);
    return ok ? entered : null;
  }

  /// 探测对端服务（读取共享根）。失败时把原因放 [_error] 供页面展示。
  Future<bool> _probe(MobilePeerAuth auth) async {
    setState(() {
      _busy = true;
    });
    try {
      final MobilePeerHome home = await _gateway.home(auth);
      if (!mounted) {
        return false;
      }
      setState(() {
        _home = home;
        _busy = false;
        _error = null;
      });
      return true;
    } catch (error) {
      if (!mounted) {
        return false;
      }
      setState(() {
        _busy = false;
        _error = _messageOf(error);
      });
      if (error is MobilePeerException &&
          error.kind == MobilePeerErrorKind.auth) {
        MobilePeerCredentialsStore.forget(widget.device);
      }
      return false;
    }
  }

  Future<void> _retry() async {
    final MobilePeerAuth? auth = _auth;
    if (auth == null || _error != null) {
      await _promptAuth(errorText: _error);
      return;
    }
    final bool ok = await _probe(auth);
    if (!ok && mounted) {
      await _promptAuth(errorText: _error);
    }
  }

  Future<void> _pickAndSend({required bool mediaOnly}) async {
    if (!_channelAvailable) {
      showUuToast(context, UnavailablePeerGateway.unavailable.message);
      return;
    }
    final MobilePeerAuth? auth = _auth ?? await _promptAuth();
    if (auth == null || !mounted) {
      return;
    }
    final String? dir = _localRoot ?? await _localDirectory();
    if (dir == null || !mounted) {
      return;
    }
    final Directory local = Directory(dir);
    if (!local.existsSync()) {
      local.createSync(recursive: true);
    }
    final List<File> files = <File>[];
    for (final FileSystemEntity entity in local.listSync()) {
      if (entity is! File) {
        continue;
      }
      if (mediaOnly && !_kMediaExtensions.contains(_extensionOf(entity.path))) {
        continue;
      }
      files.add(entity);
    }
    files.sort((File a, File b) {
      return b.statSync().modified.compareTo(a.statSync().modified);
    });
    if (files.isEmpty) {
      showUuToast(
        context,
        mediaOnly
            ? '接收目录里还没有照片或视频：先用「从电脑下载文件到手机」取回文件，或手动放进 ' + dir
            : '接收目录里还没有文件：把要发送的文件放进 ' + dir,
      );
      return;
    }
    final File? picked = await showModalBottomSheet<File>(
      context: context,
      backgroundColor: const Color(0x00000000),
      builder: (BuildContext sheetContext) {
        return _LocalFileSheet(
          files: files,
          directoryPath: dir,
          title: mediaOnly ? '选择要发送的照片或视频' : '选择要发送的文件',
        );
      },
    );
    if (picked == null || !mounted) {
      return;
    }
    await _send(auth, picked);
  }

  Future<void> _send(MobilePeerAuth auth, File file) async {
    final String name = _basename(file.path);
    final _TransferTask task = _TransferTask(
      id: _nextTaskId,
      direction: _TransferDirection.sent,
      name: name,
      sizeBytes: file.lengthSync(),
      targetLabel: '被控端根目录',
    );
    _nextTaskId += 1;
    setState(() {
      _tasks.insert(0, task);
      _error = null;
    });
    try {
      await _gateway.upload(
        auth,
        localPath: file.path,
        remoteDir: '',
        onProgress: (double fraction) {
          if (!mounted) {
            return;
          }
          setState(() {
            task.progress = _clamp01(fraction);
          });
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        task.status = _TransferStatus.done;
        task.progress = 1;
        task.detail = '已发送到被控端根目录';
      });
      showUuToast(context, '已发送：' + name);
    } catch (error) {
      _markFailed(task, error);
    }
  }

  Future<void> _download(MobilePeerAuth auth, MobilePeerEntry entry) async {
    final String? dir = _localRoot ?? await _localDirectory();
    if (dir == null || !mounted) {
      return;
    }
    final Directory local = Directory(dir);
    if (!local.existsSync()) {
      local.createSync(recursive: true);
    }
    final String localPath = dir + Platform.pathSeparator + entry.name;
    final _TransferTask task = _TransferTask(
      id: _nextTaskId,
      direction: _TransferDirection.received,
      name: entry.name,
      sizeBytes: entry.size,
      targetLabel: entry.path,
    );
    _nextTaskId += 1;
    setState(() {
      _tasks.insert(0, task);
      _error = null;
    });
    try {
      final String saved = await _gateway.download(
        auth,
        remotePath: entry.path,
        localPath: localPath,
        onProgress: (double fraction) {
          if (!mounted) {
            return;
          }
          setState(() {
            task.progress = _clamp01(fraction);
          });
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        task.status = _TransferStatus.done;
        task.progress = 1;
        task.detail = '已保存到 ' + saved;
      });
      showUuToast(context, '已下载：' + entry.name);
    } catch (error) {
      _markFailed(task, error);
    }
  }

  void _markFailed(_TransferTask task, Object error) {
    if (!mounted) {
      return;
    }
    final String message = _messageOf(error);
    setState(() {
      task.status = _TransferStatus.failed;
      task.detail = message;
    });
    showUuToast(context, message);
  }

  Future<void> _openRemoteBrowser() async {
    if (!_channelAvailable) {
      showUuToast(context, UnavailablePeerGateway.unavailable.message);
      return;
    }
    final MobilePeerAuth? auth = _auth ?? await _promptAuth();
    if (auth == null || !mounted) {
      return;
    }
    final MobilePeerAuth resolved = auth;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0x00000000),
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return _RemoteBrowserSheet(
          gateway: _gateway,
          auth: resolved,
          onDownload: (MobilePeerEntry entry) => _download(resolved, entry),
        );
      },
    );
  }

  List<_TransferTask> get _running => _tasks
      .where((_TransferTask task) => task.status == _TransferStatus.running)
      .toList();

  List<_TransferTask> get _received => _tasks
      .where(
        (_TransferTask task) =>
            task.direction == _TransferDirection.received &&
            task.status != _TransferStatus.running,
      )
      .toList();

  List<_TransferTask> get _sent => _tasks
      .where(
        (_TransferTask task) =>
            task.direction == _TransferDirection.sent &&
            task.status != _TransferStatus.running,
      )
      .toList();

  static double _clamp01(double value) {
    if (value < 0) {
      return 0;
    }
    if (value > 1) {
      return 1;
    }
    return value;
  }

  static String _extensionOf(String path) {
    final int dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) {
      return '';
    }
    return path.substring(dot + 1).toLowerCase();
  }

  static String _basename(String path) {
    final List<String> parts = path.split(Platform.pathSeparator);
    return parts.isEmpty ? path : parts.last;
  }

  @override
  Widget build(BuildContext context) {
    final String receiveDir = _localRoot ?? '应用私有目录 /received';
    return UuPageScaffold(
      child: Column(
        children: <Widget>[
          KeyedSubtree(
            key: const ValueKey<String>('files-close'),
            child: UuPageHeader(
              title: widget.device.name,
              onBack: () => Navigator.of(context).maybePop(),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double h = UuSurfaces.pagePadding(constraints.maxWidth);
                return ListView(
                  padding: EdgeInsets.fromLTRB(h, 6, h, 28),
                  children: <Widget>[
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: UuSurfaces.maxContentWidth,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _SendEntries(
                              onPhotos: () => _pickAndSend(mediaOnly: true),
                              onFiles: () => _pickAndSend(mediaOnly: false),
                              onDownload: _openRemoteBrowser,
                            ),
                            if (!_channelAvailable) ...<Widget>[
                              const SizedBox(height: 16),
                              _NoticeCard(
                                message:
                                    '当前构建没有注入 peer 通道，'
                                            '上传与下载暂不可用：' +
                                        UnavailablePeerGateway
                                            .unavailable
                                            .message,
                              ),
                            ],
                            const SizedBox(height: 18),
                            if (_auth == null)
                              _AuthCard(
                                available: _channelAvailable,
                                onPressed: _retry,
                              )
                            else
                              _ConnectedStrip(
                                endpoint: _auth!.endpoint,
                                rootName: _home?.rootName,
                                busy: _busy,
                                onChange: () => _promptAuth(),
                              ),
                            if (_error != null) ...<Widget>[
                              const SizedBox(height: 10),
                              _ErrorCard(message: _error!, onRetry: _retry),
                            ],
                            _TransferSection(
                              title: '传输中',
                              tasks: _running,
                              emptyHint: '暂无正在传输的文件',
                            ),
                            _TransferSection(
                              title: '已接收',
                              tasks: _received,
                              emptyHint: '还没有从电脑下载的文件',
                            ),
                            _TransferSection(
                              title: '已发送',
                              tasks: _sent,
                              emptyHint: '还没有发送到电脑的文件',
                            ),
                            const SizedBox(height: 22),
                            UuNote('手机接收目录：' + receiveDir),
                            const UuNote(
                              '下载的文件保存在上面这个目录，可在「我的 → 已接收文件」查看；'
                              '接收目录暂固定在应用私有目录，后续版本可在设置里修改。',
                              padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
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

class _SendEntries extends StatelessWidget {
  const _SendEntries({
    required this.onPhotos,
    required this.onFiles,
    required this.onDownload,
  });

  final VoidCallback onPhotos;
  final VoidCallback onFiles;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    return UuCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: _SendEntry(
              label: '发送照片 & 视频',
              asset: UuAssets.gallery,
              onTap: onPhotos,
            ),
          ),
          Expanded(
            child: _SendEntry(
              label: '发送文件',
              asset: UuAssets.toolFileTransfer,
              onTap: onFiles,
            ),
          ),
          Expanded(
            child: _SendEntry(
              label: '从电脑下载文件到手机',
              asset: UuAssets.transferFromDevice,
              onTap: onDownload,
            ),
          ),
        ],
      ),
    );
  }
}

class _SendEntry extends StatelessWidget {
  const _SendEntry({
    required this.label,
    required this.asset,
    required this.onTap,
  });

  final String label;
  final String asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // 这三张贴图本身是彩色/深色图标，不做单色染色与反色。
              UuAssetIcon(asset, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySmall?.copyWith(
                  color: surfaces.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({required this.available, required this.onPressed});

  final bool available;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              UuAssetIcon(
                UuAssets.toolFileTransfer,
                size: 22,
                color: surfaces.text,
                invert: surfaces.isDark,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '需要访问码',
                  style: context.type.titleSmall?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '被控端在 PobR 设置里开启「被控服务」后显示一个 6 位访问码；'
            '输入后即可上传、下载文件并打开终端。',
            style: context.type.bodyMedium?.copyWith(
              height: 1.5,
              color: surfaces.muted,
            ),
          ),
          const SizedBox(height: 14),
          UuTextButton(
            label: available ? '输入访问码' : '重试连接',
            filled: true,
            onTap: onPressed,
          ),
        ],
      ),
    );
  }
}

class _ConnectedStrip extends StatelessWidget {
  const _ConnectedStrip({
    required this.endpoint,
    required this.rootName,
    required this.busy,
    required this.onChange,
  });

  final String endpoint;
  final String? rootName;
  final bool busy;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final String detail = rootName == null
        ? '正在连接 $endpoint…'
        : '已连接 $endpoint · 共享目录 $rootName';
    return UuCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: <Widget>[
          if (busy)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            UuAssetIcon(
              UuAssets.check,
              size: 16,
              color: surfaces.online,
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySmall?.copyWith(color: surfaces.muted),
            ),
          ),
          const SizedBox(width: 8),
          IgnorePointer(
            ignoring: busy,
            child: Opacity(
              opacity: busy ? 0.5 : 1,
              child: UuTextButton(label: '更换访问码', onTap: onChange),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const UuAssetIcon(UuAssets.warnYellow, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '文件通道未接入',
                  style: context.type.titleSmall?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: context.type.bodySmall?.copyWith(
                    color: surfaces.note,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuCard(
      border: surfaces.danger,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const UuAssetIcon(UuAssets.warnRed, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '传输失败',
                      style: context.type.titleSmall?.copyWith(
                        color: surfaces.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message,
                      style: context.type.bodySmall?.copyWith(
                        color: surfaces.note,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          UuTextButton(label: '重试', filled: true, onTap: onRetry),
        ],
      ),
    );
  }
}

class _TransferSection extends StatelessWidget {
  const _TransferSection({
    required this.title,
    required this.tasks,
    required this.emptyHint,
  });

  final String title;
  final List<_TransferTask> tasks;
  final String emptyHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UuSectionTitle(label: '$title (${tasks.length})'),
        if (tasks.isEmpty)
          UuNote(
            emptyHint,
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
          )
        else
          UuCard(
            child: Column(
              children: <Widget>[
                for (int i = 0; i < tasks.length; i += 1)
                  _TaskRow(task: tasks[i], showDivider: i != tasks.length - 1),
              ],
            ),
          ),
        if (title == '传输中' && tasks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          _ActiveProgress(task: tasks.first),
        ],
      ],
    );
  }
}

class _ActiveProgress extends StatelessWidget {
  const _ActiveProgress({required this.task});

  final _TransferTask task;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return UuCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  task.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyMedium?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${(task.progress * 100).toStringAsFixed(0)}%',
                style: context.type.bodySmall?.copyWith(
                  color: surfaces.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: task.progress,
              minHeight: 4,
              color: surfaces.brand,
              backgroundColor: surfaces.subtle,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.showDivider});

  final _TransferTask task;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final String subtitle =
        '${formatMobilePeerBytes(task.sizeBytes)} · ${task.detail ?? task.targetLabel}';
    return UuListRow(
      label: task.name,
      subtitle: subtitle,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          UuAssetIcon(
            task.direction == _TransferDirection.sent
                ? UuAssets.uploadFile
                : UuAssets.downloadFile,
            size: 16,
            color: surfaces.muted,
            invert: surfaces.isDark,
          ),
          const SizedBox(width: 8),
          UuAssetIcon(_fileTypeAsset(task.name), size: 28),
        ],
      ),
      trailing: _TaskTrailing(task: task),
      showDivider: showDivider,
    );
  }
}

class _TaskTrailing extends StatelessWidget {
  const _TaskTrailing({required this.task});

  final _TransferTask task;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    switch (task.status) {
      case _TransferStatus.running:
        return SizedBox(
          width: 58,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '${(task.progress * 100).toStringAsFixed(0)}%',
                style: context.type.bodySmall?.copyWith(color: surfaces.muted),
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: task.progress,
                  minHeight: 3,
                  color: surfaces.brand,
                  backgroundColor: surfaces.subtle,
                ),
              ),
            ],
          ),
        );
      case _TransferStatus.done:
        return Text(
          '已完成',
          style: context.type.bodySmall?.copyWith(color: surfaces.online),
        );
      case _TransferStatus.failed:
        return Text(
          '失败',
          style: context.type.bodySmall?.copyWith(color: surfaces.danger),
        );
    }
  }
}

class _RemoteBrowserSheet extends StatefulWidget {
  const _RemoteBrowserSheet({
    required this.gateway,
    required this.auth,
    required this.onDownload,
  });

  final MobilePeerGateway gateway;
  final MobilePeerAuth auth;
  final void Function(MobilePeerEntry entry) onDownload;

  @override
  State<_RemoteBrowserSheet> createState() => _RemoteBrowserSheetState();
}

class _RemoteBrowserSheetState extends State<_RemoteBrowserSheet> {
  MobilePeerHome? _home;
  MobilePeerListing? _listing;
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load(''));
  }

  Future<void> _load(String path) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final MobilePeerHome home =
          _home ?? await widget.gateway.home(widget.auth);
      final MobilePeerListing listing = await widget.gateway.list(
        widget.auth,
        path: path,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _home = home;
        _listing = listing;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = error is MobilePeerException
            ? error.message
            : '读取远端目录失败：$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    final MobilePeerListing? listing = _listing;
    final String root = _home?.rootName ?? '远端目录';
    final String path = listing?.path ?? '';
    final String shown = path.isEmpty ? root : root + path;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.66,
          child: UuSheet(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '从电脑下载',
                        style: context.type.titleSmall?.copyWith(
                          color: surfaces.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    UuTextButton(
                      label: '刷新',
                      onTap: () => _load(listing?.path ?? ''),
                    ),
                    const SizedBox(width: 4),
                    Semantics(
                      button: true,
                      label: '关闭',
                      child: InkResponse(
                        onTap: () => Navigator.of(context).maybePop(),
                        radius: 20,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: UuAssetIcon(
                            UuAssets.closeBlack,
                            size: 20,
                            color: surfaces.text,
                            invert: surfaces.isDark,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const UuAssetIcon(UuAssets.folderYellow, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        shown,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: surfaces.text,
                        ),
                      ),
                    ),
                    if (listing?.parent != null)
                      Semantics(
                        button: true,
                        label: '上级',
                        child: InkWell(
                          onTap: _busy ? null : () => _load(listing!.parent!),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Text(
                              '上级',
                              style: context.type.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: surfaces.brand,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(height: 1, color: surfaces.divider),
                Expanded(child: _buildBody(listing: listing)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({required MobilePeerListing? listing}) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: <Widget>[
            Expanded(
              child: Center(
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: context.type.bodyMedium?.copyWith(
                    height: 1.5,
                    color: surfaces.danger,
                  ),
                ),
              ),
            ),
            UuTextButton(
              label: '重试',
              filled: true,
              onTap: () => _load(listing?.path ?? ''),
            ),
          ],
        ),
      );
    }
    if (_busy && listing == null) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2),
        ),
      );
    }
    if (listing == null) {
      return const SizedBox.shrink();
    }
    if (listing.entries.isEmpty) {
      return Center(
        child: Text(
          '这个目录是空的',
          style: context.type.bodyMedium?.copyWith(color: surfaces.muted),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: <Widget>[
        for (int i = 0; i < listing.entries.length; i += 1)
          UuListRow(
            label: listing.entries[i].name,
            leading: UuAssetIcon(
              listing.entries[i].directory
                  ? UuAssets.folderYellow
                  : listing.entries[i].symlink
                  ? UuAssets.iconShortcut
                  : _fileTypeAsset(listing.entries[i].name),
              size: 28,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  listing.entries[i].sizeLabel,
                  style: context.type.bodySmall?.copyWith(
                    color: surfaces.muted,
                  ),
                ),
                const SizedBox(width: 6),
                UuChevron(color: surfaces.disabled, size: 14),
              ],
            ),
            showDivider: i != listing.entries.length - 1,
            onTap: listing.entries[i].directory
                ? () => _load(listing.entries[i].path)
                : () => widget.onDownload(listing.entries[i]),
          ),
      ],
    );
  }
}

class _LocalFileSheet extends StatelessWidget {
  const _LocalFileSheet({
    required this.files,
    required this.directoryPath,
    required this.title,
  });

  final List<File> files;
  final String directoryPath;
  final String title;

  @override
  Widget build(BuildContext context) {
    final UuSurfaces surfaces = UuSurfaces.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: UuSheet(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Text(
                  title,
                  style: context.type.titleSmall?.copyWith(
                    color: surfaces.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(
                  '来自 $directoryPath',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodySmall?.copyWith(
                    color: surfaces.note,
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    for (int i = 0; i < files.length; i += 1)
                      UuListRow(
                        label: files[i].uri.pathSegments.last,
                        subtitle: formatMobilePeerBytes(files[i].lengthSync()),
                        leading: UuAssetIcon(
                          _fileTypeAsset(files[i].uri.pathSegments.last),
                          size: 28,
                        ),
                        showDivider: i != files.length - 1,
                        onTap: () => Navigator.of(context).pop(files[i]),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: UuTextButton(
                  label: '取消',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
