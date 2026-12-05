/// IPv6 地址拼接回归测试（G7：访问码连接报 Invalid port）。
library;

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

void main() {
  group('peerBaseUri', () {
    test('IPv4 不加方括号', () {
      expect(
        peerBaseUri('192.168.1.10', 47995).toString(),
        'http://192.168.1.10:47995',
      );
    });

    test('IPv6 加方括号', () {
      expect(
        peerBaseUri('2408:8256:481:8e6e:d525:cb2:5a51:8999', 47995).toString(),
        'http://[2408:8256:481:8e6e:d525:cb2:5a51:8999]:47995',
      );
    });

    test('IPv6 不再抛 FormatException: Invalid port', () {
      final PeerClient client = PeerClient(
        host: '2408:8256:481:8e6e:d525:cb2:5a51:8999',
        port: 47995,
        token: '123456',
      );
      final Uri uri = client.baseUri;
      expect(uri.port, 47995);
      expect(uri.host, '2408:8256:481:8e6e:d525:cb2:5a51:8999');
    });
  });
}
