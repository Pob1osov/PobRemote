import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Minimal ASN.1 DER reader, enough to walk an X.509 certificate.
///
/// Sunshine extracts the signature with `X509_get0_signature` and hashes it
/// together with the pairing secrets (src/crypto.cpp:404), so we need the exact
/// BIT STRING contents of the certificate signature. Sunshine also verifies our
/// client certificate signature with its public key, so the same extraction is
/// used for local checks.
class DerTlv {
  DerTlv(this.tag, this.raw, this.value, this.children);

  /// ASN.1 tag byte (0x30 = SEQUENCE, 0x03 = BIT STRING, 0x02 = INTEGER, ...).
  final int tag;

  /// Full encoded TLV, header included.
  final Uint8List raw;

  /// Content octets.
  final Uint8List value;

  /// Parsed children for constructed types, empty otherwise.
  final List<DerTlv> children;

  bool get isConstructed => (tag & 0x20) != 0;

  /// Parse a single TLV at the start of [data].
  static DerTlv parse(Uint8List data, [int offset = 0]) {
    final parsed = _parseAt(data, offset, data.length);
    return parsed.tlv;
  }

  static List<DerTlv> parseAll(Uint8List data) {
    final out = <DerTlv>[];
    var offset = 0;
    while (offset < data.length) {
      final parsed = _parseAt(data, offset, data.length);
      out.add(parsed.tlv);
      offset = parsed.end;
    }
    return out;
  }

  static _Parsed _parseAt(Uint8List data, int offset, int end) {
    if (offset + 2 > end) {
      throw const FormatException('truncated DER header');
    }
    final tag = data[offset];
    var cursor = offset + 1;
    var length = data[cursor];
    cursor += 1;
    if ((length & 0x80) != 0) {
      final count = length & 0x7f;
      if (count == 0 || count > 4) {
        throw const FormatException('unsupported DER length');
      }
      length = 0;
      for (var i = 0; i < count; i++) {
        if (cursor >= end) {
          throw const FormatException('truncated DER length');
        }
        length = (length << 8) | data[cursor];
        cursor += 1;
      }
    }
    final valueStart = cursor;
    final valueEnd = valueStart + length;
    if (valueEnd > end) {
      throw const FormatException('truncated DER value');
    }
    final value = Uint8List.sublistView(data, valueStart, valueEnd);
    final raw = Uint8List.sublistView(data, offset, valueEnd);
    final children = <DerTlv>[];
    if ((tag & 0x20) != 0 && length > 0) {
      var childOffset = valueStart;
      while (childOffset < valueEnd) {
        final parsed = _parseAt(data, childOffset, valueEnd);
        children.add(parsed.tlv);
        childOffset = parsed.end;
      }
    }
    return _Parsed(DerTlv(tag, raw, value, children), valueEnd);
  }
}

class _Parsed {
  _Parsed(this.tlv, this.end);
  final DerTlv tlv;
  final int end;
}

/// Helpers that pull the pieces the pairing protocol needs out of a
/// certificate (PEM or DER). Equivalent to OpenSSL's `crypto::signature` and
/// `X509_get0_pubkey`.
class CertificateInfo {
  CertificateInfo._(this.der, this.signature, this.tbs, this.publicKey);

  final Uint8List der;

  /// Raw certificate signature bytes (BIT STRING contents without the
  /// unused-bits octet), exactly what Sunshine hashes.
  final Uint8List signature;

  /// The signed TBSCertificate DER, needed only for local verification.
  final Uint8List tbs;

  final RSAPublicKey publicKey;

  static CertificateInfo fromDer(Uint8List der) {
    final root = DerTlv.parse(der);
    if (root.tag != 0x30 || root.children.length < 3) {
      throw const FormatException('not an X.509 certificate');
    }
    final tbs = root.children[0];
    final signatureValue = root.children[2];
    if (signatureValue.tag != 0x03 || signatureValue.value.isEmpty) {
      throw const FormatException('missing certificate signature');
    }
    if (signatureValue.value[0] != 0) {
      throw const FormatException('unexpected unused bits in signature');
    }
    final signature = Uint8List.sublistView(signatureValue.value, 1);
    final publicKey = _publicKeyFromTbs(tbs);
    return CertificateInfo._(der, signature, tbs.raw, publicKey);
  }

  static CertificateInfo fromPem(String pem) {
    return fromDer(pemToDer(pem));
  }

  static RSAPublicKey _publicKeyFromTbs(DerTlv tbs) {
    DerTlv? spki;
    for (final child in tbs.children) {
      if (child.tag == 0x30 &&
          child.children.length == 2 &&
          child.children[0].tag == 0x30 &&
          child.children[1].tag == 0x03) {
        spki = child;
        break;
      }
    }
    if (spki == null) {
      throw const FormatException('missing SubjectPublicKeyInfo');
    }
    final bits = spki.children[1].value;
    if (bits.isEmpty || bits[0] != 0) {
      throw const FormatException('unsupported public key bit string');
    }
    final rsa = DerTlv.parse(Uint8List.sublistView(bits, 1));
    if (rsa.tag != 0x30 || rsa.children.length < 2) {
      throw const FormatException('public key is not an RSA key');
    }
    final modulus = _unsignedBigInt(rsa.children[0].value);
    final exponent = _unsignedBigInt(rsa.children[1].value);
    return RSAPublicKey(modulus, exponent);
  }

  static BigInt _unsignedBigInt(Uint8List bytes) {
    var result = BigInt.zero;
    for (final byte in bytes) {
      result = (result << 8) | BigInt.from(byte);
    }
    return result;
  }
}

/// Strip PEM armour and return the DER bytes.
Uint8List pemToDer(String pem) {
  final body = StringBuffer();
  for (final rawLine in pem.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('-----')) {
      continue;
    }
    body.write(line);
  }
  return base64Decode(body.toString());
}