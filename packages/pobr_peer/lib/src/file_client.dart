/// 主控端的文件传输客户端。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'errors.dart';
import 'http_client.dart';
import 'models.dart';
import 'protocol.dart';

/// 文件传输客户端：list / download / upload / delete / mkdir / rename / thumb。
class FileClient {
  FileClient({
    required Uri baseUri,
    required String token,
    Duration connectTimeout = const Duration(seconds: 8),
    HttpClient? httpClient,
  }) : transport = PeerHttpTransport(
         baseUri: baseUri,
         token: token,
         connectTimeout: connectTimeout,
         httpClient: httpClient,
       );

  /// 共享的 HTTP 通道。
  final PeerHttpTransport transport;

  bool get isClosed => transport.isClosed;

  /// 共享根目录信息。
  Future<FsInfo> home() async {
    final HttpClientRequest request = await transport.open(
      'GET',
      transport.uri('/api/fs/home'),
    );
    final HttpClientResponse response = await transport.receive(request);
    return FsInfo.fromJson(await transport.readJsonObject(response));
  }

  /// 列目录；[path] 为空串表示根目录。
  Future<DirectoryListing> list([String path = '']) async {
    final HttpClientRequest request = await transport.open(
      'GET',
      transport.uri('/api/fs/list', <String, String>{'path': path}),
    );
    final HttpClientResponse response = await transport.receive(request);
    return DirectoryListing.fromJson(await transport.readJsonObject(response));
  }

  /// 下载到本地文件；先写 .part 再改名，失败不会破坏已有文件。
  Future<TransferResult> download({
    required String remotePath,
    required String localPath,
    void Function(TransferProgress)? onProgress,
    CancelToken? cancelToken,
    bool overwrite = false,
  }) async {
    final Stopwatch watch = Stopwatch()..start();
    cancelToken?.throwIfCancelled();
    final File target = File(localPath);
    if (!overwrite && await target.exists()) {
      throw PeerConflictException('本地文件已存在：' + localPath, path: remotePath);
    }
    final Directory parent = target.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    final String partPath = localPath + '.part';
    final File part = File(partPath);
    final HttpClientRequest request = await transport.open(
      'GET',
      transport.uri('/api/fs/download', <String, String>{'path': remotePath}),
    );
    request.headers.set('Accept', '*/*');
    final void Function()? disposeCancel = cancelToken?.onCancel(() {
      try {
        request.abort();
      } on Object {
        // 已结束。
      }
    });
    RandomAccessFile? handle;
    int transferred = 0;
    try {
      final HttpClientResponse response = await transport.receive(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final String body = await response
            .transform(const Utf8Decoder(allowMalformed: true))
            .join();
        throw transport.errorFrom(response.statusCode, body);
      }
      final int? total =
          response.contentLength >= 0 ? response.contentLength : null;
      handle = await part.open(mode: FileMode.write);
      onProgress?.call(
        TransferProgress(
          path: remotePath,
          transferred: 0,
          total: total,
          direction: TransferDirection.download,
        ),
      );
      await for (final List<int> chunk in response) {
        cancelToken?.throwIfCancelled();
        await handle.writeFrom(chunk);
        transferred += chunk.length;
        onProgress?.call(
          TransferProgress(
            path: remotePath,
            transferred: transferred,
            total: total,
            direction: TransferDirection.download,
          ),
        );
      }
      await handle.close();
      handle = null;
      if (await target.exists()) await target.delete();
      await part.rename(localPath);
      return TransferResult(
        path: remotePath,
        bytes: transferred,
        elapsed: watch.elapsed,
        localPath: localPath,
        overwritten: overwrite,
      );
    } on Object catch (error) {
      await handle?.close();
      handle = null;
      await _deleteQuietly(partPath);
      if (cancelToken?.isCancelled ?? false) {
        throw TransferCancelledException();
      }
      if (error is PeerException) rethrow;
      if (error is SocketException || error is HttpException) {
        throw PeerConnectionException(
          '下载中断：' + error.toString(),
          cause: error,
          path: remotePath,
        );
      }
      rethrow;
    } finally {
      disposeCancel?.call();
    }
  }

