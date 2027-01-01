import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/messaging/e2e.dart';
import 'package:buddy_up_flutter/features/messaging/e2e_service.dart';

void main() {
  test('E2EService: encrypt→decrypt round-trips a 1:1 envelope', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();
    final sender = E2EService(initialMyKey: alice);
    final recipient = E2EService(initialMyKey: bob);

    final env = await sender.encryptWithPeerKey('hello service', bob.publicKey);
    expect(env, startsWith('e2e:v2:'));

    final recovered = await recipient.decryptWithSenderKey(env, alice.publicKey);
    expect(recovered, 'hello service');
  });

  test('E2EService: tampered envelope is rejected', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();
    final me = E2EService(initialMyKey: alice);

    final env = await me.encryptWithPeerKey('secret', bob.publicKey);
    final parts = env.split(':');
    final raw = base64Decode(parts[3]);
    raw[raw.length - 1] ^= 0xff;
    final tampered = 'e2e:v2:${parts[2]}:${base64Encode(raw)}';

    expect(
      () => me.decryptWithSenderKey(tampered, alice.publicKey),
      throwsA(anything),
    );
  });

  test('E2EService: cross-key does not decrypt', () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();
    final mallory = await E2E.generateKeyPair();
    final me = E2EService(initialMyKey: alice);

    final env = await me.encryptWithPeerKey('secret', bob.publicKey);
    expect(
      () => me.decryptWithSenderKey(env, mallory.publicKey),
      throwsA(anything),
    );
  });

  test('E2EService: envelope matches web format (prefix/keyId/payload length)',
      () async {
    final alice = await E2E.generateKeyPair();
    final bob = await E2E.generateKeyPair();
    final me = E2EService(initialMyKey: alice);

    final plaintext = 'format parity';
    final env = await me.encryptWithPeerKey(plaintext, bob.publicKey);
    final parts = env.split(':');
    expect(parts.length, 4);
    expect(parts[0], 'e2e');
    expect(parts[1], 'v2');
    expect(parts[2], alice.keyId);
    expect(
      base64Decode(parts[3]).length,
      12 + plaintext.length + 16,
    );
  });
}