import { create } from 'zustand';
import { persist, createJSONStorage } from 'zustand/middleware';
import { countdownsApi } from '@/api/countdowns';
import { enqueueOp, isRetryableOutboxError, newClientId } from '@/lib/offlineOutbox';
import { readSnapshot, snapshotKey, writeSnapshot } from '@/lib/offlineSnapshots';
import type {
  UserCountdown,
  CountdownTemplate,
  CountdownSignal,
  CreateUserCountdown,
} from '@/types/countdowns';
import { useAuthStore } from './authStore';

const ownerId = (): string | null => useAuthStore.getState().user?.id ?? null;
const cacheKey = (resource: string) => snapshotKey(resource, ownerId());

/** A locally-created row that has not reached the server yet. */
const isPendingId = (id: string) => id.startsWith('client:');

function optimisticCountdown(payload: CreateUserCountdown, tempId: string): UserCountdown {
  const now = new Date().toISOString();
  return {
    id: tempId,
    template: payload.template ?? null,
    template_detail: null,
    custom_reason: payload.custom_reason ?? '',
    countdown_type: payload.countdown_type ?? 'manual',
    unit: payload.unit ?? 'days',
    current_count: 0,
    target_count: payload.target_count ?? 0,
    start_date: payload.start_date ?? now.slice(0, 10),
    last_checkin_at: null,
    last_auto_advance_at: null,
    auto_advance_signal: payload.auto_advance_signal ?? null,
    is_active: true,
    completed_at: null,
    days_since_start: 0,
    display_reason: payload.custom_reason || 'Countdown',
    display_icon: '📅',
    created_at: now,
    updated_at: now,
    elapsed_units: 0,
    run_started_at: null,
    run_elapsed_seconds: 0,
    next_checkin_at: null,
    last_reset_at: null,
    visibility: payload.visibility,
    direction: payload.direction,
  };
}

interface CountdownsState {
  templates: CountdownTemplate[];
  countdowns: UserCountdown[];
  signals: CountdownSignal[];
  loading: boolean;
  error: string | null;

  fetchTemplates: () => Promise<void>;
  fetchCountdowns: (is_active?: boolean) => Promise<void>;
  fetchSignals: () => Promise<void>;
  createCountdown: (payload: CreateUserCountdown) => Promise<UserCountdown>;
  checkIn: (id: string) => Promise<void>;
  resetCountdown: (id: string) => Promise<void>;
  updateCountdown: (id: string, payload: Partial<CreateUserCountdown>) => Promise<void>;
  deleteCountdown: (id: string) => Promise<void>;
  setTemplates: (templates: CountdownTemplate[]) => void;
}

