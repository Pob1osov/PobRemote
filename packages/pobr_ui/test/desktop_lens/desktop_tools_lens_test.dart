import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_peer/pobr_peer.dart' as peer;
import 'package:pobr_ui/src/desktop/desktop_file_transfer_page.dart';
import 'package:pobr_ui/src/desktop/desktop_port_mapping_page.dart';
import 'package:pobr_ui/src/desktop/desktop_terminal_page.dart';
import 'package:pobr_ui/src/desktop/peer_connection.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';

import '_support.dart';

/// 不碰真实网络的 UPnP 客户端：discover 直接返回假网关。
class _FakeUpnp extends peer.UpnpClient {
  _FakeUpnp({this.fail = false});

  final bool fail;

  static final peer.UpnpGatewayInfo _gateway = peer.UpnpGatewayInfo(
    descriptionUrl: Uri.parse('http://192.168.1.1:5000/rootDesc.xml'),
    controlUrl: Uri.parse('http://192.168.1.1:5000/ctl/IPConn'),
    serviceType: 'urn:schemas-upnp-org:service:WANIPConnection:1',
    friendlyName: '测试网关',
    localAddress: '192.168.1.10',
  );

  static const peer.UpnpPortMapping _mapping = peer.UpnpPortMapping(
    externalPort: 47995,
    internalPort: 47995,
    protocol: 'TCP',
    internalClient: '192.168.1.10',
    description: 'PobR peer',
  );

  @override
  Future<peer.UpnpGatewayInfo?> discover({Duration? timeout}) async {
    if (fail) {
      throw StateError('no upnp gateway');
    }
    return _gateway;
  }

  @override
  Future<String> getExternalIp() async => '203.0.113.7';

  @override
  Future<List<peer.UpnpPortMapping>> listMappings({
    int start = 0,
    int limit = 32,
    String? protocol,
  }) async {
    return <peer.UpnpPortMapping>[_mapping];
  }

  @override
  Future<peer.UpnpPortMapping> addPortMapping({
    required int internalPort,
    int? externalPort,
    String protocol = 'TCP',
    String description = 'PobR peer',
    int leaseDuration = 0,
    String? internalClient,
  }) async {
    return peer.UpnpPortMapping(
      externalPort: externalPort ?? internalPort,
      internalPort: internalPort,
      protocol: protocol,
      internalClient: '192.168.1.10',
      description: description,
    );
  }

  @override
  Future<void> deletePortMapping({
    required int externalPort,
    String protocol = 'TCP',
  }) async {}
}

void main() {
  setUp(() {
    PeerConnectionController.shared.disconnect();
  });

  testWidgets('终端页：连接卡是 LensPanel，动作键全是 LensButton，字体走 mono', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) => const PobrTerminalPage(),
    );

    expect(find.text('终端'), findsOneWidget);
    expect(find.text('被控端终端'), findsOneWidget);
    expect(find.byType(LensPanel), findsWidgets);
    expect(find.widgetWithText(LensButton, '打开终端'), findsOneWidget);
    expect(find.widgetWithText(LensButton, '关闭会话'), findsOneWidget);
    expect(find.widgetWithText(LensButton, '发送'), findsOneWidget);
    expect(find.text('连接后终端输出会显示在这里。'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('terminal-command')),
      findsOneWidget,
    );
    expectNoLayoutError(tester);
  });

  testWidgets('文件传输页：两张玻璃面板 + 发送 / 取消是 LensButton', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) => const PobrFileTransferPage(),
    );

    expect(find.text('文件传输'), findsOneWidget);
    expect(find.text('本机文件'), findsWidgets);
    expect(find.text('被控端目录'), findsWidgets);
    expect(find.byType(LensPanel), findsWidgets);
    expect(find.widgetWithText(LensButton, '发送到被控端'), findsOneWidget);
    expect(find.widgetWithText(LensButton, '取消传输'), findsOneWidget);
    expect(find.text('连接被控端后，这里会列出它的共享目录。'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('transfer-local-path')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('transfer-remote-path')),
      findsOneWidget,
    );
    expectNoLayoutError(tester);
  });

  testWidgets('文件传输页深色：深色玻璃与输入区无溢出', (WidgetTester tester) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      brightness: Brightness.dark,
      build: (DesktopHarness harness) => const PobrFileTransferPage(),
    );

    expect(find.byType(LensPanel), findsWidgets);
    expect(find.text('上传填本机文件路径；下载保存到下面这个目录。'), findsOneWidget);
    expectNoLayoutError(tester);
  });

  testWidgets('端口映射：网关卡与映射列表是 LensPanel，删除是 LensIconButton', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) =>
          PobrPortMappingPage(client: _FakeUpnp()),
    );
    await waitForIo(tester);

    expect(find.text('端口映射'), findsOneWidget);
    expect(find.text('测试网关'), findsOneWidget);
    expect(find.textContaining('203.0.113.7'), findsOneWidget);
    expect(find.byType(LensPanel), findsWidgets);
    expect(find.widgetWithText(LensButton, '新增映射'), findsOneWidget);
    expect(find.text('当前映射'), findsOneWidget);
    // subtitle = 描述 · 内网客户端；假数据描述为 'PobR peer'。
    expect(find.textContaining('PobR peer · 192.168.1.10'), findsOneWidget);
    expect(find.byType(LensIconButton), findsWidgets);
    expectNoLayoutError(tester);
  });

  testWidgets('端口映射失败：错误走 LensNotification，网关提示保持原文', (
    WidgetTester tester,
  ) async {
    await loadCjkFont();
    await pumpDesktopPage(
      tester,
      build: (DesktopHarness harness) =>
          PobrPortMappingPage(client: _FakeUpnp(fail: true)),
    );
    await waitForIo(tester);

    expect(find.byType(LensNotification), findsWidgets);
    expect(find.text('端口映射操作失败'), findsOneWidget);
    expect(find.text('尚未发现 UPnP 网关'), findsOneWidget);
    expectNoLayoutError(tester);
  });
}