  /// 下载到内存（适合缩略图/小文件）。
  Future<Uint8List> readFile(
    String remotePath, {
    int? maxBytes,
    CancelToken? cancelToken,
  }) async {
    final HttpClientRequest request = await transport.open(
      'GET',
      transport.uri('/api/fs/download', <String, String>{'path': remotePath}),
    );
    final HttpClientResponse response = await transport.receive(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final String body = await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join();
      throw transport.errorFrom(response.statusCode, body);
    }
    final BytesBuilder builder = BytesBuilder(copy: false);
    int total = 0;
    await for (final List<int> chunk in response) {
      cancelToken?.throwIfCancelled();
      total += chunk.length;
      if (maxBytes != null && total > maxBytes) {
        throw PeerPayloadTooLargeException(
          '文件超过读取上限 ' + maxBytes.toString() + ' 字节',
          path: remotePath,
        );
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  /// 上传本地文件到远端目录。
  Future<TransferResult> upload({
    required String remoteDir,
    required String localPath,
    String? remoteName,
    void Function(TransferProgress)? onProgress,
    CancelToken? cancelToken,
    bool overwrite = true,
  }) async {
    final Stopwatch watch = Stopwatch()..start();
    cancelToken?.throwIfCancelled();
    final File file = File(localPath);
    if (!await file.exists()) {
      throw PeerNotFoundException('本地文件不存在：' + localPath, localPath);
    }
    final int length = await file.length();
    final String name =
        remoteName ??
        localPath
            .replaceAll('\\', '/')
            .split('/')
            .last;
    final HttpClientRequest request = await transport.open(
      'POST',
      transport.uri('/api/fs/upload', <String, String>{
        'path': remoteDir,
        'overwrite': overwrite ? '1' : '0',
      }),
    );
    request.headers.set(
      PeerProtocol.filenameHeader,
      Uri.encodeComponent(name),
    );
    request.headers.contentType = ContentType.binary;
    request.contentLength = length;
    final void Function()? disposeCancel = cancelToken?.onCancel(() {
      try {
        request.abort();
      } on Object {
        // 已结束。
      }
    });
    int transferred = 0;
    try {
      onProgress?.call(
        TransferProgress(
          path: remoteDir.isEmpty ? name : remoteDir + '/' + name,
          transferred: 0,
          total: length,
          direction: TransferDirection.upload,
        ),
      );
      await for (final List<int> chunk in file.openRead()) {
        cancelToken?.throwIfCancelled();
        request.add(chunk);
        transferred += chunk.length;
        onProgress?.call(
          TransferProgress(
            path: remoteDir.isEmpty ? name : remoteDir + '/' + name,
            transferred: transferred,
            total: length,
            direction: TransferDirection.upload,
          ),
        );
      }
      final HttpClientResponse response = await transport.receive(request);
      final Map<String, Object?> json = await transport.readJsonObject(response);
      final Object? remotePath = json['path'];
      final Object? bytes = json['bytes'];
      final Object? elapsedMs = json['elapsedMs'];
      final Object? overwritten = json['overwritten'];
      return TransferResult(
        path: remotePath is String ? remotePath : name,
        bytes: bytes is num ? bytes.toInt() : length,
        elapsed: elapsedMs is num
            ? Duration(milliseconds: elapsedMs.toInt())
            : watch.elapsed,
        localPath: localPath,
        overwritten: overwritten == true,
      );
    } on Object catch (error) {
      if (cancelToken?.isCancelled ?? false) {
        throw TransferCancelledException();
      }
      if (error is PeerException) rethrow;
      if (error is SocketException || error is HttpException) {
        throw PeerConnectionException(
          '上传中断：' + error.toString(),
          cause: error,
          path: remoteDir,
        );
      }
      rethrow;
    } finally {
      disposeCancel?.call();
    }
  }

  /// 删除文件或目录。
  Future<void> delete(String path, {bool recursive = false}) async {
    final HttpClientRequest request = await transport.open(
      'DELETE',
      transport.uri('/api/fs', <String, String>{
        'path': path,
        if (recursive) 'recursive': '1',
      }),
    );
    final HttpClientResponse response = await transport.receive(request);
    await transport.readJsonObject(response);
  }

  /// 新建目录，返回相对路径。
  Future<String> mkdir({required String parent, required String name}) async {
    final HttpClientRequest request = await transport.open(
      'POST',
      transport.uri('/api/fs/mkdir', <String, String>{
        'path': parent,
        'name': name,
      }),
    );
    final HttpClientResponse response = await transport.receive(request);
    final Map<String, Object?> json = await transport.readJsonObject(response);
    final Object? path = json['path'];
    return path is String ? path : name;
  }

  /// 重命名/移动，返回新的相对路径。
  Future<String> rename(String path, String newName) async {
    final HttpClientRequest request = await transport.open(
      'POST',
      transport.uri('/api/fs/rename', <String, String>{
        'path': path,
        'name': newName,
      }),
    );
    final HttpClientResponse response = await transport.receive(request);
    final Map<String, Object?> json = await transport.readJsonObject(response);
    final Object? result = json['path'];
    return result is String ? result : newName;
  }

  /// 取图片字节（本版服务端不重采样，只限制大小与类型）。
  Future<Uint8List> thumb(String path) async {
    final HttpClientRequest request = await transport.open(
      'GET',
      transport.uri('/api/fs/thumb', <String, String>{'path': path}),
    );
    final HttpClientResponse response = await transport.receive(request);
    final List<int> bytes = await transport.readBytes(response);
    return Uint8List.fromList(bytes);
  }

  /// 关闭底层连接。
  void close() => transport.close();

  static Future<void> _deleteQuietly(String path) async {
    try {
      final File file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // 清理失败不影响结果。
    }
  }
}