export const useCountdownsStore = create<CountdownsState>()(
  persist(
    (set, get) => ({
      templates: [],
      countdowns: [],
      signals: [],
      loading: false,
      error: null,

      fetchTemplates: async () => {
        set({ loading: true, error: null });
        try {
          const templates = await countdownsApi.listTemplates();
          set({ templates, loading: false });
          await writeSnapshot(cacheKey('countdownTemplates'), templates);
        } catch (err: any) {
          const cached = await readSnapshot<CountdownTemplate[]>(cacheKey('countdownTemplates'));
          set({
            templates: cached ?? get().templates,
            error: cached ? null : (err?.response?.data?.message || 'Failed to load templates'),
            loading: false,
          });
        }
      },

      fetchSignals: async () => {
        try {
          const signals = await countdownsApi.listSignals();
          set({ signals });
        } catch {
          // The picker falls back to a static list when this is unavailable.
        }
      },

      fetchCountdowns: async (is_active) => {
        set({ loading: true, error: null });
        try {
          const countdowns = await countdownsApi.listCountdowns({ is_active });
          set({ countdowns, loading: false });
          await writeSnapshot(cacheKey('countdowns'), countdowns);
        } catch (err: any) {
          // Offline cold start: show the last known list rather than nothing.
          const cached = await readSnapshot<UserCountdown[]>(cacheKey('countdowns'));
          set({
            countdowns: cached ?? get().countdowns,
            error: cached ? null : (err?.response?.data?.message || 'Failed to load countdowns'),
            loading: false,
          });
        }
      },

      createCountdown: async (payload) => {
        set({ loading: true, error: null });
        const clientId = newClientId();
        const body = { ...payload, client_id: clientId };
        try {
          const created = await countdownsApi.createCountdown(body);
          set((state) => ({
            countdowns: [created, ...state.countdowns],
            loading: false,
          }));
          await writeSnapshot(cacheKey('countdowns'), get().countdowns);
          return created;
        } catch (err: any) {
          const owner = ownerId();
          if (owner && isRetryableOutboxError(err)) {
            const tempId = `client:${clientId}`;
            await enqueueOp({
              ownerId: owner,
              kind: 'countdown.create',
              method: 'POST',
              path: '/countdowns/',
              body,
              clientId,
              tempId,
            });
            const optimistic = optimisticCountdown(payload, tempId);
            set((state) => ({
              countdowns: [optimistic, ...state.countdowns],
              loading: false,
              error: 'Saved offline — it will sync when you reconnect.',
            }));
            await writeSnapshot(cacheKey('countdowns'), get().countdowns);
            return optimistic;
          }
          set({ error: err?.response?.data?.message || 'Failed to create countdown', loading: false });
          throw err;
        }
      },

      checkIn: async (id) => {
        const target = get().countdowns.find((c) => c.id === id);
        if (target && isPendingId(id)) {
          set({ error: 'This countdown is still syncing — check in once it is saved.' });
          return;
        }
        try {
          const updated = await countdownsApi.checkIn(id);
          set((state) => ({
            countdowns: state.countdowns.map((c) => (c.id === id ? updated : c)),
          }));
          await writeSnapshot(cacheKey('countdowns'), get().countdowns);
        } catch (err: any) {
          const owner = ownerId();
          if (owner && target && isRetryableOutboxError(err)) {
            const now = new Date();
            const bucket = target.unit === 'hours'
              ? `${now.toISOString().slice(0, 13)}`
              : now.toISOString().slice(0, 10);
            await enqueueOp({
              ownerId: owner,
              kind: 'countdown.checkin',
              method: 'POST',
              path: `/countdowns/${id}/checkin/`,
              dedupeKey: `countdown.checkin:${id}:${bucket}`,
            });
            set((state) => ({
              countdowns: state.countdowns.map((c) =>
                c.id === id
                  ? {
                      ...c,
                      current_count: c.current_count + 1,
                      checkin_count: (c.checkin_count ?? 0) + 1,
                      last_checkin_at: now.toISOString(),
                    }
                  : c,
              ),
              error: 'Saved offline — it will sync when you reconnect.',
            }));
            await writeSnapshot(cacheKey('countdowns'), get().countdowns);
            return;
          }
          set({ error: err?.response?.data?.message || 'Check-in failed' });
          throw err;
        }
      },

      resetCountdown: async (id) => {
        const target = get().countdowns.find((c) => c.id === id);
        if (target && isPendingId(id)) {
          set({ error: 'This countdown is still syncing — reset it once it is saved.' });
          return;
        }
        try {
          const updated = await countdownsApi.reset(id);
          set((state) => ({
            countdowns: state.countdowns.map((c) => (c.id === id ? updated : c)),
          }));
          await writeSnapshot(cacheKey('countdowns'), get().countdowns);
        } catch (err: any) {
          const owner = ownerId();
          if (owner && target && isRetryableOutboxError(err)) {
            await enqueueOp({
              ownerId: owner,
              kind: 'countdown.reset',
              method: 'POST',
              path: `/countdowns/${id}/reset/`,
              dedupeKey: `countdown.reset:${id}`,
            });
            set((state) => ({
              countdowns: state.countdowns.map((c) =>
                c.id === id ? { ...c, current_count: 0, last_checkin_at: null } : c,
              ),
              error: 'Saved offline — it will sync when you reconnect.',
            }));
            await writeSnapshot(cacheKey('countdowns'), get().countdowns);
            return;
          }
          set({ error: err?.response?.data?.message || 'Reset failed' });
          throw err;
        }
      },

      updateCountdown: async (id, payload) => {
        set({ loading: true, error: null });
        try {
          const updated = await countdownsApi.updateCountdown(id, payload);
          set((state) => ({
            countdowns: state.countdowns.map((c) => (c.id === id ? updated : c)),
            loading: false,
          }));
          await writeSnapshot(cacheKey('countdowns'), get().countdowns);
        } catch (err: any) {
          const owner = ownerId();
          if (owner && isRetryableOutboxError(err)) {
            await enqueueOp({
              ownerId: owner,
              kind: 'countdown.update',
              method: 'PATCH',
              path: `/countdowns/${id}/`,
              body: payload,
              tempId: isPendingId(id) ? id : undefined,
              dedupeKey: `countdown.update:${id}`,
            });
            set((state) => ({
              countdowns: state.countdowns.map((c) => (c.id === id ? { ...c, ...payload } : c)),
              loading: false,
              error: 'Saved offline — it will sync when you reconnect.',
            }));
            await writeSnapshot(cacheKey('countdowns'), get().countdowns);
            return;
          }
          set({ error: err?.response?.data?.message || 'Failed to update countdown', loading: false });
          throw err;
        }
      },

      deleteCountdown: async (id) => {
        set({ loading: true, error: null });
        try {
          await countdownsApi.deleteCountdown(id);
          set((state) => ({
            countdowns: state.countdowns.filter((c) => c.id !== id),
            loading: false,
          }));
          await writeSnapshot(cacheKey('countdowns'), get().countdowns);
        } catch (err: any) {
          const owner = ownerId();
          if (owner && isRetryableOutboxError(err)) {
            await enqueueOp({
              ownerId: owner,
              kind: 'countdown.delete',
              method: 'DELETE',
              path: `/countdowns/${id}/`,
              tempId: isPendingId(id) ? id : undefined,
              dedupeKey: `countdown.delete:${id}`,
            });
            set((state) => ({
              countdowns: state.countdowns.filter((c) => c.id !== id),
              loading: false,
              error: 'Deleted on this device — it will sync when you reconnect.',
            }));
            await writeSnapshot(cacheKey('countdowns'), get().countdowns);
            return;
          }
          set({ error: err?.response?.data?.message || 'Failed to delete countdown', loading: false });
          throw err;
        }
      },

      setTemplates: (templates) => set({ templates }),
    }),
    {
      name: 'buddyup-countdowns',
      storage: createJSONStorage(() => localStorage),
      partialize: (state) => ({ templates: state.templates }),
    },
  ),
);
