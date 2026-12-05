import 'dart:convert';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';

import '../crypto/der.dart';
import '../crypto/pob_crypto.dart';
import '../http/gf_xml.dart';
import '../http/pairing_transport.dart';
import '../identity/client_identity.dart';
import 'pairing_models.dart';

/// Result of opening a pairing session, pairing id included because a conflict
/// on the host forces a retry with a new client identifier.
class _PairingSessionStart {
  _PairingSessionStart(this.uniqueId, this.server);
  final String uniqueId;
  final ServerCertificate server;
}

/// Client side of the Moonlight/Sunshine pairing handshake.
///
/// Implements the four phases Sunshine serves in `src/nvhttp.cpp`
/// (getservercert, clientchallenge, serverchallengeresp, clientpairingsecret)
/// plus the trailing `pairchallenge` request Moonlight sends to confirm.
///
/// Current Sunshine versions hold the `getservercert` response until the host
/// operator enters the 4 digit PIN in the web UI, so [pair] can block for
/// minutes inside the first request.
class GameStreamPairing {
  GameStreamPairing({
    required this.identity,
    required this.httpGet,
    this.deviceName = 'PobRemote',
    String? uniqueId,
    void Function(String message)? logger,
  })  : uniqueId = uniqueId ?? newUniqueId(),
        _log = logger;

  final ClientIdentity identity;
  final PairingHttpGet httpGet;
  final String deviceName;

  /// Client identifier persisted across sessions; the host keys pairing and
  /// authorization state by it.
  final String uniqueId;

  final void Function(String message)? _log;

  /// Generate a random UUID v4 in the upper case form Moonlight uses.
  static String newUniqueId() {
    final bytes = PobCrypto.randomBytes(16);
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = PobCrypto.toHex(bytes).toUpperCase();
    return hex.substring(0, 8) +
        '-' +
        hex.substring(8, 12) +
        '-' +
        hex.substring(12, 16) +
        '-' +
        hex.substring(16, 20) +
        '-' +
        hex.substring(20);
  }

  /// Run the handshake with a fresh PIN.
  ///
  /// [pin] must be the four digits shown to the user; the host operator types
  /// the same digits into the Sunshine web UI.
  Future<PairingResult> pair({
    required String pin,
    void Function(PairingStage stage)? onStage,
    String? uniqueIdOverride,
  }) async {
    if (!RegExp(r'^[0-9]{4}$').hasMatch(pin)) {
      throw PairingException('PIN 必须是 4 位数字。', stage: PairingStage.requestCertificate);
    }
    final salt = PobCrypto.randomBytes(16);
    final aesKey = PobCrypto.genAesKey(salt, pin);

    final session = await _openSession(uniqueIdOverride ?? uniqueId, salt, pin, onStage);
    final activeUniqueId = session.uniqueId;
    final serverCert = session.server.info;

    // Phase 2: prove knowledge of the PIN by encrypting our challenge.
    onStage?.call(PairingStage.clientChallenge);
    final clientChallenge = PobCrypto.randomBytes(16);
    final encryptedChallenge = PobCrypto.aesEcbEncrypt(aesKey, clientChallenge);
    final challengeXml = await _request(
      activeUniqueId,
      'phrase=clientchallenge&clientchallenge=' + PobCrypto.toHex(encryptedChallenge),
      PairingStage.clientChallenge,
    );
    final challengeResponseHex = GfXml.tag(challengeXml, 'challengeresponse');
    if (challengeResponseHex == null || challengeResponseHex.isEmpty) {
      throw PairingException(
        GfXml.statusMessage(challengeXml) ?? '被控端未返回质询响应。',
        stage: PairingStage.clientChallenge,
        statusCode: GfXml.statusCode(challengeXml),
      );
    }
    final decrypted = PobCrypto.aesEcbDecrypt(aesKey, PobCrypto.fromHex(challengeResponseHex));
    if (decrypted.length < 48) {
      throw PairingException('质询响应长度异常，PIN 可能不正确。', stage: PairingStage.clientChallenge, pinMismatch: true);
    }
    final serverResponse = decrypted.sublist(0, 32);
    final serverChallenge = decrypted.sublist(32, 48);

    // Phase 3: answer the server challenge with a hash chained to our secret.
    onStage?.call(PairingStage.serverChallengeResponse);
    final clientSecret = PobCrypto.randomBytes(16);
    final clientHash = PobCrypto.sha256(PobCrypto.concat([
      serverChallenge,
      identity.certificateSignature,
      clientSecret,
    ]));
    final keyXml = await _request(
      activeUniqueId,
      'phrase=serverchallengeresp&serverchallengeresp=' + PobCrypto.toHex(PobCrypto.aesEcbEncrypt(aesKey, clientHash)),
      PairingStage.serverChallengeResponse,
    );
    final pairingSecretHex = GfXml.tag(keyXml, 'pairingsecret');
    if (pairingSecretHex == null || pairingSecretHex.isEmpty) {
      throw PairingException(
        GfXml.statusMessage(keyXml) ?? '被控端未返回配对密钥。',
        stage: PairingStage.serverChallengeResponse,
        statusCode: GfXml.statusCode(keyXml),
      );
    }
    final pairingSecret = PobCrypto.fromHex(pairingSecretHex);
    if (pairingSecret.length <= 16) {
      throw PairingException('配对密钥长度异常。', stage: PairingStage.serverChallengeResponse);
    }
    final serverSecret = pairingSecret.sublist(0, 16);
    final serverSecretSignature = pairingSecret.sublist(16);

    final signatureOk = CryptoUtils.rsaVerify(serverCert.publicKey, serverSecret, serverSecretSignature);
    if (!signatureOk) {
      throw PairingException('被控端证书签名校验失败，连接可能被劫持。', stage: PairingStage.serverChallengeResponse);
    }

    final expectedResponse = PobCrypto.sha256(PobCrypto.concat([
      clientChallenge,
      serverCert.signature,
      serverSecret,
    ]));
    if (!PobCrypto.constantTimeEquals(expectedResponse, serverResponse)) {
      throw PairingException('PIN 码不正确，请在被控端重新输入上方显示的 PIN。', stage: PairingStage.serverChallengeResponse, pinMismatch: true);
    }

    // Phase 4: hand our secret and its signature to the host.
    onStage?.call(PairingStage.clientPairingSecret);
    final clientSecretBlob = PobCrypto.concat([
      clientSecret,
      identity.signSha256(clientSecret),
    ]);
    final finalXml = await _request(
      activeUniqueId,
      'phrase=clientpairingsecret&clientpairingsecret=' + PobCrypto.toHex(clientSecretBlob),
      PairingStage.clientPairingSecret,
    );
    if (GfXml.tag(finalXml, 'paired') != '1') {
      final message = GfXml.statusMessage(finalXml) ?? '被控端拒绝了配对请求。';
      throw PairingException(message, stage: PairingStage.clientPairingSecret, statusCode: GfXml.statusCode(finalXml));
    }

    // Moonlight sends this trailing request; Sunshine answers paired=1 so the
    // host UI switches the client to paired.
    onStage?.call(PairingStage.finalize);
    await _request(activeUniqueId, 'phrase=pairchallenge', PairingStage.finalize);

    onStage?.call(PairingStage.completed);
    return PairingResult(
      server: session.server,
      uniqueId: activeUniqueId,
      deviceName: deviceName,
      pin: pin,
    );
  }

