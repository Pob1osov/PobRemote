import 'dart:convert';
import 'dart:io';

import 'package:pobr_core/pobr_core.dart';

/// End-to-end check against a real Sunshine host:
///   1. pair over HTTP 47989 with a PIN (argv, default 5338)
///   2. serverinfo / applist over HTTPS 47984 with our certificate
///   3. launch the requested app and print the RTSP session URL
///
/// Usage: dart run tool/live_e2e.dart <host> [pin] [appId] [width] [height] [fps]
Future<void> main(List<String> argv) async {
  final host = argv.isNotEmpty ? argv[0] : '127.0.0.1';
  final pin = argv.length > 1 ? argv[1] : '5338';
  final appIdArg = argv.length > 2 ? argv[2] : '1';
  final width = argv.length > 3 ? int.parse(argv[3]) : 1920;
  final height = argv.length > 4 ? int.parse(argv[4]) : 1080;
  final fps = argv.length > 5 ? int.parse(argv[5]) : 60;
  const identityPath = 'E:/POBR/_e2e/client_identity.json';

  final identityFile = File(identityPath);
  late ClientIdentity identity;
  String? storedUniqueId;
  if (identityFile.existsSync()) {
    final map = jsonDecode(identityFile.readAsStringSync()) as Map<String, dynamic>;
    identity = ClientIdentity.fromPems(
      certificatePem: map['cert'] as String,
      privateKeyPem: map['key'] as String,
    );
    storedUniqueId = map['uniqueId'] as String?;
    stdout.writeln('identity: loaded / key matches cert = ' +
        identity.verifyOwnCertificate().toString());
  } else {
    identity = ClientIdentity.generate();
    identityFile.parent.createSync(recursive: true);
    identityFile.writeAsStringSync(jsonEncode({
      'cert': identity.certificatePem,
      'key': identity.privateKeyPem,
    }));
    stdout.writeln('identity: generated and saved');
  }

  final uniqueId = storedUniqueId ?? GameStreamPairing.newUniqueId();
  stdout.writeln('client uniqueId: ' + uniqueId);

  // 真实客户端只配对一次：若本机证书已被被控端接受，就直接复用，避免重复配对。
  // Sunshine 会把每次配对都追加一条设备记录，同一证书出现两条时反而拒绝授权。
  NvHttpClient? authorized;
  try {
    final probe = NvHttpClient(host: host, identity: identity, uniqueId: uniqueId);
    final info0 = await probe.serverInfo();
    authorized = probe;
    stdout.writeln('already paired: hostname=' + info0.hostname + ' (skip pairing)');
  } catch (error) {
    stdout.writeln('not authorized yet: ' + error.toString().split('\n').first);
  }

  if (authorized == null) {
    final pairingTransport = PobHttpClient.pairing(host);
    final pairing = GameStreamPairing(
      identity: identity,
      httpGet: pairingTransport.getBody,
      uniqueId: uniqueId,
      logger: (message) => stdout.writeln('  [pair] ' + message),
    );

    final PairingResult result;
    try {
      result = await pairing.pair(
        pin: pin,
        onStage: (stage) => stdout.writeln('pair stage: ' + stage.name),
      );
    } on PairingException catch (error) {
      stderr.writeln('PAIRING FAILED: ' + error.toString());
      exitCode = 2;
      return;
    }
    stdout.writeln('paired: uniqueId=' +
        result.uniqueId +
        ' hostCertSig=' +
        result.server.info.signature.length.toString() +
        ' bytes');

    identityFile.writeAsStringSync(jsonEncode({
      'cert': identity.certificatePem,
      'key': identity.privateKeyPem,
      'uniqueId': result.uniqueId,
    }));

    authorized = NvHttpClient(
      host: host,
      identity: identity,
      uniqueId: result.uniqueId,
    );
  }

  final client = authorized;

  final info = await client.serverInfo();
  stdout.writeln('server: hostname=' +
      info.hostname +
      ' appVersion=' +
      info.appVersion +
      ' state=' +
      info.state +
      ' pairStatus=' +
      info.pairStatus.toString() +
      ' httpsPort=' +
      info.httpsPort.toString() +
      ' codecMask=0x' +
      info.serverCodecModeSupport.toRadixString(16));

  final apps = await client.appList();
  for (final app in apps) {
    stdout.writeln('app: id=' +
        app.id.toString() +
        ' title=' +
        Uri.decodeFull(app.title) +
        ' hdr=' +
        app.isHdrSupported.toString());
  }

  var appId = int.tryParse(appIdArg) ?? 1;
  if (!apps.any((app) => app.id == appId)) {
    appId = apps.isNotEmpty ? apps.first.id : 1;
  }
  // Drop any session left over from an earlier run so /launch does not 400.
  try {
    await client.quit();
  } catch (_) {
    // No session running: nothing to cancel.
  }

  final session = await client.launch(
    appId,
    width: width,
    height: height,
    fps: fps,
  );
  stdout.writeln('LAUNCHED appId=' + appId.toString());
  stdout.writeln('  ' + session.sessionUrl);
  stdout.writeln('  riKey=' +
      session.riKey.map((b) => b.toRadixString(16).padLeft(2, '0')).join() +
      ' riKeyId=' +
      session.riKeyId.toString());
  String hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  // Session descriptor consumed by the native probe (pobr_probe).
  final sessionFile = File('E:/POBR/_e2e/session.txt');
  sessionFile.parent.createSync(recursive: true);
  sessionFile.writeAsStringSync(<String>[
    'host=' + host,
    'rtsp=' + session.sessionUrl,
    'appVersion=' + info.appVersion,
    'codecMask=0x' + info.serverCodecModeSupport.toRadixString(16),
    'width=' + width.toString(),
    'height=' + height.toString(),
    'fps=' + fps.toString(),
    'bitrateKbps=20000',
    'videoFormat=0x1',
    'rikey=' + hex(session.riKey),
    'rikeyiv=' + hex(session.riKeyIv),
    '',
  ].join('\n'));
  stdout.writeln('PROBE_ARGS=' + sessionFile.path + ' E:/POBR/_e2e/frames 30');
}
