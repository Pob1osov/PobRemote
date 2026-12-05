import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../pairing/pairing_models.dart';

/// Performs one GameStream HTTP GET against the host and returns the body.
///
/// The pairing handshake is a sequence of such requests; the first one may stay
/// open for several minutes while the host operator types the PIN we display,
/// so the timeout is generous.
typedef PairingHttpGet = Future<String> Function(String pathAndQuery);

/// HTTPS transport used for pairing and control traffic.
///
/// Sunshine uses a self signed certificate, exactly like NVIDIA's hosts, so the
/// certificate is accepted without validation. The channel is still encrypted;
/// authenticity comes from the pairing handshake that verifies the host
/// certificate signature.
class HttpPairingTransport {
  HttpPairingTransport({
    required this.host,
    this.port = 47984,
    this.connectTimeout = const Duration(seconds: 8),
    this.requestTimeout = const Duration(minutes: 6),
  });

  final String host;
  final int port;
  final Duration connectTimeout;
  final Duration requestTimeout;

  /// Base URL with IPv6 literals bracketed correctly.
  String get baseUrl {
    final needsBrackets = host.contains(':') && !host.startsWith('[');
    final hostPart = needsBrackets ? '[' + host + ']' : host;
    return 'https://' + hostPart + ':' + port.toString();
  }

  /// Execute [pathAndQuery] (already percent encoded) and return the body.
  Future<String> get(String pathAndQuery) async {
    final client = HttpClient()..connectionTimeout = connectTimeout;
    client.badCertificateCallback = (certificate, certHost, certPort) => true;
    try {
      final uri = Uri.parse(baseUrl + pathAndQuery);
      final request = await client.getUrl(uri).timeout(connectTimeout);
      request.headers.set(HttpHeaders.connectionHeader, 'close');
      final response = await request.close().timeout(requestTimeout);
      final body = await response.transform(utf8.decoder).join();
      return body;
    } on SocketException catch (error) {
      throw PairingException('无法连接到被控端 ' + baseUrl + '，请检查 IP、端口与防火墙。', cause: error);
    } on TimeoutException catch (error) {
      throw PairingException('连接被控端超时，请确认 Sunshine 正在运行。', cause: error);
    } finally {
      client.close(force: true);
    }
  }
}
