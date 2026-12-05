import 'dart:io';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempRoot;
  late PathGuard guard;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('pobr-guard-');
    guard = PathGuard(root: tempRoot.path);
    await guard.validate();
  });

  tearDown(() async {
    try {
      await tempRoot.delete(recursive: true);
    } on FileSystemException {
      // Windows 上偶发占用，忽略清理失败。
    }
  });

  group('normalizePath', () {
    // normalizePath 统一输出当前平台分隔符：Windows 为 \，其它平台为 /。
    final String sep = Platform.pathSeparator;

    test('折叠 . 与 ..', () {
      expect(PathGuard.normalizePath(r'C:\a\b\..\c'), 'C:' + sep + 'a' + sep + 'c');
      expect(PathGuard.normalizePath(r'C:\a\.\b\'), 'C:' + sep + 'a' + sep + 'b');
      expect(PathGuard.normalizePath('/a/b/../c'), sep + 'a' + sep + 'c');
    });

    test('绝对路径不允许退到根之上', () {
      expect(PathGuard.normalizePath(r'C:\..\..\Windows'), 'C:' + sep + 'Windows');
      expect(PathGuard.normalizePath('/../../etc'), sep + 'etc');
    });

    test('UNC 前缀保留', () {
      expect(
        PathGuard.normalizePath(r'\\server\share\a\..\b'),
        sep + sep + 'server' + sep + 'share' + sep + 'b',
      );
    });
  });

  group('resolve 越权拦截', () {
    test('相对路径拼到根目录下', () {
      expect(guard.resolve(''), guard.root);
      expect(guard.resolve('/'), guard.root);
      expect(
        guard.resolve('docs/a.txt'),
        PathGuard.normalizePath(guard.root + Platform.pathSeparator + 'docs/a.txt'),
      );
    });

    test('.. 逃逸被拒绝', () {
      for (final String bad in <String>['..', '../x', 'a/../../x', 'a/../../../x']) {
        expect(
          () => guard.resolve(bad),
          throwsA(isA<PeerPathException>()),
          reason: bad,
        );
      }
    });

    test('绝对路径在根外被拒绝', () {
      final String outside = Directory(tempRoot.path).parent.path;
      expect(
        () => guard.resolve(outside),
        throwsA(isA<PeerPathException>()),
      );
      if (Platform.isWindows) {
        expect(
          () => guard.resolve(r'C:\Windows\win.ini'),
          throwsA(isA<PeerPathException>()),
        );
      } else {
        expect(
          () => guard.resolve('/etc/passwd'),
          throwsA(isA<PeerPathException>()),
        );
      }
    });

    test('空字符被拒绝', () {
      expect(
        () => guard.resolve('a\u0000b'),
        throwsA(isA<PeerPathException>()),
      );
    });

    test('Windows 备用数据流冒号被拒绝', () {
      if (!Platform.isWindows) return;
      expect(
        () => guard.resolve('file.txt:secret'),
        throwsA(isA<PeerPathException>()),
      );
    });

    test('相对路径 round-trip', () {
      final String absolute = guard.resolve('a/b.txt');
      expect(guard.relative(absolute), '/a/b.txt');
      expect(guard.relative(guard.root), '/');
    });
  });

  group('真实文件与链接', () {
    test('resolveExisting 解析真实路径', () async {
      final Directory dir = Directory(
        PathGuard.normalizePath(guard.root + '/sub'),
      );
      await dir.create();
      final File file = File(
        PathGuard.normalizePath(guard.root + '/sub/a.txt'),
      );
      await file.writeAsString('hello');
      final String resolved = await guard.resolveExisting('sub/a.txt');
      expect(await File(resolved).readAsString(), 'hello');
    });

    test('不存在的路径抛 PeerNotFoundException', () async {
      await expectLater(
        guard.resolveExisting('missing.txt'),
        throwsA(isA<PeerNotFoundException>()),
      );
    });

    test('目录联接指向根外时拒绝读取', () async {
      if (!Platform.isWindows) return;
      final Directory outside = await Directory.systemTemp.createTemp('pobr-outside-');
      addTearDown(() async {
        try {
          await outside.delete(recursive: true);
        } on FileSystemException {
          // 忽略。
        }
      });
      final String linkPath =
          PathGuard.normalizePath(guard.root + '/escape');
      final ProcessResult result = await Process.run(
        'cmd.exe',
        <String>['/c', 'mklink', '/J', linkPath, outside.path],
      );
      if (result.exitCode != 0) {
        markTestSkipped('无法创建 junction（需要权限）：' + result.stderr.toString());
        return;
      }
      await expectLater(
        guard.resolveExisting('escape'),
        throwsA(isA<PeerPathException>()),
      );
      await expectLater(
        guard.resolveForWrite('escape/a.txt'),
        throwsA(isA<PeerPathException>()),
      );
    });
  });
}
