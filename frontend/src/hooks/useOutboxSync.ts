import { useCallback, useEffect, useRef, useState } from 'react';
import { apiClient } from '@/api/client';
import { useAuthStore } from '@/store/authStore';
import { useCountdownsStore } from '@/store/countdownsStore';
import {
  OUTBOX_CHANGED,
  OUTBOX_SYNCED,
  countPendingOps,
  flushOutbox,
  type OutboxSender,
} from '@/lib/offlineOutbox';

const AUTO_SYNC_INTERVAL_MS = 60_000;

/** Replays outbox ops through the shared axios client. Media ops (a file
 * plus scalar fields) go out as multipart form data. */
export const apiOutboxSender: OutboxSender = async ({ method, path, body, file, filename, files }) => {
  const allFiles = files ?? (file ? [{ blob: file, filename: filename ?? 'upload.bin' }] : undefined);
  const forceMultipart = !!(body && typeof body === 'object' && (body as Record<string, unknown>)._multipart);
  const headers: Record<string, string> = {};
  let payload: unknown = body;
  if (body && typeof body === 'object' && '_headers' in (body as Record<string, unknown>)) {
    const { _headers, ...rest } = body as Record<string, unknown> & { _headers?: Record<string, string> };
    Object.assign(headers, _headers ?? {});
    payload = rest;
  }
  if (payload && typeof payload === 'object' && '_retain' in (payload as Record<string, unknown>)) {
    const { _retain, ...rest } = payload as Record<string, unknown>;
    payload = rest;
  }
  if (allFiles?.length || forceMultipart) {
    const form = new FormData();
    const fileField = (payload as Record<string, unknown> | undefined)?._file_field as string | undefined ?? 'file';
    for (const entry of allFiles ?? []) form.append(fileField, entry.blob, entry.filename);
    if (payload && typeof payload === 'object') {
      for (const [key, value] of Object.entries(payload as Record<string, unknown>)) {
        if (value === undefined || value === null || key === '_file_field' || key === '_multipart') continue;
        if (Array.isArray(value)) {
          for (const item of value) form.append(key, String(item));
        } else {
          form.append(key, String(value));
        }
      }
    }
    const response = await apiClient.request({ method, url: path, data: form, headers });
    return response.data;
  }
  const response = await apiClient.request({ method, url: path, data: payload, headers });
  return response.data;
};

/**
 * Keeps the routines/countdowns outbox moving:
 * - on mount, when the browser reconnects, when the tab becomes visible and
 *   on a slow interval;
 * - after a successful pass it refreshes the countdowns store, and fires
 *   OUTBOX_SYNCED so pages with local state (routines) can reload too.
 */
export function useOutboxSync() {
  const ownerId = useAuthStore((s) => s.user?.id ?? null);
  const [pending, setPending] = useState(0);
  const [syncing, setSyncing] = useState(false);
  const syncingRef = useRef(false);

  const refresh = useCallback(async () => {
    setPending(await countPendingOps(ownerId));
  }, [ownerId]);

  const syncNow = useCallback(async () => {
    if (!ownerId || syncingRef.current) return;
    if (typeof navigator !== 'undefined' && navigator.onLine === false) return;
    syncingRef.current = true;
    setSyncing(true);
    try {
      const result = await flushOutbox(ownerId, apiOutboxSender);
      setPending(result.remaining);
      if (result.synced) {
        const countdowns = useCountdownsStore.getState();
        void countdowns.fetchCountdowns();
        void countdowns.fetchTemplates();
      }
    } finally {
      syncingRef.current = false;
      setSyncing(false);
    }
  }, [ownerId]);

  useEffect(() => {
    void refresh();
    void syncNow();
    const onChanged = () => void refresh();
    const onSynced = () => void refresh();
    const onOnline = () => void syncNow();
    const onVisibility = () => {
      if (document.visibilityState === 'visible') {
        void refresh();
        void syncNow();
      }
    };
    window.addEventListener(OUTBOX_CHANGED, onChanged);
    window.addEventListener(OUTBOX_SYNCED, onSynced);
    window.addEventListener('online', onOnline);
    document.addEventListener('visibilitychange', onVisibility);
    const interval = window.setInterval(() => void syncNow(), AUTO_SYNC_INTERVAL_MS);
    return () => {
      window.removeEventListener(OUTBOX_CHANGED, onChanged);
      window.removeEventListener(OUTBOX_SYNCED, onSynced);
      window.removeEventListener('online', onOnline);
      document.removeEventListener('visibilitychange', onVisibility);
      window.clearInterval(interval);
    };
  }, [refresh, syncNow]);

  return { ownerId, pending, syncing, syncNow, refresh };
}
