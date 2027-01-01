// End-to-end encryption for 1:1 TEXT messages using libsodium (X25519 + XSalsa20-Poly1305 via crypto_box).
//
// Threat model / scope (v1):
//  - 1:1 text only. The server stores and relays an opaque ciphertext envelope and
//    never decrypts it. Media, groups, forward/reaction-on-encrypted and
//    forward-secrecy (double ratchet) are NOT covered in v1 and are documented as
//    future work. The server still sees metadata (who/when/size).
//
// Envelope format (shared with Flutter/backend flagging):
//   e2e:v2:<senderKeyId>:<base64(nonce || ciphertext)>
// The recipient derives the same shared key via crypto_box with its own secret key
// and the sender's public key (fetched from the server).

import sodium from 'libsodium-wrappers';

const ENVELOPE_PREFIX = 'e2e:v2:';

// Resolve the wrapped sodium. The default export is the wrapped API in the
// browser (ESM build); under some Node/CommonJS loaders the default lacks the
// crypto_box_* primitives, so fall back to the explicit ESM build there.
let impl: typeof sodium = sodium;
let ready: Promise<void> | null = null;
async function ensureSodium(): Promise<void> {
  if (!ready) {
    ready = (async () => {
      await sodium.ready;
      if (!(sodium as unknown as { crypto_box_keypair?: unknown }).crypto_box_keypair) {
        const esm = (await import('libsodium-wrappers')) as { default?: typeof sodium };
        const cand = (esm.default ?? esm) as typeof sodium;
        if (typeof (cand as unknown as { crypto_box_keypair?: unknown }).crypto_box_keypair === 'function') {
          impl = cand;
        }
      }
    })().then(() => undefined);
  }
  return ready;
}

export interface E2EKeyPair {
  keyId: string;
  publicKey: Uint8Array;
  privateKey: Uint8Array;
}

// Portable base64 via btoa/atob (available in browsers and modern Node), so the
// helper behaves identically in the browser and in Node tests.
const b64 = (b: Uint8Array): string => {
  let s = '';
  for (let i = 0; i < b.length; i++) s += String.fromCharCode(b[i]);
  return btoa(s);
};
const unb64 = (s: string): Uint8Array => {
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
};
// Safe concat (randombytes_buf output type varies across libsodium builds).
function _concat(a: Uint8Array, b: Uint8Array): Uint8Array {
  const out = new Uint8Array(a.length + b.length);
  out.set(a, 0);
  out.set(b, a.length);
  return out;
}

// Private keys are held in localStorage for this v1; a production app should use
// a platform secure storage/keystore. Public keys are registered on the server.
const PRIVATE_KEY_STORAGE = 'buddyup:e2e:private:key';

export function newKeyId(): string {
  // 16 hex chars from a random 64-bit value, unique enough per device.
  const b = sodium.randombytes_buf(8);
  return Array.from(b).map((x) => x.toString(16).padStart(2, '0')).join('');
}

/** Generate a fresh X25519 key pair and return it (private key not yet persisted). */
export async function generateKeyPair(): Promise<E2EKeyPair> {
  await ensureSodium();
  const kp = impl.crypto_box_keypair();
  return { keyId: newKeyId(), publicKey: kp.publicKey, privateKey: kp.privateKey };
}

export function publicKeyToB64(pub: Uint8Array): string {
  return b64(pub);
}

export function privateKeyToB64(priv: Uint8Array): string {
  return b64(priv);
}

export function privateKeyFromB64(b64str: string): Uint8Array {
  return unb64(b64str);
}

export function publicKeyFromB64(b64str: string): Uint8Array {
  return unb64(b64str);
}

/** Persist this device's private key (v1: localStorage). */
export function storePrivateKey(privateKey: Uint8Array): void {
  try {
    localStorage.setItem(PRIVATE_KEY_STORAGE, privateKeyToB64(privateKey));
  } catch { /* storage unavailable */ }
}

export function loadPrivateKey(): Uint8Array | null {
  try {
    const raw = localStorage.getItem(PRIVATE_KEY_STORAGE);
    return raw ? privateKeyFromB64(raw) : null;
  } catch {
    return null;
  }
}

export function clearPrivateKey(): void {
  try { localStorage.removeItem(PRIVATE_KEY_STORAGE); } catch { /* noop */ }
}

export interface E2EEnvelope {
  keyId: string;
  nonceAndCiphertext: Uint8Array;
}

/** Parse an envelope string; returns null if it is not an E2E envelope. */
export function parseEnvelope(envelope: string): E2EEnvelope | null {
  if (!envelope.startsWith(ENVELOPE_PREFIX)) return null;
  const parts = envelope.split(':');
  if (parts.length !== 4) return null;
  const keyId = parts[2];
  const nonceAndCiphertext = unb64(parts[3]);
  return { keyId, nonceAndCiphertext };
}

export function isE2EEnvelope(body: string): boolean {
  return body.startsWith(ENVELOPE_PREFIX);
}

/**
 * Encrypt a plaintext message to a recipient using the sender's private key and
 * the recipient's public key. Returns the envelope string, or null on failure.
 */
export async function encryptMessage(
  plaintext: string,
  myPrivateKey: Uint8Array,
  recipientPublicKey: Uint8Array,
  senderKeyId: string,
): Promise<string | null> {
  await ensureSodium();
  try {
    const nonce = impl.randombytes_buf(impl.crypto_box_NONCEBYTES);
    const ct = impl.crypto_box_easy(
      impl.from_string(plaintext),
      nonce,
      recipientPublicKey,
      myPrivateKey,
    );
    return `${ENVELOPE_PREFIX}${senderKeyId}:${b64(_concat(nonce, ct))}`;
  } catch {
    return null;
  }
}

/**
 * Decrypt an envelope using the recipient's private key and the sender's public
 * key. Returns the plaintext, or null if decryption fails.
 */
export async function decryptMessage(
  envelope: string,
  myPrivateKey: Uint8Array,
  senderPublicKey: Uint8Array,
): Promise<string | null> {
  await ensureSodium();
  const parsed = parseEnvelope(envelope);
  if (!parsed) return null;
  try {
    const { nonceAndCiphertext } = parsed;
    const nonce = nonceAndCiphertext.slice(0, impl.crypto_box_NONCEBYTES);
    const ct = nonceAndCiphertext.slice(impl.crypto_box_NONCEBYTES);
    const pt = impl.crypto_box_open_easy(ct, nonce, senderPublicKey, myPrivateKey);
    return impl.to_string(pt);
  } catch {
    return null;
  }
}

export const E2E_SUPPORTED = true;