import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pobr_core/pobr_core.dart';

/// 造一条真实的「待批准配对请求」，用来验证被控端 App 里的 PIN 输入区。
///
/// Sunshine 在非 PIN_STDIN 模式下会把 getservercert 请求挂起，直到有人在网页门户
/// （或 PobR 的 PIN 审批区）输入 PIN，因此这个进程会一直停在 getservercert 阶段，
/// 直到被批准或超时。
///
/// 用法：dart run tool/pair_request.dart <host> <port> <pin> [timeoutSeconds]
Future<void> main(List<String> argv) async {
  final String host = argv.isNotEmpty ? argv[0] : '127.0.0.1';
  final int port = argv.length > 1 ? int.parse(argv[1]) : 47989;
  final String pin = argv.length > 2 ? argv[2] : '4321';
  final int timeoutSeconds = argv.length > 3 ? int.parse(argv[3]) : 600;

  final ClientIdentity identity = ClientIdentity.generate();
  final PobHttpClient transport = PobHttpClient.pairing(host, port: port);
  final String uniqueId = GameStreamPairing.newUniqueId();
  final GameStreamPairing pairing = GameStreamPairing(
    identity: identity,
    httpGet: transport.getBody,
    uniqueId: uniqueId,
    logger: (String message) => stdout.writeln('[pair] ' + message),
  );
  stdout.writeln('REQUEST_STARTED host=' +
      host +
      ' port=' +
      port.toString() +
      ' pin=' +
      pin +
      ' uniqueId=' +
      uniqueId);

  final String identityPath =
      'E:/POBR/_e2e/ui_v111/pair_request_identity.json';
  try {
    final PairingResult result = await pairing
        .pair(
          pin: pin,
          onStage: (PairingStage stage) =>
              stdout.writeln('stage: ' + stage.name),
        )
        .timeout(Duration(seconds: timeoutSeconds));
    stdout.writeln('PAIRED_OK uniqueId=' + result.uniqueId);
    final File file = File(identityPath);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode(<String, String>{
      'cert': identity.certificatePem,
      'key': identity.privateKeyPem,
      'uniqueId': result.uniqueId,
    }));
    stdout.writeln('IDENTITY_SAVED ' + identityPath);
  } on TimeoutException {
    stderr.writeln('PAIRING_TIMEOUT after ' + timeoutSeconds.toString() + 's');
    exitCode = 3;
  } catch (error) {
    stderr.writeln('PAIRING_FAILED: ' + error.toString());
    exitCode = 2;
  }
}
