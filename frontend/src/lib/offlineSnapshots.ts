/**
 * Last-known server lists, so an offline cold start still renders.
 *
 * Snapshots are keyed by account (`<resource>:<ownerId>`) and cleared on
 * logout: they are copies of personal data, unlike the owner-scoped outbox,
 * which survives logout so unsynced work is never lost.
 */

import { SNAPSHOT_STORE, idbDelete, idbGet, idbGetAll, idbPut } from './offlineDb';

interface SnapshotRow<T> {
  key: string;
  data: T;
  savedAt: number;
}

const FALLBACK_PREFIX = 'buddyup-snapshot:';

export function snapshotKey(resource: string, ownerId: string | null): string {
  return `${resource}:${ownerId ?? 'anon'}`;
}

export async function readSnapshot<T>(key: string): Promise<T | null> {
  try {
    const row = await idbGet<SnapshotRow<T>>(SNAPSHOT_STORE, key);
    return row?.data ?? null;
  } catch {
    try {
      const raw = localStorage.getItem(FALLBACK_PREFIX + key);
      return raw ? (JSON.parse(raw) as T) : null;
    } catch {
      return null;
    }
  }
}

export async function writeSnapshot<T>(key: string, data: T): Promise<void> {
  try {
    await idbPut(SNAPSHOT_STORE, { key, data, savedAt: Date.now() } satisfies SnapshotRow<T>);
  } catch {
    try {
      localStorage.setItem(FALLBACK_PREFIX + key, JSON.stringify(data));
    } catch {
      // Quota exceeded: caching is an optimisation, never a blocker.
    }
  }
}

/** Read-modify-write the snapshot (used to fold a queued mutation in). */
export async function updateSnapshot<T>(
  key: string,
  apply: (current: T | null) => T,
): Promise<void> {
  await writeSnapshot(key, apply(await readSnapshot<T>(key)));
}

/** Drop every cached list. Called on logout (shared-device hygiene). */
export async function clearAllSnapshots(): Promise<void> {
  try {
    const rows = await idbGetAll<SnapshotRow<unknown>>(SNAPSHOT_STORE);
    for (const row of rows) await idbDelete(SNAPSHOT_STORE, row.key);
  } catch {
    // IndexedDB unavailable: fall through to the localStorage fallback.
  }
  try {
    const keys: string[] = [];
    for (let i = 0; i < localStorage.length; i += 1) {
      const key = localStorage.key(i);
      if (key?.startsWith(FALLBACK_PREFIX)) keys.push(key);
    }
    for (const key of keys) localStorage.removeItem(key);
  } catch {
    // No storage.
  }
}
