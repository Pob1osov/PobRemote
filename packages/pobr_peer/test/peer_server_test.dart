import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

String _p(String dir, String name) => dir + Platform.pathSeparator + name;

Future<Directory> _tempDir(String prefix) =>
    Directory.systemTemp.createTemp('pobr-srv-' + prefix + '-');

class _RawResponse {
  _RawResponse(this.status, this.body, this.headers);

  final int status;
  final String body;
  final HttpHeaders headers;

  Object? get json => body.isEmpty ? null : jsonDecode(body);

  Map<String, Object?> get jsonMap => json! as Map<String, Object?>;

  String? get serverHeader => headers.value(PeerProtocol.serverHeader);
}

Future<_RawResponse> _rawRequest(
  String method,
  Uri uri, {
  String? token,
  String? body,
  String? contentType,
}) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest request = await client.openUrl(method, uri);
    if (token != null) request.headers.set(PeerProtocol.tokenHeader, token);
    if (contentType != null) request.headers.set('Content-Type', contentType);
    final List<int> bytes = body == null ? const <int>[] : utf8.encode(body);
    request.contentLength = bytes.length;
    if (bytes.isNotEmpty) request.add(bytes);
    final HttpClientResponse response = await request.close();
    final String text = await response
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    return _RawResponse(response.statusCode, text, response.headers);
  } finally {
    client.close(force: true);
  }
}

Future<File> _writeRandomFile(Directory dir, int bytes, int seed) async {
  final Random random = Random(seed);
  final Uint8List data = Uint8List(bytes);
  for (int i = 0; i < bytes; i++) {
    data[i] = random.nextInt(256);
  }
  final File file = File(_p(dir.path, 'upload-' + seed.toString() + '.bin'));
  await file.writeAsBytes(data, flush: true);
  return file;
}

