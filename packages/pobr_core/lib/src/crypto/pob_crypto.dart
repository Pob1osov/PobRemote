import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as c;
import 'package:pointycastle/export.dart';

/// Cryptographic primitives used by the GameStream/Sunshine pairing protocol.
///
/// Everything here mirrors OpenSSL usage inside Sunshine's `crypto.cpp`:
/// SHA-256 for hashing and key derivation, AES-128 in ECB mode without padding
/// (all pairing payloads are already block aligned), RSA PKCS#1 v1.5 + SHA-256
/// for signatures.
class PobCrypto {
  PobCrypto._();

  /// SHA-256 digest of [data].
  static Uint8List sha256(List<int> data) =>
      Uint8List.fromList(c.sha256.convert(data).bytes);

  /// Cryptographically secure random bytes.
  static Uint8List randomBytes(int length) {
    final rnd = Random.secure();
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = rnd.nextInt(256);
    }
    return out;
  }

  /// Lowercase hex encoding (Sunshine uses lowercase hex in query params).
  static String toHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Decode hex, tolerating upper and lower case.
  static Uint8List fromHex(String hex) {
    final clean = hex.trim();
    if (clean.length.isOdd) {
      throw const FormatException('hex string has odd length');
    }
    final out = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  /// Derive the pairing AES key: `SHA256(salt || pin)[0..16]`.
  ///
  /// Mirrors `crypto::gen_aes_key` (src/crypto.cpp:325).
  static Uint8List genAesKey(List<int> salt, String pin) {
    final pinBytes = utf8.encode(pin);
    final buf = Uint8List(salt.length + pinBytes.length);
    buf.setRange(0, salt.length, salt);
    buf.setRange(salt.length, buf.length, pinBytes);
    return sha256(buf).sublist(0, 16);
  }

  /// AES ECB encryption without padding (input length must be a multiple of 16).
  static Uint8List aesEcbEncrypt(List<int> key, List<int> plain) =>
      _aesEcb(key, plain, true);

  /// AES ECB decryption without padding (input length must be a multiple of 16).
  static Uint8List aesEcbDecrypt(List<int> key, List<int> cipher) =>
      _aesEcb(key, cipher, false);

  static Uint8List _aesEcb(List<int> key, List<int> data, bool encrypt) {
    if (data.length % 16 != 0) {
      throw ArgumentError.value(
          data.length, 'data', 'AES ECB payload must be a multiple of 16 bytes');
    }
    final engine = AESEngine()..init(encrypt, KeyParameter(Uint8List.fromList(key)));
    final input = Uint8List.fromList(data);
    final out = Uint8List(input.length);
    for (var offset = 0; offset < input.length; offset += 16) {
      engine.processBlock(input, offset, out, offset);
    }
    return out;
  }

  /// Constant time equality for MAC/hash comparisons.
  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) {
      return false;
    }
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Concatenate byte lists.
  static Uint8List concat(List<List<int>> parts) {
    final total = parts.fold<int>(0, (sum, p) => sum + p.length);
    final out = Uint8List(total);
    var offset = 0;
    for (final part in parts) {
      out.setRange(offset, offset + part.length, part);
      offset += part.length;
    }
    return out;
  }
}