  /// Open the pairing session, regenerating our identifier if the host still
  /// holds an abandoned handshake for it (status 409).
  Future<_PairingSessionStart> _openSession(
    String initialUniqueId,
    Uint8List salt,
    String pin,
    void Function(PairingStage stage)? onStage,
  ) async {
    var activeUniqueId = initialUniqueId;
    for (var attempt = 0;; attempt++) {
      try {
        final server = await _requestServerCertificate(activeUniqueId, salt, pin, onStage);
        return _PairingSessionStart(activeUniqueId, server);
      } on PairingException catch (error) {
        if (error.statusCode == 409 && attempt < 3) {
          _log?.call('被控端仍保留旧配对会话，改用新的客户端标识重试。');
          activeUniqueId = newUniqueId();
          continue;
        }
        rethrow;
      }
    }
  }

  Future<ServerCertificate> _requestServerCertificate(
    String activeUniqueId,
    Uint8List salt,
    String pin,
    void Function(PairingStage stage)? onStage,
  ) async {
    onStage?.call(PairingStage.requestCertificate);
    final query = 'phrase=getservercert' +
        '&salt=' + PobCrypto.toHex(salt) +
        '&clientcert=' + PobCrypto.toHex(identity.certificatePemBytes);
    final xml = await _request(activeUniqueId, query, PairingStage.requestCertificate);
    final status = GfXml.statusCode(xml);
    if (GfXml.tag(xml, 'paired') != '1') {
      final message = GfXml.statusMessage(xml) ?? '';
      throw PairingException(
        message.isEmpty ? '被控端没有进入配对状态，请在 Sunshine 网页中批准配对并输入显示的 PIN。' : message,
        stage: PairingStage.requestCertificate,
        statusCode: status,
      );
    }
    final plaincert = GfXml.tag(xml, 'plaincert');
    if (plaincert == null || plaincert.isEmpty) {
      throw PairingException('被控端未返回证书。', stage: PairingStage.requestCertificate, statusCode: status);
    }
    final pem = utf8.decode(PobCrypto.fromHex(plaincert));
    return ServerCertificate(pem, CertificateInfo.fromPem(pem));
  }

  Future<String> _request(String activeUniqueId, String query, PairingStage stage) async {
    final path = '/pair?uniqueid=' +
        Uri.encodeComponent(activeUniqueId) +
        '&devicename=' +
        Uri.encodeComponent(deviceName) +
        '&' +
        query;
    _log?.call('GET ' + path);
    try {
      final body = await httpGet(path);
      if (body.trim().isEmpty) {
        throw PairingException('被控端返回了空响应。', stage: stage);
      }
      return body;
    } on PairingException {
      rethrow;
    } catch (error) {
      throw PairingException('与被控端通信失败：' + error.toString(), stage: stage, cause: error);
    }
  }
}
