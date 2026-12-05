/// 被控端的文件系统服务：所有路径都经过 PathGuard 校验。
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'errors.dart';
import 'models.dart';
import 'multipart.dart';
import 'path_guard.dart';
import 'protocol.dart';

/// 下载目标（真实路径 + 元数据）。
class DownloadTarget {
  const DownloadTarget({
    required this.absolutePath,
    required this.relativePath,
    required this.name,
    required this.size,
    required this.modified,
  });

  final String absolutePath;

  /// 相对根目录的 posix 路径（根目录为空串）。
  final String relativePath;
  final String name;
  final int size;
  final DateTime? modified;

  File get file => File(absolutePath);
}

/// 文件系统服务的实现，HTTP 层只负责把请求映射到这些方法。
class FileService {
  FileService({
    required this.guard,
    this.maxUploadBytes = PeerProtocol.defaultMaxUploadBytes,
    this.maxThumbnailBytes = PeerProtocol.maxThumbnailBytes,
  });

  /// 共享根目录与越权校验。
  final PathGuard guard;

  /// 单次上传上限。
  final int maxUploadBytes;

  /// 缩略图允许的最大源文件大小。
  final int maxThumbnailBytes;

  int _tempCounter = 0;

  /// 共享根目录信息。
  Future<FsInfo> describe() async {
    await guard.validate();
    return FsInfo(
      root: guard.root,
      rootName: guard.rootName,
      separator: Platform.pathSeparator,
      maxUploadBytes: maxUploadBytes,
    );
  }

