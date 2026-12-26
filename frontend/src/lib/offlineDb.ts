/**
 * One IndexedDB for every offline feature.
 *
 * Activities, the mutation outbox and read snapshots each need durable local
 * storage, and two modules opening the same database at different versions
 * is a VersionError waiting to happen (the second open fails once the first
 * has upgraded). So the schema lives here, in one upgrade handler:
 *
 * - activities: the existing offline activity queue (keyPath clientId)
 * - outbox:     queued routines/countdown mutations (keyPath id)
 * - media:      highlight files waiting to upload (keyPath id) — Blobs do not
 *               belong in the JSON outbox rows or the localStorage fallback
 * - snapshots:  last-known lists for offline reads (keyPath key)
 *
 * Everything degrades to the caller's own fallback when IndexedDB is
 * unavailable (private windows in some browsers).
 */

export const DB_NAME = 'buddyup-offline';
export const DB_VERSION = 3;
export const ACTIVITY_STORE = 'activities';
export const OUTBOX_STORE = 'outbox';
export const SNAPSHOT_STORE = 'snapshots';
export const MEDIA_STORE = 'media';

let dbPromise: Promise<IDBDatabase> | null = null;

export function openOfflineDb(): Promise<IDBDatabase> {
  if (dbPromise) return dbPromise;
  dbPromise = new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const request = indexedDB.open(DB_NAME, DB_VERSION);
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains(ACTIVITY_STORE)) {
        db.createObjectStore(ACTIVITY_STORE, { keyPath: 'clientId' });
      }
      if (!db.objectStoreNames.contains(OUTBOX_STORE)) {
        db.createObjectStore(OUTBOX_STORE, { keyPath: 'id' });
      }
      if (!db.objectStoreNames.contains(SNAPSHOT_STORE)) {
        db.createObjectStore(SNAPSHOT_STORE, { keyPath: 'key' });
      }
      if (!db.objectStoreNames.contains(MEDIA_STORE)) {
        db.createObjectStore(MEDIA_STORE, { keyPath: 'id' });
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error ?? new Error('Could not open IndexedDB'));
    request.onblocked = () => reject(new Error('IndexedDB blocked'));
  });
  return dbPromise;
}

/** Test hook: forget the cached connection between cases. */
export function resetOfflineDb(): void {
  dbPromise = null;
}

export async function idbGetAll<T>(store: string): Promise<T[]> {
  const db = await openOfflineDb();
  return new Promise<T[]>((resolve, reject) => {
    const tx = db.transaction(store, 'readonly');
    const request = tx.objectStore(store).getAll();
    request.onsuccess = () => resolve((request.result as T[]) ?? []);
    request.onerror = () => reject(request.error ?? new Error('Could not read from IndexedDB'));
  });
}

export async function idbGet<T>(store: string, key: IDBValidKey): Promise<T | undefined> {
  const db = await openOfflineDb();
  return new Promise<T | undefined>((resolve, reject) => {
    const tx = db.transaction(store, 'readonly');
    const request = tx.objectStore(store).get(key);
    request.onsuccess = () => resolve(request.result as T | undefined);
    request.onerror = () => reject(request.error ?? new Error('Could not read from IndexedDB'));
  });
}

export async function idbPut(store: string, value: unknown): Promise<void> {
  const db = await openOfflineDb();
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(store, 'readwrite');
    tx.objectStore(store).put(value);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error ?? new Error('Could not write to IndexedDB'));
    tx.onabort = () => reject(tx.error ?? new Error('IndexedDB write aborted'));
  });
}

export async function idbDelete(store: string, key: IDBValidKey): Promise<void> {
  const db = await openOfflineDb();
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(store, 'readwrite');
    tx.objectStore(store).delete(key);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error ?? new Error('Could not delete from IndexedDB'));
    tx.onabort = () => reject(tx.error ?? new Error('IndexedDB delete aborted'));
  });
}
