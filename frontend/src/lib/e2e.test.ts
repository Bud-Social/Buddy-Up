import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  parseEnvelope, isE2EEnvelope, publicKeyToB64, privateKeyFromB64, privateKeyToB64,
} from './e2e';

// NOTE: the crypto round-trip/tamper/wrong-key assertions live in e2e.verify.mts
// (run under true ESM with libsodium's ESM build, which the browser uses); the
// tsx/node-CJS runner resolves a libsodium build lacking crypto_box_*.

test('parseEnvelope: valid envelope parses', () => {
  const envelope = `e2e:v2:keyid1:${Buffer.from([1,2,3,4]).toString('base64')}`;
  const p = parseEnvelope(envelope);
  assert.ok(p);
  assert.equal(p!.keyId, 'keyid1');
  assert.deepEqual(Array.from(p!.nonceAndCiphertext), [1, 2, 3, 4]);
});

test('parseEnvelope: non-envelope returns null', () => {
  assert.equal(parseEnvelope('hello'), null);
  assert.equal(parseEnvelope('e2e:v1:xx:yy'), null); // wrong version
  assert.equal(parseEnvelope('e2e:v2:onlythreeparts'), null);
});

test('isE2EEnvelope', () => {
  assert.equal(isE2EEnvelope('e2e:v2:k:AAAA'), true);
  assert.equal(isE2EEnvelope('plain text'), false);
});

test('public/private key base64 round-trip', async () => {
  // 32-byte public / private keys encoded base64
  const pub = new Uint8Array(32).fill(7);
  const priv = new Uint8Array(32).fill(9);
  assert.equal(publicKeyToB64(pub).length > 0, true);
  assert.deepEqual(Array.from(privateKeyFromB64(privateKeyToB64(priv))), Array.from(priv));
});