  /// 列目录。
  Future<DirectoryListing> list(String path) async {
    final String absolute = await _existing(path);
    final FileSystemEntityType type =
        await FileSystemEntity.type(absolute, followLinks: true);
    if (type != FileSystemEntityType.directory) {
      throw PeerBadRequestException('不是目录：' + path, path: path);
    }
    final Directory directory = Directory(absolute);
    final String normalizedPath =
        _relRelative(_posix(guard.relative(absolute)));
    final List<FileEntry> entries = <FileEntry>[];
    try {
      await for (final FileSystemEntity entity
          in directory.list(followLinks: false)) {
        final FileSystemEntityType entryType =
            await FileSystemEntity.type(entity.path, followLinks: false);
        final bool isDirectory = entryType == FileSystemEntityType.directory;
        if (entryType != FileSystemEntityType.directory &&
            entryType != FileSystemEntityType.file &&
            entryType != FileSystemEntityType.link) {
          continue;
        }
        int size = 0;
        DateTime? modified;
        try {
          final FileStat stat = await entity.stat();
          if (!isDirectory && entryType != FileSystemEntityType.link) {
            size = stat.size;
          } else if (entryType == FileSystemEntityType.link) {
            size = stat.size;
          }
          modified = stat.modified;
        } on FileSystemException {
          // 权限不足的条目仍然列出，但大小未知。
        }
        final String name = _basename(entity.path);
        entries.add(
          FileEntry(
            name: name,
            path: _relativeEntry(normalizedPath, name),
            isDirectory: isDirectory,
            size: size,
            modified: modified,
            isSymlink: entryType == FileSystemEntityType.link,
          ),
        );
      }
    } on FileSystemException catch (error) {
      throw _ioError(error, path);
    }
    entries.sort((FileEntry a, FileEntry b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return DirectoryListing(
      path: normalizedPath,
      absolutePath: absolute,
      parent: _parentOf(normalizedPath),
      entries: List<FileEntry>.unmodifiable(entries),
    );
  }

  /// 解析下载目标；文件不存在/是目录时报错。
  Future<DownloadTarget> downloadTarget(String path) async {
    final String absolute = await _existing(path);
    final FileSystemEntityType type =
        await FileSystemEntity.type(absolute, followLinks: true);
    if (type == FileSystemEntityType.directory) {
      throw PeerBadRequestException('用 list 列目录，不能下载目录：' + path, path: path);
    }
    if (type != FileSystemEntityType.file) {
      throw PeerNotFoundException('文件不存在：' + path, path);
    }
    final File file = File(absolute);
    final FileStat stat = await file.stat();
    final String relative = _relRelative(_posix(guard.relative(absolute)));
    return DownloadTarget(
      absolutePath: absolute,
      relativePath: relative,
      name: _basename(absolute),
      size: stat.size,
      modified: stat.modified,
    );
  }

  /// 接收上传。
  ///
  /// * [directory]：目标目录（相对根目录）。
  /// * [filename]：已经确定的文件名（X-Filename / 查询参数），multipart 里带的优先。
  /// * [body]：请求体。
  /// * [multipartBoundary]：非 null 时按 multipart 解析。
  Future<TransferResult> upload({
    required String directory,
    required String? filename,
    required Stream<List<int>> body,
    String? multipartBoundary,
    bool overwrite = true,
    String? contentType,
  }) async {
    final Stopwatch watch = Stopwatch()..start();
    final String absoluteDirectory = await _existing(directory);
    final FileSystemEntityType type =
        await FileSystemEntity.type(absoluteDirectory, followLinks: true);
    if (type != FileSystemEntityType.directory) {
      throw PeerBadRequestException('上传目标不是目录：' + directory, path: directory);
    }
    String? uploadName = filename;
    String? tempPath;
    int bytes = 0;
    try {
      if (multipartBoundary != null && multipartBoundary.isNotEmpty) {
        final MultipartUpload? part = await receiveMultipartFile(
          body,
          boundary: multipartBoundary,
          tempDirectory: absoluteDirectory,
          tempName: _tempName,
          maxBytes: maxUploadBytes,
        );
        if (part == null) {
          throw PeerBadRequestException('multipart 请求里没有文件部分');
        }
        tempPath = part.tempPath;
        bytes = part.bytes;
        uploadName = part.filename ?? uploadName;
      } else {
        final String name = _tempName();
        tempPath = _join(absoluteDirectory, name);
        bytes = await _writeStream(body, File(tempPath));
      }
      String? safeName = uploadName == null
          ? null
          : PeerProtocol.sanitizeFileName(uploadName);
      if (safeName == null || safeName.isEmpty) {
        safeName = 'upload-' +
            DateTime.now().millisecondsSinceEpoch.toString() +
            '.bin';
      }
      final String targetCandidate = _join(absoluteDirectory, safeName);
      final String absoluteTarget =
          await guard.resolveForWrite(_relForResolve(guard.relative(targetCandidate)));
      final bool existed = await FileSystemEntity.type(
            absoluteTarget,
            followLinks: false,
          ) !=
          FileSystemEntityType.notFound;
      if (existed && !overwrite) {
        throw PeerConflictException('文件已存在：' + safeName, path: safeName);
      }
      await _replaceFile(tempPath, absoluteTarget);
      tempPath = null;
      final String relative =
          _relRelative(_posix(guard.relative(absoluteTarget)));
      return TransferResult(
        path: relative,
        bytes: bytes,
        elapsed: watch.elapsed,
        overwritten: existed,
      );
    } on PeerException {
      rethrow;
    } on FileSystemException catch (error) {
      throw _ioError(error, directory);
    } finally {
      if (tempPath != null) {
        await _deleteQuietly(tempPath);
      }
    }
  }

  /// 删除文件或空目录；[recursive] 为 true 时递归删除目录。
  Future<void> delete(String path, {bool recursive = false}) async {
    final String absolute = await _existing(path);
    final FileSystemEntityType type =
        await FileSystemEntity.type(absolute, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      throw PeerNotFoundException('文件不存在：' + path, path);
    }
    if (type == FileSystemEntityType.directory) {
      final Directory directory = Directory(absolute);
      if (!recursive) {
        final bool empty = await directory.list(followLinks: false).isEmpty;
        if (!empty) {
          throw PeerConflictException(
            '目录不为空：' + path,
            code: PeerErrorCode.directoryNotEmpty,
            path: path,
          );
        }
      }
      await directory.delete(recursive: recursive);
      return;
    }
    if (type == FileSystemEntityType.link) {
      await Link(absolute).delete();
      return;
    }
    await File(absolute).delete();
  }

  /// 新建目录，返回相对路径。
  Future<String> mkdir(String parent, String name) async {
    final String safe = _singleSegment(name);
    final String absoluteParent = await _existing(parent);
    final String candidate = _join(absoluteParent, safe);
    final String absolute =
        await guard.resolveForWrite(_relForResolve(guard.relative(candidate)));
    final FileSystemEntityType type =
        await FileSystemEntity.type(absolute, followLinks: false);
    if (type != FileSystemEntityType.notFound) {
      throw PeerConflictException('已存在：' + safe, path: safe);
    }
    try {
      await Directory(absolute).create();
    } on FileSystemException catch (error) {
      throw _ioError(error, parent);
    }
    return _relRelative(_posix(guard.relative(absolute)));
  }

  /// 重命名/移动，[newName] 可以只是名字，也可以是相对根目录的路径。
  Future<String> rename(String path, String newName) async {
    final String source = await _existing(path);
    final String raw = newName.trim();
    if (raw.isEmpty) {
      throw PeerBadRequestException('新名字不能为空');
    }
    final String candidate;
    if (PeerProtocol.looksAbsolute(raw) ||
        raw.contains('/') ||
        raw.contains('\\')) {
      candidate = guard.resolve(raw);
    } else {
      final String safe = _singleSegment(raw);
      candidate = _join(_dirname(source), safe);
    }
    final String target =
        await guard.resolveForWrite(_relForResolve(guard.relative(candidate)));
    if (_fold(target) == _fold(source)) {
      return _relRelative(_posix(guard.relative(source)));
    }
    final FileSystemEntityType existing =
        await FileSystemEntity.type(target, followLinks: false);
    if (existing != FileSystemEntityType.notFound) {
      throw PeerConflictException('目标已存在：' + raw, path: raw);
    }
    final FileSystemEntityType sourceType =
        await FileSystemEntity.type(source, followLinks: false);
    try {
      if (sourceType == FileSystemEntityType.directory) {
        await Directory(source).rename(target);
      } else if (sourceType == FileSystemEntityType.link) {
        await Link(source).rename(target);
      } else {
        await File(source).rename(target);
      }
    } on FileSystemException catch (error) {
      throw _ioError(error, path);
    }
    return _relRelative(_posix(guard.relative(target)));
  }

  /// 读取图片原始字节（本版不做重采样，只做大小与类型限制）。
  Future<Uint8List> thumbnail(String path) async {
    final DownloadTarget target = await downloadTarget(path);
    if (!PeerProtocol.isImageFileName(target.name)) {
      throw PeerUnsupportedException('不是图片：' + target.name, path: path);
    }
    if (target.size > maxThumbnailBytes) {
      throw PeerPayloadTooLargeException(
        '图片超过缩略图上限 ' + maxThumbnailBytes.toString() + ' 字节',
        path: path,
      );
    }
    try {
      return await target.file.readAsBytes();
    } on FileSystemException catch (error) {
      throw _ioError(error, path);
    }
  }

  Future<String> _existing(String path) async {
    final String absolute = guard.resolve(path);
    final FileSystemEntityType type =
        await FileSystemEntity.type(absolute, followLinks: true);
    if (type == FileSystemEntityType.notFound) {
      throw PeerNotFoundException('路径不存在：' + path, path);
    }
    return guard.resolveExisting(path);
  }

  Future<int> _writeStream(Stream<List<int>> body, File file) async {
    final IOSink sink = file.openWrite();
    int total = 0;
    try {
      await for (final List<int> chunk in body) {
        total += chunk.length;
        if (total > maxUploadBytes) {
          throw PeerPayloadTooLargeException(
            '上传超过上限 ' + maxUploadBytes.toString() + ' 字节',
          );
        }
        sink.add(chunk);
      }
      await sink.flush();
    } on PeerException {
      await sink.close();
      rethrow;
    } on Object {
      await sink.close();
      rethrow;
    }
    await sink.close();
    return total;
  }

  Future<void> _replaceFile(String? tempPath, String target) async {
    if (tempPath == null) {
      throw PeerException(PeerErrorCode.internal, '缺少上传临时文件');
    }
    final File temp = File(tempPath);
    final FileSystemEntityType type =
        await FileSystemEntity.type(target, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      throw PeerConflictException('目标是一个目录：' + target);
    }
    String? backup;
    try {
      if (type != FileSystemEntityType.notFound) {
        backup = target + '.pobr-bak-' + _hex(4);
        await File(target).rename(backup);
      }
      await temp.rename(target);
      if (backup != null) await _deleteQuietly(backup);
    } on FileSystemException catch (error) {
      if (backup != null) {
        try {
          if (await File(backup).exists()) {
            await File(backup).rename(target);
          }
        } on FileSystemException {
          // 还原失败只能把错误报给调用方。
        }
      }
      throw _ioError(error, target);
    }
  }

  String _tempName() {
    _tempCounter++;
    return '.pobr-upload-' +
        _hex(12) +
        '-' +
        _tempCounter.toString() +
        '.part';
  }

  static String _hex(int digits) {
    final Random random = Random.secure();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < digits; i++) {
      buffer.write(random.nextInt(16).toRadixString(16));
    }
    return buffer.toString();
  }

  String _relativeEntry(String directoryPath, String name) {
    final String base = directoryPath.replaceAll('\\', '/');
    if (base.isEmpty) return name;
    return base + '/' + name;
  }

  static String? _parentOf(String path) {
    if (path.isEmpty) return null;
    final int index = path.lastIndexOf('/');
    if (index < 0) return '';
    return path.substring(0, index);
  }

  static String _singleSegment(String name) {
    final String value = name.trim();
    if (value.isEmpty) throw PeerBadRequestException('名字不能为空');
    if (value == '.' || value == '..') {
      throw PeerPathException('非法名字：' + value);
    }
    if (value.contains('/') || value.contains('\\')) {
      throw PeerPathException('名字不能包含路径分隔符：' + value);
    }
    final String? sanitized = PeerProtocol.sanitizeFileName(value);
    if (sanitized == null) {
      throw PeerPathException('非法名字：' + value);
    }
    return sanitized;
  }

  static String _basename(String path) {
    String value = path;
    while (value.endsWith(Platform.pathSeparator) ||
        value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    final int index = value.lastIndexOf(RegExp(r'[\\/]'));
    return index < 0 ? value : value.substring(index + 1);
  }

  static String _dirname(String path) {
    final int index = path.lastIndexOf(Platform.pathSeparator);
    if (index < 0) return '.';
    if (index == 0) return Platform.pathSeparator;
    final String parent = path.substring(0, index);
    if (RegExp(r'^[A-Za-z]:$').hasMatch(parent)) {
      return parent + Platform.pathSeparator;
    }
    return parent;
  }

  static String _join(String directory, String name) {
    if (directory.endsWith(Platform.pathSeparator)) return directory + name;
    return directory + Platform.pathSeparator + name;
  }

  static String _posix(String path) => path.replaceAll('\\', '/');

  /// PathGuard.relative 返回以 / 开头的协议路径；对外统一成不带前导斜杠的相对路径。
  static String _relRelative(String relative) {
    if (relative == '/' || relative.isEmpty) return '';
    return relative.startsWith('/') ? relative.substring(1) : relative;
  }

  /// resolve() 只接受相对路径，因此去掉前导斜杠。
  static String _relForResolve(String relative) => _relRelative(relative);

  static String _fold(String path) =>
      Platform.isWindows ? path.toLowerCase() : path;

  static Future<void> _deleteQuietly(String path) async {
    try {
      final File file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // 清理失败不影响主流程。
    }
  }

  static PeerException _ioError(FileSystemException error, String path) {
    final int code = error.osError?.errorCode ?? 0;
    if (code == 2 || code == 3) {
      return PeerNotFoundException('路径不存在：' + path, path);
    }
    if (code == 5) {
      return PeerException(
        PeerErrorCode.forbiddenPath,
        '没有权限访问：' + path,
        statusCode: HttpStatus.forbidden,
        path: path,
        cause: error,
      );
    }
    if (code == 183) {
      return PeerConflictException('目标已存在：' + path, path: path);
    }
    return PeerException(
      PeerErrorCode.internal,
      '文件操作失败：' + error.message,
      statusCode: HttpStatus.internalServerError,
      path: path,
      cause: error,
    );
  }
}
