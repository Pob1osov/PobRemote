import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';
import 'package:pobr_peer/pobr_peer.dart';
// pobr_ui 也导出了窗口端自己的 PeerTerminalSession，这里只要移动端适配器用的类型。
import 'package:pobr_ui/pobr_ui.dart' hide PeerTerminalSession;

/// 访问码错误时给用户看的文案。
const String kPeerAuthMessage = '访问码不正确';

/// 连不上服务时给用户看的文案。
const String kPeerConnectionMessage = '无法连接到被控端的 PobR 服务，请确认对方已在设置里开启被控服务';

/// 把真正的 PeerClient 接进 pobr_ui 的薄适配器（Android 主控端）。
///
/// UI 只依赖 [MobilePeerGateway]；这里负责 PeerClient 的创建、错误归一化
/// 以及终端会话的适配，让 pobr_ui 不必依赖 pobr_peer。
void installPeerBridge() {
  mobilePeerGatewayFactory = (PobrDevice device) => AndroidPeerBridge(device);
  mobilePeerLocalDirectory = () async {
    try {
      final Directory documents = await getApplicationDocumentsDirectory();
      final Directory received = Directory(
        documents.path + Platform.pathSeparator + 'received',
      );
      if (!received.existsSync()) {
        received.createSync(recursive: true);
      }
      return received.path;
    } catch (error) {
      debugPrint('获取本机接收目录失败：' + error.toString());
      return null;
    }
  };
}

class AndroidPeerBridge implements MobilePeerGateway {
  AndroidPeerBridge(this.device);

  final PobrDevice device;
  final Map<String, PeerClient> _clients = <String, PeerClient>{};

  String _key(MobilePeerAuth auth) {
    return auth.host +
        ':' +
        auth.port.toString() +
        '#' +
        auth.token.toLowerCase();
  }

  PeerClient _client(MobilePeerAuth auth) {
    final String key = _key(auth);
    final PeerClient? existing = _clients[key];
    if (existing != null && !existing.isClosed) {
      return existing;
    }
    final PeerClient client = PeerClient(
      host: auth.host,
      port: auth.port,
      token: auth.token,
      connectTimeout: const Duration(seconds: 6),
    );
    _clients[key] = client;
    return client;
  }

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on PeerAuthException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.auth,
        kPeerAuthMessage,
        cause: error,
      );
    } on PeerConnectionException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.connection,
        kPeerConnectionMessage,
        cause: error,
      );
    } on PeerNotFoundException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.notFound,
        '远端路径不存在：' + error.message,
        cause: error,
      );
    } on PeerPathException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.notFound,
        '远端路径不可用：' + error.message,
        cause: error,
      );
    } on PeerConflictException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.conflict,
        '远端拒绝了这次操作：' + error.message,
        cause: error,
      );
    } on PeerUnsupportedException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.unsupported,
        '被控端不支持该操作：' + error.message,
        cause: error,
      );
    } on TransferCancelledException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.cancelled,
        '传输已取消',
        cause: error,
      );
    } on PeerException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.protocol,
        error.message.isEmpty
            ? '被控端返回错误：' + error.code
            : '被控端返回错误：' + error.message,
        cause: error,
      );
    } on SocketException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.connection,
        kPeerConnectionMessage,
        cause: error,
      );
    } on TimeoutException catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.connection,
        kPeerConnectionMessage,
        cause: error,
      );
    } on MobilePeerException {
      rethrow;
    } catch (error) {
      throw MobilePeerException(
        MobilePeerErrorKind.unknown,
        '操作失败：' + error.toString(),
        cause: error,
      );
    }
  }

  @override
  Future<MobilePeerHome> home(MobilePeerAuth auth) {
    return _guard<MobilePeerHome>(() async {
      final FsInfo info = await _client(auth).fsHome();
      return MobilePeerHome(
        rootName: info.rootName,
        separator: info.separator,
        maxUploadBytes: info.maxUploadBytes,
      );
    });
  }

  @override
  Future<MobilePeerListing> list(MobilePeerAuth auth, {String path = ''}) {
    return _guard<MobilePeerListing>(() async {
      final DirectoryListing listing = await _client(auth).list(path);
      final List<MobilePeerEntry> entries = <MobilePeerEntry>[];
      for (final FileEntry entry in listing.entries) {
        entries.add(
          MobilePeerEntry(
            name: entry.name,
            path: entry.path,
            size: entry.size,
            directory: entry.isDirectory,
            modified: entry.modified,
            symlink: entry.isSymlink,
          ),
        );
      }
      entries.sort((MobilePeerEntry a, MobilePeerEntry b) {
        if (a.directory != b.directory) {
          return a.directory ? -1 : 1;
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return MobilePeerListing(
        path: listing.path,
        parent: listing.parent,
        entries: entries,
      );
    });
  }

  @override
  Future<String> download(
    MobilePeerAuth auth, {
    required String remotePath,
    required String localPath,
    void Function(double fraction)? onProgress,
  }) {
    return _guard<String>(() async {
      final String? parent = _parentOf(localPath);
      if (parent != null) {
        Directory(parent).createSync(recursive: true);
      }
      final TransferResult result = await _client(auth).download(
        remotePath: remotePath,
        localPath: localPath,
        overwrite: true,
        onProgress: (TransferProgress progress) {
          final double? fraction = progress.fraction;
          if (fraction != null) {
            onProgress?.call(fraction);
          }
        },
      );
      return result.localPath ?? localPath;
    });
  }

  @override
  Future<void> upload(
    MobilePeerAuth auth, {
    required String localPath,
    required String remoteDir,
    String? remoteName,
    void Function(double fraction)? onProgress,
  }) {
    return _guard<void>(() async {
      await _client(auth).upload(
        remoteDir: remoteDir,
        localPath: localPath,
        remoteName: remoteName,
        overwrite: true,
        onProgress: (TransferProgress progress) {
          final double? fraction = progress.fraction;
          if (fraction != null) {
            onProgress?.call(fraction);
          }
        },
      );
    });
  }

  @override
  Future<MobilePeerTerminal> openTerminal(
    MobilePeerAuth auth, {
    int cols = 100,
    int rows = 30,
  }) {
    return _guard<MobilePeerTerminal>(() async {
      final PeerTerminalSession session = await _client(auth)
          .openTerminal(cols: cols, rows: rows);
      return _PeerTerminalAdapter(session);
    });
  }

  @override
  Future<void> close() async {
    for (final PeerClient client in _clients.values) {
      client.close();
    }
    _clients.clear();
  }

  static String? _parentOf(String path) {
    final int index = path.lastIndexOf(Platform.pathSeparator);
    if (index <= 0) {
      return null;
    }
    return path.substring(0, index);
  }
}

class _PeerTerminalAdapter implements MobilePeerTerminal {
  _PeerTerminalAdapter(this.session);

  final PeerTerminalSession session;

  @override
  Stream<String> get output => session.output;

  @override
  Future<int?> get closed => session.closed;

  @override
  void write(String data) => session.write(data);

  @override
  Future<void> close() => session.close();
}
