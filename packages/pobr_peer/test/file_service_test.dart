import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

Future<List<int>> _collect(Stream<List<int>> stream) async {
  final List<int> bytes = <int>[];
  await for (final List<int> chunk in stream) {
    bytes.addAll(chunk);
  }
  return bytes;
}

void main() {
  late Directory tempRoot;
  late FileService files;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('pobr-fs-');
    final PathGuard guard = PathGuard(root: tempRoot.path);
    await guard.validate();
    files = FileService(guard: guard);
  });

  tearDown(() async {
    try {
      await tempRoot.delete(recursive: true);
    } on FileSystemException {
      // Windows 偶发占用。
    }
  });

  group('describe', () {
    test('返回根目录与分隔符', () async {
      final FsInfo info = await files.describe();
      expect(info.root, isNotEmpty);
      expect(info.rootName, isNotEmpty);
      expect(info.separator, Platform.pathSeparator);
      expect(info.maxUploadBytes, PeerProtocol.defaultMaxUploadBytes);
    });
  });

  group('上传与下载', () {
    test('裸流上传后能列出、能取下载目标并读回字节', () async {
      final List<int> payload = utf8.encode('你好 pobr');
      final TransferResult result = await files.upload(
        directory: '',
        filename: 'hello.txt',
        body: Stream<List<int>>.value(payload),
      );
      expect(result.path, 'hello.txt');
      expect(result.bytes, payload.length);
      expect(result.overwritten, isFalse);

      final DirectoryListing listing = await files.list('');
      expect(listing.path, '');
      expect(listing.parent, isNull);
      expect(listing.entries, hasLength(1));
      expect(listing.entries.single.name, 'hello.txt');
      expect(listing.entries.single.path, 'hello.txt');
      expect(listing.entries.single.isDirectory, isFalse);
      expect(listing.entries.single.size, payload.length);

      final DownloadTarget target = await files.downloadTarget('hello.txt');
      expect(target.name, 'hello.txt');
      expect(target.relativePath, 'hello.txt');
      expect(target.size, payload.length);
      expect(await _collect(target.file.openRead()), payload);
    });

    test('overwrite=false 时冲突，overwrite=true 时覆盖', () async {
      await files.upload(
        directory: '',
        filename: 'a.txt',
        body: Stream<List<int>>.value(utf8.encode('one')),
      );
      await expectLater(
        files.upload(
          directory: '',
          filename: 'a.txt',
          body: Stream<List<int>>.value(utf8.encode('two')),
          overwrite: false,
        ),
        throwsA(isA<PeerConflictException>()),
      );
      final TransferResult second = await files.upload(
        directory: '',
        filename: 'a.txt',
        body: Stream<List<int>>.value(utf8.encode('two')),
      );
      expect(second.overwritten, isTrue);
      expect(
        await File(
          PathGuard.normalizePath(tempRoot.path + '/a.txt'),
        ).readAsString(),
        'two',
      );
    });

    test('上传超过上限抛 PeerPayloadTooLargeException 且不留临时文件', () async {
      final FileService small = FileService(
        guard: PathGuard(root: tempRoot.path),
        maxUploadBytes: 8,
      );
      await expectLater(
        small.upload(
          directory: '',
          filename: 'big.bin',
          body: Stream<List<int>>.value(List<int>.filled(64, 7)),
        ),
        throwsA(isA<PeerPayloadTooLargeException>()),
      );
      expect(
        File(PathGuard.normalizePath(tempRoot.path + '/big.bin')).existsSync(),
        isFalse,
      );
      final List<FileSystemEntity> left = await tempRoot.list().toList();
      expect(
        left.where((FileSystemEntity e) =>
            e.path.contains('.pobr-upload-')),
        isEmpty,
      );
    });

    test('multipart 上传取 filename 字段', () async {
      const String boundary = '----pobr-test-boundary';
      final List<int> body = <int>[
        ...utf8.encode('--' + boundary + '\r\n'),
        ...utf8.encode(
          'Content-Disposition: form-data; name="file"; filename="pic.png"\r\n',
        ),
        ...utf8.encode('Content-Type: image/png\r\n\r\n'),
        ...List<int>.filled(32, 9),
        ...utf8.encode('\r\n--' + boundary + '--\r\n'),
      ];
      final TransferResult result = await files.upload(
        directory: '',
        filename: null,
        body: Stream<List<int>>.value(body),
        multipartBoundary: boundary,
      );
      expect(result.path, 'pic.png');
      expect(result.bytes, 32);
      final DirectoryListing listing = await files.list('');
      expect(listing.entries.single.name, 'pic.png');
    });

    test('下载不存在的文件抛 NotFound，下载目录抛 BadRequest', () async {
      await expectLater(
        files.downloadTarget('missing.bin'),
        throwsA(isA<PeerNotFoundException>()),
      );
      await Directory(
        PathGuard.normalizePath(tempRoot.path + '/dir'),
      ).create();
      await expectLater(
        files.downloadTarget('dir'),
        throwsA(isA<PeerBadRequestException>()),
      );
    });
  });

  group('目录操作', () {
    test('mkdir 返回相对路径，重复创建冲突', () async {
      final String created = await files.mkdir('', 'docs');
      expect(created, 'docs');
      expect(
        Directory(
          PathGuard.normalizePath(tempRoot.path + '/docs'),
        ).existsSync(),
        isTrue,
      );
      await expectLater(
        files.mkdir('', 'docs'),
        throwsA(isA<PeerConflictException>()),
      );
      final DirectoryListing listing = await files.list('');
      expect(listing.entries.single.isDirectory, isTrue);
      expect(listing.entries.single.path, 'docs');
    });

    test('rename 改名并返回新相对路径', () async {
      await files.upload(
        directory: '',
        filename: 'a.txt',
        body: Stream<List<int>>.value(utf8.encode('x')),
      );
      final String renamed = await files.rename('a.txt', 'b.txt');
      expect(renamed, 'b.txt');
      expect(
        File(PathGuard.normalizePath(tempRoot.path + '/b.txt')).existsSync(),
        isTrue,
      );
      expect(
        File(PathGuard.normalizePath(tempRoot.path + '/a.txt')).existsSync(),
        isFalse,
      );
      final String again = await files.rename('b.txt', 'c.txt');
      expect(again, 'c.txt');
      // 目标已存在时冲突。
      await files.upload(
        directory: '',
        filename: 'd.txt',
        body: Stream<List<int>>.value(utf8.encode('y')),
      );
      await expectLater(
        files.rename('d.txt', 'c.txt'),
        throwsA(isA<PeerConflictException>()),
      );
    });

    test('删除非空目录需要 recursive，递归删除生效', () async {
      await files.mkdir('', 'dir');
      await files.upload(
        directory: 'dir',
        filename: 'a.txt',
        body: Stream<List<int>>.value(utf8.encode('x')),
      );
      await expectLater(
        files.delete('dir'),
        throwsA(
          isA<PeerConflictException>().having(
            (PeerConflictException e) => e.code,
            'code',
            PeerErrorCode.directoryNotEmpty,
          ),
        ),
      );
      await files.delete('dir', recursive: true);
      expect(
        Directory(PathGuard.normalizePath(tempRoot.path + '/dir')).existsSync(),
        isFalse,
      );
    });
  });

  group('越权与缩略图', () {
    test('路径逃出根目录一律拒绝', () async {
      await expectLater(
        files.list('../'),
        throwsA(isA<PeerPathException>()),
      );
      await expectLater(
        files.upload(
          directory: '../outside',
          filename: 'a.txt',
          body: Stream<List<int>>.value(<int>[1]),
        ),
        throwsA(isA<PeerPathException>()),
      );
      await expectLater(
        files.downloadTarget('../../secret.txt'),
        throwsA(isA<PeerPathException>()),
      );
      await expectLater(
        files.delete('../x'),
        throwsA(isA<PeerPathException>()),
      );
    });

    test('thumbnail 只接受图片并返回原始字节', () async {
      final List<int> png = <int>[0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4];
      await files.upload(
        directory: '',
        filename: 'pic.png',
        body: Stream<List<int>>.value(png),
      );
      final List<int> thumb = await files.thumbnail('pic.png');
      expect(thumb, png);
      await files.upload(
        directory: '',
        filename: 'note.txt',
        body: Stream<List<int>>.value(utf8.encode('txt')),
      );
      await expectLater(
        files.thumbnail('note.txt'),
        throwsA(isA<PeerUnsupportedException>()),
      );
    });
  });
}
