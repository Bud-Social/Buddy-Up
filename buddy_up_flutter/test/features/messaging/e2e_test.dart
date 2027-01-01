import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/messaging/e2e.dart';

void main() {
  test('E2E envelope round-trips (string format)', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();

    final env = await E2E.encrypt(
      me: alice,
      their: bob.publicKey,
      plaintext: 'hello from flutter',
    );

    expect(env, startsWith('e2e:v2:'));
    final parts = env.split(':');
    expect(parts.length, 4);
    expect(parts[2], alice.keyId);
    // payload = nonce(12) || ciphertext || mac(16)
    expect(base64Decode(parts[3]).length, 12 + 16 + 'hello from flutter'.length);

    final recovered = await E2E.decrypt(
      me: bob,
      their: alice.publicKey,
      envelope: env,
    );
    expect(recovered, 'hello from flutter');
  });

  test('E2E rejects tampering with the ciphertext', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();

    final env = await E2E.encrypt(
      me: alice,
      their: bob.publicKey,
      plaintext: 'secret',
    );
    final parts = env.split(':');
    final raw = base64Decode(parts[3]);
    raw[raw.length - 1] ^= 0x01;
    final tampered = '${e2ePrefix(parts[2])}:${base64Encode(raw)}';

    expect(
      () => E2E.decrypt(me: bob, their: alice.publicKey, envelope: tampered),
      throwsA(anything),
    );
  });

  test('E2E cross-key does not decrypt', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();
    final mallory = await E2E.generateKeyPair();

    final env = await E2E.encrypt(
      me: alice,
      their: bob.publicKey,
      plaintext: 'secret',
    );

    expect(
      () => E2E.decrypt(me: mallory, their: bob.publicKey, envelope: env),
      throwsA(anything),
    );
  });

  test('E2E decrypts a web-format envelope (nonce12||ct||tag16, b64, prefix)',
      () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();

    // Build the envelope exactly the way the web does, then decrypt with the
    // Flutter helper to prove the shared wire format.
    final secret = await alice.sharedSecretWith(bob.publicKey);
    final aead = AesGcm.with256bits();
    final nonce = await aead.newNonce();
    final box = await aead.encrypt(
      utf8.encode('web to flutter'),
      secretKey: SecretKey(secret),
      nonce: nonce,
    );
    final webEnv =
        'e2e:v2:${alice.keyId}:${base64Encode(box.concatenation())}';

    final recovered = await E2E.decrypt(
      me: bob,
      their: alice.publicKey,
      envelope: webEnv,
    );
    expect(recovered, 'web to flutter');
  });
}

String e2ePrefix(String keyId) => 'e2e:v2:$keyId:';