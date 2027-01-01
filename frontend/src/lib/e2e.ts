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
      const full =
        (sodium as unknown as { crypto_box_keypair?: unknown; crypto_scalarmult?: unknown })
          .crypto_box_keypair &&
        (sodium as unknown as { crypto_scalarmult?: unknown }).crypto_scalarmult;
      if (!full) {
        const esm = (await import('libsodium-wrappers')) as { default?: typeof sodium };
        const cand = (esm.default ?? esm) as typeof sodium;
        const candFull =
          (cand as unknown as { crypto_box_keypair?: unknown; crypto_scalarmult?: unknown })
            .crypto_box_keypair &&
          (cand as unknown as { crypto_scalarmult?: unknown }).crypto_scalarmult;
        if (candFull) {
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

// Derive an X25519 public key from a private key (call after ensureSodium).
function privateKeyToPublic(privateKey: Uint8Array): Uint8Array {
  return impl.crypto_scalarmult_base(privateKey);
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

const KEY_ID_STORAGE = 'buddyup:e2e:key:id';

/** My key id + private key together (v1: localStorage). */
export function getMyKey(): { keyId: string; privateKey: Uint8Array } | null {
  try {
    const priv = localStorage.getItem(PRIVATE_KEY_STORAGE);
    const keyId = localStorage.getItem(KEY_ID_STORAGE);
    if (!priv || !keyId) return null;
    return { keyId, privateKey: privateKeyFromB64(priv) };
  } catch {
    return null;
  }
}

function storeMyKey(keyId: string, privateKey: Uint8Array): void {
  try {
    localStorage.setItem(KEY_ID_STORAGE, keyId);
    localStorage.setItem(PRIVATE_KEY_STORAGE, privateKeyToB64(privateKey));
  } catch { /* storage unavailable */ }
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

// ── Web Crypto AES-256-GCM symmetric layer (interops with Flutter's E2E) ────
// The shared secret is the raw X25519 output (32 bytes) from libsodium's
// crypto_scalarmult, used directly as the AES-256 key. The wire layout is
// nonce (12) || ciphertext || tag (16), identical to the Flutter E2E helper's
// SecretBox.concatenation(), so web and Flutter can exchange envelopes.

const NONCE_LENGTH = 12;
const TAG_LENGTH = 16;

function newNonce(): Uint8Array {
  return globalThis.crypto.getRandomValues(new Uint8Array(NONCE_LENGTH));
}

async function importAesKey(sharedSecret: Uint8Array): Promise<CryptoKey> {
  return globalThis.crypto.subtle.importKey(
    'raw',
    new Uint8Array(sharedSecret),
    { name: 'AES-GCM' },
    false,
    ['encrypt', 'decrypt'],
  );
}

async function aesGcmEncrypt(
  sharedSecret: Uint8Array,
  plaintext: string,
  nonce: Uint8Array,
): Promise<Uint8Array> {
  const key = await importAesKey(sharedSecret);
  const ct = await globalThis.crypto.subtle.encrypt(
    { name: 'AES-GCM', iv: new Uint8Array(nonce) },
    key,
    new TextEncoder().encode(plaintext),
  );
  return new Uint8Array(ct); // ciphertext || tag
}

async function aesGcmDecrypt(
  sharedSecret: Uint8Array,
  nonce: Uint8Array,
  ciphertextWithTag: Uint8Array,
): Promise<string | null> {
  try {
    const key = await importAesKey(sharedSecret);
    const pt = await globalThis.crypto.subtle.decrypt(
      { name: 'AES-GCM', iv: new Uint8Array(nonce) },
      key,
      new Uint8Array(ciphertextWithTag),
    );
    return new TextDecoder().decode(pt);
  } catch {
    return null;
  }
}

function deriveSharedSecret(
  myPrivateKey: Uint8Array,
  theirPublicKey: Uint8Array,
): Uint8Array {
  // X25519 raw shared secret (32 bytes), same derivation Flutter performs.
  return new Uint8Array(impl.crypto_scalarmult(myPrivateKey, theirPublicKey));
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
  try {
    const shared = deriveSharedSecret(myPrivateKey, recipientPublicKey);
    const nonce = newNonce();
    const ct = await aesGcmEncrypt(shared, plaintext, nonce);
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
  const parsed = parseEnvelope(envelope);
  if (!parsed) return null;
  try {
    const { nonceAndCiphertext } = parsed;
    const nonce = nonceAndCiphertext.slice(0, NONCE_LENGTH);
    const ct = nonceAndCiphertext.slice(NONCE_LENGTH);
    const shared = deriveSharedSecret(myPrivateKey, senderPublicKey);
    return await aesGcmDecrypt(shared, nonce, ct);
  } catch {
    return null;
  }
}

export const E2E_SUPPORTED = true;

// ── Key management + per-message helpers (used by the app) ──────────────────

// Caller supplies the messaging API for key registration/retrieval so this
// module stays UI-agnostic.
export interface E2EKeyApi {
  registerKey(keyId: string, publicKeyB64: string): Promise<void>;
  getPublicKey(username: string): Promise<{ key_id: string; public_key: string } | null>;
}

const peerKeyCache = new Map<string, { keyId: string; publicKey: Uint8Array }>();

/** Generate a key pair and register the public key if we don't already have a
 *  private key locally. Returns my keys (with keyId), or null on failure. */
export async function ensureMyKeyRegistered(api: E2EKeyApi): Promise<E2EKeyPair | null> {
  await ensureSodium();
  const existing = getMyKey();
  if (existing) {
    return {
      keyId: existing.keyId,
      publicKey: privateKeyToPublic(existing.privateKey),
      privateKey: existing.privateKey,
    };
  }
  const kp = await generateKeyPair();
  try {
    await api.registerKey(kp.keyId, publicKeyToB64(kp.publicKey));
  } catch { /* registration failure; callers fall back to plaintext */ }
  storeMyKey(kp.keyId, kp.privateKey);
  return kp;
}

/** Load my private key (null if none). */
export function getMyPrivateKey(): Uint8Array | null {
  return getMyKey()?.privateKey ?? null;
}

/** Fetch (and cache) a peer's E2E public key by username. */
export async function getPeerPublicKey(
  username: string,
  api: E2EKeyApi,
): Promise<Uint8Array | null> {
  await ensureSodium();
  const cached = peerKeyCache.get(username);
  if (cached) return cached.publicKey;
  try {
    const pub = await api.getPublicKey(username);
    if (!pub) return null;
    const key = { keyId: pub.key_id, publicKey: publicKeyFromB64(pub.public_key) };
    peerKeyCache.set(username, key);
    return key.publicKey;
  } catch {
    return null;
  }
}

/** Decrypt a single E2E message body given my private key and the sender's pub. */
export async function decryptE2EBody(
  envelope: string,
  myPrivateKey: Uint8Array,
  senderPublicKey: Uint8Array,
): Promise<string | null> {
  return decryptMessage(envelope, myPrivateKey, senderPublicKey);
}