import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/messaging/e2e.dart';

void main() {
  test('E2E X25519 + AES-256-GCM round-trips a message', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();

    final payload = await E2E.encrypt(
      me: alice,
      their: bob.publicKey,
      plaintext: 'hello from flutter',
    );

    final recovered = await E2E.decrypt(
      me: bob,
      their: alice.publicKey,
      payload: payload,
    );
    expect(recovered, 'hello from flutter');
  });

  test('E2E rejects tampering with the ciphertext', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();

    final payload = await E2E.encrypt(
      me: alice,
      their: bob.publicKey,
      plaintext: 'secret',
    );

    final tampered = Uint8List.fromList(payload);
    tampered[tampered.length - 1] ^= 0x01;

    expect(
      () => E2E.decrypt(me: bob, their: alice.publicKey, payload: tampered),
      throwsA(anything),
    );
  });

  test('E2E cross-key does not decrypt', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();
    final mallory = await E2E.generateKeyPair();

    final payload = await E2E.encrypt(
      me: alice,
      their: bob.publicKey,
      plaintext: 'secret',
    );

    expect(
      () => E2E.decrypt(me: mallory, their: bob.publicKey, payload: payload),
      throwsA(anything),
    );
  });
}