import { useState, useEffect, useCallback, useRef, type ReactNode } from 'react';
import { useNavigate, useParams, NavLink } from 'react-router-dom';
import {
  Radio, Calendar, Play, Clock, Users, Dumbbell, Flame,
  Globe, UsersRound, Building2, Monitor, Search, X,
  Repeat, Shuffle, CheckCircle, AlertCircle, Zap, Headphones,
  Eye, Tag, Video, MoreHorizontal,
} from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Avatar } from '@/components/ui/Avatar';
import { Card } from '@/components/ui/Card';
import { livesApi } from '@/api/lives';
import { analyticsApi } from '@/api/analytics';
import { profilesApi } from '@/api';
import { useAuthStore } from '@/store/authStore';
import ReplayPlayer from '@/components/live/ReplayPlayer';
import type { BuddyLive } from '@/types/live';
import type { Profile } from '@/types';

type Tab = 'live' | 'upcoming' | 'replays';

const CATEGORIES = ['strength', 'cardio', 'hiit', 'yoga', 'pilates', 'stretching', 'nutrition_talk', 'q&a', 'challenge', 'other'];

// Category-hashed gradient, mirroring the Flutter LiveCard so the same room
// looks the same on both clients.
const LIVE_GRADIENTS: [string, string][] = [
  ['#00C896', '#7B61FF'],
  ['#3B82F6', '#00C896'],
  ['#FF6B35', '#FF4757'],
  ['#FFD700', '#FF6B35'],
  ['#7B61FF', '#3B82F6'],
  ['#009E78', '#00C896'],
];

function liveGradient(seed: string): [string, string] {
  const key = (seed || 'live').trim().toLowerCase();
  let hash = 0;
  for (let i = 0; i < key.length; i += 1) hash = (hash * 31 + key.charCodeAt(i)) & 0x7fffffff;
  return LIVE_GRADIENTS[hash % LIVE_GRADIENTS.length];
}

function liveStartsIn(iso: string): string {
  const diff = new Date(iso).getTime() - Date.now();
  if (!Number.isFinite(diff) || diff <= 0) return 'Starting now';
  const minutes = Math.round(diff / 60000);
  if (minutes < 60) return `Starts in ${minutes}m`;
  const hours = Math.ceil(minutes / 60);
  if (hours < 48) return `Starts in ${hours}h`;
  return `Starts in ${Math.ceil(minutes / 1440)}d`;
}

function replayDuration(start?: string | null, end?: string | null): string | null {
  if (!start || !end) return null;
  const seconds = Math.max(0, Math.round((new Date(end).getTime() - new Date(start).getTime()) / 1000));
  if (!Number.isFinite(seconds)) return null;
  const h = Math.floor(seconds / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  const s = seconds % 60;
  const ss = String(s).padStart(2, '0');
  return h > 0 ? `${h}:${String(m).padStart(2, '0')}:${ss}` : `${m}:${ss}`;
}

const chipClass =
  'inline-flex items-center gap-1 rounded-md bg-black/50 px-1.5 py-0.5 text-[11px] text-white';

function LivePreviewArea({
  liveId,
  isLive,
  gradient,
  hostAvatar,
  hostName,
  audienceNote,
  children,
}: {
  liveId: string;
  isLive: boolean;
  gradient: [string, string];
  hostAvatar?: string;
  hostName?: string;
  audienceNote?: string;
  children?: ReactNode;
}) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const videoHostRef = useRef<HTMLDivElement | null>(null);
  const roomRef = useRef<any>(null);
  const [inView, setInView] = useState(false);
  const [hasVideo, setHasVideo] = useState(false);

  useEffect(() => {
    const el = containerRef.current;
    if (!el || !isLive) return;
    const obs = new IntersectionObserver(
      (entries) => {
        const entry = entries[0];
        setInView(!!entry?.isIntersecting);
      },
      { threshold: 0.6 },
    );
    obs.observe(el);
    return () => obs.disconnect();
  }, [isLive]);

  useEffect(() => {
    if (!isLive || !inView) {
      const room = roomRef.current;
      roomRef.current = null;
      try { room?.disconnect?.(); } catch {}
      setHasVideo(false);
      if (videoHostRef.current) videoHostRef.current.innerHTML = '';
      return;
    }

    let cancelled = false;
    (async () => {
      try {
        const res = await livesApi.getLivePreview(liveId);
        const creds = res.data?.credentials?.livekit;
        if (cancelled || !creds?.url || !creds?.token) return;
        const { Room } = await import('livekit-client');
        if (cancelled) return;
        const room = new Room({ adaptiveStream: true, dynacast: true });
        roomRef.current = room;

        const attachExisting = () => {
          for (const p of room.remoteParticipants.values()) {
            for (const pub of p.trackPublications.values()) {
              if (pub.track && pub.kind === 'video' && videoHostRef.current) {
                videoHostRef.current.innerHTML = '';
                videoHostRef.current.appendChild(pub.track.attach());
                setHasVideo(true);
                return;
              }
            }
          }
        };

        room.on('trackSubscribed', (track: any) => {
          if (cancelled) return;
          if (track.kind === 'video' && videoHostRef.current) {
            videoHostRef.current.innerHTML = '';
            videoHostRef.current.appendChild(track.attach());
            setHasVideo(true);
          }
        });
        room.on('trackUnsubscribed', (track: any) => {
          try { track.detach?.(); } catch {}
          if (videoHostRef.current) videoHostRef.current.innerHTML = '';
          setHasVideo(false);
        });
        room.on('disconnected', () => {
          if (!cancelled) setHasVideo(false);
        });

        await room.connect(creds.url, creds.token);
        if (cancelled) {
          room.disconnect();
          return;
        }
        attachExisting();
      } catch {
        // Keep gradient fallback on preview failure.
      }
    })();

    return () => {
      cancelled = true;
      const room = roomRef.current;
      roomRef.current = null;
      try { room?.disconnect?.(); } catch {}
      if (videoHostRef.current) videoHostRef.current.innerHTML = '';
      setHasVideo(false);
    };
  }, [isLive, inView, liveId]);

  return (
    <div
      ref={containerRef}
      className="relative h-36 overflow-hidden rounded-t-xl"
      style={{ background: `linear-gradient(135deg, ${gradient[0]}, ${gradient[1]})` }}
    >
      <div className="absolute inset-0 flex items-center justify-center">
        {hostAvatar ? (
          <Avatar src={hostAvatar} alt={hostName || 'Live host'} size="xl" className="ring-4 ring-white/25 shadow-2xl" />
        ) : <Video size={46} className="text-white/30" />}
      </div>
      <div ref={videoHostRef} className={`absolute inset-0 [&_video]:h-full [&_video]:w-full [&_video]:object-cover ${hasVideo ? 'opacity-100' : 'opacity-0'}`} />
      {!hasVideo && <div className="absolute inset-0 bg-gradient-to-t from-black/20 to-transparent" />}
      {audienceNote && !hasVideo && (
        <div className="absolute inset-x-16 bottom-3 rounded-xl bg-black/45 px-3 py-2 text-center text-xs text-white/90 line-clamp-2 backdrop-blur-sm">
          {audienceNote}
        </div>
      )}
      {children}
    </div>
  );
}

