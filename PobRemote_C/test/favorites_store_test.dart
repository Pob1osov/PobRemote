import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/pobr_ui.dart';

void main() {
  late Directory tempDir;
  late File file;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pobr-favorites-test-');
    file = File(tempDir.path + Platform.pathSeparator + 'favorites.json');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  const PobrFavoriteDevice pc = PobrFavoriteDevice(
    id: 'pc-1',
    name: '办公室电脑',
    host: '192.168.1.20',
    port: 47989,
  );
  const PobrFavoriteDevice phone = PobrFavoriteDevice(
    id: 'phone-1',
    name: '手机',
    host: '192.168.1.31',
    port: 47990,
    platform: 'phone',
    note: '移动端',
  );

  test('收藏写入 favorites.json 并可重新读回', () async {
    final PobrFavoritesStore store = PobrFavoritesStore(file: file);
    await store.load();
    expect(store.favorites, isEmpty);

    await store.add(pc);
    await store.add(phone);
    expect(await file.exists(), isTrue);
    expect(store.contains('pc-1'), isTrue);
    expect(store.contains('phone-1'), isTrue);

    final Map<String, dynamic> decoded =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    expect(decoded['version'], 1);
    expect((decoded['devices'] as List<dynamic>).length, 2);

    final PobrFavoritesStore reopened = PobrFavoritesStore(file: file);
    await reopened.load();
    expect(reopened.favorites.length, 2);
    expect(reopened.favorites.first.name, '办公室电脑');
    expect(reopened.favorites.last.isPhone, isTrue);
    expect(reopened.favorites.last.port, 47990);
    expect(reopened.error, isNull);
  });

  test('移除收藏会同步落盘', () async {
    final PobrFavoritesStore store = PobrFavoritesStore(file: file);
    await store.load();
    await store.add(pc);
    await store.add(phone);
    await store.remove('pc-1');
    expect(store.contains('pc-1'), isFalse);

    final PobrFavoritesStore reopened = PobrFavoritesStore(file: file);
    await reopened.load();
    expect(reopened.favorites.length, 1);
    expect(reopened.favorites.single.id, 'phone-1');
  });

  test('toggle 在收藏与取消之间切换', () async {
    final PobrFavoritesStore store = PobrFavoritesStore(file: file);
    await store.load();
    expect(await store.toggle(pc), isTrue);
    expect(store.contains('pc-1'), isTrue);
    expect(await store.toggle(pc), isFalse);
    expect(store.contains('pc-1'), isFalse);
  });

  test('坏数据被跳过，不影响整份收藏', () async {
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(<String, Object?>{
      'version': 1,
      'devices': <Object?>[
        <String, Object?>{'id': '', 'name': '坏数据', 'host': '1.2.3.4'},
        <String, Object?>{'id': 'ok-1', 'name': '好设备', 'host': '10.0.0.2'},
        '不是对象',
      ],
    }));

    final PobrFavoritesStore store = PobrFavoritesStore(file: file);
    await store.load();
    expect(store.favorites.length, 1);
    expect(store.favorites.single.id, 'ok-1');
    expect(store.favorites.single.port, 47989);
  });

  test('同一 id 再次收藏视为覆盖', () async {
    final PobrFavoritesStore store = PobrFavoritesStore(file: file);
    await store.load();
    await store.add(pc);
    await store.add(const PobrFavoriteDevice(
      id: 'pc-1',
      name: '改名后的电脑',
      host: '192.168.1.20',
    ));
    expect(store.favorites.length, 1);
    expect(store.favorites.single.name, '改名后的电脑');
  });

  test('默认落盘路径指向 %APPDATA% 下的 favorites.json', () {
    final String path = PobrFavoritesStore.defaultFile().path;
    expect(path.endsWith('favorites.json'), isTrue);
    expect(path.contains('PobR'), isTrue);
  });
}