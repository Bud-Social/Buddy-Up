/**
 * Device-only notes and the unified log sync mode (privacy preference).
 *
 * Log sync modes:
 * - `online`: upload now, or queue and upload when connectivity returns;
 *   the local copy is removed after the server accepts it.
 * - `offline`: never upload. Entries live only on this device.
 * - `hybrid`: upload/queue like `online`, but retain the local copy and log
 *   record, so the item stays reviewable offline forever.
 *
 * The old boolean keep-notes-locally flag is kept in step for compatibility
 * (`offline` == keep-local). Stored in localStorage so it applies offline
 * and takes effect immediately.
 */

const KEEP_LOCAL_KEY = 'buddyup.keep-notes-local';
const MODE_KEY = 'buddyup.log-sync-mode';
const NOTES_KEY = 'buddyup.local-notes';

export type LogSyncMode = 'online' | 'offline' | 'hybrid';

/**
 * Packaging hook for the premium log-sync features (hybrid retention and
 * per-item mode choices). No user-premium entitlement exists yet, so this
 * is open to everyone for now; flip when billing lands.
 */
export const LOG_SYNC_PREMIUM_ENABLED = true;

export function logSyncMode(): LogSyncMode {
  try {
    const stored = localStorage.getItem(MODE_KEY);
    if (stored === 'offline' || stored === 'hybrid') return stored;
    if (stored === 'online') return 'online';
    return localStorage.getItem(KEEP_LOCAL_KEY) === '1' ? 'offline' : 'online';
  } catch {
    return 'online';
  }
}

export function setLogSyncMode(mode: LogSyncMode): void {
  try {
    localStorage.setItem(MODE_KEY, mode);
    if (mode === 'offline') localStorage.setItem(KEEP_LOCAL_KEY, '1');
    else localStorage.removeItem(KEEP_LOCAL_KEY);
  } catch {
    // Storage unavailable: the preference simply does not persist.
  }
}

/** Resolve the effective mode, downgrading hybrid when premium is off. */
export function resolveLogSyncMode(perItem?: LogSyncMode | null): LogSyncMode {
  const mode = perItem ?? logSyncMode();
  if (!LOG_SYNC_PREMIUM_ENABLED && mode === 'hybrid') return 'online';
  return mode;
}

export type LocalNoteTarget = 'routine' | 'activity' | 'countdown';

export interface LocalNote {
  id: string;
  targetType: LocalNoteTarget;
  targetId: string;
  text: string;
  createdAt: number;
}

export function keepNotesLocalEnabled(): boolean {
  return logSyncMode() === 'offline';
}

export function setKeepNotesLocalEnabled(value: boolean): void {
  setLogSyncMode(value ? 'offline' : 'online');
}

export function listLocalNotes(): LocalNote[] {
  try {
    const raw = localStorage.getItem(NOTES_KEY);
    const parsed = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed) ? (parsed as LocalNote[]) : [];
  } catch {
    return [];
  }
}

export function saveLocalNote(
  targetType: LocalNoteTarget,
  targetId: string,
  text: string,
): void {
  const trimmed = text.trim();
  if (!trimmed) return;
  const notes = listLocalNotes();
  notes.push({
    id: `${Date.now()}-${Math.random().toString(36).slice(2, 10)}`,
    targetType,
    targetId,
    text: trimmed,
    createdAt: Date.now(),
  });
  try {
    localStorage.setItem(NOTES_KEY, JSON.stringify(notes.slice(-500)));
  } catch {
    // Quota exceeded: the note is lost, but never uploaded by accident.
  }
}

/* ------------------------------------------------------------------ */
/* Local media logs (offline-only entries + hybrid retained copies).    */
/* Blobs live in the IndexedDB media store; this index is metadata.     */
/* ------------------------------------------------------------------ */

const LOCAL_MEDIA_KEY = 'buddyup.local-media-logs';

export interface LocalMediaLog {
  id: string;
  targetType: 'routine_highlight' | 'chat_message';
  targetId: string;
  kind: string;
  mediaId: string;
  filename: string;
  clientId: string;
  mode: Exclude<LogSyncMode, 'online'>;
  caption?: string;
  mime?: string;
  body?: string;
  durationMs?: number;
  tempId?: string;
  metadata?: Record<string, unknown>;
  createdAt: number;
}

export function listLocalMediaLogs(): LocalMediaLog[] {
  try {
    const raw = localStorage.getItem(LOCAL_MEDIA_KEY);
    const parsed = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed) ? (parsed as LocalMediaLog[]) : [];
  } catch {
    return [];
  }
}

export function saveLocalMediaLog(log: Omit<LocalMediaLog, 'id' | 'createdAt'>): LocalMediaLog {
  const record: LocalMediaLog = {
    ...log,
    id: `${Date.now()}-${Math.random().toString(36).slice(2, 10)}`,
    createdAt: Date.now(),
  };
  const logs = listLocalMediaLogs().filter((l) => l.clientId !== record.clientId);
  logs.push(record);
  try {
    localStorage.setItem(LOCAL_MEDIA_KEY, JSON.stringify(logs.slice(-300)));
  } catch {
    // Quota exceeded: the blob may still be queued for upload.
  }
  return record;
}

export function localMediaLogsFor(
  targetType: LocalMediaLog['targetType'],
  targetId: string,
): LocalMediaLog[] {
  return listLocalMediaLogs().filter(
    (l) => l.targetType === targetType && l.targetId === targetId,
  );
}
