import { useCallback, useEffect, useState } from 'react';
import {
  Calendar, Activity, Dumbbell, Heart, X, Plus, Pencil, Check,
  ArrowDown, ArrowUp, Camera, Mic, Video, Trash2, Image as ImageIcon,
  Share2, Bell, Clock, ChevronDown, Zap,
} from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Modal } from '@/components/ui/Modal';
import { Input } from '@/components/ui/Input';
import { Badge } from '@/components/ui/Badge';
import { countdownsApi } from '@/api/countdowns';
import { profilesApi } from '@/api/profiles';
import { enqueueOp, isRetryableOutboxError, loadMedia, newClientId, storeMedia } from '@/lib/offlineOutbox';
import { readSnapshot, snapshotKey, writeSnapshot } from '@/lib/offlineSnapshots';
import { keepNotesLocalEnabled, saveLocalNote, logSyncMode, resolveLogSyncMode, localMediaLogsFor, saveLocalMediaLog, LOG_SYNC_PREMIUM_ENABLED, type LogSyncMode } from '@/lib/offlineNotes';
import { useAuthStore } from '@/store/authStore';
import type { Profile } from '@/types';
import type {
  Routine, CreateRoutine, RoutineType, HighlightKind, RoutineHighlight,
  RoutinePartner, RoutineCheckIn,
} from '@/types/countdowns';

const ROUTINE_TYPES: { key: RoutineType; label: string; icon: typeof Dumbbell; color: string; bg: string; hint: string }[] = [
  { key: 'walk', label: 'Walking', icon: Activity, color: 'text-buddy-green', bg: 'bg-buddy-green/10', hint: '5,000 steps' },
  { key: 'run', label: 'Running', icon: Activity, color: 'text-buddy-red', bg: 'bg-buddy-red/10', hint: '5 km' },
  { key: 'cycle', label: 'Cycling', icon: Activity, color: 'text-buddy-electric', bg: 'bg-buddy-electric/10', hint: '10 km' },
  { key: 'hike', label: 'Hiking', icon: Activity, color: 'text-buddy-orange', bg: 'bg-buddy-orange/10', hint: '5 km' },
  { key: 'workout', label: 'Workout', icon: Dumbbell, color: 'text-buddy-gold', bg: 'bg-buddy-gold/10', hint: '30 min' },
  { key: 'gym', label: 'Gym', icon: Dumbbell, color: 'text-buddy-blue', bg: 'bg-buddy-blue/10', hint: '4 sessions' },
  { key: 'other', label: 'Other', icon: Activity, color: 'text-buddy-text-secondary', bg: 'bg-buddy-surface-raised', hint: 'Custom' },
];

// Monday first, matching the backend contract (0 = Monday).
const ROUTINE_DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const ACTIVATION_OPTIONS = [
  { key: 'week', label: 'Weekly' },
  { key: 'month', label: 'Monthly' },
  { key: 'holiday', label: 'Holiday' },
] as const;
const REMINDER_PRESETS = [0, 5, 15, 30, 60];
const OVERLAY_OPTIONS = [
  { key: 'top', label: 'Top' },
  { key: 'middle', label: 'Middle' },
  { key: 'bottom', label: 'Bottom' },
] as const;

function routineIcon(type: RoutineType) {
  return ROUTINE_TYPES.find((t) => t.key === type)?.icon || Activity;
}

function routineColors(type: RoutineType) {
  return ROUTINE_TYPES.find((t) => t.key === type) || ROUTINE_TYPES[0];
}

