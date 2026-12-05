import 'dart:convert';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';

import '../crypto/der.dart';
import '../crypto/pob_crypto.dart';

/// The long lived client identity used for GameStream pairing.
///
/// Moonlight generates a 2048 bit RSA key with a self signed certificate once
/// and reuses it forever; Sunshine stores that certificate per paired client.
/// The certificate signature is part of the pairing handshake, so it must stay
/// stable between sessions.
class ClientIdentity {
  ClientIdentity._(this.privateKey, this.certificatePem, this.certificate);

  final RSAPrivateKey privateKey;
  final String certificatePem;
  final CertificateInfo certificate;

  /// PEM bytes exactly as sent to the host in the `clientcert` parameter.
  Uint8List get certificatePemBytes => Uint8List.fromList(utf8.encode(certificatePem));

  /// Certificate signature bytes, hashed by Sunshine during pairing.
  Uint8List get certificateSignature => certificate.signature;

  /// PEM encoded private key, for persistence.
  String get privateKeyPem => CryptoUtils.encodeRSAPrivateKeyToPem(privateKey);

  /// Sign [data] with RSA PKCS#1 v1.5 + SHA-256, the scheme Sunshine verifies.
  Uint8List signSha256(List<int> data) =>
      CryptoUtils.rsaSign(privateKey, Uint8List.fromList(data));

  /// Generate a fresh identity. RSA key generation takes a moment, do it off
  /// the UI thread and persist the result.
  static ClientIdentity generate({
    String commonName = 'NVIDIA GameStream Client',
    String organization = 'PobRemote',
    int keyBits = 2048,
    int validityDays = 3650,
  }) {
    final pair = CryptoUtils.generateRSAKeyPair(keySize: keyBits);
    final privateKey = pair.privateKey as RSAPrivateKey;
    final publicKey = pair.publicKey as RSAPublicKey;

    final csr = X509Utils.generateRsaCsrPem(
      {
        'CN': commonName,
        'O': organization,
      },
      privateKey,
      publicKey,
    );

    final certificatePem = X509Utils.generateSelfSignedCertificate(
      privateKey,
      csr,
      validityDays,
      sans: const ['localhost'],
      // basic_utils parses this as a decimal BigInt, so hand it one.
      serialNumber: BigInt.parse(PobCrypto.toHex(PobCrypto.randomBytes(8)), radix: 16).toString(),
    );

    return fromPems(privateKeyPem: CryptoUtils.encodeRSAPrivateKeyToPem(privateKey), certificatePem: certificatePem);
  }

  /// Rebuild an identity from persisted PEM text.
  static ClientIdentity fromPems({
    required String privateKeyPem,
    required String certificatePem,
  }) {
    final privateKey = CryptoUtils.rsaPrivateKeyFromPem(privateKeyPem);
    final certificate = CertificateInfo.fromPem(certificatePem);
    return ClientIdentity._(privateKey, certificatePem, certificate);
  }

  /// Verify our own certificate signature, a cheap sanity check for the DER
  /// extraction used on both sides of the handshake.
  bool verifyOwnCertificate() {
    return CryptoUtils.rsaVerify(
      certificate.publicKey,
      certificate.tbs,
      certificate.signature,
    );
  }
}
