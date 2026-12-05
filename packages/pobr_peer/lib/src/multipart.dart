/// 零依赖的最小 multipart/form-data 流式解析。
///
/// 只提取第一个带 filename 的文件部分，边读边写临时文件，不会把整个请求放进内存。
/// 其它部分（包括额外的文件）会被读掉但丢弃。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'errors.dart';

/// 解析出的单个上传文件。
class MultipartUpload {
  const MultipartUpload({
    required this.filename,
    required this.tempPath,
    required this.bytes,
  });

  /// 原始 filename（可能带客户端路径，使用前要 sanitize）。
  final String? filename;

  /// 临时文件绝对路径。
  final String tempPath;

  /// 字节数。
  final int bytes;
}

/// 从 [source] 里读出一个 multipart 文件。
///
/// 没有文件部分时返回 null；超过 [maxBytes] 抛 PeerPayloadTooLargeException。
Future<MultipartUpload?> receiveMultipartFile(
  Stream<List<int>> source, {
  required String boundary,
  required String tempDirectory,
  required String Function() tempName,
  required int maxBytes,
}) async {
  if (boundary.isEmpty) {
    throw PeerBadRequestException('multipart 缺少 boundary');
  }
  final _MultipartParser parser = _MultipartParser(
    boundary: boundary,
    tempDirectory: tempDirectory,
    tempName: tempName,
    maxBytes: maxBytes,
  );
  try {
    await for (final List<int> chunk in source) {
      await parser.add(chunk);
      if (parser.isDone) break;
    }
    return await parser.finish();
  } on Object {
    await parser.abort();
    rethrow;
  }
}

class _MultipartParser {
  _MultipartParser({
    required String boundary,
    required this.tempDirectory,
    required this.tempName,
    required this.maxBytes,
  }) : delimiter = utf8.encode('\r\n--' + boundary);

  final List<int> delimiter;
  final String tempDirectory;
  final String Function() tempName;
  final int maxBytes;

  static const List<int> _headerEnd = <int>[13, 10, 13, 10];

  final List<int> _buffer = <int>[13, 10];
  int _stage = 0; // 0 前导, 1 分隔符后, 2 头部, 3 数据, 4 结束
  RandomAccessFile? _file;
  String? _tempPath;
  String? _filename;
  int _written = 0;
  bool _discard = false;
  bool _closed = false;

  bool get isDone => _stage == 4;

  Future<void> add(List<int> chunk) async {
    if (_stage == 4) return;
    _buffer.addAll(chunk);
    while (true) {
      switch (_stage) {
        case 0:
          final int index = _indexOf(_buffer, delimiter);
          if (index < 0) {
            final int keep = delimiter.length - 1;
            if (_buffer.length > keep) {
              _buffer.removeRange(0, _buffer.length - keep);
            }
            return;
          }
          _buffer.removeRange(0, index + delimiter.length);
          _stage = 1;
          break;
        case 1:
          if (_buffer.length < 2) return;
          if (_buffer[0] == 45 && _buffer[1] == 45) {
            _stage = 4;
            return;
          }
          if (_buffer[0] == 13 && _buffer[1] == 10) {
            _buffer.removeRange(0, 2);
            _stage = 2;
            break;
          }
          // 容错：跳过 1 字节继续找。
          _buffer.removeAt(0);
          break;
        case 2:
          final int index = _indexOf(_buffer, _headerEnd);
          if (index < 0) {
            if (_buffer.length > 64 * 1024) {
              throw PeerBadRequestException('multipart 头超过 64 KiB');
            }
            return;
          }
          final String headers =
              utf8.decode(_buffer.sublist(0, index), allowMalformed: true);
          _buffer.removeRange(0, index + _headerEnd.length);
          final String? name = _extractFilename(headers);
          if (name == null || _discard || _tempPath != null) {
            _discard = true;
            _stage = 3;
            break;
          }
          _filename = name;
          _tempPath = _join(tempDirectory, tempName());
          _file = await File(_tempPath!).open(mode: FileMode.write);
          _stage = 3;
          break;
        case 3:
          final int index = _indexOf(_buffer, delimiter);
          if (index < 0) {
            final int keep = delimiter.length - 1;
            final int flush = _buffer.length - keep;
            if (flush > 0) {
              await _write(_buffer.sublist(0, flush));
              _buffer.removeRange(0, flush);
            }
            return;
          }
          if (index > 0) {
            await _write(_buffer.sublist(0, index));
          }
          _buffer.removeRange(0, index + delimiter.length);
          await _closeFile();
          _stage = 1;
          break;
        default:
          return;
      }
    }
  }

  Future<MultipartUpload?> finish() async {
    await _closeFile();
    final String? path = _tempPath;
    if (path == null) return null;
    return MultipartUpload(
      filename: _filename,
      tempPath: path,
      bytes: _written,
    );
  }

  /// 出错时清理临时文件。
  Future<void> abort() async {
    await _closeFile();
    final String? path = _tempPath;
    _tempPath = null;
    if (path != null) {
      try {
        final File file = File(path);
        if (await file.exists()) await file.delete();
      } on FileSystemException {
        // 清理失败不覆盖原始错误。
      }
    }
  }

  Future<void> _write(List<int> bytes) async {
    if (_discard || bytes.isEmpty) return;
    final RandomAccessFile? file = _file;
    if (file == null) return;
    if (_written + bytes.length > maxBytes) {
      throw PeerPayloadTooLargeException(
        '上传超过上限 ' + maxBytes.toString() + ' 字节',
      );
    }
    await file.writeFrom(bytes);
    _written += bytes.length;
  }

  Future<void> _closeFile() async {
    if (_closed) return;
    _closed = true;
    final RandomAccessFile? file = _file;
    _file = null;
    if (file != null) {
      try {
        await file.close();
      } on FileSystemException {
        // 忽略关闭错误，大小以 _written 为准。
      }
    }
  }

  static String? _extractFilename(String headers) {
    for (final String line in headers.split('\r\n')) {
      final String lower = line.toLowerCase();
      if (!lower.startsWith('content-disposition:')) continue;
      final String value = line.substring(line.indexOf(':') + 1);
      final RegExpMatch? star = RegExp(
        r'filename\*\s*=\s*([^;]+)',
        caseSensitive: false,
      ).firstMatch(value);
      if (star != null) {
        String raw = star.group(1)!.trim();
        if (raw.startsWith('"') && raw.endsWith('"') && raw.length >= 2) {
          raw = raw.substring(1, raw.length - 1);
        }
        final int split = raw.indexOf("''");
        if (split >= 0) raw = raw.substring(split + 2);
        try {
          return Uri.decodeComponent(raw);
        } on ArgumentError {
          return raw;
        }
      }
      final RegExpMatch? plain = RegExp(
        r'filename\s*=\s*("([^"]*)"|[^;]+)',
        caseSensitive: false,
      ).firstMatch(value);
      if (plain != null) {
        final String raw = (plain.group(2) ?? plain.group(1) ?? '').trim();
        if (raw.isEmpty) return null;
        return raw;
      }
    }
    return null;
  }

  static int _indexOf(List<int> haystack, List<int> needle, [int start = 0]) {
    if (needle.isEmpty) return start;
    final int first = needle[0];
    final int last = haystack.length - needle.length;
    for (int i = start; i <= last; i++) {
      if (haystack[i] != first) continue;
      bool match = true;
      for (int j = 1; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return i;
    }
    return -1;
  }

  static String _join(String directory, String name) {
    final String separator = Platform.pathSeparator;
    if (directory.endsWith(separator)) return directory + name;
    return directory + separator + name;
  }

}
