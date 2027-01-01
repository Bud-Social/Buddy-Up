// ESM verification of the web E2E crypto contract (X25519 crypto_box + envelope
// format), using libsodium's ESM build (the same build the browser gets). The
// tsx/node-CJS test runner resolves a libsodium build lacking crypto_box, so the
// round-trip/tamper/wrong-key assertions live here under true ESM.
import sodium from 'libsodium-wrappers';
import { test } from 'node:test';
import assert from 'node:assert/strict';

await sodium.ready;

const PREFIX = 'e2e:v2:';
const b64 = (b: Uint8Array): string => { let s=''; for (const x of b) s+=String.fromCharCode(x); return btoa(s); };
const unb64 = (s: string): Uint8Array => { const bin=atob(s); const o=new Uint8Array(bin.length); for (let i=0;i<bin.length;i++) o[i]=bin.charCodeAt(i); return o; };
const _concat = (a: Uint8Array, b: Uint8Array): Uint8Array =>{ const o=new Uint8Array(a.length+b.length); o.set(a,0); o.set(b,a.length); return o; };

function newKeyId(): string { return Array.from(sodium.randombytes_buf(8)).map(x=>x.toString(16).padStart(2,'0')).join(''); }

async function encrypt(plaintext: string, myPriv: Uint8Array, recipientPub: Uint8Array, senderKeyId: string): Promise<string> {
  const nonce = sodium.randombytes_buf(sodium.crypto_box_NONCEBYTES);
  const ct = sodium.crypto_box_easy(sodium.from_string(plaintext), nonce, recipientPub, myPriv);
  return `${PREFIX}${senderKeyId}:${b64(_concat(nonce, ct))}`;
}
async function decrypt(envelope: string, myPriv: Uint8Array, senderPub: Uint8Array): Promise<string | null> {
  if (!envelope.startsWith(PREFIX)) return null;
  const parts = envelope.split(':');
  if (parts.length !== 4) return null;
  const n = unb64(parts[3]);
  const nonce = n.slice(0, sodium.crypto_box_NONCEBYTES);
  const ct = n.slice(sodium.crypto_box_NONCEBYTES);
  try { return sodium.to_string(sodium.crypto_box_open_easy(ct, nonce, senderPub, myPriv)); }
  catch { return null; }
}

test('ESM E2E: encrypt→decrypt round-trip', async () => {
  const A = sodium.crypto_box_keypair();
  const B = sodium.crypto_box_keypair();
  const env = await encrypt('hello e2e', A.privateKey, B.publicKey, 'kA');
  assert.ok(env.startsWith(PREFIX));
  assert.equal(await decrypt(env, B.privateKey, A.publicKey), 'hello e2e');
});

test('ESM E2E: wrong recipient key fails', async () => {
  const A = sodium.crypto_box_keypair();
  const B = sodium.crypto_box_keypair();
  const C = sodium.crypto_box_keypair();
  const env = await encrypt('secret', A.privateKey, B.publicKey, 'kA');
  assert.equal(await decrypt(env, C.privateKey, A.publicKey), null);
});

test('ESM E2E: tampered ciphertext fails', async () => {
  const A = sodium.crypto_box_keypair();
  const B = sodium.crypto_box_keypair();
  const env = await encrypt('secret', A.privateKey, B.publicKey, 'kA');
  const parts = env.split(':');
  const n = unb64(parts[3]); n[n.length-1] ^= 0xff;
  const tampered = `${PREFIX}${parts[2]}:${b64(n)}`;
  assert.equal(await decrypt(tampered, B.privateKey, A.publicKey), null);
});

test('ESM E2E: unicode round-trip', async () => {
  const A = sodium.crypto_box_keypair();
  const B = sodium.crypto_box_keypair();
  const msg = 'héllo 🌍 — テスト';
  const env = await encrypt(msg, A.privateKey, B.publicKey, 'kA');
  assert.equal(await decrypt(env, B.privateKey, A.publicKey), msg);
});