export default function Lives() {
  const navigate = useNavigate();
  const myUserId = useAuthStore((s) => s.profile?.user_id || '');
  const { category } = useParams<{ category?: string }>();
  const [tab, setTab] = useState<Tab>('live');
  const [replayScope, setReplayScope] = useState<'all' | 'mine'>('all');
  const [sortBy, setSortBy] = useState<'latest' | 'viral'>('latest');
  const [lives, setLives] = useState<BuddyLive[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const livesRef = useRef<BuddyLive[]>([]);
  const [showStartLive, setShowStartLive] = useState(false);
  const [showRandomDrop, setShowRandomDrop] = useState(false);
  const [replayLive, setReplayLive] = useState<BuddyLive | null>(null);
  const [error, setError] = useState('');
  const [menuLiveId, setMenuLiveId] = useState<string | null>(null);
  const [endingLiveId, setEndingLiveId] = useState<string | null>(null);

  const handleEndLive = async (liveId: string) => {
    if (!window.confirm('End this live for everyone?')) return;
    setEndingLiveId(liveId);
    setError('');
    try {
      await livesApi.endLive(liveId, false);
      setMenuLiveId(null);
      await fetchLives(tab);
    } catch (err: unknown) {
      const message = (err as { response?: { data?: { message?: string } } })?.response?.data?.message;
      setError(message || 'Failed to end live.');
    } finally {
      setEndingLiveId(null);
    }
  };

  const fetchLives = useCallback(async (t: Tab, opts?: { silent?: boolean }) => {
    const silent = opts?.silent ?? livesRef.current.length > 0;
    if (!silent) setIsLoading(true);
    setError('');
    try {
      const res = await livesApi.browse({
        tab: t === 'upcoming' ? 'scheduled' : t,
        category,
        mine: t === 'replays' && replayScope === 'mine' ? true : undefined,
      });
      const next = res.data || [];
      livesRef.current = next;
      setLives(next);
    } catch {
      setError((prev) => prev || 'Failed to load lives. Check your connection.');
      // Keep existing lives on silent refresh failure.
    } finally {
      if (!silent) setIsLoading(false);
    }
  }, [replayScope, category]);

  useEffect(() => { fetchLives(tab, { silent: false }); }, [tab, fetchLives]);

  const handleInstantLive = () => setShowStartLive(true);

  const tabs: { key: Tab; label: string; icon: typeof Radio }[] = [
    { key: 'live', label: 'Live Now', icon: Radio },
    { key: 'upcoming', label: 'Upcoming', icon: Calendar },
    { key: 'replays', label: 'Replays', icon: Play },
  ];

  return (
    <div className="max-w-lg lg:max-w-2xl xl:max-w-3xl mx-auto p-4">
      <div className="flex items-center justify-between mb-6">
        <h1 className="font-display text-2xl font-extrabold">Buddy Lives</h1>
        <div className="flex gap-2">
          <Button size="sm" variant="secondary" className="gap-1.5" onClick={() => setShowRandomDrop(true)}>
            <Flame size={14} /> Drop In
          </Button>
          <Button size="sm" variant="secondary" className="gap-1.5" onClick={handleInstantLive} title="Start a live with quick setup">
            <Zap size={14} /> Quick Live
          </Button>
          <Button size="sm" className="gap-1.5" onClick={() => setShowStartLive(true)}>
            <Radio size={14} /> Go Live
          </Button>
        </div>
      </div>

      <div className="flex rounded-xl bg-buddy-surface p-1 mb-4">
        {tabs.map(({ key, label, icon: Icon }) => (
          <button key={key} onClick={() => setTab(key)}
            className={`flex-1 py-2 text-sm font-medium rounded-lg transition-colors flex items-center justify-center gap-1.5 ${
              tab === key ? 'bg-buddy-green text-[#04241A]' : 'text-buddy-text-secondary hover:text-buddy-text-primary'
            }`}
          >
            <Icon size={14} /> {label}
          </button>
        ))}
      </div>

      {tab === 'replays' && (
        <div className="flex gap-1 rounded-xl bg-buddy-surface p-1 mb-4">
          {([
            { value: 'all', label: 'All Replays' },
            { value: 'mine', label: 'My Replays' },
          ] as const).map(({ value, label }) => (
            <button key={value} onClick={() => setReplayScope(value)}
              className={`flex-1 py-1.5 text-xs font-medium rounded-lg transition-colors ${
                replayScope === value ? 'bg-buddy-green text-[#04241A]' : 'text-buddy-text-secondary hover:text-buddy-text-primary'
              }`}
            >{label}</button>
          ))}
        </div>
      )}

      <div className="flex items-center justify-center gap-2 mb-3">
        {(['latest', 'viral'] as const).map((s) => (
          <button
            key={s}
            type="button"
            onClick={() => setSortBy(s)}
            className={`px-3 py-1.5 rounded-full text-xs font-medium transition-colors ${sortBy === s ? 'bg-buddy-surface-raised text-buddy-text-primary border border-buddy-green/40' : 'text-buddy-text-secondary hover:text-buddy-text-primary'}`}
          >
            {s === 'latest' ? 'Latest' : 'Viral'}
          </button>
        ))}
      </div>
      <div className="flex flex-wrap justify-center gap-2 mb-4">
        <NavLink to="/lives" end
          className={({ isActive }) => `inline-flex items-center px-3 py-1.5 rounded-full text-xs font-medium capitalize whitespace-nowrap transition-colors ${
            isActive ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
          }`}
        >All</NavLink>
        {CATEGORIES.map((c) => (
          <NavLink key={c} to={`/lives/${c}`} end
            className={({ isActive }) => `inline-flex items-center px-3 py-1.5 rounded-full text-xs font-medium capitalize whitespace-nowrap transition-colors ${
              isActive ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
            }`}
          >{c.replace('_', ' ')}</NavLink>
        ))}
      </div>

      {error && (
        <div className="flex items-center gap-2 bg-buddy-red/10 border border-buddy-red/20 rounded-xl px-4 py-3 mb-4 text-sm text-buddy-red">
          <AlertCircle size={16} /> {error}
        </div>
      )}

      {isLoading ? (
        <div className="space-y-3">
          {Array.from({ length: 3 }).map((_, i) => (
            <Card key={i} className="p-4 animate-pulse"><div className="h-24 bg-buddy-surface-raised rounded-xl" /></Card>
          ))}
        </div>
      ) : lives.length === 0 ? (
        <div className="text-center py-20">
          <Radio size={48} className="mx-auto text-buddy-text-secondary/30 mb-4" />
          <p className="text-buddy-text-secondary text-lg">
            {tab === 'live' ? 'No live sessions right now' : tab === 'upcoming' ? 'No upcoming lives' : replayScope === 'mine' ? 'No replays saved by you yet' : 'No replays yet'}
          </p>
          <p className="text-buddy-text-secondary/50 text-sm mt-1">
            {tab === 'live' ? 'Be the first to start a Buddy Live!' : tab === 'upcoming' ? 'Schedule a live session for your community.' : 'End a live with "Save Replay" to create one.'}
          </p>
        </div>
      ) : (
        <div className="space-y-3">
          {([...lives].sort((a, b) => {
            if (sortBy === 'viral') {
              const av = (a.viewer_count ?? a.viewer_peak ?? 0);
              const bv = (b.viewer_count ?? b.viewer_peak ?? 0);
              if (bv !== av) return bv - av;
            }
            const at = new Date(a.started_at || a.scheduled_for || a.created_at || 0).getTime();
            const bt = new Date(b.started_at || b.scheduled_for || b.created_at || 0).getTime();
            return bt - at;
          })).map((live) => {
            const gradient = liveGradient(live.category || live.live_type);
            const isLive = live.status === 'live';
            const isScheduled = live.status === 'scheduled';
            const duration = !isLive && !isScheduled
              ? replayDuration(live.started_at, live.ended_at)
              : null;
            const hasFee = !!live.artifact_fee && Object.keys(live.artifact_fee).length > 0;
            const feeLabel = hasFee
              ? Object.entries(live.artifact_fee as Record<string, number>)
                  .map(([key, value]) => `${value} ${key}`)
                  .join(' + ')
              : '';
            return (
              <Card
                key={live.id}
                className="hover:border-buddy-green/40 transition-colors cursor-pointer"
                onClick={() => (isLive ? navigate(`/live/${live.id}`) : null)}
              >
                <LivePreviewArea
                  liveId={live.id}
                  isLive={isLive}
                  gradient={gradient}
                  hostAvatar={live.host?.avatar_url}
                  hostName={live.host?.display_name}
                  audienceNote={live.audience_note}
                >
                  <span
                    className={`absolute top-3 left-3 inline-flex items-center gap-1.5 rounded-md px-2 py-0.5 text-[11px] font-bold text-white ${
                      isLive ? 'bg-buddy-red' : 'bg-black/55'
                    }`}
                  >
                    {isLive && <span className="w-2 h-2 rounded-full bg-white animate-pulse" />}
                    {isLive ? 'LIVE' : isScheduled ? 'Scheduled' : 'Replay'}
                  </span>
                  {isLive && (
                    <span className={`absolute top-3 right-3 ${chipClass}`}>
                      <Eye size={12} /> {live.viewer_count ?? live.viewer_peak ?? 0}
                    </span>
                  )}
                  {isScheduled && live.scheduled_for && (
                    <span className={`absolute top-11 left-3 ${chipClass}`}>
                      <Clock size={12} /> {liveStartsIn(live.scheduled_for)}
                    </span>
                  )}
                  {duration && (
                    <span className={`absolute bottom-3 right-3 ${chipClass}`}>
                      <Play size={12} /> {duration}
                    </span>
                  )}
                  {live.category && (
                    <span className={`absolute bottom-3 left-3 ${chipClass} capitalize`}>
                      <Tag size={12} /> {live.category.replaceAll('_', ' ')}
                    </span>
                  )}
                </LivePreviewArea>
                <div className="p-4">
                  <div className="flex items-center gap-3">
                    <div
                      className="rounded-full p-[2px] flex-shrink-0"
                      style={{ background: `linear-gradient(135deg, ${gradient[0]}, ${gradient[1]})` }}
                    >
                      <div className="rounded-full p-[2px] bg-buddy-surface">
                        <Avatar
                          src={live.host?.avatar_url}
                          alt={live.host?.display_name || 'User'}
                          size="md"
                        />
                      </div>
                    </div>
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2">
                        <h3 className="font-heading font-semibold text-sm truncate">{live.title}</h3>
                        {hasFee && (
                          <span className="text-[10px] text-buddy-gold font-semibold flex-shrink-0">
                            💰 Paid
                          </span>
                        )}
                      </div>
                      <p className="text-xs text-buddy-text-secondary truncate">
                        {live.host?.display_name}
                      </p>
                      <p className="text-[11px] text-buddy-text-secondary truncate">
                        {isLive
                          ? ((live.viewer_count ?? live.viewer_peak ?? 0) > 0
                              ? `${live.viewer_count ?? live.viewer_peak ?? 0} watching now`
                              : 'Live now')
                          : isScheduled && live.scheduled_for
                            ? new Date(live.scheduled_for).toLocaleString()
                            : duration
                              ? `Replay · ${duration}`
                              : live.status === 'ended'
                                ? 'Ended'
                                : ''}
                      </p>
                    </div>
                    {isLive && (
                      <Button
                        size="sm"
                        onClick={(e) => {
                          e.stopPropagation();
                          navigate(`/live/${live.id}`);
                        }}
                      >
                        Join
                      </Button>
                    )}
                    {isScheduled && (
                      <Button
                        size="sm"
                        variant={live.has_rsvped ? 'primary' : 'outline'}
                        onClick={(e) => {
                          e.stopPropagation();
                          setError('');
                          livesApi
                            .rsvpLive(live.id)
                            .then(() => {
                              setError('');
                              fetchLives(tab);
                            })
                            .catch((err: unknown) => {
                              const message =
                                (err as { response?: { data?: { message?: string } } })
                                  ?.response?.data?.message;
                              setError(message || 'Failed to RSVP.');
                            });
                        }}
                      >
                        {live.has_rsvped ? 'RSVPed' : hasFee ? `Commit ${feeLabel}` : 'RSVP'}
                      </Button>
                    )}
                    <div className="relative flex-shrink-0">
                      <button
                        type="button"
                        className="p-2 rounded-lg text-buddy-text-secondary hover:bg-buddy-surface-raised hover:text-buddy-text transition-colors"
                        aria-label="More options"
                        onClick={(e) => {
                          e.stopPropagation();
                          setMenuLiveId((id) => (id === live.id ? null : live.id));
                        }}
                      >
                        <MoreHorizontal size={18} />
                      </button>
                      {menuLiveId === live.id && (
                        <div
                          className="absolute right-0 top-full mt-1 z-20 w-44 rounded-xl border border-buddy-border bg-buddy-surface shadow-lg py-1"
                          onClick={(e) => e.stopPropagation()}
                        >
                          <button
                            type="button"
                            className="w-full px-3 py-2 text-left text-sm hover:bg-buddy-surface-raised"
                            onClick={() => {
                              void navigator.clipboard?.writeText(`${window.location.origin}/live/${live.id}`);
                              setMenuLiveId(null);
                            }}
                          >
                            Copy live link
                          </button>
                          {live.host?.user_id && (
                            <button
                              type="button"
                              className="w-full px-3 py-2 text-left text-sm hover:bg-buddy-surface-raised"
                              onClick={() => {
                                setMenuLiveId(null);
                                navigate(`/profile/${live.host.username || live.host.user_id}`);
                              }}
                            >
                              View host
                            </button>
                          )}
                          {isLive && myUserId && live.host?.user_id === myUserId && (
                            <button
                              type="button"
                              className="w-full px-3 py-2 text-left text-sm text-buddy-red hover:bg-buddy-red/10 disabled:opacity-50"
                              disabled={endingLiveId === live.id}
                              onClick={() => void handleEndLive(live.id)}
                            >
                              {endingLiveId === live.id ? 'Ending…' : 'End live'}
                            </button>
                          )}
                        </div>
                      )}
                    </div>
                    {live.status === 'ended' && live.replay_url && (
                      <Button
                        size="sm"
                        variant="outline"
                        className="gap-1.5"
                        onClick={(e) => {
                          e.stopPropagation();
                          setReplayLive(live);
                        }}
                      >
                        <Play size={12} /> Watch
                      </Button>
                    )}
                  </div>
                  {live.equipment_list?.length > 0 && (
                    <div className="flex flex-wrap gap-1 mt-3">
                      {live.equipment_list.map((equipment) => (
                        <span
                          key={equipment}
                          className="text-[11px] bg-buddy-surface-raised px-2 py-0.5 rounded-full text-buddy-text-secondary"
                        >
                          {equipment}
                        </span>
                      ))}
                    </div>
                  )}
                </div>
              </Card>
            );
          })}
        </div>
      )}

      {showStartLive && <StartLiveSheet onClose={() => setShowStartLive(false)} />}
      {showRandomDrop && <RandomDropSheet onClose={() => setShowRandomDrop(false)} />}
      {replayLive && (
        <ReplayPlayer
          title={replayLive.title}
          hostName={replayLive.host?.display_name || 'Unknown'}
          replayUrl={replayLive.replay_url}
          muxPlaybackId={replayLive.mux_playback_id}
          liveId={replayLive.id}
          access={replayLive.access}
          isHost={replayLive.host?.user_id === myUserId}
          onShareReplay={async () => {
            try {
              const draft = await analyticsApi.sharePrepare({ kind: 'live', obj_id: replayLive.id });
              navigate(`/create?draft=${draft.draft_id}`);
            } catch {
              /* leave the player open; nothing published */
            }
          }}
          onVisibilityChange={(access) => {
            livesApi.updateVisibility(replayLive.id, access).catch(() => {});
          }}
          onClose={() => setReplayLive(null)}
        />
      )}
    </div>
  );
}

function StartLiveSheet({ onClose }: { onClose: () => void }) {
  const navigate = useNavigate();
  const [title, setTitle] = useState('');
  const [category, setCategory] = useState('strength');
  const [liveType, setLiveType] = useState('open_sweat');
  const [mediaMode, setMediaMode] = useState<'audio_only' | 'host_video' | 'speaker_stage' | 'everyone_av'>('host_video');
  const [audienceNote, setAudienceNote] = useState('');
  const [access, setAccess] = useState('public');
  const [equipment, setEquipment] = useState<string[]>([]);
  const [scheduledFor, setScheduledFor] = useState('');
  const [isRecurring, setIsRecurring] = useState(false);
  const [recurrenceRule, setRecurrenceRule] = useState('weekly');
  const [coHostSearch, setCoHostSearch] = useState('');
  const [coHostResults, setCoHostResults] = useState<Profile[]>([]);
  const [coHosts, setCoHosts] = useState<Profile[]>([]);
  const [gymId] = useState('');
  const [feeDumbbell, setFeeDumbbell] = useState(0);
  const [recordingConsent, setRecordingConsent] = useState<'auto_record' | 'opt_out'>('auto_record');
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [submitError, setSubmitError] = useState('');

  const categories = ['strength', 'cardio', 'hiit', 'yoga', 'pilates', 'stretching', 'nutrition_talk', 'q&a', 'challenge', 'other'];
  const equipOptions = ['dumbbells', 'barbell', 'kettlebell', 'resistance bands', 'yoga mat', 'medicine ball', 'jump rope', 'battle ropes', 'box', 'bench'];
  const liveTypes = [
    { value: 'open_sweat', label: 'Open Sweat', icon: Radio, desc: 'Public, free, up to 4 hours' },
    { value: 'buddy_circle', label: 'Buddy Circle', icon: Users, desc: 'Buddies only, up to 2 hours' },
    { value: 'gym_live', label: 'Gym Live', icon: Building2, desc: 'For gym members, scheduled' },
    { value: 'pt_session_live', label: 'PT Session', icon: Dumbbell, desc: 'Personal trainer led session' },
    { value: 'practitioner_live', label: 'Practitioner', icon: Monitor, desc: 'Health & wellness session' },
    { value: 'audio', label: 'Audio Live', icon: Headphones, desc: 'Voice-only — no camera needed' },
  ];

  const toggleEquipment = (item: string) => {
    setEquipment((prev) => prev.includes(item) ? prev.filter((e) => e !== item) : [...prev, item]);
  };

  const handleCoHostSearch = async (q: string) => {
    setCoHostSearch(q);
    if (q.length < 2) { setCoHostResults([]); return; }
    try {
      const res = await profilesApi.searchProfiles({ q, limit: 5 });
      setCoHostResults(res.data || []);
    } catch { setCoHostResults([]); }
  };

  const addCoHost = (p: Profile) => {
    if (!coHosts.find((c) => c.user_id === p.user_id)) {
      setCoHosts([...coHosts, p]);
    }
    setCoHostSearch('');
    setCoHostResults([]);
  };

  const removeCoHost = (id: string) => {
    setCoHosts(coHosts.filter((c) => c.user_id !== id));
  };

  const handleStart = async () => {
    if (!title.trim()) { setSubmitError('Add a title before starting your live.'); return; }
    setIsSubmitting(true);
    setSubmitError('');
    try {
      const payload: import('@/api/lives').StartLivePayload = {
        title: title.trim(),
        live_type: liveType,
        media_mode: liveType === 'audio' ? 'audio_only' : mediaMode,
        audience_note: audienceNote.trim() || undefined,
        category,
        access,
        equipment_list: equipment,
        co_hosts: coHosts.map((c) => c.user_id),
        scheduled_for: scheduledFor || undefined,
        is_recurring: isRecurring,
        recurrence_rule: isRecurring ? recurrenceRule : '',
        gym_id: gymId || undefined,
        artifact_fee: feeDumbbell > 0 ? { dumbbell: feeDumbbell } : undefined,
        recording_consent: recordingConsent,
      };
      const res = await livesApi.startLive(payload);
      onClose();
      navigate(`/live/${res.data.live.id}`);
    } catch (err: any) {
      const msg = err?.response?.data?.message;
      if (err?.response?.status === 409) {
        setSubmitError(msg || 'You already have an active live session. End it first.');
      } else {
        setSubmitError('Failed to start live. Please try again.');
      }
    } finally { setIsSubmitting(false); }
  };

  const handleInstantStart = async () => {
    if (!title.trim()) { setSubmitError('Add a title before starting your live.'); return; }
    setIsSubmitting(true);
    setSubmitError('');
    try {
      const res = await livesApi.startLive({
        title: title.trim(), live_type: liveType, media_mode: liveType === 'audio' ? 'audio_only' : mediaMode,
        audience_note: audienceNote.trim() || undefined, category, access,
        recording_consent: recordingConsent,
      });
      onClose();
      navigate(`/live/${res.data.live.id}`);
    } catch (err: any) {
      const msg = err?.response?.data?.message;
      if (err?.response?.status === 409) {
        setSubmitError(msg || 'You already have an active live session. End it first.');
      } else {
        setSubmitError('Failed to start live. Please try again.');
      }
    } finally { setIsSubmitting(false); }
  };

  return (
    <div className="fixed inset-0 z-50 flex flex-col bg-buddy-black">
      <div className="flex items-center justify-between p-4 border-b border-buddy-surface">
        <button onClick={onClose} className="p-1 rounded-lg hover:bg-buddy-surface text-buddy-text-secondary">Cancel</button>
        <h2 className="font-heading font-semibold">Start a Buddy Live</h2>
        <Button size="sm" variant="secondary" onClick={handleInstantStart} isLoading={isSubmitting} title="Go live instantly — no setup">
          <Zap size={14} /> Instant
        </Button>
      </div>
      <div className="flex-1 overflow-y-auto p-4 space-y-5 pb-24">
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Title</label>
          <input type="text" value={title} onChange={(e) => setTitle(e.target.value)} maxLength={80}
            placeholder="e.g., Monday Morning HIIT"
            className="w-full bg-buddy-surface rounded-xl px-4 py-3 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Prompt for the live discussion (optional)</label>
          <textarea value={audienceNote} onChange={(e) => setAudienceNote(e.target.value)} maxLength={240}
            placeholder="What should people discuss or respond to?"
            className="w-full min-h-20 resize-y bg-buddy-surface rounded-xl px-4 py-3 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Audio and video setup</label>
          <div className="grid sm:grid-cols-2 gap-2">
            {([
              ['audio_only', 'Audio only', 'Host and approved speakers use audio; everyone else listens.'],
              ['host_video', 'Host video', 'Audience listens; people can request to speak.'],
              ['speaker_stage', 'Speaker stage', 'Approved speakers can join with a mic or camera.'],
              ['everyone_av', 'Video + audio for everyone', 'Everyone may publish audio and video when joining.'],
            ] as const).map(([value, label, desc]) => (
              <button key={value} type="button" onClick={() => setMediaMode(value)}
                className={`rounded-xl border-2 p-3 text-left ${mediaMode === value ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface'}`}>
                <span className="block text-sm font-semibold">{label}</span>
                <span className="mt-1 block text-xs text-buddy-text-secondary">{desc}</span>
              </button>
            ))}
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Category</label>
          <div className="flex flex-wrap gap-2">
            {categories.map((c) => (
              <button key={c} onClick={() => setCategory(c)}
                className={`px-3 py-1.5 rounded-full text-xs capitalize transition-colors ${
                  category === c ? 'bg-buddy-green text-[#04241A] font-medium' : 'border border-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
                }`}
              >{c.replace('_', ' ')}</button>
            ))}
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Live Type</label>
          <div className="space-y-2">
            {liveTypes.map(({ value, label, icon: Icon, desc }) => (
              <button key={value} onClick={() => setLiveType(value)}
                className={`w-full p-4 rounded-xl border-2 text-left transition-colors ${
                  liveType === value ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'
                }`}
              >
                <div className="flex items-center gap-3">
                  <Icon size={22} className={liveType === value ? 'text-buddy-green' : 'text-buddy-text-secondary'} />
                  <div>
                    <p className="font-medium text-sm">{label}</p>
                    <p className="text-xs text-buddy-text-secondary">{desc}</p>
                  </div>
                </div>
              </button>
            ))}
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Access</label>
          <div className="flex gap-2">
            {[
              { value: 'public', label: 'Public', icon: Globe },
              { value: 'buddies', label: 'Buddies Only', icon: UsersRound },
            ].map(({ value, label, icon: Icon }) => (
              <button key={value} onClick={() => setAccess(value)}
                className={`flex-1 p-3 rounded-xl border-2 text-center transition-colors ${
                  access === value ? 'border-buddy-green bg-buddy-green/5 text-buddy-green' : 'border-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
                }`}
              >
                <Icon size={18} className="mx-auto mb-1" />
                <p className="text-xs font-medium">{label}</p>
              </button>
            ))}
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Equipment Needed</label>
          <div className="flex flex-wrap gap-2">
            {equipOptions.map((item) => (
              <button key={item} onClick={() => toggleEquipment(item)}
                className={`px-3 py-1.5 rounded-full text-xs capitalize transition-colors ${
                  equipment.includes(item) ? 'bg-buddy-green text-[#04241A] font-medium' : 'border border-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
                }`}
              >{item}</button>
            ))}
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Co-hosts</label>
          <div className="relative">
            <div className="flex flex-wrap gap-1 mb-2">
              {coHosts.map((c) => (
                <span key={c.user_id} className="flex items-center gap-1 text-xs bg-buddy-surface px-2 py-1 rounded-full">
                  {c.display_name}
                  <button onClick={() => removeCoHost(c.user_id)} className="hover:text-buddy-red"><X size={12} /></button>
                </span>
              ))}
            </div>
            <div className="relative">
              <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-buddy-text-secondary" />
              <input type="text" value={coHostSearch} onChange={(e) => handleCoHostSearch(e.target.value)}
                placeholder="Search users..."
                className="w-full bg-buddy-surface rounded-xl pl-9 pr-4 py-2.5 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
              {coHostResults.length > 0 && (
                <div className="absolute top-full mt-1 left-0 right-0 bg-buddy-surface rounded-xl shadow-lg z-10 border border-buddy-surface-raised overflow-hidden">
                  {coHostResults.map((p) => (
                    <button key={p.user_id} onClick={() => addCoHost(p)}
                      className="flex items-center gap-2 w-full px-3 py-2 text-sm hover:bg-buddy-surface-raised text-left">
                      <Avatar src={p.avatar_url} alt={p.display_name} size="sm" />
                      <span>{p.display_name}</span>
                      <span className="text-buddy-text-secondary text-xs">@{p.username}</span>
                    </button>
                  ))}
                </div>
              )}
            </div>
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Schedule (optional)</label>
          <input type="datetime-local" value={scheduledFor} onChange={(e) => setScheduledFor(e.target.value)}
            className="w-full bg-buddy-surface rounded-xl px-4 py-3 text-sm text-buddy-text-primary focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
          {scheduledFor && (
            <label className="flex items-center gap-2 mt-2 text-sm text-buddy-text-secondary cursor-pointer">
              <input type="checkbox" checked={isRecurring} onChange={(e) => setIsRecurring(e.target.checked)} className="accent-buddy-green" />
              <Repeat size={14} /> Repeat
              {isRecurring && (
                <select value={recurrenceRule} onChange={(e) => setRecurrenceRule(e.target.value)}
                  className="bg-buddy-surface rounded-lg px-2 py-1 text-xs text-buddy-text-primary focus:outline-none">
                  <option value="daily">Daily</option>
                  <option value="weekly">Weekly</option>
                  <option value="monthly">Monthly</option>
                </select>
              )}
            </label>
          )}
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Entry Fee (optional)</label>
          <div className="flex items-center gap-2">
            <input type="number" min="0" value={feeDumbbell} onChange={(e) => setFeeDumbbell(Math.max(0, parseInt(e.target.value) || 0))}
              placeholder="0"
              className="w-24 bg-buddy-surface rounded-xl px-4 py-3 text-sm text-buddy-text-primary focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
            <span className="text-sm text-buddy-text-secondary"><Dumbbell size={14} className="inline mr-1" />Dumbbells</span>
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Recording Consent</label>
          <div className="space-y-2">
            <button type="button" onClick={() => setRecordingConsent('auto_record')}
              className={`w-full p-3 rounded-xl border-2 text-left transition-colors ${recordingConsent === 'auto_record' ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface'}`}>
              <p className="text-sm font-medium">Auto-record for replays</p>
              <p className="text-xs text-buddy-text-secondary">This live is automatically recorded and saved as a replay.</p>
            </button>
            <button type="button" onClick={() => setRecordingConsent('opt_out')}
              className={`w-full p-3 rounded-xl border-2 text-left transition-colors ${recordingConsent === 'opt_out' ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface'}`}>
              <p className="text-sm font-medium">Opt out of auto-recording</p>
              <p className="text-xs text-buddy-text-secondary">Nothing is recorded automatically. You can still capture short snippets during the live.</p>
            </button>
          </div>
        </div>
        {submitError && (
          <div className="flex items-center gap-2 bg-buddy-red/10 border border-buddy-red/20 rounded-xl px-4 py-3 text-sm text-buddy-red">
            <AlertCircle size={16} /> {submitError}
          </div>
        )}
      </div>
      <div className="p-4 border-t border-buddy-surface shrink-0">
        <Button className="w-full" size="lg" onClick={handleStart} isLoading={isSubmitting} disabled={!title.trim()}>
          <Radio size={18} className="mr-2" /> Go Live
        </Button>
      </div>
    </div>
  );
}

function RandomDropSheet({ onClose }: { onClose: () => void }) {
  const navigate = useNavigate();
  const [step, setStep] = useState<'configure' | 'searching' | 'matched'>('configure');
  const [activityType, setActivityType] = useState('hiit');
  const [duration, setDuration] = useState(30);
  const [countdown, setCountdown] = useState(180);
  const [matchedLiveId, setMatchedLiveId] = useState<string | null>(null);
  const intervalRef = useRef<ReturnType<typeof setInterval>>();

  const activities = ['weights', 'cardio', 'hiit', 'yoga', 'pilates', 'crossfit', 'running', 'cycling', 'other'];

  const handleDropIn = async () => {
    setStep('searching');
    setCountdown(180);
    try {
      await livesApi.startRandomDrop({ activity_type: activityType, duration });
      pollStatus();
    } catch { setStep('configure'); }
  };

  const pollStatus = () => {
    intervalRef.current = setInterval(async () => {
      setCountdown((c) => c - 1);
      try {
        const res = await livesApi.getRandomDropStatus();
        if (res.data?.status === 'matched') {
          clearInterval(intervalRef.current);
          setMatchedLiveId(res.data.live_id || null);
          setStep('matched');
        } else if (res.data?.status === 'not_searching') {
          clearInterval(intervalRef.current);
          setStep('configure');
        }
      } catch {}
    }, 2000);
  };

  useEffect(() => {
    return () => clearInterval(intervalRef.current);
  }, []);

  const handleCancel = () => {
    clearInterval(intervalRef.current);
    livesApi.cancelRandomDrop();
    onClose();
  };

  return (
    <div className="fixed inset-0 z-50 flex flex-col bg-buddy-black">
      <div className="flex items-center justify-between p-4 border-b border-buddy-surface">
        <button onClick={handleCancel} className="p-1 rounded-lg hover:bg-buddy-surface text-buddy-text-secondary">Cancel</button>
        <h2 className="font-heading font-semibold">Random Drop</h2>
        <div className="w-8" />
      </div>

      <div className="flex-1 flex flex-col items-center justify-center p-6">
        {step === 'configure' && (
          <div className="w-full space-y-6">
            <div className="text-center">
              <Shuffle size={48} className="mx-auto text-buddy-green mb-4" />
              <h3 className="font-heading text-xl font-semibold mt-4">Random Drop</h3>
              <p className="text-buddy-text-secondary text-sm mt-1">Get matched with random workout buddies!</p>
            </div>
            <div>
              <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Activity Type</label>
              <div className="flex flex-wrap gap-2">
                {activities.map((a) => (
                  <button key={a} onClick={() => setActivityType(a)}
                    className={`px-4 py-2 rounded-full text-sm capitalize transition-colors ${
                      activityType === a ? 'bg-buddy-green text-[#04241A] font-medium' : 'border border-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
                    }`}
                  >{a}</button>
                ))}
              </div>
            </div>
            <div>
              <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Duration</label>
              <div className="flex gap-2">
                {[15, 30, 45].map((d) => (
                  <button key={d} onClick={() => setDuration(d)}
                    className={`flex-1 py-3 rounded-xl border-2 text-center transition-colors ${
                      duration === d ? 'border-buddy-green bg-buddy-green/5 text-buddy-green' : 'border-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
                    }`}
                  >{d} min</button>
                ))}
              </div>
            </div>
            <Button className="w-full" size="lg" onClick={handleDropIn}>
              <Flame size={18} className="mr-2" /> Drop In
            </Button>
            <p className="text-xs text-buddy-text-secondary text-center">
              You'll be matched with 2–15 compatible users. <br />No hosts — everyone's equal.
            </p>
          </div>
        )}

        {step === 'searching' && (
          <div className="text-center space-y-6">
            <div className="relative">
              <div className="w-24 h-24 rounded-full border-4 border-buddy-surface border-t-buddy-green animate-spin mx-auto" />
              <Search size={28} className="absolute inset-0 m-auto text-buddy-text-secondary" />
            </div>
            <div>
              <h3 className="font-heading text-xl font-semibold">Searching for workout buddies…</h3>
              <p className="text-buddy-text-secondary text-sm mt-1">Finding people who match your vibe</p>
            </div>
            <div className="flex items-center gap-2 justify-center">
              <span className="font-mono text-2xl font-bold text-buddy-green">{Math.floor(countdown / 60)}:{(countdown % 60).toString().padStart(2, '0')}</span>
            </div>
            <Button variant="ghost" onClick={handleCancel}>Cancel Search</Button>
          </div>
        )}

        {step === 'matched' && (
          <div className="text-center space-y-6">
            <CheckCircle size={56} className="mx-auto text-buddy-green" />
            <div>
              <h3 className="font-heading text-xl font-semibold text-buddy-green">Match Found!</h3>
              <p className="text-buddy-text-secondary text-sm mt-1">You've been matched with workout buddies!</p>
            </div>
            <Button className="w-full" size="lg" onClick={() => { navigate(`/live/${matchedLiveId}`); }}>Join Session</Button>
            <Button variant="ghost" onClick={() => setStep('configure')}>Start New Search</Button>
          </div>
        )}
      </div>
    </div>
  );
}
