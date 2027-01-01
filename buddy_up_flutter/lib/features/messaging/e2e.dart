import 'dart:convert';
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
class E2E {
  static final X25519 _x25519 = X25519();
  static final AesGcm _aead = AesGcm.with256bits();

  static const int nonceLength = 12;
  static const int macLength = 16; // AES-GCM tag

  static Future<KeyPair> generateKeyPair() async {
    final wand = await _x25519.newKeyExchangeWand();
    final publicKey = await wand.extractPublicKey();
    return KeyPair._(wand, publicKey);
  }

  static Future<Uint8List> encrypt({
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
    return box.concatenation();
  }

  static Future<String> decrypt({
    required KeyPair me,
    required PublicKey their,
    required Uint8List payload,
  }) async {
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
  final KeyExchangeWand _wand;
  final PublicKey publicKey;

  KeyPair._(this._wand, this.publicKey);

  Future<Uint8List> sharedSecretWith(PublicKey other) async {
    final secret = await _wand.sharedSecretKey(remotePublicKey: other);
    return Uint8List.fromList(await secret.extractBytes());
  }
}