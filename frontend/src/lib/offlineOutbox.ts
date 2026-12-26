/**
 * Durable outbox for mutations made while the web client is offline.
 *
 * Same contract as the mobile outbox: an op is (method, path, body), scoped to
 * the account that created it, replayed oldest-first. Creates carry a
 * client-generated `client_id` the server de-dupes on, so a lost response
 * cannot write twice; a local placeholder id is mapped to the server id once
 * the create succeeds so later ops can reference it.
 *
 * IndexedDB is the primary store (the DB lives in offlineDb.ts); localStorage
 * is the fallback when IndexedDB is unavailable.
 */

import { MEDIA_STORE, OUTBOX_STORE, idbDelete, idbGet, idbGetAll, idbPut } from './offlineDb';

export const OUTBOX_CHANGED = 'buddyup:outbox-changed';
export const OUTBOX_SYNCED = 'buddyup:outbox-synced';

const FALLBACK_KEY = 'buddyup-offline-outbox';
const ID_MAP_KEY = 'buddyup-offline-idmap';

export interface OutboxOp {
  id: string;
  ownerId: string;
  kind: string;
  method: 'POST' | 'PATCH' | 'PUT' | 'DELETE';
  path: string;
  body?: unknown;
  clientId?: string;
  tempId?: string;
  dedupeKey?: string;
  /** Row in the media store holding the file to upload (media ops only). */
  mediaId?: string;
  /** Extra media rows for multi-file ops (a post's media). */
  mediaIds?: string[];
  queuedAt: number;
  attempts: number;
  lastError?: string;
}

export interface OutboxFlushResult {
  synced: number;
  failed: number;
  remaining: number;
}

