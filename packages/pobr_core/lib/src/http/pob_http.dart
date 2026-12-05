import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../identity/client_identity.dart';
import '../pairing/pairing_models.dart';

/// One HTTP response from a GameStream host.
class PobHttpResponse {
  PobHttpResponse(this.statusCode, this.body);

  final int statusCode;
  final String body;

  bool get isOk => statusCode >= 200 && statusCode < 300;
}

/// HTTP(S) transport for GameStream hosts.
///
/// Pairing runs over plain HTTP (port 47989): Sunshine's HTTPS listener answers
/// 401 "The client is not authorized" for any certificate it has not approved
/// yet, so the handshake that creates that approval cannot happen there. Once
/// the client is paired, control endpoints use HTTPS (port 47984) and present
/// our client certificate.
class PobHttpClient {
  PobHttpClient({
    required this.host,
    required this.port,
    this.scheme = 'http',
    this.identity,
    this.connectTimeout = const Duration(seconds: 8),
    this.requestTimeout = const Duration(minutes: 6),
  });

  /// Plain HTTP client for the pairing endpoints.
  factory PobHttpClient.pairing(String host, {int port = 47989}) =>
      PobHttpClient(host: host, port: port);

  /// HTTPS client for the control endpoints, authenticated by certificate.
  factory PobHttpClient.control(
    String host,
    ClientIdentity identity, {
    int port = 47984,
  }) =>
      PobHttpClient(host: host, port: port, scheme: 'https', identity: identity);

  final String host;
  final int port;
  final String scheme;

  /// Client certificate presented on HTTPS calls; null for pairing.
  final ClientIdentity? identity;

  final Duration connectTimeout;
  final Duration requestTimeout;

  /// Base URL, with IPv6 literals bracketed correctly.
  String get baseUrl {
    final needsBrackets = host.contains(':') && !host.startsWith('[');
    final hostPart = needsBrackets ? '[' + host + ']' : host;
    return scheme + '://' + hostPart + ':' + port.toString();
  }

  HttpClient _newClient() {
    final identity = this.identity;
    if (identity == null) {
      final client = HttpClient()..connectionTimeout = connectTimeout;
      client.badCertificateCallback = (certificate, certHost, certPort) => true;
      return client;
    }
    final context = SecurityContext(withTrustedRoots: false);
    context.useCertificateChainBytes(identity.certificatePemBytes);
    context.usePrivateKeyBytes(utf8.encode(identity.privateKeyPem));
    final client = HttpClient(context: context)
      ..connectionTimeout = connectTimeout;
    // Sunshine self signs its certificate; authenticity comes from the pairing
    // handshake, which verifies the host signature.
    client.badCertificateCallback = (certificate, certHost, certPort) => true;
    return client;
  }

  /// Execute the path and query and return the response.
  Future<PobHttpResponse> get(String pathAndQuery) async {
    final client = _newClient();
    try {
      final uri = Uri.parse(baseUrl + pathAndQuery);
      final request = await client.getUrl(uri).timeout(connectTimeout);
      request.headers.set(HttpHeaders.connectionHeader, 'close');
      final response = await request.close().timeout(requestTimeout);
      final body = await response.transform(utf8.decoder).join();
      return PobHttpResponse(response.statusCode, body);
    } on SocketException catch (error) {
      throw PairingException(
        '无法连接到 ' + baseUrl + '，请检查 IP、端口与防火墙设置。',
        cause: error,
      );
    } on TimeoutException catch (error) {
      throw PairingException('与 ' + baseUrl + ' 通信超时。', cause: error);
    } on HandshakeException catch (error) {
      throw PairingException(
        '与 ' + baseUrl + ' 的加密握手失败：' + error.message,
        cause: error,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Execute the path and query and return the body text.
  Future<String> getBody(String pathAndQuery) async =>
      (await get(pathAndQuery)).body;

  /// Build an a=1&b=2 query string from ordered values.
  static String query(Map<String, String> parameters) {
    final buffer = StringBuffer();
    parameters.forEach((key, value) {
      if (buffer.isNotEmpty) {
        buffer.write('&');
      }
      buffer.write(Uri.encodeQueryComponent(key));
      buffer.write('=');
      buffer.write(Uri.encodeQueryComponent(value));
    });
    return buffer.toString();
  }
}
