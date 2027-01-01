import 'dart:convert';

import 'package:cryptography/cryptography.dart'
    show PublicKey, SimplePublicKey, KeyPairType;
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buddy_up_flutter/core/api/api_client.dart';

import 'e2e.dart';

/// Manages the device's E2E identity and 1:1 message encrypt/decrypt.
///
/// The private key lives in secure storage; the public key is registered on the
/// backend (`/messaging/keys/`). Peer public keys are fetched on demand
/// (`/messaging/keys/<username>/`) and cached. Envelopes use the exact
/// `e2e:v2:<keyId>:<b64(nonce||ct||mac)>` format the web helper and the backend
/// expect, so Flutter and web interoperate.
class E2EService {
  E2EService({FlutterSecureStorage? storage, Dio? dio, KeyPair? initialMyKey})
      : _storage = storage ?? const FlutterSecureStorage(),
        _dioOverride = dio,
        _myKey = initialMyKey;

  static const _privKey = 'buddyup:e2e:private_key';
  static const _keyId = 'buddyup:e2e:key_id';

  final FlutterSecureStorage _storage;
  final Dio? _dioOverride;
  KeyPair? _myKey;

  Dio get _dio => _dioOverride ?? ApiClient().dio;
  final Map<String, PublicKey> _peerKeys = {};

  static const _mirrorKey = 'buddyup:e2e:own_mirror';
  SharedPreferences? _prefs;
  final Map<String, String> _ownMirror = {};

  Future<SharedPreferences> _prefsInstance() async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Persist the plaintext of my own outgoing E2E message (keyed by client temp
  /// id) so the echo/history show plaintext after a restart. The wire envelope
  /// is encrypted to the peer and can't be re-decrypted by the sender, so the
  /// plaintext mirror is the only way to display our own sent message.
  Future<void> rememberOwnE2E(String clientTempId, String plaintext) async {
    _ownMirror[clientTempId] = plaintext;
    final prefs = await _prefsInstance();
    final map = <String, String>{};
    final raw = prefs.getString(_mirrorKey);
    if (raw != null) {
      try {
        (jsonDecode(raw) as Map<String, dynamic>).forEach(
          (k, v) => map[k] = v as String,
        );
      } catch (_) {}
    }
    map[clientTempId] = plaintext;
    await prefs.setString(_mirrorKey, jsonEncode(map));
  }

  Future<String?> ownE2EPlain(String clientTempId) async {
    final mem = _ownMirror[clientTempId];
    if (mem != null) return mem;
    final prefs = await _prefsInstance();
    final raw = prefs.getString(_mirrorKey);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map[clientTempId] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<KeyPair> _ensureMyKey() async {
    if (_myKey != null) return _myKey!;
    final privB64 = await _storage.read(key: _privKey);
    final id = await _storage.read(key: _keyId);
    if (privB64 != null && id != null) {
      _myKey = await E2E.fromSeed(seed: base64Decode(privB64), keyId: id);
      return _myKey!;
    }
    final kp = await E2E.generateKeyPair();
    final seed = await kp.extractPrivateKeyBytes();
    await _storage.write(key: _privKey, value: base64Encode(seed));
    await _storage.write(key: _keyId, value: kp.keyId);
    await _register(kp);
    _myKey = kp;
    return _myKey!;
  }

  Future<void> _register(KeyPair kp) async {
    try {
      await _dio.post(
        '/messaging/keys/',
        data: {'key_id': kp.keyId, 'public_key': base64Encode((kp.publicKey as SimplePublicKey).bytes)},
      );
    } catch (_) {
      // Registration failure is non-fatal; sends fall back to plaintext upstream.
    }
  }

  Future<PublicKey> _peerKey(String username) async {
    final cached = _peerKeys[username];
    if (cached != null) return cached;
    final res = await _dio.get('/messaging/keys/$username/');
    final data = (res.data['data'] as Map<String, dynamic>);
    final pub = SimplePublicKey(
      base64Decode(data['public_key'] as String),
      type: KeyPairType.x25519,
    );
    _peerKeys[username] = pub;
    return pub;
  }

  bool isE2E(String body) => body.startsWith('e2e:v2:');

  /// Encrypt to a peer whose public key is already known (no HTTP). Used by
  /// [encryptToPeer] after key fetch and by tests.
  Future<String> encryptWithPeerKey(String plaintext, PublicKey peerPublicKey) async {
    final me = await _ensureMyKey();
    return E2E.encrypt(me: me, their: peerPublicKey, plaintext: plaintext);
  }

  /// Decrypt an envelope from a sender whose public key is known (no HTTP).
  Future<String> decryptWithSenderKey(String envelope, PublicKey senderPublicKey) async {
    final me = await _ensureMyKey();
    return E2E.decrypt(me: me, their: senderPublicKey, envelope: envelope);
  }

  Future<String?> encryptToPeer(String plaintext, String peerUsername) async {
    try {
      final peer = await _peerKey(peerUsername);
      return await encryptWithPeerKey(plaintext, peer);
    } catch (_) {
      return null;
    }
  }

  Future<String?> decryptFromSender(String envelope, String senderUsername) async {
    try {
      final sender = await _peerKey(senderUsername);
      return await decryptWithSenderKey(envelope, sender);
    } catch (_) {
      return null;
    }
  }
}