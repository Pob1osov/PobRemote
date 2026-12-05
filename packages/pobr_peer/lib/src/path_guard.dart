/// 把客户端传来的路径限制在共享根目录内，并阻止符号链接/目录联接逃逸。
library;

import 'dart:io';

import 'errors.dart';

/// 路径规范化与越权校验。
///
/// 规则：
/// * 相对路径相对于 [root]；绝对路径必须落在 [root] 内。
/// * normalize 之后才做前缀判断，所以 "a/../../.." 这类写法无法逃出根目录。
/// * 读/写之前用 [resolveExisting]/[resolveForWrite] 解析真实路径（跟随符号链接），
///   再检查真实路径仍在真实根目录内，防止 junction/symlink 逃逸。
class PathGuard {
  /// [root] 必须是绝对路径；不存在会在 [validate] 时报错。
  PathGuard({required String root}) : root = normalizePath(root) {
    if (!_isAbsolute(root)) {
      throw PeerPathException('共享根目录必须是绝对路径：' + root, path: root);
    }
  }

  /// 默认根目录：Windows 用 %USERPROFILE%，其它系统用 $HOME。
  factory PathGuard.forUserHome() {
    return PathGuard(root: userHomePath);
  }

  /// 当前用户的 home 目录。
  static String get userHomePath {
    final Map<String, String> env = Platform.environment;
    if (Platform.isWindows) {
      final String? profile = env['USERPROFILE'];
      if (profile != null && profile.isNotEmpty) return profile;
      final String? drive = env['HOMEDRIVE'];
      final String? homePath = env['HOMEPATH'];
      if (drive != null && homePath != null) return drive + homePath;
    }
    final String? home = env['HOME'];
    if (home != null && home.isNotEmpty) return home;
    return Directory.current.path;
  }

  /// 规范化后的共享根目录（绝对路径，使用本机分隔符）。
  final String root;

  /// 规范化根目录的显示名（最后一段）。
  String get rootName {
    final String trimmed = root.replaceAll(RegExp(r'[\\/]+$'), '');
    final int index = trimmed.lastIndexOf(RegExp(r'[\\/]'));
    if (index < 0) return trimmed;
    final String name = trimmed.substring(index + 1);
    return name.isEmpty ? trimmed : name;
  }

  /// 确认根目录存在且是目录。
  Future<void> validate() async {
    final FileSystemEntityType type =
        await FileSystemEntity.type(root, followLinks: true);
    if (type == FileSystemEntityType.notFound) {
      throw PeerNotFoundException('共享根目录不存在：' + root, root);
    }
    if (type != FileSystemEntityType.directory) {
      throw PeerPathException('共享根目录不是目录：' + root, path: root);
    }
  }

  /// 把客户端路径解析为根目录内的绝对路径（纯字符串，不访问磁盘）。
  String resolve(String input) {
    final String raw = input.trim();
    if (raw.contains('\u0000')) {
      throw PeerPathException('路径包含空字符');
    }
    if (raw.isEmpty || raw == '/' || raw == '.' || raw == Platform.pathSeparator) {
      return root;
    }
    final String candidate;
    if (_isAbsolute(raw)) {
      candidate = normalizePath(raw);
    } else {
      candidate = normalizePath(root + Platform.pathSeparator + raw);
    }
    _checkColon(candidate);
    if (!isInsideRoot(candidate)) {
      throw PeerPathException('路径越权：' + input, path: input);
    }
    return candidate;
  }

  /// [absolutePath] 是否等于根目录或位于其下。
  bool isInsideRoot(String absolutePath) {
    final String candidate = _fold(normalizePath(absolutePath));
    final String base = _fold(root);
    if (candidate == base) return true;
    final String withSep = base.endsWith(Platform.pathSeparator)
        ? base
        : base + Platform.pathSeparator;
    return candidate.startsWith(withSep);
  }

  /// 相对根目录的路径，根目录本身返回 '/'。
  String relative(String absolutePath) {
    final String candidate = normalizePath(absolutePath);
    if (!isInsideRoot(candidate)) {
      throw PeerPathException('路径不在共享目录内：' + absolutePath, path: absolutePath);
    }
    final String base = root.endsWith(Platform.pathSeparator)
        ? root
        : root + Platform.pathSeparator;
    if (_fold(candidate) == _fold(root)) return '/';
    return '/' + candidate.substring(base.length).replaceAll(Platform.pathSeparator, '/');
  }

  /// 解析一个"应已存在"的路径：跟随符号链接后仍须在根目录内。
  Future<String> resolveExisting(String input) async {
    final String candidate = resolve(input);
    final String realRoot = await _realRoot();
    final String real = await _realPath(candidate, mustExist: true);
    if (!_isInside(realRoot, real)) {
      throw PeerPathException('符号链接指向共享目录之外：' + input, path: input);
    }
    return real;
  }