export default function Routines() {
  const ownerId = useAuthStore((s) => s.user?.id ?? null);
  const [routines, setRoutines] = useState<Routine[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [customType, setCustomType] = useState('');
  const [showCustomInput, setShowCustomInput] = useState(false);

  // Routine editor + studio modal
  const [editing, setEditing] = useState<Routine | null>(null);
  const [draft, setDraft] = useState<CreateRoutine>({ type: 'walk', target: 30, unit: 'min' });
  const [studioTab, setStudioTab] = useState<'edit' | 'highlights' | 'share'>('edit');
  const [highlightTab, setHighlightTab] = useState<HighlightKind>('photo');
  const [highlightMode, setHighlightMode] = useState<LogSyncMode>(() => logSyncMode());
  const [highlights, setHighlights] = useState<RoutineHighlight[]>([]);
  const [highlightBusy, setHighlightBusy] = useState(false);
  const [studioError, setStudioError] = useState<string | null>(null);

  // Share controls
  const [shareAsStory, setShareAsStory] = useState(true);
  const [shareOverlay, setShareOverlay] = useState<'top' | 'middle' | 'bottom'>('middle');
  const [shareVisibility, setShareVisibility] = useState('public');
  const [shareBody, setShareBody] = useState('');
  const [shareBusy, setShareBusy] = useState(false);
  const [shareMessage, setShareMessage] = useState<string | null>(null);

  // Accountability partners (share/studio tab) + per-routine card tally
  const [partnersByRoutine, setPartnersByRoutine] = useState<Record<string, RoutinePartner[]>>({});
  const [partnerQuery, setPartnerQuery] = useState('');
  const [partnerResults, setPartnerResults] = useState<Profile[]>([]);
  const [partnerSearching, setPartnerSearching] = useState(false);
  const [partnerBusy, setPartnerBusy] = useState<string | null>(null);
  const [partnerError, setPartnerError] = useState<string | null>(null);
  const [partnerMessage, setPartnerMessage] = useState<string | null>(null);
  const currentProfile = useAuthStore((s) => s.profile);

  // Check-in logs (expandable per routine)
  const [logsExpandedId, setLogsExpandedId] = useState<string | null>(null);
  const [routineLogs, setRoutineLogs] = useState<RoutineCheckIn[]>([]);
  const [logsLoadingId, setLogsLoadingId] = useState<string | null>(null);
  const [logsError, setLogsError] = useState<string | null>(null);

  // Public / partner-seeking discovery + join
  const [publicRoutines, setPublicRoutines] = useState<Routine[]>([]);
  const [joiningId, setJoiningId] = useState<string | null>(null);
  const [discoveryMessage, setDiscoveryMessage] = useState<string | null>(null);

  // Check-in modal for manual routines
  const [checkInRoutine, setCheckInRoutine] = useState<Routine | null>(null);
  const [checkInNote, setCheckInNote] = useState('');
  const [checkInValue, setCheckInValue] = useState('');
  const [checkInBusy, setCheckInBusy] = useState(false);

  /** Queue one mutation for replay. Returns false when nobody is signed in. */
  const queueOffline = useCallback(
    async (input: {
      kind: string;
      method: 'POST' | 'PATCH' | 'DELETE';
      path: string;
      body?: unknown;
      clientId?: string;
      tempId?: string;
      dedupeKey?: string;
      mediaId?: string;
    }) => {
      if (!ownerId) return false;
      await enqueueOp({ ownerId, ...input });
      return true;
    },
    [ownerId],
  );

  const loadPartners = useCallback(async (routineId: string): Promise<RoutinePartner[]> => {
    if (typeof countdownsApi.getRoutinePartners !== 'function') return [];
    try {
      const partners = await countdownsApi.getRoutinePartners(routineId);
      const list = Array.isArray(partners) ? partners : [];
      setPartnersByRoutine((prev) => ({ ...prev, [routineId]: list }));
      setRoutines((prev) => prev.map((r) => (r.id === routineId ? { ...r, partners: list } : r)));
      return list;
    } catch {
      return [];
    }
  }, []);

  const fetchRoutines = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const data = await countdownsApi.listRoutines();
      const list = Array.isArray(data) ? data : [];
      setRoutines(list);
      // Partners ship inside the list payload now: no per-routine requests.
      await writeSnapshot(snapshotKey('routines', ownerId), list);
    } catch (err: any) {
      // Offline cold start: show the last known workspace instead of nothing.
      const cached = await readSnapshot<Routine[]>(snapshotKey('routines', ownerId));
      if (cached) {
        setRoutines(cached);
        setError(null);
      } else {
        setError(err?.response?.data?.message || 'Failed to load routines');
      }
    } finally {
      setLoading(false);
    }
  }, [loadPartners, ownerId]);

  useEffect(() => {
    const onSynced = () => { void fetchRoutines(); };
    window.addEventListener('buddyup:outbox-synced', onSynced);
    return () => window.removeEventListener('buddyup:outbox-synced', onSynced);
  }, [fetchRoutines]);

  useEffect(() => {
    fetchRoutines();
    if (typeof countdownsApi.listPublicRoutines === 'function') {
      countdownsApi
        .listPublicRoutines()
        .then((list) => setPublicRoutines(Array.isArray(list) ? list : []))
        .catch(() => setPublicRoutines([]));
    }
  }, [fetchRoutines]);

  const joinPublicRoutine = async (routine: Routine) => {
    setJoiningId(routine.id);
    setDiscoveryMessage(null);
    try {
      await countdownsApi.joinRoutine(routine.id);
      setPublicRoutines((prev) => prev.filter((r) => r.id !== routine.id));
      setDiscoveryMessage(
        `Joined ${(routine as { display_name?: string }).display_name || routine.name || 'routine'} — you will get check-in pings.`,
      );
      await fetchRoutines();
    } catch (err: any) {
      setDiscoveryMessage(err?.response?.data?.message || 'Could not join that routine. Try again.');
    } finally {
      setJoiningId(null);
    }
  };

  // Buddy search for partner invites (same profiles search the app uses).
  useEffect(() => {
    if (!editing) return;
    const q = partnerQuery.trim();
    if (q.length < 2) {
      setPartnerResults([]);
      setPartnerSearching(false);
      return;
    }
    setPartnerSearching(true);
    const timer = setTimeout(async () => {
      try {
        const res = await profilesApi.searchProfiles({ q, limit: 6 });
        setPartnerResults(res.data || []);
      } catch {
        setPartnerResults([]);
      } finally {
        setPartnerSearching(false);
      }
    }, 250);
    return () => clearTimeout(timer);
  }, [partnerQuery, editing]);

  const invitePartner = async (username: string) => {
    if (!editing || !username) return;
    setPartnerBusy(username);
    setPartnerError(null);
    setPartnerMessage(null);
    try {
      await countdownsApi.inviteRoutinePartner(editing.id, { username });
      setPartnerMessage(`Invited @${username} to this routine.`);
      setPartnerQuery('');
      setPartnerResults([]);
      await loadPartners(editing.id);
    } catch (err: any) {
      setPartnerError(
        err?.response?.data?.message
          || err?.response?.data?.detail
          || 'Could not invite that buddy. Only a confirmed buddy can be invited.',
      );
    } finally {
      setPartnerBusy(null);
    }
  };

  const respondToPartnerInvite = async (status: 'accepted' | 'declined') => {
    if (!editing) return;
    setPartnerBusy('respond');
    setPartnerError(null);
    setPartnerMessage(null);
    try {
      await countdownsApi.updateRoutinePartner(editing.id, { status });
      setPartnerMessage(status === 'accepted' ? 'You joined this routine.' : 'Invite declined.');
      await loadPartners(editing.id);
    } catch (err: any) {
      setPartnerError(
        err?.response?.data?.message || err?.response?.data?.detail || 'Could not update that invite.',
      );
    } finally {
      setPartnerBusy(null);
    }
  };

  const toggleLogs = async (routine: Routine) => {
    if (logsExpandedId === routine.id) {
      setLogsExpandedId(null);
      setRoutineLogs([]);
      setLogsError(null);
      return;
    }
    setLogsExpandedId(routine.id);
    setLogsLoadingId(routine.id);
    setLogsError(null);
    setRoutineLogs([]);
    try {
      const logs = await countdownsApi.listRoutineCheckIns(routine.id);
      setRoutineLogs(Array.isArray(logs) ? logs : []);
    } catch (err: any) {
      setLogsError(
        err?.response?.data?.message || err?.response?.data?.detail || 'Could not load check-in logs.',
      );
    } finally {
      setLogsLoadingId(null);
    }
  };

  // ── Create ────────────────────────────────────────────────────────────
  const addRoutine = async (typeKey: RoutineType, customName?: string) => {
    const typeInfo = ROUTINE_TYPES.find((t) => t.key === typeKey) || ROUTINE_TYPES[0];
    if (typeKey === 'other' && !customName?.trim()) {
      setShowCustomInput(true);
      return;
    }
    const payload: CreateRoutine = {
      type: typeKey,
      custom_name: typeKey === 'other' ? customName?.trim() : '',
      name: typeKey === 'other' ? customName?.trim() || 'Custom' : typeInfo.label,
      target: typeKey === 'walk' ? 5000
        : typeKey === 'run' || typeKey === 'hike' ? 5
        : typeKey === 'cycle' ? 10
        : typeKey === 'gym' ? 4
        : typeKey === 'workout' ? 30 : 10,
      unit: typeKey === 'walk' ? 'steps'
        : typeKey === 'run' || typeKey === 'cycle' || typeKey === 'hike' ? 'km'
        : typeKey === 'gym' ? 'sessions' : 'min',
      days: [],
      reminder_mode: 'ping',
      visibility: 'private',
    };
    const clientId = newClientId();
    try {
      const created = await countdownsApi.createRoutine(payload);
      setRoutines((prev) => [...prev, created]);
      setCustomType('');
      setShowCustomInput(false);
    } catch (err: any) {
      const tempId = `client:${clientId}`;
      if (
        isRetryableOutboxError(err) &&
        (await queueOffline({
          kind: 'routine.create',
          method: 'POST',
          path: '/countdowns/routines/',
          body: { ...payload, client_id: clientId },
          clientId,
          tempId,
        }))
      ) {
        const now = new Date().toISOString();
        const optimistic: Routine = {
          id: tempId,
          type: payload.type,
          type_label: typeInfo.label,
          custom_name: payload.custom_name ?? '',
          display_name: payload.custom_name || payload.name || typeInfo.label,
          name: payload.name ?? typeInfo.label,
          target: payload.target,
          unit: payload.unit,
          days: payload.days ?? [],
          target_day: payload.target_day ?? null,
          time_of_day: payload.time_of_day ?? null,
          reminder_minutes: payload.reminder_minutes ?? [],
          reminder_mode: payload.reminder_mode,
          visibility: payload.visibility,
          activation: payload.activation ?? 'week',
          tracking: payload.tracking ?? 'app',
          sort_order: routines.length,
          streak: 0,
          completed_today: false,
          last_checkin_at: null,
          is_active: true,
          auto_generated: false,
          checkin_count: 0,
          highlights: [],
          created_at: now,
          updated_at: now,
        };
        setRoutines((prev) => [...prev, optimistic]);
        setCustomType('');
        setShowCustomInput(false);
        setError('Saved offline — it will sync when you reconnect.');
        return;
      }
      setError(err?.response?.data?.message || 'Failed to create routine');
    }
  };

  const submitCustom = () => {
    const trimmed = customType.trim();
    if (!trimmed) return;
    addRoutine('other', trimmed);
  };

  // ── Edit / studio ─────────────────────────────────────────────────────
  const openStudio = async (routine: Routine, tab: typeof studioTab = 'edit') => {
    setStudioError(null);
    setShareMessage(null);
    setPartnerQuery('');
    setPartnerResults([]);
    setPartnerError(null);
    setPartnerMessage(null);
    setEditing(routine);
    setStudioTab(tab);
    setShareBody(`${routine.display_name} — ${routine.streak} day streak.`);
    setDraft({
      type: routine.type,
      name: routine.name,
      custom_name: routine.custom_name,
      target: routine.target,
      unit: routine.unit,
      days: [...routine.days],
      target_day: routine.target_day,
      time_of_day: routine.time_of_day ? routine.time_of_day.slice(0, 5) : null,
      reminder_minutes: [...routine.reminder_minutes],
      reminder_mode: routine.reminder_mode || 'ping',
      visibility: routine.visibility || 'private',
      activation: routine.activation,
      tracking: routine.tracking,
    });
    void loadPartners(routine.id);
    try {
      const items = await countdownsApi.listRoutineHighlights(routine.id);
      setHighlights(await mergeLocalHighlights(routine.id, items));
    } catch {
      setHighlights(await mergeLocalHighlights(routine.id, []));
    }
  };

  const saveDraft = async () => {
    if (!editing) return;
    setStudioError(null);
    try {
      const updated = await countdownsApi.updateRoutine(editing.id, draft);
      setRoutines((prev) => prev.map((r) => (r.id === editing.id ? updated : r)));
      setEditing(updated);
    } catch (err: any) {
      if (
        isRetryableOutboxError(err) &&
        (await queueOffline({
          kind: 'routine.update',
          method: 'PATCH',
          path: `/countdowns/routines/${editing.id}/`,
          body: draft,
          tempId: editing.id.startsWith('client:') ? editing.id : undefined,
          dedupeKey: `routine.update:${editing.id}`,
        }))
      ) {
        const optimistic = { ...editing, ...draft } as Routine;
        setRoutines((prev) => prev.map((r) => (r.id === editing.id ? optimistic : r)));
        setEditing(optimistic);
        setStudioError('Saved offline — it will sync when you reconnect.');
        return;
      }
      setStudioError(err?.response?.data?.message || 'Could not save the routine.');
    }
  };

  const toggleDraftDay = (dayIndex: number) => {
    setDraft((prev) => ({
      ...prev,
      days: (prev.days || []).includes(dayIndex)
        ? (prev.days || []).filter((d) => d !== dayIndex)
        : [...(prev.days || []), dayIndex].sort((a, b) => a - b),
    }));
  };

  const toggleReminder = (minutes: number) => {
    setDraft((prev) => ({
      ...prev,
      reminder_minutes: (prev.reminder_minutes || []).includes(minutes)
        ? (prev.reminder_minutes || []).filter((m) => m !== minutes)
        : [...(prev.reminder_minutes || []), minutes].sort((a, b) => a - b),
    }));
  };

  // ── Reorder ──────────────────────────────────────────────────────────
  const move = async (routineId: string, direction: -1 | 1) => {
    const index = routines.findIndex((r) => r.id === routineId);
    const target = index + direction;
    if (index < 0 || target < 0 || target >= routines.length) return;
    const reordered = [...routines];
    const [moved] = reordered.splice(index, 1);
    reordered.splice(target, 0, moved);
    setRoutines(reordered);
    try {
      const saved = await countdownsApi.reorderRoutines(reordered.map((r) => r.id));
      setRoutines(saved);
    } catch (err: any) {
      if (
        isRetryableOutboxError(err) &&
        (await queueOffline({
          kind: 'routine.reorder',
          method: 'POST',
          path: '/countdowns/routines/reorder/',
          body: { ordered_ids: reordered.map((r) => r.id) },
          dedupeKey: 'routine.reorder',
        }))
      ) {
        setError('Saved offline — it will sync when you reconnect.');
        return;
      }
      setError(err?.response?.data?.message || 'Could not save the order');
      fetchRoutines();
    }
  };

  const toggleDay = async (routineId: string, dayIndex: number) => {
    const routine = routines.find((r) => r.id === routineId);
    if (!routine) return;
    const newDays = routine.days.includes(dayIndex)
      ? routine.days.filter((d) => d !== dayIndex)
      : [...routine.days, dayIndex].sort((a, b) => a - b);
    try {
      const updated = await countdownsApi.updateRoutine(routineId, { days: newDays });
      setRoutines((prev) => prev.map((r) => (r.id === routineId ? updated : r)));
    } catch (err) {
      if (
        isRetryableOutboxError(err) &&
        (await queueOffline({
          kind: 'routine.update',
          method: 'PATCH',
          path: `/countdowns/routines/${routineId}/`,
          body: { days: newDays },
          dedupeKey: `routine.update:${routineId}`,
        }))
      ) {
        setRoutines((prev) => prev.map((r) => (r.id === routineId ? { ...r, days: newDays } : r)));
        setError('Saved offline — it will sync when you reconnect.');
        return;
      }
      setError('Failed to update routine');
    }
  };

  const deleteRoutine = async (id: string) => {
    if (!window.confirm('Delete this routine?')) return;
    try {
      await countdownsApi.deleteRoutine(id);
      setRoutines((prev) => prev.filter((r) => r.id !== id));
    } catch (err) {
      if (
        isRetryableOutboxError(err) &&
        (await queueOffline({
          kind: 'routine.delete',
          method: 'DELETE',
          path: `/countdowns/routines/${id}/`,
          tempId: id.startsWith('client:') ? id : undefined,
          dedupeKey: `routine.delete:${id}`,
        }))
      ) {
        setRoutines((prev) => prev.filter((r) => r.id !== id));
        setError('Deleted on this device — it will sync when you reconnect.');
        return;
      }
      setError('Failed to delete routine');
    }
  };

  // ── Check-in ─────────────────────────────────────────────────────────
  const checkIn = async (routine: Routine) => {
    if (routine.tracking === 'manual') {
      setCheckInRoutine(routine);
      setCheckInNote('');
      setCheckInValue('');
      return;
    }
    setCheckInBusy(true);
    try {
      const result = await countdownsApi.checkInRoutine(routine.id);
      setRoutines((prev) => prev.map((r) => (r.id === routine.id ? result.routine : r)));
    } catch (err: any) {
      const clientId = newClientId();
      if (
        isRetryableOutboxError(err) &&
        (await queueOffline({
          kind: 'routine.checkin',
          method: 'POST',
          path: `/countdowns/routines/${routine.id}/checkin/`,
          body: { client_id: clientId },
          clientId,
          dedupeKey: `routine.checkin:${routine.id}:${new Date().toISOString().slice(0, 10)}`,
        }))
      ) {
        setRoutines((prev) =>
          prev.map((r) => (r.id === routine.id ? { ...r, completed_today: true, streak: r.streak + 1 } : r)),
        );
        setError('Saved offline — it will sync when you reconnect.');
        return;
      }
      setError(err?.response?.data?.message || 'Could not check in');
    } finally {
      setCheckInBusy(false);
    }
  };

  const submitManualCheckIn = async () => {
    if (!checkInRoutine) return;
    setCheckInBusy(true);
    try {
      const keepLocal = keepNotesLocalEnabled();
      if (keepLocal && checkInNote.trim()) {
        saveLocalNote('routine', checkInRoutine.id, checkInNote);
      }
      const result = await countdownsApi.checkInRoutine(checkInRoutine.id, {
        note: keepLocal ? undefined : checkInNote,
        value: checkInValue ? Number(checkInValue) : undefined,
      });
      setRoutines((prev) => prev.map((r) => (r.id === checkInRoutine.id ? result.routine : r)));
      setCheckInRoutine(null);
    } catch (err: any) {
      const routine = checkInRoutine;
      const clientId = newClientId();
      if (
        routine &&
        isRetryableOutboxError(err) &&
        (await queueOffline({
          kind: 'routine.checkin',
          method: 'POST',
          path: `/countdowns/routines/${routine.id}/checkin/`,
          body: {
            client_id: clientId,
            note: keepNotesLocalEnabled() ? undefined : checkInNote,
            value: checkInValue ? Number(checkInValue) : undefined,
          },
          clientId,
          dedupeKey: `routine.checkin:${routine.id}:${new Date().toISOString().slice(0, 10)}`,
        }))
      ) {
        setRoutines((prev) =>
          prev.map((r) => (r.id === routine.id ? { ...r, completed_today: true, streak: r.streak + 1 } : r)),
        );
        setCheckInRoutine(null);
        setError('Saved offline — it will sync when you reconnect.');
        return;
      }
      setStudioError(err?.response?.data?.message || 'Could not record that check-in.');
    } finally {
      setCheckInBusy(false);
    }
  };

  // ── Highlights ───────────────────────────────────────────────────────
  /** Device-kept highlights merged in front of the server list. */
  const mergeLocalHighlights = useCallback(
    async (routineId: string, server: RoutineHighlight[]): Promise<RoutineHighlight[]> => {
      const serverClientIds = new Set(
        server.map((h) => (h as { client_id?: string }).client_id).filter(Boolean),
      );
      const locals: RoutineHighlight[] = [];
      for (const log of localMediaLogsFor('routine_highlight', routineId)) {
        if (serverClientIds.has(log.clientId)) continue;
        const media = await loadMedia(log.mediaId).catch(() => null);
        if (!media) continue;
        locals.push({
          id: `client:${log.clientId}`,
          routine: routineId,
          kind: log.kind as HighlightKind,
          file_url: URL.createObjectURL(media.blob),
          thumbnail_url: '',
          caption: log.caption ?? '',
          duration_ms: log.durationMs ?? null,
          created_at: new Date(log.createdAt).toISOString(),
        });
      }
      return [...locals, ...server];
    },
    [],
  );

  const uploadHighlight = async (file: File) => {
    if (!editing) return;
    setHighlightBusy(true);
    const clientId = newClientId();
    const mode = resolveLogSyncMode(highlightMode);
    if (mode === 'offline') {
      try {
        const mediaId = await storeMedia(file);
        saveLocalMediaLog({
          targetType: 'routine_highlight',
          targetId: editing.id,
          kind: highlightTab,
          mediaId,
          filename: file.name,
          clientId,
          mode: 'offline',
        });
        const optimistic: RoutineHighlight = {
          id: `client:${clientId}`,
          routine: editing.id,
          kind: highlightTab,
          file_url: URL.createObjectURL(file),
          thumbnail_url: '',
          caption: '',
          duration_ms: null,
          created_at: new Date().toISOString(),
        };
        setHighlights((prev) => [optimistic, ...prev]);
        setRoutines((prev) => prev.map((r) =>
          r.id === editing.id ? { ...r, highlights: [optimistic, ...r.highlights] } : r,
        ));
        setStudioError('Saved on this device only — it never uploads.');
      } catch {
        setStudioError('Could not save that highlight on this device.');
      } finally {
        setHighlightBusy(false);
      }
      return;
    }
    try {
      const created = await countdownsApi.uploadRoutineHighlight(editing.id, highlightTab, file, undefined, clientId);
      if (mode === 'hybrid') {
        try {
          const mediaId = await storeMedia(file);
          saveLocalMediaLog({
            targetType: 'routine_highlight',
            targetId: editing.id,
            kind: highlightTab,
            mediaId,
            filename: file.name,
            clientId,
            mode: 'hybrid',
          });
        } catch { /* retention is best-effort */ }
      }
      setHighlights((prev) => [created, ...prev]);
      // Keep the row card's tally fresh without a refetch.
      setRoutines((prev) => prev.map((r) =>
        r.id === editing.id ? { ...r, highlights: [created, ...r.highlights] } : r,
      ));
    } catch (err: any) {
      // Offline: park the file in IndexedDB and queue the upload. The same
      // client_id rides along, so a lost response cannot duplicate it.
      let queued = false;
      if (isRetryableOutboxError(err) && ownerId) {
        try {
          const mediaId = await storeMedia(file);
          queued = await queueOffline({
            kind: 'routine.highlight',
            method: 'POST',
            path: `/countdowns/routines/${editing.id}/highlights/`,
            body: { kind: highlightTab, client_id: clientId, ...(mode === 'hybrid' ? { _retain: true } : {}) },
            clientId,
            mediaId,
          });
          if (queued && mode === 'hybrid') {
            saveLocalMediaLog({
              targetType: 'routine_highlight',
              targetId: editing.id,
              kind: highlightTab,
              mediaId,
              filename: file.name,
              clientId,
              mode: 'hybrid',
            });
          }
        } catch {
          queued = false;
        }
      }
      if (queued) {
        const optimistic = {
          id: `client:${clientId}`,
          routine: editing.id,
          kind: highlightTab,
          file_url: URL.createObjectURL(file),
          thumbnail_url: '',
          caption: '',
          duration_ms: null,
          created_at: new Date().toISOString(),
        };
        setHighlights((prev) => [optimistic, ...prev]);
        setRoutines((prev) => prev.map((r) =>
          r.id === editing.id ? { ...r, highlights: [optimistic, ...r.highlights] } : r,
        ));
        setStudioError('Saved offline — it will upload when you reconnect.');
        return;
      }
      setStudioError(err?.response?.data?.message || 'Could not upload that highlight.');
    } finally {
      setHighlightBusy(false);
    }
  };

  const removeHighlight = async (highlight: RoutineHighlight) => {
    if (!editing) return;
    try {
      await countdownsApi.deleteRoutineHighlight(editing.id, highlight.id);
      setHighlights((prev) => prev.filter((h) => h.id !== highlight.id));
      setRoutines((prev) => prev.map((r) =>
        r.id === editing.id ? { ...r, highlights: r.highlights.filter((h) => h.id !== highlight.id) } : r,
      ));
    } catch (err: any) {
      let queued = false;
      if (isRetryableOutboxError(err) && ownerId) {
        try {
          queued = await queueOffline({
            kind: 'routine.highlight_delete',
            method: 'DELETE',
            path: `/countdowns/routines/${editing.id}/highlights/${highlight.id}/`,
            dedupeKey: `highlight.delete:${highlight.id}`,
          });
        } catch {
          queued = false;
        }
      }
      if (queued) {
        setHighlights((prev) => prev.filter((h) => h.id !== highlight.id));
        setRoutines((prev) => prev.map((r) =>
          r.id === editing.id ? { ...r, highlights: r.highlights.filter((h) => h.id !== highlight.id) } : r,
        ));
        setStudioError('Removed on this device — it will sync when you reconnect.');
        return;
      }
      setStudioError('Could not remove that highlight.');
    }
  };

  // ── Share ────────────────────────────────────────────────────────────
  const share = async () => {
    if (!editing) return;
    setShareBusy(true);
    setShareMessage(null);
    try {
      const highlight = highlights[0];
      const result = await countdownsApi.shareRoutine(editing.id, {
        as_story: shareAsStory,
        overlay_position: shareOverlay,
        visibility: shareVisibility,
        media_url: highlight?.file_url || undefined,
        body: shareBody,
      });
      setShareMessage(`Shared as ${shareAsStory ? 'a story' : 'a post'} (${result.post_type}).`);
    } catch (err: any) {
      setStudioError(err?.response?.data?.message || 'Could not share the routine.');
    } finally {
      setShareBusy(false);
    }
  };

  const today = (new Date().getDay() + 6) % 7; // Monday = 0
  const visibleHighlights = highlights.filter((h) => h.kind === highlightTab);

  return (
    <div className="p-4 max-w-5xl mx-auto space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div>
          <h1 className="font-display text-2xl font-bold">Routines</h1>
          <p className="text-sm text-buddy-text-secondary mt-0.5">
            Build recurring habits — walking, running, gym and your own. Set targets,
            reminders and the day that matters.
          </p>
        </div>
        <Button size="lg" onClick={() => document.getElementById('routine-types')?.scrollIntoView({ behavior: 'smooth' })}>
          <Plus size={16} className="mr-1" /> New Routine
        </Button>
      </div>

      {error && (
        <div className="rounded-lg bg-buddy-red/10 p-3 border border-buddy-red/20 text-buddy-red text-sm" role="alert">
          {error}
        </div>
      )}

      {/* Quick-add */}
      <Card id="routine-types" className="p-5 space-y-3">
        <div className="flex items-center justify-between">
          <h3 className="font-semibold">Routine types</h3>
          <span className="text-xs text-buddy-text-secondary">Pick one to start tracking</span>
        </div>
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-7 gap-3">
          {ROUTINE_TYPES.map((t) => (
            <button
              key={t.key}
              type="button"
              onClick={() => addRoutine(t.key)}
              className={`flex flex-col items-center gap-2 p-3 rounded-xl border border-buddy-surface-raised ${t.bg} ${t.color} hover:border-buddy-green transition-colors`}
            >
              <t.icon size={22} />
              <span className="font-medium text-xs text-buddy-text-primary">{t.label}</span>
              <span className="text-[10px] text-buddy-text-secondary">{t.hint}</span>
            </button>
          ))}
        </div>
        {(showCustomInput || customType) && (
          <div className="flex gap-2">
            <Input
              value={customType}
              onChange={(e) => setCustomType(e.target.value)}
              placeholder="Custom routine name (e.g. Cold shower)"
              onKeyDown={(e) => e.key === 'Enter' && (e.preventDefault(), submitCustom())}
              autoFocus
            />
            <Button onClick={submitCustom} disabled={!customType.trim()}>Add</Button>
          </div>
        )}
      </Card>

      {/* Discovery: public / partner-seeking routines with Join */}
      <Card className="p-5 space-y-3">
        <div className="flex items-center justify-between">
          <h3 className="font-semibold">Find an accountability routine</h3>
          <span className="text-xs text-buddy-text-secondary">Public routines and buddies seeking a partner</span>
        </div>
        {discoveryMessage && (
          <div className="rounded-lg bg-buddy-green/10 p-3 border border-buddy-green/20 text-sm" role="status">
            {discoveryMessage}
          </div>
        )}
        {publicRoutines.length === 0 ? (
          <p className="text-sm text-buddy-text-secondary">
            No public routines yet. Routines you join as an accountability partner will appear under Your Routines.
          </p>
        ) : (
          <ol className="space-y-2">
            {publicRoutines.map((routine) => (
              <li
                key={routine.id}
                className="flex items-center justify-between gap-3 p-3 rounded-xl border border-buddy-surface-raised bg-buddy-surface"
              >
                <div className="min-w-0">
                  <p className="font-medium text-sm truncate">
                    {(routine as { display_name?: string }).display_name || routine.name || routine.type}
                    {routine.seeking_partner && (
                      <span className="ml-2 text-[10px] px-1.5 py-0.5 rounded-full bg-buddy-green/15 text-buddy-green">
                        Seeking partner
                      </span>
                    )}
                  </p>
                  <p className="text-xs text-buddy-text-secondary">
                    {routine.type} • {routine.target} {routine.unit} • {routine.days?.length ?? 0} days per week
                  </p>
                </div>
                <Button
                  size="sm"
                  onClick={() => void joinPublicRoutine(routine)}
                  disabled={joiningId === routine.id}
                >
                  {joiningId === routine.id ? 'Joining…' : 'Join'}
                </Button>
              </li>
            ))}
          </ol>
        )}
      </Card>

      {/* List */}
      <Card className="p-5 space-y-4">
        <h3 className="font-semibold">Your Routines</h3>
        {loading ? (
          <div className="text-center py-12 text-buddy-text-secondary text-sm">Loading routines…</div>
        ) : routines.length === 0 ? (
          <div className="text-center py-12 text-buddy-text-secondary text-sm">
            <Calendar size={48} className="mx-auto mb-3 opacity-50" />
            <p>No routines yet. Create one above to start building habits.</p>
          </div>
        ) : (
          <ol className="space-y-3">
            {routines.map((routine) => {
              const typeInfo = routineColors(routine.type);
              const Icon = routineIcon(routine.type);
              const activeToday = routine.days.includes(today);
              return (
                <li
                  key={routine.id}
                  className={`group relative overflow-hidden p-4 rounded-2xl border transition-all hover:border-buddy-green/40 hover:bg-buddy-surface-raised/40 ${
                    routine.completed_today
                      ? 'bg-buddy-green/10 border-buddy-green/30'
                      : 'border-buddy-surface-raised bg-buddy-surface'
                  }`}
                >
                  <span
                    aria-hidden
                    className={`absolute inset-y-0 left-0 w-1 ${routine.completed_today ? 'bg-buddy-green' : 'bg-buddy-green/25'}`}
                  />
                  <div className="flex items-start gap-3">
                    {/* Reorder */}
                    <div className="flex flex-col pt-1 shrink-0">
                      <button type="button" aria-label="Move up" onClick={() => move(routine.id, -1)} className="p-1 text-buddy-text-secondary hover:text-buddy-text-primary">
                        <ArrowUp size={14} />
                      </button>
                      <button type="button" aria-label="Move down" onClick={() => move(routine.id, 1)} className="p-1 text-buddy-text-secondary hover:text-buddy-text-primary">
                        <ArrowDown size={14} />
                      </button>
                    </div>

                    <div className={`w-10 h-10 rounded-xl flex items-center justify-center shrink-0 ${typeInfo.bg} ${typeInfo.color}`}>
                      <Icon size={20} />
                    </div>

                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2 flex-wrap">
                        <h4 className={`font-medium truncate ${routine.completed_today ? 'line-through text-buddy-text-secondary' : ''}`}>
                          {routine.display_name}
                        </h4>
                        <Badge variant="silver" label={routine.activation} />
                        {routine.auto_generated && <Badge variant="green" label="Auto" />}
                        {routine.tracking === 'manual' && <Badge variant="gold" label="Off-app" />}
                        {activeToday && <Badge variant="green" label="Today" />}
                      </div>
                      <p className="flex items-center gap-1.5 flex-wrap text-xs text-buddy-text-secondary mt-1">
                        <span className="font-medium text-buddy-text-primary">
                          {routine.target} {routine.unit}
                        </span>
                        <span className="inline-flex items-center gap-1 rounded-full bg-buddy-gold/10 px-2 py-0.5 text-buddy-gold font-medium">
                          <Zap size={11} /> {routine.streak}d streak
                        </span>
                        {routine.time_of_day ? <span>{routine.time_of_day.slice(0, 5)}</span> : null}
                        {routine.reminder_minutes.length > 0 && (
                          <span>reminder {routine.reminder_minutes.join('/')}m</span>
                        )}
                      </p>
                      {(() => {
                        const partners = routine.partners || partnersByRoutine[routine.id] || [];
                        if (partners.length === 0) return null;
                        return (
                          <p className="text-xs text-buddy-text-secondary mt-1 flex items-center gap-1.5 flex-wrap">
                            <span className="font-medium">Partners:</span>
                            {partners.map((partner) => (
                              <span
                                key={partner.id || partner.username}
                                className="inline-flex items-center gap-1 rounded-full bg-buddy-surface-raised px-2 py-0.5"
                              >
                                {partner.avatar_url && (
                                  <img src={partner.avatar_url} alt="" className="w-4 h-4 rounded-full object-cover ring-1 ring-buddy-surface" />
                                )}
                                @{partner.username || partner.display_name}
                                <span className="capitalize text-buddy-text-secondary/70">({partner.status})</span>
                              </span>
                            ))}
                          </p>
                        );
                      })()}
                    </div>

                    <div className="flex items-center gap-1 shrink-0">
                      <button
                        type="button"
                        onClick={() => checkIn(routine)}
                        disabled={checkInBusy}
                        aria-label={`Check in ${routine.display_name}`}
                        className={`p-2 rounded-lg transition-colors ${
                          routine.completed_today
                            ? 'bg-buddy-green text-[#04241A]'
                            : 'bg-buddy-surface-raised text-buddy-text-secondary hover:text-buddy-green'
                        }`}
                      >
                        <Check size={16} />
                      </button>
                      <button
                        type="button"
                        aria-label={`Edit ${routine.display_name}`}
                        disabled={routine.is_owner === false}
                        title={routine.is_owner === false ? 'Partner routine — log only' : undefined}
                        onClick={() => openStudio(routine, 'edit')}
                        className="p-2 rounded-lg text-buddy-text-secondary hover:bg-buddy-surface-raised"
                      >
                        <Pencil size={16} />
                      </button>
                      <button
                        type="button"
                        aria-label={`Share ${routine.display_name}`}
                        disabled={routine.is_owner === false}
                        title={routine.is_owner === false ? 'Partner routine — log only' : undefined}
                        onClick={() => openStudio(routine, 'share')}
                        className="p-2 rounded-lg text-buddy-text-secondary hover:bg-buddy-surface-raised"
                      >
                        <Share2 size={16} />
                      </button>
                      <button
                        type="button"
                        aria-label={`Delete ${routine.display_name}`}
                        disabled={routine.is_owner === false}
                        title={routine.is_owner === false ? 'Partner routine — log only' : undefined}
                        onClick={() => deleteRoutine(routine.id)}
                        className="p-2 rounded-lg text-buddy-text-secondary hover:text-buddy-red"
                      >
                        <X size={16} />
                      </button>
                    </div>
                  </div>

                  {/* Day strip: today carries the arrow + active colour; the
                      target day is marked with a dot. */}
                  <div className="mt-3 flex items-center gap-1 flex-wrap">
                    {ROUTINE_DAYS.map((day, index) => {
                      const isActive = routine.days.includes(index);
                      const isTarget = routine.target_day === index;
                      const isToday = index === today;
                      return (
                        <button
                          key={day}
                          type="button"
                          onClick={() => toggleDay(routine.id, index)}
                          aria-label={`${day}${isActive ? ' (active)' : ''}${isTarget ? ' (target day)' : ''}`}
                          className={`relative w-8 h-8 rounded-md text-[10px] font-semibold flex flex-col items-center justify-center transition-colors ${
                            isActive
                              ? 'bg-buddy-green text-[#04241A]'
                              : 'bg-buddy-surface-raised text-buddy-text-secondary/60'
                          } ${isToday ? 'ring-2 ring-buddy-green' : ''}`}
                        >
                          {day}
                          {isToday && <ChevronDown size={8} className="absolute -top-1.5 text-buddy-green" />}
                          {isTarget && <span className="absolute bottom-0.5 w-1 h-1 rounded-full bg-buddy-gold" />}
                        </button>
                      );
                    })}
                  </div>

                  {routine.completed_today && (
                    <div className="mt-3 flex items-center gap-2 text-xs text-buddy-green">
                      <Heart size={14} className="fill-buddy-green" />
                      <span>Completed today</span>
                    </div>
                  )}

                  {/* Check-in logs */}
                  <div className="mt-3">
                    <button
                      type="button"
                      onClick={() => void toggleLogs(routine)}
                      aria-expanded={logsExpandedId === routine.id}
                      className="inline-flex items-center gap-1.5 text-xs text-buddy-text-secondary hover:text-buddy-green transition-colors"
                    >
                      <ChevronDown size={13} className={logsExpandedId === routine.id ? 'rotate-180 transition-transform' : 'transition-transform'} />
                      {logsExpandedId === routine.id ? 'Hide logs' : 'Logs'}
                    </button>
                    {logsExpandedId === routine.id && (
                      <div className="mt-2 rounded-lg border border-buddy-surface-raised bg-buddy-surface p-3">
                        {logsLoadingId === routine.id ? (
                          <p className="text-xs text-buddy-text-secondary">Loading logs…</p>
                        ) : logsError ? (
                          <p className="text-xs text-buddy-red" role="alert">{logsError}</p>
                        ) : routineLogs.length === 0 ? (
                          <p className="text-xs text-buddy-text-secondary">No check-ins logged yet.</p>
                        ) : (
                          <ol className="space-y-1.5">
                            {routineLogs.map((log) => (
                              <li key={log.id} className="flex items-start gap-2 text-xs">
                                <span className="text-buddy-text-primary whitespace-nowrap">
                                  {new Date(log.occurred_at).toLocaleString()}
                                </span>
                                <span className="capitalize text-buddy-text-secondary">{log.source}</span>
                                {log.value != null && (
                                  <span className="text-buddy-text-secondary">{log.value} {routine.unit}</span>
                                )}
                                {log.note && <span className="text-buddy-text-secondary/80">{log.note}</span>}
                              </li>
                            ))}
                          </ol>
                        )}
                      </div>
                    )}
                  </div>
                </li>
              );
            })}
          </ol>
        )}
      </Card>

      {/* ── Manual check-in ───────────────────────────────────────────── */}
      <Modal isOpen={!!checkInRoutine} onClose={() => setCheckInRoutine(null)} title="Log a session">
        <div className="space-y-3">
          <p className="text-sm text-buddy-text-secondary">
            {checkInRoutine?.display_name} — manual routines are logged by hand.
          </p>
          <Input
            label={`Value (${checkInRoutine?.unit || 'reps'}, optional)`}
            type="number"
            value={checkInValue}
            onChange={(e) => setCheckInValue(e.target.value)}
          />
          <div>
            <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Note</label>
            <textarea
              value={checkInNote}
              onChange={(e) => setCheckInNote(e.target.value)}
              rows={2}
              className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30 resize-none"
              placeholder="How did it go?"
            />
          </div>
          <Button className="w-full" onClick={submitManualCheckIn} isLoading={checkInBusy}>
            <Check size={14} className="mr-1" /> Save check-in
          </Button>
        </div>
      </Modal>

      {/* ── Studio modal: edit / highlights / share ────────────────────── */}
      <Modal isOpen={!!editing} onClose={() => setEditing(null)} title={editing?.display_name || 'Routine'} size="lg">
        {editing && (
          <div className="space-y-4">
            <div className="flex gap-1 border-b border-buddy-surface">
              {([
                { key: 'edit', label: 'Edit' },
                { key: 'highlights', label: `Highlights (${highlights.length})` },
                { key: 'share', label: 'Share' },
              ] as const).map(({ key, label }) => (
                <button
                  key={key}
                  type="button"
                  onClick={() => setStudioTab(key)}
                  className={`px-4 py-2 text-sm border-b-2 -mb-px transition-colors ${
                    studioTab === key
                      ? 'border-buddy-green text-buddy-green font-semibold'
                      : 'border-transparent text-buddy-text-secondary'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>

            {studioError && (
              <p className="text-xs text-buddy-red" role="alert">{studioError}</p>
            )}

            {/* Edit tab */}
            {studioTab === 'edit' && (
              <div className="space-y-3 max-h-[60vh] overflow-y-auto">
                {draft.type === 'other' && (
                  <Input
                    label="Custom name"
                    value={draft.custom_name || ''}
                    onChange={(e) => setDraft({ ...draft, custom_name: e.target.value })}
                  />
                )}
                <Input
                  label="Name"
                  value={draft.name || ''}
                  onChange={(e) => setDraft({ ...draft, name: e.target.value })}
                />
                <div className="grid grid-cols-2 gap-3">
                  <Input
                    label="Target"
                    type="number"
                    value={String(draft.target)}
                    onChange={(e) => setDraft({ ...draft, target: Number(e.target.value || 0) })}
                  />
                  <Input
                    label="Unit"
                    value={draft.unit}
                    onChange={(e) => setDraft({ ...draft, unit: e.target.value })}
                  />
                </div>

                <div>
                  <p className="text-sm font-medium text-buddy-text-secondary mb-1.5">Active days</p>
                  <div className="flex gap-1">
                    {ROUTINE_DAYS.map((day, index) => {
                      const active = (draft.days || []).includes(index);
                      return (
                        <button
                          key={day}
                          type="button"
                          onClick={() => toggleDraftDay(index)}
                          className={`w-8 h-8 rounded-md text-[10px] font-semibold ${
                            active ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-secondary'
                          }`}
                        >
                          {day}
                        </button>
                      );
                    })}
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Target day</label>
                    <select
                      value={draft.target_day ?? ''}
                      onChange={(e) => setDraft({ ...draft, target_day: e.target.value === '' ? null : Number(e.target.value) })}
                      className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                    >
                      <option value="">None</option>
                      {ROUTINE_DAYS.map((day, index) => (
                        <option key={day} value={index}>{day}</option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">
                      <Clock size={12} className="inline mr-1" />Time of day
                    </label>
                    <input
                      type="time"
                      value={draft.time_of_day || ''}
                      onChange={(e) => setDraft({ ...draft, time_of_day: e.target.value || null })}
                      className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                    />
                  </div>
                </div>

                <div>
                  <p className="text-sm font-medium text-buddy-text-secondary mb-1.5">
                    <Bell size={12} className="inline mr-1" />Reminders before
                  </p>
                  <div className="flex gap-1 flex-wrap">
                    {REMINDER_PRESETS.map((minutes) => {
                      const active = (draft.reminder_minutes || []).includes(minutes);
                      return (
                        <button
                          key={minutes}
                          type="button"
                          onClick={() => toggleReminder(minutes)}
                          className={`px-3 py-1.5 rounded-full text-xs ${
                            active ? 'bg-buddy-green text-[#04241A] font-semibold' : 'bg-buddy-surface text-buddy-text-secondary'
                          }`}
                        >
                          {minutes === 0 ? 'At start' : `${minutes}m`}
                        </button>
                      );
                    })}
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Activation</label>
                    <select
                      value={draft.activation || 'week'}
                      onChange={(e) => setDraft({ ...draft, activation: e.target.value as CreateRoutine['activation'] })}
                      className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                    >
                      {ACTIVATION_OPTIONS.map((option) => (
                        <option key={option.key} value={option.key}>{option.label}</option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Tracking</label>
                    <select
                      value={draft.tracking || 'app'}
                      onChange={(e) => setDraft({ ...draft, tracking: e.target.value as CreateRoutine['tracking'] })}
                      className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                    >
                      <option value="app">In-app</option>
                      <option value="manual">Manual / off-app</option>
                    </select>
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Reminder mode</label>
                    <select
                      value={draft.reminder_mode || 'ping'}
                      onChange={(e) => setDraft({ ...draft, reminder_mode: e.target.value as CreateRoutine['reminder_mode'] })}
                      className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                    >
                      <option value="ping">Ping</option>
                      <option value="alarm">Alarm</option>
                    </select>
                  </div>
                  <div>
                    <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Visibility</label>
                    <select
                      value={draft.visibility || 'private'}
                      onChange={(e) => setDraft({ ...draft, visibility: e.target.value as CreateRoutine['visibility'] })}
                      className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                    >
                      <option value="public">Public</option>
                      <option value="followers">Followers</option>
                      <option value="buddies">Buddies</option>
                      <option value="private">Private</option>
                    </select>
                  </div>
                </div>

                <Button className="w-full" onClick={saveDraft}>Save changes</Button>
              </div>
            )}

            {/* Highlights tab */}
            {studioTab === 'highlights' && (
              <div className="space-y-3">
                <div className="flex gap-1">
                  {(['photo', 'voice', 'video'] as HighlightKind[]).map((kind) => {
                    const Icon = kind === 'photo' ? Camera : kind === 'voice' ? Mic : Video;
                    return (
                      <button
                        key={kind}
                        type="button"
                        onClick={() => setHighlightTab(kind)}
                        className={`flex items-center gap-1.5 px-3 py-2 rounded-full text-xs capitalize ${
                          highlightTab === kind
                            ? 'bg-buddy-green text-[#04241A] font-semibold'
                            : 'bg-buddy-surface text-buddy-text-secondary'
                        }`}
                      >
                        <Icon size={12} /> {kind}
                      </button>
                    );
                  })}
                </div>
                <div className="flex items-center gap-1.5 mb-2" role="radiogroup" aria-label="Highlight sync mode">
                  {([
                    { value: 'online' as LogSyncMode, label: 'Sync' },
                    { value: 'offline' as LogSyncMode, label: 'This device' },
                    { value: 'hybrid' as LogSyncMode, label: LOG_SYNC_PREMIUM_ENABLED ? 'Both' : 'Both (premium)' },
                  ]).map((option) => (
                    <button
                      key={option.value}
                      type="button"
                      role="radio"
                      aria-checked={highlightMode === option.value}
                      disabled={option.value === 'hybrid' && !LOG_SYNC_PREMIUM_ENABLED}
                      onClick={() => setHighlightMode(option.value)}
                      className={`px-2.5 py-1 rounded-full text-[11px] font-medium border ${
                        highlightMode === option.value
                          ? 'bg-buddy-green/15 text-buddy-green border-buddy-green/40'
                          : 'text-buddy-text-secondary border-buddy-surface-raised disabled:opacity-50'
                      }`}
                    >
                      {option.label}
                    </button>
                  ))}
                </div>
                <label className="flex items-center justify-center gap-2 w-full py-3 rounded-xl border border-dashed border-buddy-surface-raised text-sm text-buddy-text-secondary cursor-pointer hover:border-buddy-green">
                  {highlightBusy ? 'Uploading…' : `Add a ${highlightTab} highlight`}
                  <input
                    type="file"
                    className="hidden"
                    disabled={highlightBusy}
                    accept={highlightTab === 'photo' ? 'image/*' : highlightTab === 'video' ? 'video/*' : 'audio/*'}
                    capture={highlightTab === 'voice' ? undefined : 'environment'}
                    onChange={(e) => e.target.files?.[0] && uploadHighlight(e.target.files[0])}
                  />
                </label>
                {visibleHighlights.length === 0 ? (
                  <p className="text-center text-xs text-buddy-text-secondary py-6">
                    No {highlightTab} highlights yet.
                  </p>
                ) : (
                  <div className="grid grid-cols-3 gap-2">
                    {visibleHighlights.map((item) => (
                      <div key={item.id} className="relative aspect-square rounded-xl overflow-hidden bg-buddy-surface group">
                        {item.kind === 'photo' && (
                          <img src={item.file_url} alt={item.caption || 'Highlight'} className="w-full h-full object-cover" loading="lazy" />
                        )}
                        {item.kind === 'video' && (
                          <video src={item.file_url} className="w-full h-full object-cover" muted playsInline />
                        )}
                        {item.kind === 'voice' && (
                          <div className="w-full h-full flex items-center justify-center"><Mic size={28} className="text-buddy-green" /></div>
                        )}
                        <button
                          type="button"
                          aria-label="Remove highlight"
                          onClick={() => removeHighlight(item)}
                          className="absolute top-1 right-1 p-1.5 rounded-full bg-black/70 text-white opacity-0 group-hover:opacity-100 transition-opacity"
                        >
                          <Trash2 size={12} />
                        </button>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            )}

            {/* Share tab */}
            {studioTab === 'share' && (
              <div className="space-y-4">
                <div>
                  <p className="text-sm font-medium text-buddy-text-secondary mb-1">Metrics overlay</p>
                  <p className="text-xs text-buddy-text-secondary/70 mb-2">
                    Where the streak card sits on your {shareAsStory ? 'story' : 'post'}.
                  </p>
                  <div className="grid grid-cols-3 gap-2">
                    {OVERLAY_OPTIONS.map((option) => (
                      <button
                        key={option.key}
                        type="button"
                        onClick={() => setShareOverlay(option.key)}
                        className={`py-2 rounded-xl text-xs border transition-colors ${
                          shareOverlay === option.key
                            ? 'border-buddy-green bg-buddy-green/10 text-buddy-green font-semibold'
                            : 'border-buddy-surface-raised text-buddy-text-secondary'
                        }`}
                      >
                        {option.label}
                      </button>
                    ))}
                  </div>
                </div>

                <label className="flex items-center gap-2 text-sm">
                  <input
                    type="checkbox"
                    checked={shareAsStory}
                    onChange={(e) => setShareAsStory(e.target.checked)}
                    className="accent-buddy-green"
                  />
                  Share as a story (moment) instead of a feed post
                </label>

                <div>
                  <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Visibility</label>
                  <select
                    value={shareVisibility}
                    onChange={(e) => setShareVisibility(e.target.value)}
                    className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                  >
                    <option value="public">Public</option>
                    <option value="buddies">Buddies only</option>
                    <option value="gym_members">Gym members</option>
                    <option value="private">Private</option>
                  </select>
                </div>

                <div>
                  <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Caption</label>
                  <textarea
                    value={shareBody}
                    onChange={(e) => setShareBody(e.target.value)}
                    rows={2}
                    className="w-full bg-buddy-surface border border-transparent rounded-xl p-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30 resize-none"
                  />
                </div>

                {highlights.length > 0 && (
                  <p className="text-xs text-buddy-text-secondary flex items-center gap-2">
                    <ImageIcon size={12} /> Using {highlights[0].kind} highlight as media ({highlights.length} saved)
                  </p>
                )}

                {/* Accountability partners */}
                <div className="space-y-2 border-t border-buddy-surface pt-3">
                  <p className="text-sm font-medium text-buddy-text-secondary">Accountability partners</p>
                  <p className="text-xs text-buddy-text-secondary/70">
                    Invite a confirmed buddy — they can accept or decline, and get pinged on your check-ins.
                  </p>
                  {(() => {
                    const partners = partnersByRoutine[editing.id] || editing.partners || [];
                    if (partners.length === 0) {
                      return <p className="text-xs text-buddy-text-secondary">No partners yet.</p>;
                    }
                    return (
                      <ul className="space-y-1.5">
                        {partners.map((partner) => {
                          const isMe = Boolean(
                            currentProfile?.username && partner.username === currentProfile.username,
                          );
                          return (
                            <li key={partner.id || partner.username} className="flex items-center gap-2 text-sm">
                              {partner.avatar_url && (
                                <img src={partner.avatar_url} alt="" className="w-6 h-6 rounded-full object-cover" />
                              )}
                              <span className="font-medium">{partner.display_name || partner.username}</span>
                              <span className="text-xs text-buddy-text-secondary">@{partner.username}</span>
                              <Badge variant="silver" label={partner.status} />
                              {isMe && partner.status === 'pending' && (
                                <span className="ml-auto flex gap-1">
                                  <button
                                    type="button"
                                    disabled={partnerBusy === 'respond'}
                                    onClick={() => void respondToPartnerInvite('accepted')}
                                    className="px-2 py-1 rounded-lg bg-buddy-green text-[#04241A] text-xs font-semibold disabled:opacity-50"
                                  >
                                    Accept
                                  </button>
                                  <button
                                    type="button"
                                    disabled={partnerBusy === 'respond'}
                                    onClick={() => void respondToPartnerInvite('declined')}
                                    className="px-2 py-1 rounded-lg bg-buddy-surface-raised text-buddy-text-secondary text-xs font-semibold disabled:opacity-50"
                                  >
                                    Decline
                                  </button>
                                </span>
                              )}
                            </li>
                          );
                        })}
                      </ul>
                    );
                  })()}
                  <Input
                    value={partnerQuery}
                    onChange={(e) => setPartnerQuery(e.target.value)}
                    placeholder="Search buddies by name or username"
                    aria-label="Search buddies to invite"
                  />
                  {partnerSearching && (
                    <p className="text-xs text-buddy-text-secondary">Searching…</p>
                  )}
                  {partnerResults.length > 0 && (
                    <ul className="space-y-1.5">
                      {partnerResults.map((candidate) => {
                        const existing = (partnersByRoutine[editing.id] || editing.partners || [])
                          .some((p) => p.username === candidate.username);
                        return (
                          <li key={candidate.username} className="flex items-center gap-2 text-sm">
                            {candidate.avatar_url && (
                              <img src={candidate.avatar_url} alt="" className="w-6 h-6 rounded-full object-cover" />
                            )}
                            <span className="font-medium">{candidate.display_name}</span>
                            <span className="text-xs text-buddy-text-secondary">@{candidate.username}</span>
                            <button
                              type="button"
                              disabled={existing || partnerBusy === candidate.username}
                              onClick={() => void invitePartner(candidate.username)}
                              className="ml-auto px-2 py-1 rounded-lg bg-buddy-green text-[#04241A] text-xs font-semibold disabled:opacity-50"
                            >
                              {existing ? 'Partner' : partnerBusy === candidate.username ? 'Inviting…' : 'Invite'}
                            </button>
                          </li>
                        );
                      })}
                    </ul>
                  )}
                  {partnerError && (
                    <p className="text-xs text-buddy-red" role="alert">{partnerError}</p>
                  )}
                  {partnerMessage && <p className="text-xs text-buddy-green">{partnerMessage}</p>}
                </div>

                {shareMessage && <p className="text-xs text-buddy-green">{shareMessage}</p>}
                <Button className="w-full" onClick={share} isLoading={shareBusy}>
                  <Share2 size={14} className="mr-1" /> Share
                </Button>
              </div>
            )}
          </div>
        )}
      </Modal>
    </div>
  );
}