void main() {
  group('鉴权与基础接口（真 HttpServer）', () {
    late Directory root;
    late PeerServer server;
    late PeerServerInfo info;

    setUp(() async {
      root = await _tempDir('auth');
      server = PeerServer(
        root: root.path,
        port: 0,
        bindAddress: '127.0.0.1',
        accessCode: '123456',
      );
      info = await server.start();
    });

    tearDown(() async {
      await server.stop();
      await root.delete(recursive: true);
    });

    test('ping 不需要 token，返回身份信息', () async {
      final _RawResponse response = await _rawRequest('GET', info.baseUri.resolve('/api/ping'));
      expect(response.status, 200);
      final Map<String, Object?> json = response.jsonMap;
      expect(json['ok'], isTrue);
      expect(json['app'], 'pobr-peer');
      expect(json['version'], PeerProtocol.version);
      expect(json['authRequired'], isTrue);
      expect(response.serverHeader, PeerProtocol.serverIdentity);
    });

    test('缺少 token 时 401 且错误码为 authRequired', () async {
      final _RawResponse response =
          await _rawRequest('GET', info.baseUri.resolve('/api/fs/home'));
      expect(response.status, 401);
      final Map<String, Object?> error = response.jsonMap['error']! as Map<String, Object?>;
      expect(error['code'], PeerErrorCode.authRequired);
      expect(error['message'], contains('缺少访问码'));
      expect(error['status'], 401);
      expect(error['message'], isA<String>());
    });

    test('错误 token 时 401', () async {
      final _RawResponse response = await _rawRequest(
        'GET',
        info.baseUri.resolve('/api/fs/home'),
        token: '000000',
      );
      expect(response.status, 401);
      expect((response.jsonMap['error']! as Map<String, Object?>)['code'],
          PeerErrorCode.authInvalid);
    });

    test('Bearer 头与 ?token= 查询参数也能通过', () async {
      final HttpClient client = HttpClient();
      try {
        final HttpClientRequest request =
            await client.getUrl(info.baseUri.resolve('/api/fs/home'));
        request.headers.set('Authorization', 'Bearer ' + info.token);
        final HttpClientResponse response = await request.close();
        expect(response.statusCode, 200);
        await response.drain<void>();
      } finally {
        client.close(force: true);
      }
      final _RawResponse query = await _rawRequest(
        'GET',
        info.baseUri.resolve('/api/fs/home').replace(
              queryParameters: <String, String>{'token': info.token},
            ),
      );
      expect(query.status, 200);
    });

    test('POST /api/auth 用访问码换 token，错误访问码 401', () async {
      final _RawResponse ok = await _rawRequest(
        'POST',
        info.baseUri.resolve('/api/auth'),
        body: jsonEncode(<String, Object?>{'code': '123456'}),
        contentType: 'application/json',
      );
      expect(ok.status, 200);
      expect(ok.jsonMap['ok'], isTrue);
      expect(ok.jsonMap['token'], '123456');
      expect(ok.jsonMap['client'], 'access-code');

      final _RawResponse bad = await _rawRequest(
        'POST',
        info.baseUri.resolve('/api/auth'),
        body: jsonEncode(<String, Object?>{'code': '999999'}),
        contentType: 'application/json',
      );
      expect(bad.status, 401);
      expect((bad.jsonMap['error']! as Map<String, Object?>)['code'],
          PeerErrorCode.authInvalid);
    });

    test('未知接口返回 404 错误 envelope', () async {
      final _RawResponse response = await _rawRequest(
        'GET',
        info.baseUri.resolve('/api/nope'),
        token: info.token,
      );
      expect(response.status, 404);
      expect((response.jsonMap['error']! as Map<String, Object?>)['code'],
          PeerErrorCode.notFound);
    });

    test('访问码可以重新生成，旧码失效', () async {
      final String oldCode = info.token;
      final String fresh = await server.regenerateAccessCode();
      expect(fresh, isNot(oldCode));
      expect(PeerProtocol.isAccessCode(fresh), isTrue);
      final _RawResponse rejected = await _rawRequest(
        'GET',
        info.baseUri.resolve('/api/fs/home'),
        token: oldCode,
      );
      expect(rejected.status, 401);
      final _RawResponse accepted = await _rawRequest(
        'GET',
        info.baseUri.resolve('/api/fs/home'),
        token: fresh,
      );
      expect(accepted.status, 200);
    });
  });

  group('客户端端到端：1MB 上传下载与目录操作', () {
    late Directory root;
    late Directory work;
    late PeerServer server;
    late PeerClient client;
    late File source;

    setUp(() async {
      root = await _tempDir('fs');
      work = await _tempDir('local');
      server = PeerServer(
        root: root.path,
        port: 0,
        bindAddress: '127.0.0.1',
        accessCode: '654321',
      );
      final PeerServerInfo info = await server.start();
      client = PeerClient(host: '127.0.0.1', port: info.port, token: '654321');
      source = await _writeRandomFile(work, 1024 * 1024, 20261128);
    });

    tearDown(() async {
      client.close();
      await server.stop();
      await root.delete(recursive: true);
      await work.delete(recursive: true);
    });

    test('上传 1MB 随机文件并下载，SHA-256 一致', () async {
      final List<int> sentProgress = <int>[];
      final TransferResult uploaded = await client.upload(
        remoteDir: '',
        localPath: source.path,
        remoteName: 'big.bin',
        onProgress: (TransferProgress progress) {
          expect(progress.direction, TransferDirection.upload);
          sentProgress.add(progress.transferred);
        },
      );
      expect(uploaded.path, 'big.bin');
      expect(uploaded.bytes, 1024 * 1024);
      expect(sentProgress, isNotEmpty);
      expect(sentProgress.last, 1024 * 1024);

      final List<int> receivedProgress = <int>[];
      final File target = File(_p(work.path, 'downloaded.bin'));
      final TransferResult downloaded = await client.download(
        remotePath: 'big.bin',
        localPath: target.path,
        onProgress: (TransferProgress progress) {
          expect(progress.direction, TransferDirection.download);
          receivedProgress.add(progress.transferred);
        },
      );
      expect(downloaded.path, 'big.bin');
      expect(downloaded.bytes, 1024 * 1024);
      expect(receivedProgress, isNotEmpty);

      final Uint8List original = await source.readAsBytes();
      final Uint8List copied = await target.readAsBytes();
      final String originalSha = Sha256.hex(original);
      final String copiedSha = Sha256.hex(copied);
      expect(copiedSha, originalSha);
      expect(copied.length, original.length);
    });

    test('列表、mkdir、rename、delete 全链路', () async {
      final FsInfo home = await client.fsHome();
      expect(home.rootName, PathGuard(root: root.path).rootName);

      final String docs = await client.mkdir(parent: '', name: 'docs');
      expect(docs, 'docs');

      final TransferResult uploaded = await client.upload(
        remoteDir: 'docs',
        localPath: source.path,
        remoteName: 'note.txt',
      );
      expect(uploaded.path, 'docs/note.txt');

      final DirectoryListing listing = await client.list('docs');
      expect(listing.entries.map((FileEntry e) => e.name), contains('note.txt'));

      final String moved = await client.rename('docs/note.txt', 'renamed.txt');
      expect(moved, 'docs/renamed.txt');
      final DirectoryListing afterRename = await client.list('docs');
      expect(afterRename.entries.map((FileEntry e) => e.name), contains('renamed.txt'));

      await client.delete('docs/renamed.txt');
      final DirectoryListing empty = await client.list('docs');
      expect(empty.entries, isEmpty);

      await client.delete('docs');
      final DirectoryListing rootListing = await client.list();
      expect(rootListing.entries, isEmpty);
    });

    test('路径逃逸被拒：list/download/upload 都返回 403', () async {
      await expectLater(
        client.list('../'),
        throwsA(isA<PeerHttpException>().having((PeerHttpException e) => e.statusCode, 'status', 403)),
      );

      final _RawResponse listEscape = await _rawRequest(
        'GET',
        client.baseUri.resolve('/api/fs/list').replace(
              queryParameters: <String, String>{'path': '../secret'},
            ),
        token: '654321',
      );
      expect(listEscape.status, 403);
      expect((listEscape.jsonMap['error']! as Map<String, Object?>)['code'],
          PeerErrorCode.forbiddenPath);

      final _RawResponse downloadEscape = await _rawRequest(
        'GET',
        client.baseUri.resolve('/api/fs/download').replace(
              queryParameters: <String, String>{'path': '../../windows/win.ini'},
            ),
        token: '654321',
      );
      expect(downloadEscape.status, 403);

      final HttpClient http = HttpClient();
      try {
        final HttpClientRequest request = await http.postUrl(
          client.baseUri.resolve('/api/fs/upload').replace(
                queryParameters: <String, String>{'path': '..'},
              ),
        );
        request.headers.set(PeerProtocol.tokenHeader, '654321');
        request.headers.set(PeerProtocol.filenameHeader, 'evil.bin');
        final Uint8List payload = Uint8List.fromList(utf8.encode('x'));
        request.contentLength = payload.length;
        request.add(payload);
        final HttpClientResponse response = await request.close();
        expect(response.statusCode, 403);
        await response.drain<void>();
      } finally {
        http.close(force: true);
      }

      expect(File(_p(root.path, 'evil.bin')).existsSync(), isFalse);
    });

    test('overwrite=false 时重复上传返回 409', () async {
      await client.upload(remoteDir: '', localPath: source.path, remoteName: 'dup.bin');
      await expectLater(
        client.upload(
          remoteDir: '',
          localPath: source.path,
          remoteName: 'dup.bin',
          overwrite: false,
        ),
        throwsA(isA<PeerHttpException>().having((PeerHttpException e) => e.statusCode, 'status', 409)),
      );
    });

    test('缩略图接口返回原始图片字节', () async {
      final Uint8List png = Uint8List.fromList(<int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D,
      ]);
      await File(_p(root.path, 'pic.png')).writeAsBytes(png, flush: true);
      final Uint8List bytes = await client.thumb('pic.png');
      expect(bytes, png);
    });

    test('下载取消会抛 TransferCancelledException 且不留下半成品', () async {
      final File big = await _writeRandomFile(work, 4 * 1024 * 1024, 7);
      await client.upload(remoteDir: '', localPath: big.path, remoteName: 'cancel.bin');
      final CancelToken token = CancelToken();
      final File target = File(_p(work.path, 'cancel-part.bin'));
      final Future<TransferResult> pending = client.download(
        remotePath: 'cancel.bin',
        localPath: target.path,
        cancelToken: token,
        onProgress: (TransferProgress progress) {
          if (progress.transferred > 0) token.cancel();
        },
      );
      await expectLater(pending, throwsA(isA<TransferCancelledException>()));
      expect(target.existsSync(), isFalse);
      expect(File(target.path + '.part').existsSync(), isFalse);
    });
  });

  group('端口搜索', () {
    test('端口被占用时自动 +1 并在 info 里暴露', () async {
      final Directory root = await _tempDir('port');
      final PeerServer first = PeerServer(
        root: root.path,
        port: 0,
        bindAddress: '127.0.0.1',
      );
      final PeerServerInfo firstInfo = await first.start();
      final PeerServer second = PeerServer(
        root: root.path,
        port: firstInfo.port,
        bindAddress: '127.0.0.1',
      );
      try {
        final PeerServerInfo secondInfo = await second.start();
        expect(secondInfo.port, greaterThan(firstInfo.port));
        expect(secondInfo.portSearchAttempts, greaterThanOrEqualTo(1));
      } finally {
        await second.stop();
        await first.stop();
        await root.delete(recursive: true);
      }
    });
  });
}