export function newClientId(): string {
  const c = globalThis.crypto as Crypto | undefined;
  if (c?.randomUUID) return c.randomUUID();
  return `op-${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
}

function readFallback(): OutboxOp[] {
  try {
    const raw = localStorage.getItem(FALLBACK_KEY);
    const parsed = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed) ? (parsed as OutboxOp[]) : [];
  } catch {
    return [];
  }
}

function writeFallback(items: OutboxOp[]): void {
  try {
    localStorage.setItem(FALLBACK_KEY, JSON.stringify(items));
  } catch {
    // Quota exceeded: nothing else this device can do.
  }
}

async function readAll(): Promise<OutboxOp[]> {
  try {
    return await idbGetAll<OutboxOp>(OUTBOX_STORE);
  } catch {
    return readFallback();
  }
}

async function writeOp(op: OutboxOp): Promise<void> {
  try {
    await idbPut(OUTBOX_STORE, op);
  } catch {
    const items = readFallback().filter((item) => item.id !== op.id);
    items.push(op);
    writeFallback(items);
  }
}

async function deleteOp(id: string): Promise<void> {
  try {
    await idbDelete(OUTBOX_STORE, id);
  } catch {
    writeFallback(readFallback().filter((item) => item.id !== id));
  }
}

function notifyChanged(): void {
  if (typeof window === 'undefined') return;
  window.dispatchEvent(new CustomEvent(OUTBOX_CHANGED));
}

/** Insertion order is FIFO order; see the mobile outbox for why no sort. */
export async function pendingOps(ownerId: string | null): Promise<OutboxOp[]> {
  if (!ownerId) return [];
  return (await readAll()).filter((op) => op.ownerId === ownerId);
}

export async function countPendingOps(ownerId: string | null): Promise<number> {
  return (await pendingOps(ownerId)).length;
}

export interface EnqueueInput {
  ownerId: string;
  kind: string;
  method: OutboxOp['method'];
  path: string;
  body?: unknown;
  clientId?: string;
  tempId?: string;
  dedupeKey?: string;
  /** Stored via storeMedia(); referenced instead of embedding the Blob. */
  mediaId?: string;
  mediaIds?: string[];
}

/** A media file held in IndexedDB until its upload succeeds. */
export interface StoredMedia {
  id: string;
  blob: Blob;
  filename: string;
}

/**
 * Persist a picked file for a later upload. IndexedDB is required here: a
 * photo does not fit the localStorage fallback, so when it is unavailable
 * this rejects and the caller surfaces an error instead of queueing a
 * broken op.
 */
export async function storeMedia(file: File | Blob, filename?: string): Promise<string> {
  const id = newClientId();
  /** Blob/File are distinct types to callers; stored as one record. */
  await idbPut(MEDIA_STORE, {
    id,
    blob: file,
    filename: filename ?? (file instanceof File ? file.name : 'upload.bin'),
  } satisfies StoredMedia);
  return id;
}

export async function loadMedia(mediaId: string): Promise<StoredMedia | null> {
  const row = await idbGet<StoredMedia>(MEDIA_STORE, mediaId);
  return row ?? null;
}

export async function deleteMedia(mediaId: string | undefined): Promise<void> {
  if (!mediaId) return;
  try {
    await idbDelete(MEDIA_STORE, mediaId);
  } catch {
    // A leftover blob is harmless; the op is already gone.
  }
}

async function deleteAllMedia(op: OutboxOp): Promise<void> {
  await deleteMedia(op.mediaId);
  for (const id of op.mediaIds ?? []) await deleteMedia(id);
}

/**
 * Add an op with the same collapse rules as the mobile outbox:
 * - an update to an unsynced create merges into the create;
 * - a delete of an unsynced create drops both;
 * - ops sharing a dedupeKey replace each other.
 */
export async function enqueueOp(input: EnqueueInput): Promise<OutboxOp> {
  const items = await readAll();

  if (input.tempId) {
    const createIndex = items.findIndex(
      (op) => op.ownerId === input.ownerId && op.tempId === input.tempId && op.kind.endsWith('.create'),
    );
    if (createIndex >= 0 && input.kind.endsWith('.update')) {
      const create = items[createIndex];
      const merged: OutboxOp = {
        ...create,
        body: { ...(create.body as Record<string, unknown> | undefined), ...(input.body as Record<string, unknown> | undefined) },
      };
      await writeOp(merged);
      notifyChanged();
      return merged;
    }
    if (createIndex >= 0 && input.kind.endsWith('.delete')) {
      const related = items.filter((op) => op.ownerId === input.ownerId && op.tempId === input.tempId);
      for (const op of related) {
        await deleteOp(op.id);
        await deleteAllMedia(op);
      }
      notifyChanged();
      return {
        id: newClientId(), ownerId: input.ownerId, kind: input.kind, method: input.method,
        path: input.path, tempId: input.tempId, queuedAt: Date.now(), attempts: 0,
      };
    }
  }

  if (input.dedupeKey) {
    for (const op of items) {
      if (op.ownerId === input.ownerId && op.dedupeKey === input.dedupeKey) await deleteOp(op.id);
    }
  }

  const op: OutboxOp = {
    id: newClientId(),
    ownerId: input.ownerId,
    kind: input.kind,
    method: input.method,
    path: input.path,
    body: input.body,
    clientId: input.clientId,
    tempId: input.tempId,
    dedupeKey: input.dedupeKey,
    mediaId: input.mediaId,
    mediaIds: input.mediaIds,
    queuedAt: Date.now(),
    attempts: 0,
  };
  await writeOp(op);
  notifyChanged();
  return op;
}

export async function removeOp(id: string): Promise<void> {
  await deleteOp(id);
  notifyChanged();
}

/** Local placeholder id -> server id for ops queued behind a create. */
export function readIdMap(): Record<string, string> {
  try {
    const raw = localStorage.getItem(ID_MAP_KEY);
    const parsed = raw ? JSON.parse(raw) : {};
    return parsed && typeof parsed === 'object' ? (parsed as Record<string, string>) : {};
  } catch {
    return {};
  }
}

function writeIdMap(map: Record<string, string>): void {
  try {
    if (Object.keys(map).length === 0) localStorage.removeItem(ID_MAP_KEY);
    else localStorage.setItem(ID_MAP_KEY, JSON.stringify(map));
  } catch {
    // Storage full: the queue still works, ids just do not get rewritten.
  }
}

function resolveText(value: string, idMap: Record<string, string>): string {
  let resolved = value;
  for (const [temp, server] of Object.entries(idMap)) resolved = resolved.split(temp).join(server);
  return resolved;
}

function resolveBody(body: unknown, idMap: Record<string, string>): unknown {
  if (!body || Object.keys(idMap).length === 0) return body;
  return JSON.parse(resolveText(JSON.stringify(body), idMap)) as unknown;
}

function extractId(response: unknown): string | null {
  let data = response as Record<string, unknown> | undefined;
  if (data && typeof data === 'object' && 'data' in data) data = data.data as Record<string, unknown>;
  if (data && typeof data === 'object' && 'id' in data) return String(data.id);
  // Upload endpoints answer with a url; a chained send references it by
  // placeholder, resolved through the same id map.
  if (data && typeof data === 'object' && 'url' in data) return String(data.url);
  return null;
}

export function isRetryableOutboxError(error: unknown): boolean {
  const status = (error as { response?: { status?: number } })?.response?.status;
  if (!status) return true;
  if (status >= 500) return true;
  return status === 401 || status === 403 || status === 408 || status === 429;
}

export interface OutboxSendRequest {
  method: string;
  path: string;
  body?: unknown;
  /** Present for media ops: the stored file(s) to send as multipart. */
  file?: Blob;
  filename?: string;
  files?: Array<{ blob: Blob; filename: string }>;
}

export type OutboxSender = (op: OutboxSendRequest) => Promise<unknown>;

export interface FlushOptions {
  /** Test seam: supplies stored media without IndexedDB. */
  loadMedia?: (mediaId: string) => Promise<{ blob: Blob; filename: string } | null>;
}

let inFlight: { ownerId: string; promise: Promise<OutboxFlushResult> } | null = null;

async function runFlush(
  ownerId: string,
  send: OutboxSender,
  options?: FlushOptions,
): Promise<OutboxFlushResult> {
  const load = options?.loadMedia ?? ((id: string) => loadMedia(id));
  const idMap = readIdMap();
  const ops = await pendingOps(ownerId);
  let synced = 0;
  let failed = 0;

  for (const op of ops) {
    try {
      const mediaIds = [op.mediaId, ...(op.mediaIds ?? [])].filter(
        (id): id is string => !!id,
      );
      const files: Array<{ blob: Blob; filename: string }> = [];
      let missingMedia = false;
      for (const mediaId of mediaIds) {
        const media = await load(mediaId);
        if (!media) {
          missingMedia = true;
          break;
        }
        files.push({ blob: media.blob, filename: media.filename });
      }
      if (missingMedia) {
        // The file is gone (storage evicted): retrying cannot help, and
        // sending the fields without it would write a broken row.
        await deleteOp(op.id);
        await deleteAllMedia(op);
        failed += 1;
        continue;
      }
      const response = await send({
        method: op.method,
        path: resolveText(op.path, idMap),
        body: resolveBody(op.body, idMap),
        file: files[0]?.blob,
        filename: files[0]?.filename,
        files: files.length ? files : undefined,
      });
      if (op.tempId) {
        const serverId = extractId(response);
        if (serverId) {
          idMap[op.tempId] = serverId;
          writeIdMap(idMap);
        }
      }
      await deleteOp(op.id);
      // Hybrid retention: keep the local blob for offline review.
      const retain =
        op.body && typeof op.body === 'object' &&
        (op.body as Record<string, unknown>)._retain === true;
      if (!retain) await deleteAllMedia(op);
      synced += 1;
    } catch (error) {
      if (isRetryableOutboxError(error)) {
        await writeOp({
          ...op,
          attempts: op.attempts + 1,
          lastError: String(error).slice(0, 300),
        });
        break;
      }
      await deleteOp(op.id);
      await deleteAllMedia(op);
      failed += 1;
    }
  }

  // Prune mappings nothing queued can reference any more.
  const remainingOps = await pendingOps(ownerId);
  const text = remainingOps.map((op) => `${op.path} ${JSON.stringify(op.body ?? '')}`).join('\n');
  for (const key of Object.keys(idMap)) {
    if (!text.includes(key)) delete idMap[key];
  }
  writeIdMap(idMap);

  const remaining = remainingOps.length;
  if (synced || failed) {
    notifyChanged();
    if (synced && typeof window !== 'undefined') {
      window.dispatchEvent(new CustomEvent(OUTBOX_SYNCED, { detail: { synced, failed } }));
    }
  }
  return { synced, failed, remaining };
}

/** Replay every queued op for this account, oldest first. */
export function flushOutbox(
  ownerId: string | null,
  send: OutboxSender,
  options?: FlushOptions,
): Promise<OutboxFlushResult> {
  if (!ownerId) return Promise.resolve({ synced: 0, failed: 0, remaining: 0 });
  if (inFlight) {
    if (inFlight.ownerId === ownerId) return inFlight.promise;
    return inFlight.promise.then(() => flushOutbox(ownerId, send, options));
  }
  const promise = runFlush(ownerId, send, options).finally(() => {
    inFlight = null;
  });
  inFlight = { ownerId, promise };
  return promise;
}

/** Test hook: clear both stores between cases. */
export async function clearOutboxForTests(): Promise<void> {
  for (const op of await readAll()) await deleteOp(op.id);
  writeFallback([]);
  writeIdMap({});
}
