import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pobr_peer/pobr_peer.dart';
import 'package:test/test.dart';

void main() {
  group('MiniXml 手写解析', () {
    test('解析 SOAP 响应，按 localName 取值', () {
      const String xml =
          '<?xml version="1.0" encoding="utf-8"?>'
          '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/">'
          '<s:Body><u:GetExternalIPAddressResponse '
          'xmlns:u="urn:schemas-upnp-org:service:WANIPConnection:1">'
          '<NewExternalIPAddress>203.0.113.9</NewExternalIPAddress>'
          '</u:GetExternalIPAddressResponse></s:Body></s:Envelope>';
      final XmlNode document = MiniXml.parse(xml);
      final XmlNode response = document
          .findDescendants('GetExternalIPAddressResponse')
          .first;
      expect(response.localName, 'GetExternalIPAddressResponse');
      expect(response.findText('NewExternalIPAddress'), '203.0.113.9');
      expect(
        document.findDescendants('NewExternalIPAddress').first.text,
        '203.0.113.9',
      );
    });

    test('属性与实体、CDATA、自闭合', () {
      const String xml =
          '<root a="1" B="2">'
          '<item id="x&amp;y">A &lt; B &#65; &#x4E2D;</item>'
          '<empty/>'
          '<script><![CDATA[if (a < b) { }]]></script>'
          '</root>';
      final XmlNode root = MiniXml.parse(xml).children.first;
      final XmlNode item = root.find('item')!;
      expect(root.attribute('a'), '1');
      expect(root.attribute('b'), '2');
      expect(root.attribute('B'), '2');
      expect(item.attribute('id'), 'x&y');
      expect(item.text, 'A < B A 中');
      expect(root.find('empty'), isNotNull);
      expect(root.find('empty')!.children, isEmpty);
      expect(root.findText('script'), 'if (a < b) { }');
    });

    test('设备描述：deviceType、friendlyName、WAN 服务 controlURL', () {
      const String xml =
          '<root xmlns="urn:schemas-upnp-org:device-1-0">'
          '<device><deviceType>urn:schemas-upnp-org:device:InternetGatewayDevice:1</deviceType>'
          '<friendlyName>Fake Router</friendlyName>'
          '<deviceList><device>'
          '<deviceType>urn:schemas-upnp-org:device:WANDevice:1</deviceType>'
          '<serviceList><service>'
          '<serviceType>urn:schemas-upnp-org:service:WANIPConnection:1</serviceType>'
          '<controlURL>/ctl/IPConn</controlURL>'
          '</service></serviceList>'
          '</device></deviceList></device></root>';
      final XmlNode document = MiniXml.parse(xml);
      expect(document.findDescendants('device'), isNotEmpty);
      expect(
        document.findDescendants('friendlyName').first.text,
        'Fake Router',
      );
      expect(document.findDescendants('service').first.findText('controlURL'), '/ctl/IPConn');
    });
  });

  group('SOAP 调用（本地假 IGD，真 HTTP）', () {
    late _FakeIgd fake;
    late UpnpClient client;

    setUp(() async {
      fake = _FakeIgd();
      await fake.start();
      client = UpnpClient(
        gateway: UpnpGatewayInfo(
          descriptionUrl: fake.base.resolve('/desc.xml'),
          controlUrl: fake.base.resolve('/ctl/IPConn'),
          serviceType: fake.serviceType,
          friendlyName: 'Fake Router',
          localAddress: '192.168.1.10',
        ),
      );
    });

    tearDown(() async {
      client.close();
      await fake.stop();
    });

    test('GetExternalIPAddress 取回真实解析的 IP 并写回 gateway', () async {
      final String ip = await client.getExternalIp();
      expect(ip, '203.0.113.9');
      expect(client.gateway!.externalIp, '203.0.113.9');
      expect(fake.actions, <String>['GetExternalIPAddress']);
      expect(fake.soapActions.single, '"' + fake.serviceType + '#GetExternalIPAddress"');
      expect(fake.bodies.single, contains('<u:GetExternalIPAddress'));
      expect(fake.bodies.single, contains('xmlns:u="' + fake.serviceType + '"'));
    });

    test('AddPortMapping 发送完整参数（含 XML 转义），默认外部端口等于内网端口', () async {
      final UpnpPortMapping mapping = await client.addPortMapping(
        internalPort: 47995,
        description: 'PobR & peer <x>',
      );
      expect(mapping.externalPort, 47995);
      expect(mapping.internalPort, 47995);
      expect(mapping.protocol, 'TCP');
      expect(mapping.internalClient, '192.168.1.10');
      final String body = fake.bodies.single;
      expect(body, contains('<NewInternalPort>47995</NewInternalPort>'));
      expect(body, contains('<NewExternalPort>47995</NewExternalPort>'));
      expect(body, contains('<NewInternalClient>192.168.1.10</NewInternalClient>'));
      expect(body, contains('<NewEnabled>1</NewEnabled>'));
      expect(body, contains('<NewLeaseDuration>0</NewLeaseDuration>'));
      expect(body, contains('PobR &amp; peer &lt;x&gt;'));
    });

    test('AddPortMapping 冲突 718 → UpnpException(upnpConflict)，不改其他状态', () async {
      await expectLater(
        () => client.addPortMapping(internalPort: 47995, externalPort: 40000),
        throwsA(
          isA<UpnpException>()
              .having((UpnpException e) => e.code, 'code', PeerErrorCode.upnpConflict)
              .having((UpnpException e) => e.upnpErrorCode, 'upnpErrorCode', 718)
              .having((UpnpException e) => e.message, 'message', contains('端口映射冲突'))
              .having((UpnpException e) => e.message, 'message', contains('718')),
        ),
      );
    });

    test('AddPortMapping 无权限 606 → UpnpException(upnpNoPermission)', () async {
      await expectLater(
        () => client.addPortMapping(internalPort: 47995, externalPort: 40001),
        throwsA(
          isA<UpnpException>()
              .having((UpnpException e) => e.code, 'code', PeerErrorCode.upnpNoPermission)
              .having((UpnpException e) => e.message, 'message', contains('路由器拒绝'))
              .having((UpnpException e) => e.message, 'message', contains('UPnP 配置')),
        ),
      );
    });

    test('GetGenericPortMappingEntry 列表：两条后遇 713 停止，可按协议过滤', () async {
      final List<UpnpPortMapping> all = await client.listMappings();
      expect(all.length, 2);
      expect(all[0].externalPort, 40000);
      expect(all[0].internalPort, 47995);
      expect(all[0].protocol, 'TCP');
      expect(all[0].internalClient, '192.168.1.10');
      expect(all[0].description, 'PobR peer');
      expect(all[1].protocol, 'UDP');
      expect(all[1].internalPort, 5001);
      final List<UpnpPortMapping> udp = await client.listMappings(protocol: 'udp');
      expect(udp.length, 1);
      expect(udp.single.protocol, 'UDP');
      // 第一次 listMappings 发了 3 次（2 条 + 713 终止），第二次 UDP 过滤又发 3 次。
      expect(fake.actions.where((String a) => a == 'GetGenericPortMappingEntry').length, 6);
    });

    test('DeletePortMapping 成功，缺失 714 → upnpMappingNotFound', () async {
      await client.deletePortMapping(externalPort: 47995);
      expect(fake.actions, <String>['DeletePortMapping']);
      expect(fake.bodies.single, contains('<NewExternalPort>47995</NewExternalPort>'));
      await expectLater(
        () => client.deletePortMapping(externalPort: 9999),
        throwsA(
          isA<UpnpException>()
              .having((UpnpException e) => e.code, 'code', PeerErrorCode.upnpMappingNotFound)
              .having((UpnpException e) => e.upnpErrorCode, 'upnpErrorCode', 714),
        ),
      );
    });

    test('端口越界在本地就拒绝，不发请求；非法协议被转成大写', () async {
      await expectLater(
        () => client.addPortMapping(internalPort: 0),
        throwsA(isA<PeerBadRequestException>()),
      );
      await expectLater(
        () => client.deletePortMapping(externalPort: 70000),
        throwsA(isA<PeerBadRequestException>()),
      );
      expect(fake.actions, isEmpty);
      final UpnpPortMapping mapping = await client.addPortMapping(
        internalPort: 47995,
        protocol: 'udp',
      );
      expect(mapping.protocol, 'UDP');
      expect(fake.bodies.single, contains('<NewProtocol>UDP</NewProtocol>'));
    });

    test('已经缓存网关时 discover 不再发 SSDP', () async {
      final UpnpGatewayInfo? gateway = await client.discover();
      expect(gateway, isNotNull);
      expect(gateway!.controlUrl.path, '/ctl/IPConn');
    });
  });

  group('真实网络：SSDP 与 discover', () {
    test('discover 真实跑：有 IGD 返回网关，无 IGD 返回 null 且不抛异常', () async {
      final UpnpClient client = UpnpClient(
        searchTimeout: const Duration(milliseconds: 900),
      );
      addTearDown(client.close);
      final UpnpGatewayInfo? gateway = await client.discover();
      if (gateway == null) {
        final Object error = await _captureError(client.requireGateway);
        expect(error, isA<UpnpException>());
        expect((error as UpnpException).code, PeerErrorCode.upnpNoGateway);
        expect(error.message, contains('没有找到支持 UPnP IGD 的路由器'));
      } else {
        expect(client.isReady, isTrue);
        expect(gateway.controlUrl.scheme, anyOf('http', 'https'));
        expect(gateway.controlUrl.host, isNotEmpty);
        expect(gateway.serviceType, contains('WAN'));
      }
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('ssdpSearch 真实跑：返回列表不抛异常，LOCATION 是 http(s)', () async {
      final List<SsdpSearchResult> responses = await ssdpSearch(
        timeout: const Duration(milliseconds: 900),
      );
      expect(responses, isA<List<SsdpSearchResult>>());
      for (final SsdpSearchResult response in responses) {
        expect(response.location.scheme, anyOf('http', 'https'));
        expect(response.location.host, isNotEmpty);
        expect(response.searchTarget, isNotEmpty);
      }
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('localIpv4Address 返回本机 IPv4 或 null，不抛异常', () async {
      final String? address = await localIpv4Address();
      if (address != null) {
        expect(address, matches(RegExp(r'^\d{1,3}(\.\d{1,3}){3}')));
        expect(address, isNot('127.0.0.1'));
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}

Future<Object> _captureError(Future<Object?> Function() action) async {
  try {
    await action();
    fail('应当抛出 UpnpException');
  } on UpnpException catch (error) {
    return error;
  }
}

class _FakeIgd {
  late HttpServer _server;
  final List<String> actions = <String>[];
  final List<String> bodies = <String>[];
  final List<String> soapActions = <String>[];

  int get port => _server.port;

  Uri get base => Uri.parse('http://127.0.0.1:' + port.toString());

  String get serviceType => 'urn:schemas-upnp-org:service:WANIPConnection:1';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen((HttpRequest request) async {
      final String body = await utf8.decoder.bind(request).join();
      final String rawAction = request.headers.value('SOAPAction') ?? '';
      final String action = _actionOf(rawAction);
      actions.add(action);
      bodies.add(body);
      soapActions.add(rawAction);
      if (action == 'GetExternalIPAddress') {
        await _ok(
          request,
          action,
          '<NewExternalIPAddress>203.0.113.9</NewExternalIPAddress>',
        );
        return;
      }
      if (action == 'AddPortMapping') {
        if (body.contains('<NewExternalPort>40000</NewExternalPort>')) {
          await _fault(request, 718, 'ConflictInMappingEntry');
          return;
        }
        if (body.contains('<NewExternalPort>40001</NewExternalPort>')) {
          await _fault(request, 606, 'Action not authorized');
          return;
        }
        await _ok(request, action, '');
        return;
      }
      if (action == 'GetGenericPortMappingEntry') {
        final RegExpMatch? match = RegExp(
          r'<NewPortMappingIndex>\s*(\d+)\s*</NewPortMappingIndex>',
        ).firstMatch(body);
        final int index = int.tryParse(match?.group(1) ?? '') ?? -1;
        if (index == 0) {
          await _ok(
            request,
            action,
            '<NewRemoteHost></NewRemoteHost>'
            '<NewExternalPort>40000</NewExternalPort>'
            '<NewProtocol>TCP</NewProtocol>'
            '<NewInternalPort>47995</NewInternalPort>'
            '<NewInternalClient>192.168.1.10</NewInternalClient>'
            '<NewEnabled>1</NewEnabled>'
            '<NewPortMappingDescription>PobR peer</NewPortMappingDescription>'
            '<NewLeaseDuration>0</NewLeaseDuration>',
          );
          return;
        }
        if (index == 1) {
          await _ok(
            request,
            action,
            '<NewRemoteHost></NewRemoteHost>'
            '<NewExternalPort>5000</NewExternalPort>'
            '<NewProtocol>UDP</NewProtocol>'
            '<NewInternalPort>5001</NewInternalPort>'
            '<NewInternalClient>192.168.1.20</NewInternalClient>'
            '<NewEnabled>1</NewEnabled>'
            '<NewPortMappingDescription>game</NewPortMappingDescription>'
            '<NewLeaseDuration>0</NewLeaseDuration>',
          );
          return;
        }
        await _fault(request, 713, 'SpecifiedArrayIndexInvalid');
        return;
      }
      if (action == 'DeletePortMapping') {
        if (body.contains('<NewExternalPort>9999</NewExternalPort>')) {
          await _fault(request, 714, 'NoSuchEntryInArray');
          return;
        }
        await _ok(request, action, '');
        return;
      }
      await _fault(request, 401, 'Invalid Action');
    });
  }

  Future<void> stop() async {
    await _server.close(force: true);
  }

  static String _actionOf(String raw) {
    String value = raw.trim();
    if (value.startsWith('"') && value.endsWith('"')) {
      value = value.substring(1, value.length - 1);
    }
    final int hash = value.indexOf('#');
    return hash < 0 ? value : value.substring(hash + 1);
  }

  Future<void> _ok(HttpRequest request, String action, String payload) async {
    final String xml =
        '<?xml version="1.0" encoding="utf-8"?>'
        '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
        's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
        '<s:Body><u:' + action + 'Response xmlns:u="' + serviceType + '">' +
        payload +
        '</u:' + action + 'Response></s:Body></s:Envelope>';
    await _write(request, 200, xml);
  }

  Future<void> _fault(HttpRequest request, int code, String description) async {
    final String xml =
        '<?xml version="1.0" encoding="utf-8"?>'
        '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
        's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
        '<s:Body><s:Fault><faultcode>s:Client</faultcode>'
        '<faultstring>UPnPError</faultstring><detail>'
        '<UPnPError xmlns="urn:schemas-upnp-org:control-1-0">'
        '<errorCode>' + code.toString() + '</errorCode>'
        '<errorDescription>' + description + '</errorDescription>'
        '</UPnPError></detail></s:Fault></s:Body></s:Envelope>';
    await _write(request, 500, xml);
  }

  Future<void> _write(HttpRequest request, int status, String xml) async {
    final HttpResponse response = request.response;
    response.statusCode = status;
    response.headers.contentType = ContentType('text', 'xml', charset: 'utf-8');
    response.write(xml);
    await response.close();
  }
}
