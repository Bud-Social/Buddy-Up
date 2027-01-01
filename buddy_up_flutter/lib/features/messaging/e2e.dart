import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Minimal 1:1 E2E primitive for Flutter (scoped v1: X25519 + AES-256-GCM).
///
/// Wire format: `nonce (12) || ciphertext || mac (16)`, produced by
/// [SecretBox.concatenation] / [SecretBox.fromConcatenation].
///
/// NOT forward-secret, no groups, no media (see backend E2E contract).
/// The web side must use the same construction (X25519 -> raw 32-byte shared
/// secret as the AES-256 key, explicit 12-byte nonce) to interoperate.
final X25519 _x25519 = X25519();

class E2E {
  static final AesGcm _aead = AesGcm.with256bits();

  static const int nonceLength = 12;
  static const int macLength = 16; // AES-GCM tag
  static const String envelopePrefix = 'e2e:v2:';

  static Future<KeyPair> generateKeyPair() async {
    final kp = await _x25519.newKeyPair();
    final publicKey = await kp.extractPublicKey();
    return KeyPair._(kp, publicKey, _newKeyId());
  }

  /// Reconstruct a keypair from its 32-byte private seed (for secure storage).
  static Future<KeyPair> fromSeed({
    required List<int> seed,
    required String keyId,
  }) async {
    final kp = await _x25519.newKeyPairFromSeed(seed);
    final publicKey = await kp.extractPublicKey();
    return KeyPair._(kp, publicKey, keyId);
  }

  static String _newKeyId() {
    final rnd = Random.secure();
    final b = Uint8List.fromList(List<int>.generate(8, (_) => rnd.nextInt(256)));
    return base64UrlEncode(b);
  }

  /// Encrypt to [their], returning a web/backend-compatible envelope:
  /// `e2e:v2:<senderKeyId>:<base64(nonce||ciphertext||mac)>`.
  static Future<String> encrypt({
    required KeyPair me,
    required PublicKey their,
    required String plaintext,
  }) async {
    final secret = await me.sharedSecretWith(their);
    final key = SecretKey(secret);
    final nonce = await _aead.newNonce();
    final box = await _aead.encrypt(
      utf8.encode(plaintext),
      secretKey: key,
      nonce: nonce,
    );
    final payload = box.concatenation();
    return '${envelopePrefix}${me.keyId}:${base64Encode(payload)}';
  }

  /// Decrypt a [envelope] in the web/backend format using the sender's public
  /// key. Returns the plaintext, or throws on authentication failure.
  static Future<String> decrypt({
    required KeyPair me,
    required PublicKey their,
    required String envelope,
  }) async {
    if (!envelope.startsWith(envelopePrefix)) {
      throw FormatException('not an E2E envelope', envelope);
    }
    final parts = envelope.split(':');
    if (parts.length != 4) throw const FormatException('malformed envelope');
    final payload = base64Decode(parts[3]);
    final secret = await me.sharedSecretWith(their);
    final key = SecretKey(secret);
    final box = SecretBox.fromConcatenation(
      payload,
      nonceLength: nonceLength,
      macLength: macLength,
    );
    final clear = await _aead.decrypt(box, secretKey: key);
    return utf8.decode(clear);
  }
}

class KeyPair {
  final SimpleKeyPair _keypair;
  final PublicKey publicKey;
  final String keyId;

  KeyPair._(this._keypair, this.publicKey, this.keyId);

  Future<Uint8List> sharedSecretWith(PublicKey other) async {
    final secret = await _x25519.sharedSecretKey(
      keyPair: _keypair,
      remotePublicKey: other,
    );
    return Uint8List.fromList(await secret.extractBytes());
  }

  /// Raw 32-byte private seed, for secure-storage persistence.
  Future<List<int>> extractPrivateKeyBytes() => _keypair.extractPrivateKeyBytes();
}