// ESM verification of the web E2E crypto contract against the REAL e2e module.
// Uses the ESM build of libsodium (full X25519 API) and Web Crypto AES-GCM,
// under Node's native TS type stripping. The independent decrypt mirrors
// Flutter's construction exactly (X25519 -> raw 32-byte shared secret as the
// AES-256 key; wire layout nonce(12)||ciphertext||tag(16)) to prove format
// parity with buddy_up_flutter/lib/features/messaging/e2e.dart.
import sodium from 'libsodium-wrappers';
import { test } from 'node:test';
import assert from 'node:assert/strict';

import {
  encryptMessage,
  decryptMessage,
  generateKeyPair,
} from './e2e.ts';

await sodium.ready;

const PREFIX = 'e2e:v2:';
const unb64 = (s: string): Uint8Array => {
  const bin = atob(s);
  const o = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) o[i] = bin.charCodeAt(i);
  return o;
};
const b64 = (b: Uint8Array): string => {
  let s = '';
  for (const x of b) s += String.fromCharCode(x);
  return btoa(s);
};

// Independent decryption that mirrors the Flutter helper byte-for-byte.
async function independentDecrypt(
  envelope: string,
  myPriv: Uint8Array,
  senderPub: Uint8Array,
): Promise<string | null> {
  if (!envelope.startsWith(PREFIX)) return null;
  const parts = envelope.split(':');
  if (parts.length !== 4) return null;
  const payload = unb64(parts[3]);
  const nonce = payload.slice(0, 12);
  const ctAndTag = payload.slice(12);
  try {
    const shared = sodium.crypto_scalarmult(myPriv, senderPub);
    const key = await crypto.subtle.importKey(
      'raw',
      new Uint8Array(shared),
      { name: 'AES-GCM' },
      false,
      ['decrypt'],
    );
    const pt = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv: nonce },
      key,
      ctAndTag,
    );
    return new TextDecoder().decode(pt);
  } catch {
    return null;
  }
}

test('ESM E2E (real e2e.ts): encrypt->decrypt round-trip', async () => {
  const A = await generateKeyPair();
  const B = await generateKeyPair();
  const env = await encryptMessage('hello e2e', A.privateKey, B.publicKey, 'kA');
  assert.ok(env && env.startsWith(PREFIX));
  assert.equal(await decryptMessage(env!, B.privateKey, A.publicKey), 'hello e2e');
});

test('ESM E2E: wrong recipient key fails', async () => {
  const A = await generateKeyPair();
  const B = await generateKeyPair();
  const C = await generateKeyPair();
  const env = await encryptMessage('secret', A.privateKey, B.publicKey, 'kA');
  assert.equal(await decryptMessage(env!, C.privateKey, A.publicKey), null);
});

test('ESM E2E: tampered ciphertext fails', async () => {
  const A = await generateKeyPair();
  const B = await generateKeyPair();
  const env = await encryptMessage('secret', A.privateKey, B.publicKey, 'kA');
  const parts = env!.split(':');
  const n = unb64(parts[3]);
  n[n.length - 1] ^= 0xff;
  const tampered = `${PREFIX}${parts[2]}:${b64(n)}`;
  assert.equal(await decryptMessage(tampered, B.privateKey, A.publicKey), null);
});

test('ESM E2E: unicode round-trip', async () => {
  const A = await generateKeyPair();
  const B = await generateKeyPair();
  const msg = 'héllo 🌍 — テスト';
  const env = await encryptMessage(msg, A.privateKey, B.publicKey, 'kA');
  assert.equal(await decryptMessage(env!, B.privateKey, A.publicKey), msg);
});

test('ESM E2E: wire format matches Flutter (nonce 12 || ct || tag 16)', async () => {
  const A = await generateKeyPair();
  const B = await generateKeyPair();
  const msg = 'format parity check';
  const env = await encryptMessage(msg, A.privateKey, B.publicKey, 'kA');
  const payload = unb64(env!.split(':')[3]);
  assert.equal(payload.length, 12 + new TextEncoder().encode(msg).length + 16);
  // Independent decrypt mirroring Flutter's construction must recover plaintext.
  assert.equal(await independentDecrypt(env!, A.privateKey, B.publicKey), msg);
});