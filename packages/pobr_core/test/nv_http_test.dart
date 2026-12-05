import 'dart:io';

import 'package:pobr_core/pobr_core.dart';
import 'package:test/test.dart';

void main() {
  late HttpServer server;
  late ClientIdentity identity;
  late NvHttpClient client;
  final requests = <Uri>[];

  /// A fake Sunshine control plane; behaviours the tests need are keyed off
  /// the request itself so one handler covers every case.
  Future<void> respond(HttpRequest request) async {
    requests.add(request.uri);
    final path = request.uri.path;
    final query = request.uri.queryParameters;
    String body;
    var status = 200;
    switch (path) {
      case '/serverinfo':
        body = '<root status_code="200"><hostname>DESK</hostname>'
            '<appversion>7.1.431.-1</appversion>'
            '<uniqueid>SERVER-UID</uniqueid>'
            '<HttpsPort>47984</HttpsPort>'
            '<state>SUNSHINE_SERVER_FREE</state>'
            '<currentgame>0</currentgame>'
            '<LocalIP>192.168.1.9</LocalIP>'
            '<PairStatus>1</PairStatus></root>';
        break;
      case '/applist':
        body = '<root status_code="200">'
            '<App><IsHdrSupported>1</IsHdrSupported><AppTitle>Desktop</AppTitle><ID>1</ID></App>'
            '<App><IsHdrSupported>0</IsHdrSupported><AppTitle>Steam</AppTitle><ID>2</ID></App>'
            '</root>';
        break;
      case '/launch':
        if (query['appid'] == '999') {
          body = '<root status_code="200"><gamesession>1</gamesession></root>';
        } else if (query['appid'] == '404') {
          status = 400;
          body = '<root status_code="400" status_message="An app is already running on this host"/>';
        } else {
          body = '<root status_code="200"><gamesession>1</gamesession>'
              '<sessionUrl0>rtsp://192.168.1.9:48010</sessionUrl0></root>';
        }
        break;
      case '/cancel':
        body = '<root status_code="200"><cancel>1</cancel></root>';
        break;
      default:
        status = 404;
        body = '<root status_code="404" status_message="not found"/>';
    }
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.parse('text/xml');
    request.response.write(body);
    await request.response.close();
  }

  setUpAll(() async {
    identity = ClientIdentity.generate();
  });

  setUp(() async {
    requests.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(respond);
    client = NvHttpClient(
      host: '127.0.0.1',
      identity: identity,
      uniqueId: 'CLIENT-UID',
      httpsPort: server.port,
      // The fake host speaks plain HTTP; the certificate is still attached so
      // the same transport class is exercised.
      httpClient: PobHttpClient(host: '127.0.0.1', port: server.port, identity: identity),
    );
  });

  tearDown(() async => server.close(force: true));

  test('serverInfo parses host state', () async {
    final info = await client.serverInfo();
    expect(info.hostname, 'DESK');
    expect(info.uniqueId, 'SERVER-UID');
    expect(info.httpsPort, 47984);
    expect(info.currentGame, 0);
    expect(info.isBusy, isFalse);
    expect(info.pairStatus, '1');
    expect(requests.single.path, '/serverinfo');
  });

  test('appList parses every App element', () async {
    final apps = await client.appList();
    expect(apps.length, 2);
    expect(apps[0].id, 1);
    expect(apps[0].title, 'Desktop');
    expect(apps[0].isHdrSupported, isTrue);
    expect(apps[1].title, 'Steam');
    expect(apps[1].isHdrSupported, isFalse);
  });

  test('launch sends the required parameters and returns the session', () async {
    final session = await client.launch(1, width: 2560, height: 1440, fps: 120);
    expect(session.sessionUrl, 'rtsp://192.168.1.9:48010');
    expect(session.riKey.length, 16);
    final query = requests.single.queryParameters;
    expect(query['appid'], '1');
    expect(query['mode'], '2560x1440x120');
    expect(query['rikey']!.length, 32);
    expect(query['rikeyid'], session.riKeyId.toString());
    expect(query['localAudioPlayMode'], '0');
    expect(query['hdrMode'], '0');
    expect(query['uniqueid'], 'CLIENT-UID');
  });

  test('launch without a session url fails clearly', () async {
    await expectLater(
      client.launch(999),
      throwsA(isA<PairingException>().having((e) => e.message, 'message', contains('串流地址'))),
    );
  });

  test('host busy message is surfaced', () async {
    await expectLater(
      client.launch(404),
      throwsA(isA<PairingException>()
          .having((e) => e.message, 'message', contains('already running'))),
    );
  });

  test('quit calls cancel', () async {
    await client.quit();
    expect(requests.single.path, '/cancel');
    expect(requests.single.queryParameters['uniqueid'], 'CLIENT-UID');
  });
}
