import 'dart:convert';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

void main() {
  group('PeerBeacon 编解码（UTF-8 线格式）', () {
    test('encode -> utf8 -> tryParse 保留中文字段', () {
      final PeerBeacon beacon = PeerBeacon(
        name: 'POBCOMP',
        port: 47995,
        version: '0.0.110',
        rootName: '共享 目录',
        tokenRequired: true,
      );
      final String text = beacon.encode();
      expect(text.startsWith('POBR_PEER_V1 '), isTrue);

      // 线上是 UTF-8 字节；这里模拟一次真实的字节往返。
      final List<int> wire = utf8.encode(text);
      final String decoded = utf8.decode(wire);
      expect(decoded, text);

      final PeerBeacon? parsed = PeerBeacon.tryParse(decoded);
      expect(parsed, isNotNull);
      expect(parsed!.name, 'POBCOMP');
      expect(parsed.port, 47995);
      expect(parsed.version, '0.0.110');
      expect(parsed.rootName, '共享 目录');
      expect(parsed.tokenRequired, isTrue);
    });

    test('前缀错误 / JSON 损坏 / 空串都返回 null', () {
      expect(PeerBeacon.tryParse(''), isNull);
      expect(PeerBeacon.tryParse('HELLO {"port":1}'), isNull);
      expect(PeerBeacon.tryParse('POBR_PEER_V1 {oops'), isNull);
      expect(PeerBeacon.tryParse('POBR_PEER_V1 {"name":"x"}'), isNull);
    });

    test('rootName 省略时为 null', () {
      final PeerBeacon beacon = PeerBeacon(
        name: 'BOX',
        port: 48001,
        version: '0.0.110',
        tokenRequired: false,
      );
      final PeerBeacon? parsed = PeerBeacon.tryParse(beacon.encode());
      expect(parsed, isNotNull);
      expect(parsed!.rootName, isNull);
      expect(parsed.tokenRequired, isFalse);
    });
  });

  group('发现套接字生命周期', () {
    test('Listener 可在临时端口启动并停止', () async {
      final PeerBeaconListener listener = PeerBeaconListener(port: 0);
      expect(await listener.start(), isTrue);
      expect(listener.isRunning, isTrue);
      // broadcast 流：允许重复订阅（真实 UI 可能多处监听）
      final List<Object> subscriptions = <Object>[
        listener.beacons.listen((PeerBeacon b) {}),
        listener.beacons.listen((PeerBeacon b) {}),
      ];
      await listener.stop();
      expect(listener.isRunning, isFalse);
      for (final Object s in subscriptions) {
        await (s as dynamic).cancel();
      }
    });

    test('Broadcaster 可启动并停止（端口占用/无网卡时不崩）', () async {
      final PeerBeaconBroadcaster broadcaster = PeerBeaconBroadcaster(
        beacon: PeerBeacon(
          name: 'POBCOMP',
          port: 47995,
          version: '0.0.110',
          tokenRequired: true,
        ),
        port: 47996,
        interval: const Duration(seconds: 30),
      );
      final bool started = await broadcaster.start();
      expect(started, isTrue, reason: '本机 UDP 广播套接字应当能绑定');
      expect(broadcaster.isRunning, isTrue);
      broadcaster.stop();
      expect(broadcaster.isRunning, isFalse);
    });
  });
}