  /// 解析一个"将要写入"的路径：父目录必须存在且真实路径在根内；
  /// 目标已存在时也检查目标本身（防替换成链接）。
  Future<String> resolveForWrite(String input) async {
    final String candidate = resolve(input);
    final String realRoot = await _realRoot();
    final String parent = _dirname(candidate);
    final String realParent = await _realPath(parent, mustExist: true);
    if (!_isInside(realRoot, realParent)) {
      throw PeerPathException('父目录符号链接指向共享目录之外：' + input, path: input);
    }
    final FileSystemEntityType type =
        await FileSystemEntity.type(candidate, followLinks: false);
    if (type == FileSystemEntityType.link) {
      throw PeerPathException('不允许覆盖符号链接：' + input, path: input);
    }
    return candidate;
  }

  /// 解析根目录的真实路径（跟随根自身的链接）。
  Future<String> _realRoot() async {
    final String real = await _realPath(root, mustExist: true);
    return real;
  }

  Future<String> _realPath(String path, {required bool mustExist}) async {
    final FileSystemEntityType type =
        await FileSystemEntity.type(path, followLinks: true);
    if (type == FileSystemEntityType.notFound) {
      if (!mustExist) {
        // 目标不存在时，退回到最近存在的父目录去解析。
        final String parent = _dirname(path);
        if (parent == path) {
          throw PeerNotFoundException('路径不存在：' + path, path);
        }
        return _realPath(parent, mustExist: true);
      }
      throw PeerNotFoundException('路径不存在：' + path, path);
    }
    final FileSystemEntity entity =
        type == FileSystemEntityType.directory ? Directory(path) : File(path);
    try {
      return await entity.resolveSymbolicLinks();
    } on FileSystemException catch (error) {
      throw PeerException(
        PeerErrorCode.internal,
        '解析真实路径失败：' + path,
        statusCode: HttpStatus.internalServerError,
        path: path,
        cause: error,
      );
    }
  }

  /// 拼接目录与文件名（会规范化并校验不越权）。
  String join(String directory, String name) {
    return resolve(directory + Platform.pathSeparator + name);
  }

  /// 是否绝对路径（Windows 盘符 / UNC / POSIX 根）。
  static bool _isAbsolute(String path) {
    if (RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path)) return true;
    if (path.startsWith(r'\\')) return true;
    return path.startsWith('/');
  }

  /// 统一分隔符并折叠 . 与 ..
  static String normalizePath(String input) {
    String text = input.trim();
    if (text.isEmpty) return '.';
    text = text.replaceAll('\\', '/');
    // 根前缀
    String prefix = '';
    int floor = 0;
    if (RegExp(r'^[A-Za-z]:/').hasMatch(text)) {
      prefix = text.substring(0, 2) + '/';
      text = text.substring(3);
    } else if (text.startsWith('//')) {
      // UNC：//server/share/...
      final List<String> parts = text.substring(2).split('/');
      final List<String> keep = <String>[];
      for (final String part in parts) {
        if (part.isEmpty) continue;
        keep.add(part);
        if (keep.length == 2) break;
      }
      if (keep.isEmpty) return '//';
      prefix = '//' + keep.join('/');
      final int consumed = keep.length;
      final List<String> rest = parts.where((String p) => p.isNotEmpty).toList();
      text = rest.length > consumed ? rest.sublist(consumed).join('/') : '';
      if (text.isNotEmpty) prefix = prefix + '/';
      floor = 0;
    } else if (text.startsWith('/')) {
      prefix = '/';
      text = text.substring(1);
    }
    final List<String> out = <String>[];
    for (final String part in text.split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (out.length > floor) {
          out.removeLast();
        } else {
          // 绝对路径不允许退到根之上；相对路径保留 ..
          if (prefix.isEmpty) out.add('..');
        }
        continue;
      }
      out.add(part);
    }
    String joined = out.join('/');
    if (prefix.isNotEmpty) {
      if (prefix.endsWith('/')) {
        joined = prefix + joined;
      } else {
        joined = prefix + (joined.isEmpty ? '' : '/' + joined);
      }
    }
    if (joined.isEmpty) joined = prefix.isEmpty ? '.' : prefix;
    // 绝对路径统一成 \ 分隔（Windows）
    if (prefix.isNotEmpty) {
      return joined.replaceAll('/', Platform.pathSeparator);
    }
    return joined.replaceAll('/', Platform.pathSeparator);
  }

  static String _dirname(String path) {
    final int index = path.lastIndexOf(Platform.pathSeparator);
    if (index < 0) return '.';
    if (index == 0) return Platform.pathSeparator;
    final String parent = path.substring(0, index);
    if (RegExp(r'^[A-Za-z]:$').hasMatch(parent)) return parent + Platform.pathSeparator;
    return parent;
  }

  static bool _isInside(String realRoot, String realPath) {
    final String base = _fold(realRoot);
    final String candidate = _fold(realPath);
    if (candidate == base) return true;
    final String withSep = base.endsWith(Platform.pathSeparator)
        ? base
        : base + Platform.pathSeparator;
    return candidate.startsWith(withSep);
  }

  static String _fold(String path) {
    return Platform.isWindows ? path.toLowerCase() : path;
  }

  /// Windows 上除了盘符以外不允许出现冒号（防 NTFS 备用数据流 "file:stream"）。
  static void _checkColon(String path) {
    if (!Platform.isWindows) return;
    final String rest = path.length >= 2 && path[1] == ':' ? path.substring(2) : path;
    if (rest.contains(':')) {
      throw PeerPathException('路径不允许包含冒号：' + path, path: path);
    }
  }
}
