import 'dart:convert';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';
import 'package:pobr_core/pobr_core.dart';
import 'package:test/test.dart';

/// In-process stand-in for Sunshine's pairing endpoints.
///
/// Mirrors src/nvhttp.cpp: getservercert derives the AES key from
/// SHA256(salt || pin), clientchallenge returns
/// AES( SHA256(clientChallenge || hostCertSignature || hostSecret) ||
///      hostChallenge ), and clientpairingsecret only succeeds when our hash
/// chain and certificate signature verify.
class FakeSunshine {
  FakeSunshine({required this.pin, required this.host});

  final String pin;
  final ClientIdentity host;
  final Map<String, _Session> _sessions = {};

  _Session _session(String uniqueId) => _sessions.putIfAbsent(uniqueId, () => _Session());

  String handle(String pathAndQuery) {
    final uri = Uri.parse('https://host' + pathAndQuery);
    final query = uri.queryParameters;
    final uniqueId = query['uniqueid'] ?? '';
    final phrase = query['phrase'] ?? '';
    final session = _session(uniqueId);
    switch (phrase) {
      case 'getservercert':
        return _getServerCert(session, query);
      case 'clientchallenge':
        return _clientChallenge(session, query);
      case 'serverchallengeresp':
        return _serverChallengeResponse(session, query);
      case 'clientpairingsecret':
        return _clientPairingSecret(session, query, uniqueId);
      case 'pairchallenge':
        return '<root status_code="200"><paired>1</paired></root>';
      default:
        return '<root status_code="400"><paired>0</paired></root>';
    }
  }

  String _getServerCert(_Session session, Map<String, String> query) {
    final salt = query['salt'] ?? '';
    final clientCert = query['clientcert'] ?? '';
    if (salt.length < 32 || clientCert.isEmpty) {
      return '<root status_code="400"><paired>0</paired></root>';
    }
    session.key = PobCrypto.genAesKey(PobCrypto.fromHex(salt.substring(0, 32)), pin);
    session.clientCert = CertificateInfo.fromPem(utf8.decode(PobCrypto.fromHex(clientCert)));
    session.phase = 'getservercert';
    final plaincert = PobCrypto.toHex(utf8.encode(host.certificatePem));
    return '<root status_code="200"><paired>1</paired><plaincert>' +
        plaincert +
        '</plaincert></root>';
  }

  String _clientChallenge(_Session session, Map<String, String> query) {
    final key = session.key;
    if (key == null || session.phase != 'getservercert') {
      return '<root status_code="400"><paired>0</paired><status_message>Out of order call to clientchallenge</status_message></root>';
    }
    final decrypted = PobCrypto.aesEcbDecrypt(key, PobCrypto.fromHex(query['clientchallenge'] ?? ''));
    final serverSecret = PobCrypto.randomBytes(16);
    final serverChallenge = PobCrypto.randomBytes(16);
    final hash = PobCrypto.sha256(PobCrypto.concat([decrypted, host.certificateSignature, serverSecret]));
    final response = PobCrypto.aesEcbEncrypt(key, PobCrypto.concat([hash, serverChallenge]));
    session
      ..serverSecret = serverSecret
      ..serverChallenge = serverChallenge
      ..phase = 'clientchallenge';
    return '<root status_code="200"><paired>1</paired><challengeresponse>' +
        PobCrypto.toHex(response) +
        '</challengeresponse></root>';
  }

  String _serverChallengeResponse(_Session session, Map<String, String> query) {
    final key = session.key;
    final serverSecret = session.serverSecret;
    if (key == null || serverSecret == null || session.phase != 'clientchallenge') {
      return '<root status_code="400"><paired>0</paired></root>';
    }
    session
      ..clientHash = PobCrypto.aesEcbDecrypt(key, PobCrypto.fromHex(query['serverchallengeresp'] ?? ''))
      ..phase = 'serverchallengeresp';
    final blob = PobCrypto.concat([serverSecret, host.signSha256(serverSecret)]);
    return '<root status_code="200"><paired>1</paired><pairingsecret>' +
        PobCrypto.toHex(blob) +
        '</pairingsecret></root>';
  }

  String _clientPairingSecret(_Session session, Map<String, String> query, String uniqueId) {
    final clientCert = session.clientCert;
    final serverChallenge = session.serverChallenge;
    final clientHash = session.clientHash;
    if (clientCert == null || serverChallenge == null || clientHash == null || session.phase != 'serverchallengeresp') {
      return '<root status_code="400"><paired>0</paired></root>';
    }
    final blob = PobCrypto.fromHex(query['clientpairingsecret'] ?? '');
    if (blob.length <= 16) {
      return '<root status_code="400"><paired>0</paired><status_message>Client pairing secret too short</status_message></root>';
    }
    final secret = Uint8List.sublistView(blob, 0, 16);
    final signature = Uint8List.sublistView(blob, 16);
    final expected = PobCrypto.sha256(PobCrypto.concat([serverChallenge, clientCert.signature, secret]));
    final hashOk = PobCrypto.constantTimeEquals(expected, clientHash);
    final signOk = CryptoUtils.rsaVerify(clientCert.publicKey, secret, signature);
    if (!hashOk || !signOk) {
      return '<root status_code="400"><paired>0</paired><status_message>Invalid pairing secret</status_message></root>';
    }
    pairedClients.add(uniqueId);
    session.phase = 'paired';
    return '<root status_code="200"><paired>1</paired></root>';
  }

  final List<String> pairedClients = [];
}

class _Session {
  Uint8List? key;
  Uint8List? serverSecret;
  Uint8List? serverChallenge;
  Uint8List? clientHash;
  CertificateInfo? clientCert;
  String phase = 'none';
}

void main() {
  group('PobCrypto', () {
    test('AES-128 ECB matches FIPS-197 vector', () {
      final key = PobCrypto.fromHex('000102030405060708090a0b0c0d0e0f');
      final plain = PobCrypto.fromHex('00112233445566778899aabbccddeeff');
      final cipher = PobCrypto.aesEcbEncrypt(key, plain);
      expect(PobCrypto.toHex(cipher), '69c4e0d86a7b0430d8cdb78070b4c55a');
      expect(PobCrypto.toHex(PobCrypto.aesEcbDecrypt(key, cipher)), PobCrypto.toHex(plain));
    });

    test('genAesKey hashes salt then PIN and truncates to 16 bytes', () {
      final salt = PobCrypto.fromHex('000102030405060708090a0b0c0d0e0f');
      final key = PobCrypto.genAesKey(salt, '5338');
      expect(key.length, 16);
      final expected = PobCrypto.sha256(PobCrypto.concat([salt, utf8.encode('5338')])).sublist(0, 16);
      expect(PobCrypto.toHex(key), PobCrypto.toHex(expected));
      expect(PobCrypto.toHex(PobCrypto.genAesKey(salt, '5339')), isNot(PobCrypto.toHex(key)));
    });

    test('constant time equality detects single bit differences', () {
      final a = PobCrypto.fromHex('00' * 32);
      final b = PobCrypto.fromHex('00' * 31 + '01');
      expect(PobCrypto.constantTimeEquals(a, a), isTrue);
      expect(PobCrypto.constantTimeEquals(a, b), isFalse);
      expect(PobCrypto.constantTimeEquals(a, Uint8List(31)), isFalse);
    });
  });

  group('X.509 extraction', () {
    late ClientIdentity identity;

    setUpAll(() {
      identity = ClientIdentity.generate(commonName: 'PobRemote Test Client');
    });

    test('self signed certificate verifies and exposes a 256 byte signature', () {
      expect(identity.verifyOwnCertificate(), isTrue);
      expect(identity.certificateSignature.length, 256);
      expect(identity.certificate.publicKey.modulus!.bitLength, 2048);
      expect(identity.certificatePem.contains('BEGIN CERTIFICATE'), isTrue);
    });

    test('PEM and DER views of the same certificate agree', () {
      final fromDer = CertificateInfo.fromDer(pemToDer(identity.certificatePem));
      expect(PobCrypto.toHex(fromDer.signature), PobCrypto.toHex(identity.certificateSignature));
      expect(PobCrypto.toHex(fromDer.tbs), PobCrypto.toHex(identity.certificate.tbs));
    });

    test('identity survives a PEM round trip', () {
      final restored = ClientIdentity.fromPems(
        privateKeyPem: identity.privateKeyPem,
        certificatePem: identity.certificatePem,
      );
      final signature = restored.signSha256(utf8.encode('hello'));
      expect(CryptoUtils.rsaVerify(restored.certificate.publicKey, utf8.encode('hello'), signature), isTrue);
    });
  });

  group('GameStreamPairing', () {
    late ClientIdentity client;
    late ClientIdentity host;

    setUpAll(() {
      client = ClientIdentity.generate(commonName: 'PobRemote Pairing Client');
      host = ClientIdentity.generate(commonName: 'Sunshine Test Host');
    });

    test('completes all four phases with the right PIN', () async {
      final server = FakeSunshine(pin: '5338', host: host);
      final stages = <PairingStage>[];
      final pairing = GameStreamPairing(
        identity: client,
        httpGet: (path) async => server.handle(path),
      );

      final result = await pairing.pair(pin: '5338', onStage: stages.add);

      expect(result.pin, '5338');
      expect(result.uniqueId, pairing.uniqueId);
      expect(server.pairedClients, contains(pairing.uniqueId));
      expect(stages, [
        PairingStage.requestCertificate,
        PairingStage.clientChallenge,
        PairingStage.serverChallengeResponse,
        PairingStage.clientPairingSecret,
        PairingStage.finalize,
        PairingStage.completed,
      ]);
      expect(result.server.pem.contains('BEGIN CERTIFICATE'), isTrue);
    });

    test('rejects a wrong PIN at the challenge response stage', () async {
      final server = FakeSunshine(pin: '5338', host: host);
      final pairing = GameStreamPairing(
        identity: client,
        httpGet: (path) async => server.handle(path),
      );

      await expectLater(
        pairing.pair(pin: '1111'),
        throwsA(isA<PairingException>()
            .having((e) => e.pinMismatch, 'pinMismatch', isTrue)
            .having((e) => e.stage, 'stage', PairingStage.serverChallengeResponse)),
      );
      expect(server.pairedClients, isEmpty);
    });

    test('retries with a new identifier when the host reports 409', () async {
      final server = FakeSunshine(pin: '5338', host: host);
      var conflicts = 1;
      final pairing = GameStreamPairing(
        identity: client,
        httpGet: (path) async {
          if (path.contains('phrase=getservercert') && conflicts > 0) {
            conflicts--;
            return '<root status_code="409"><paired>0</paired>'
                '<status_message>A pairing session with this uniqueid already exists</status_message></root>';
          }
          return server.handle(path);
        },
      );

      final result = await pairing.pair(pin: '5338');
      expect(result.uniqueId, isNot(pairing.uniqueId));
      expect(server.pairedClients, contains(result.uniqueId));
    });

    test('rejects a PIN that is not four digits', () async {
      final server = FakeSunshine(pin: '5338', host: host);
      final pairing = GameStreamPairing(
        identity: client,
        httpGet: (path) async => server.handle(path),
      );
      await expectLater(pairing.pair(pin: '123'), throwsA(isA<PairingException>()));
      await expectLater(pairing.pair(pin: 'abcd'), throwsA(isA<PairingException>()));
    });
  });
}
