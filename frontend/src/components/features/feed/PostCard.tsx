import { useState, useRef, useEffect, useMemo, useCallback, type ReactNode } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Heart, MessageCircle, Repeat2, Bookmark, BookmarkCheck,
  MoreHorizontal, Dumbbell, MapPin, BarChart2,
  Maximize2, FileText, CheckSquare, CircleDot, ChevronLeft, ChevronRight,
  Volume2, VolumeX, Share2, Eye, EyeOff, Flag, Ban, Undo2,
  Clock,
} from 'lucide-react';
import { Avatar } from '@/components/ui/Avatar';
import { feedApi, profilesApi, moderationApi } from '@/api';
import { REPORT_REASONS } from '@/api/feed';
import { useAuthStore } from '@/store/authStore';
import { useToast } from '@/components/ui/Toast';
import { track } from '@/lib/analytics';
import { canonicalPostUrl } from './PostShareSheet';
import { formatPostDate } from '@/utils/formatDate';
import { toEmoji } from '@/utils/emojiUtils';
import { useInViewAutoplay } from '@/hooks/useInViewAutoplay';
import { RailAction, RAIL_ICON_SIZE, nextReactionState, totalReactions, formatCount } from './RailAction';
import { AuthorChip } from './AuthorChip';
import { VerifiedGymBadge } from '@/components/gym/VerifiedGymBadge';
import { PostShareSheet } from './PostShareSheet';
import { useRecordPostView } from './useRecordPostView';
import { mediaPagesFromPost, type MediaPage } from '@/lib/mediaPages';
import { filterCssAt, adjustCss } from '@/lib/createStudio';
import { CreativeLayer } from '@/components/create/CreativeLayer';
import { FeedTrackAudio } from '@/components/features/feed/FeedTrackAudio';
import { isProfanityFilterEnabled, maskProfanity } from '@/lib/profanity';
import { SensitiveGate } from '@/components/features/feed/SensitiveGate';
import { isSensitive, sensitiveKind } from '@/lib/sensitive';
import { useHandednessStore } from '@/store/handednessStore';

// Hashtag text renderer: splits #tag patterns into clickable links.
function HashtagText({ text }: { text: string }) {
  const navigate = useNavigate();
  const parts = text.split(/(#\w+)/g);
  return (
    <span className="whitespace-pre-wrap">
      {parts.map((part, i) => {
        if (part.startsWith('#') && part.length > 1) {
          const tag = part.slice(1);
          return (
            <button
              key={i}
              onClick={() => navigate(`/discover?q=%23${encodeURIComponent(tag)}`)}
              className="text-buddy-green font-medium hover:underline hover:text-buddy-green/90"
            >
              #{tag}
            </button>
          );
        }
        return part;
      })}
    </span>
  );
}

function combinedFilterCss(page: MediaPage): string {
  const edits = page.edit_meta;
  if (!edits) return '';
  const parts = [filterCssAt(edits.filter, edits.filter_strength ?? 100), adjustCss(edits.adjust)];
  return parts.filter(Boolean).join(' ');
}
import type { Post, PostCaption, PostMedia } from '@/types';
import EmojiPicker, { Theme, EmojiStyle } from 'emoji-picker-react';
import { parseActivitySummary, parseWorkoutMetrics } from '@/lib/workoutMetrics';
import { extractWorkoutRoute, projectRoute } from '@/lib/workoutRoute';
import { PostMap } from './PostMap';

// ─── Sub-components ───────────────────────────────────────────────────────────
function WorkoutLogCard({ data }: { data: Record<string, unknown> }) {
  // Activity shares carry the full session; strength logs keep the compact
  // set/reps/weight summary.
  const parsed = parseActivitySummary(data) ?? parseWorkoutMetrics(data);
  if (!parsed) return null;
  const route = extractWorkoutRoute(data);
  const projection = route.length ? projectRoute(route, 400, 144, 18) : null;
  const path = projection?.points
    .map((p, i) => `${i === 0 ? 'M' : 'L'}${p.x.toFixed(1)},${p.y.toFixed(1)}`)
    .join(' ') ?? '';
  const start = projection?.points[0];
  const end = projection?.points[projection.points.length - 1];

  return (
    <div className="bg-buddy-surface-raised rounded-xl p-4 mt-3 border border-buddy-surface">
      <div className="flex items-center gap-2 mb-3">
        <Dumbbell size={15} className="text-buddy-green" />
        <span className="font-heading font-semibold text-sm">{parsed.title}</span>
        {projection && (
          <span className="ml-auto text-[10px] uppercase tracking-wider text-buddy-text-secondary">Route</span>
        )}
      </div>

      {/* The GPS path, drawn as vector geometry so it works offline and can be
          reproduced exactly in the downloadable share card. */}
      {projection && path && start && end && (
        <div className="relative rounded-lg overflow-hidden mb-3 border border-buddy-border/60 bg-[#0C1510]">
          <svg
            viewBox="0 0 400 144"
            className="w-full h-32"
            role="img"
            aria-label={`${parsed.title} route map`}
            preserveAspectRatio="none"
          >
            {[0, 1, 2, 3].map((row) => (
              <line key={`h${row}`} x1="0" y1={row * 36} x2="400" y2={row * 36} stroke="rgba(34,197,94,0.09)" strokeWidth="1" />
            ))}
            {[0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map((col) => (
              <line key={`v${col}`} x1={col * 40} y1="0" x2={col * 40} y2="144" stroke="rgba(34,197,94,0.09)" strokeWidth="1" />
            ))}
            {projection.isPoint ? (
              <circle cx={start.x} cy={start.y} r="7" fill="#22C55E" />
            ) : (
              <>
                <path
                  d={path}
                  fill="none"
                  stroke="rgba(0,0,0,0.45)"
                  strokeWidth="7"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                />
                <path
                  d={path}
                  fill="none"
                  stroke="#22C55E"
                  strokeWidth="3.5"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                />
                <circle cx={start.x} cy={start.y} r="5" fill="#0C1510" stroke="#22C55E" strokeWidth="2.5" />
                <circle cx={end.x} cy={end.y} r="5" fill="#22C55E" />
              </>
            )}
          </svg>
        </div>
      )}

      <div className={`grid gap-3 text-center ${parsed.metrics.length > 3 ? 'grid-cols-2 sm:grid-cols-3' : 'grid-cols-3'}`}>
        {parsed.metrics.slice(0, 6).map((metric) => (
          <div key={metric.label}>
            <p className={`font-mono font-bold text-lg ${metric.tone === 'orange' ? 'text-buddy-orange' : 'text-buddy-green'}`}>{metric.value}</p>
            <p className="text-xs text-buddy-text-secondary mt-0.5">{metric.label}</p>
          </div>
        ))}
      </div>
    </div>
  );
}

function PollCard({ poll, postId }: { poll: NonNullable<Post['poll']>; postId: string }) {
  const [localPoll, setLocalPoll] = useState(poll);
  const [pendingSelections, setPendingSelections] = useState<string[]>([]);
  const [isSubmittingVote, setIsSubmittingVote] = useState(false);
  const hasVoted = localPoll.user_voted_option_ids && localPoll.user_voted_option_ids.length > 0;
  const total = localPoll.total_votes || 0;
  const isMulti = !!localPoll.allow_multiple;
  const minSel = Math.max(1, localPoll.min_selections ?? 1);
  const maxSel = Math.max(isMulti ? 2 : 1, localPoll.max_selections ?? 1);
  const canReceiveVotes = !hasVoted && !localPoll.is_closed;
  const selectionValid = pendingSelections.length >= minSel && pendingSelections.length <= maxSel;

  const handleSingleVote = async (optionId: string) => {
    if (!canReceiveVotes) return;
    try {
      const res = await feedApi.voteOnPoll(postId, [optionId]);
      if (res.data) setLocalPoll(res.data);
    } catch {}
  };

  const togglePending = (optionId: string) => {
    if (!canReceiveVotes) return;
    setPendingSelections(prev => {
      if (prev.includes(optionId)) return prev.filter(id => id !== optionId);
      if (prev.length >= maxSel) return prev;
      return [...prev, optionId];
    });
  };

  const submitMultiVote = async () => {
    if (!canReceiveVotes || !selectionValid) return;
    setIsSubmittingVote(true);
    try {
      const res = await feedApi.voteOnPoll(postId, pendingSelections);
      if (res.data) setLocalPoll(res.data);
    } catch {} finally {
      setIsSubmittingVote(false);
    }
  };

  return (
    <div className="mt-3 bg-buddy-surface-raised rounded-xl p-4 border border-buddy-surface">
      <div className="flex items-center gap-2 mb-3">
        <BarChart2 size={14} className="text-buddy-electric" />
        <p className="text-sm font-medium">{localPoll.question}</p>
      </div>
      {isMulti && canReceiveVotes && (
        <p className="text-[11px] text-buddy-text-secondary mb-2">
          Select {minSel === maxSel ? minSel : `${minSel}–${maxSel}`} options
        </p>
      )}
      <div className="space-y-2" role={isMulti ? 'group' : 'radiogroup'}>
        {localPoll.options.map(opt => {
          const voted = localPoll.user_voted_option_ids?.includes(opt.id);
          const pct = total > 0 ? Math.round((opt.vote_count / total) * 100) : 0;
          const pending = pendingSelections.includes(opt.id);
          const disabled = localPoll.is_closed || (!!hasVoted && !voted) || (!hasVoted && isMulti && !pending && pendingSelections.length >= maxSel);
          return (
            <button
              key={opt.id}
              onClick={() => (isMulti ? togglePending(opt.id) : handleSingleVote(opt.id))}
              disabled={disabled}
              className={`w-full relative overflow-hidden rounded-lg border text-left text-sm transition-all ${voted || (canReceiveVotes && pending) ? 'border-buddy-green bg-buddy-green/10 text-buddy-green' : 'border-buddy-surface text-buddy-text-primary hover:border-buddy-green/40'} disabled:cursor-default`}
            >
              {hasVoted && (
                <div className="absolute inset-0 rounded-lg bg-buddy-green/5" style={{ width: `${pct}%` }} />
              )}
              <div className="relative flex items-center gap-2.5 px-3 py-2">
                {/* Radio for single-choice, checkbox for multi-select */}
                {(() => {
                  const checked = voted || pending;
                  const Icon = isMulti ? CheckSquare : CircleDot;
                  return (
                    <Icon size={15} className={`shrink-0 transition-colors ${checked ? 'text-buddy-green' : 'text-buddy-text-secondary'}`} fill={checked ? 'currentColor' : 'none'} />
                  );
                })()}
                <span className="flex-1">{opt.text}</span>
                {hasVoted && <span className="text-xs font-mono font-bold">{pct}%</span>}
              </div>
            </button>
          );
        })}
      </div>
      {isMulti && canReceiveVotes && (
        <button
          onClick={submitMultiVote}
          disabled={!selectionValid || isSubmittingVote}
          className="mt-3 w-full py-2 rounded-lg bg-buddy-green text-[#04241A] text-sm font-bold disabled:opacity-40 hover:bg-buddy-green/90 transition-colors"
        >
          {isSubmittingVote ? 'Voting…' : `Vote${pendingSelections.length > 0 ? ` (${pendingSelections.length})` : ''}`}
        </button>
      )}
      <p className="text-xs text-buddy-text-secondary mt-2">{total} vote{total !== 1 ? 's' : ''}{localPoll.is_closed ? ' · Closed' : ''}</p>
    </div>
  );
}

/** One video page inside the carousel: muted autoplay-in-view, tap-to-unmute. */
function CarouselVideoPage({
  page, muted, canAutoplay, blur, captions, postId, onToggleMute, onAdvance, onViewRecorded, onInteract,
}: {
  page: MediaPage;
  muted: boolean;
  canAutoplay: boolean;
  blur: boolean;
  captions: PostCaption[];
  postId?: string;
  onToggleMute: () => void;
  /** Sequential multi-clip posts: next video page when this one ends. */
  onAdvance?: () => void;
  onViewRecorded?: (viewCount: number) => void;
  onInteract?: (action: 'cover') => void;
}) {
  const navigate = useNavigate();
  const videoRef = useRef<HTMLVideoElement>(null);
  const [activeCaption, setActiveCaption] = useState('');
  const [isPlaying, setIsPlaying] = useState(false);
  const [progress, setProgress] = useState(0);
  useInViewAutoplay(videoRef, canAutoplay);
  const viewRef = useRecordPostView(postId, { active: isPlaying, progress, onRecorded: onViewRecorded });

  // Creative-studio edits: filter preset + strength + manual adjustments
  // (CSS), playback speed, timed text overlays, stickers. Also honor the
  // editor's trim in-point on first play.
  const edits = page.edit_meta ?? null;
  const [overlayTimeMs, setOverlayTimeMs] = useState(0);
  const speed = edits?.speed && edits.speed !== 1 ? edits.speed : 1;

  useEffect(() => {
    if (videoRef.current) videoRef.current.muted = muted;
    // Editor's original-audio volume applies at playback (browser caps at 1).
    if (videoRef.current && !muted) {
      videoRef.current.volume = Math.min(1, ((page.edit_meta?.volume ?? 100) as number) / 100);
    }
  }, [muted, page.edit_meta?.volume]);

  useEffect(() => {
    if (videoRef.current) videoRef.current.playbackRate = speed;
  }, [speed]);

  const handleTimeUpdate = (e: React.SyntheticEvent<HTMLVideoElement>) => {
    const v = e.currentTarget;
    setOverlayTimeMs(v.currentTime * 1000);
    if (v.duration > 0) setProgress(v.currentTime / v.duration);
    if (captions.length === 0) return;
    const t = v.currentTime * 1000;
    const seg = captions.find((c) => t >= c.start_ms && t < c.end_ms);
    setActiveCaption(seg ? seg.text : '');
  };

  return (
    <div className="relative group/video" ref={viewRef}>
      <video
        ref={videoRef}
        src={page.url}
        poster={page.poster_url ?? undefined}
        muted={muted}
        loop={!onAdvance}
        playsInline
        preload="metadata"
        onClick={(e) => { e.stopPropagation(); onToggleMute(); }}
        onEnded={() => onAdvance?.()}
        onPlay={() => setIsPlaying(true)}
        onPause={() => setIsPlaying(false)}
        onTimeUpdate={handleTimeUpdate}
        onLoadedMetadata={(e) => {
          const startSec = (page.trim_start_ms ?? 0) / 1000;
          if (startSec > 0 && e.currentTarget.currentTime < startSec) {
            e.currentTarget.currentTime = startSec;
          }
        }}
        style={{ filter: combinedFilterCss(page) }}
        className={`w-full max-h-96 object-cover cursor-pointer ${blur ? 'blur-xl' : ''}`}
      />
      {/* Studio edits: text overlays, stickers, captions — shared renderer */}
      <CreativeLayer meta={edits} timeMs={overlayTimeMs} activeCaption={activeCaption ? { text: activeCaption } : null} />
      {/* Studio audio mix: added tracks + attached sound, synced to playback */}
      <FeedTrackAudio
        getVideo={() => videoRef.current}
        editMeta={edits}
        soundUrl={page.sound_audio_url}
        soundVolume={page.sound_volume}
        soundPlacement={edits?.sound_placement}
        trimStartMs={page.trim_start_ms}
        muted={muted}
        active={isPlaying}
      />
      {/* Tap-to-unmute affordance */}
      <button
        onClick={(e) => { e.stopPropagation(); onToggleMute(); }}
        className="absolute top-2 left-2 p-2 rounded-full bg-black/50 hover:bg-black/70 text-white transition-opacity"
        aria-label={muted ? 'Unmute video' : 'Mute video'}
      >
        {muted ? <VolumeX size={14} /> : <Volume2 size={14} />}
      </button>
      <button
        onClick={(e) => { e.stopPropagation(); onInteract?.('cover'); navigate(postId ? `/videos?start=${postId}` : '/videos'); }}
        className="absolute top-2 right-2 p-2 rounded-full bg-black/50 hover:bg-black/70 text-white opacity-0 group-hover/video:opacity-100 transition-opacity"
        title="Open full-screen video feed"
        aria-label="Open full-screen video feed"
      ><Maximize2 size={16} /></button>
    </div>
  );
}

function MediaGallery({
  post, blurred, kind, postId, onViewRecorded, onInteract,
}: {
  post: { media?: PostMedia[] | null; media_urls?: string[] | null; captions?: PostCaption[] | null };
  blurred?: boolean;
  kind?: Parameters<typeof SensitiveGate>[0]['kind'];
  postId?: string;
  onViewRecorded?: (viewCount: number) => void;
  onInteract?: (action: 'cover') => void;
}) {
  const [idx, setIdx] = useState(0);
  const [muted, setMuted] = useState(true);
  const trackRef = useRef<HTMLDivElement>(null);
  const pages = useMemo(() => mediaPagesFromPost(post), [post]);
  const captions = useMemo(() => post.captions ?? [], [post.captions]);

  const scrollToPage = useCallback((i: number) => {
    const el = trackRef.current;
    if (!el) return;
    const clamped = Math.max(0, Math.min(pages.length - 1, i));
    el.scrollTo({ left: clamped * el.clientWidth, behavior: 'smooth' });
    setIdx(clamped);
  }, [pages.length]);

  const onTrackScroll = () => {
    const el = trackRef.current;
    if (!el || el.clientWidth === 0) return;
    const next = Math.round(el.scrollLeft / el.clientWidth);
    if (next !== idx && next >= 0 && next < pages.length) setIdx(next);
  };

  if (!pages.length) return null;

  const gallery = (revealed: boolean) => {
    const gated = !!blurred && !revealed;
    return (
      <div
        ref={trackRef}
        onScroll={onTrackScroll}
        className="flex overflow-x-auto snap-x snap-mandatory scrollbar-none"
      >
        {pages.map((page, i) => (
          <div key={`${page.url}-${i}`} className="w-full shrink-0 snap-center snap-always">
            {page.type === 'video' ? (
              <CarouselVideoPage
                page={page}
                muted={muted}
                canAutoplay={!gated}
                blur={gated}
                captions={page.captions ?? captions}
                postId={postId}
                onToggleMute={() => setMuted((m) => !m)}
                onViewRecorded={onViewRecorded}
                onInteract={onInteract}
                onAdvance={
                  pages.length > 1 && i < pages.length - 1 && pages[i + 1].type === 'video'
                    ? () => scrollToPage(i + 1)
                    : undefined
                }
              />
            ) : page.type === 'audio' ? (
              <div className={`p-4 bg-buddy-surface-raised w-full ${gated ? 'blur-xl select-none' : ''}`}>
                <audio src={page.url} controls className="w-full" />
              </div>
            ) : page.type === 'document' ? (
              <a href={page.url} target="_blank" rel="noreferrer" onClick={(e) => e.stopPropagation()}
                className={`flex items-center gap-3 p-4 bg-buddy-surface-raised hover:bg-buddy-surface transition-colors ${gated ? 'blur-xl select-none pointer-events-none' : ''}`}>
                <div className="w-11 h-11 rounded-xl bg-buddy-green/15 text-buddy-green flex items-center justify-center shrink-0">
                  <FileText size={22} />
                </div>
                <div className="flex-1 min-w-0">
                  <p className="text-sm font-medium truncate">{page.url.split('?')[0].split('/').pop() || 'document'}</p>
                  <p className="text-xs text-buddy-text-secondary">Tap to open document</p>
                </div>
                <Maximize2 size={16} className="text-buddy-text-secondary shrink-0" />
              </a>
            ) : (
              <img
                src={page.url}
                alt={page.alt_text ?? ''}
                className={`w-full max-h-96 object-cover ${gated ? 'blur-xl' : ''}`}
                loading="lazy"
              />
            )}
          </div>
        ))}
      </div>
    );
  };

  return (
    <div className="mt-3 relative rounded-xl overflow-hidden bg-buddy-surface group">
      {blurred && postId ? (
        <SensitiveGate key={postId} postId={postId} blurred={!!blurred} kind={kind ?? null}>
          {(revealed) => gallery(revealed)}
        </SensitiveGate>
      ) : (
        gallery(true)
      )}

      {/* Desktop arrows */}
      {idx > 0 && (
        <button
          onClick={(e) => { e.stopPropagation(); scrollToPage(idx - 1); }}
          className="hidden md:flex absolute left-2 top-1/2 -translate-y-1/2 p-1.5 rounded-full bg-black/50 hover:bg-black/70 text-white opacity-0 group-hover:opacity-100 transition-opacity"
          aria-label="Previous media"
        ><ChevronLeft size={16} /></button>
      )}
      {idx < pages.length - 1 && (
        <button
          onClick={(e) => { e.stopPropagation(); scrollToPage(idx + 1); }}
          className="hidden md:flex absolute right-2 top-1/2 -translate-y-1/2 p-1.5 rounded-full bg-black/50 hover:bg-black/70 text-white opacity-0 group-hover:opacity-100 transition-opacity"
          aria-label="Next media"
        ><ChevronRight size={16} /></button>
      )}

      {/* Dots — active elongates */}
      {pages.length > 1 && (
        <div className="absolute bottom-2 left-1/2 -translate-x-1/2 flex gap-1">
          {pages.map((_, i) => (
            <button key={i} onClick={(e) => { e.stopPropagation(); scrollToPage(i); }} aria-label={`Go to media ${i + 1}`}
              className={`h-1.5 rounded-full transition-all ${i === idx ? 'bg-buddy-green w-4' : 'bg-white/50 w-1.5'}`} />
          ))}
        </div>
      )}
    </div>
  );
}

// ─── Bud Press helpers ──────────────────────────────────────────────────────

/** Bucket a focus duration for analytics (keeps the event low-cardinality). Pure helper, unit-tested. */
export function bucketFocusDuration(ms: number): string {
  if (ms < 1000) return '<1s';
  if (ms < 3000) return '1-3s';
  if (ms < 10000) return '3-10s';
  return '10s+';
}

/** Prefer the server's message (notably the defensive 404s from hide/mute while the backend lands). */
function serverMessage(err: unknown, fallback: string): string {
  const e = err as { response?: { data?: { message?: string } } } | null;
  const m = e?.response?.data?.message;
  return typeof m === 'string' && m.length > 0 ? m : fallback;
}

/**
 * Repost avatar pop/out keyframes. Scoped here (not globals.css) so the
 * animation ships with the component that owns it. Both PostCard and the
 * fullscreen feed render their own copy; the definition is identical.
 */
export function AvatarPopStyle() {
  return (
    <style>{`@keyframes budpress-avatar-pop{0%{opacity:0;transform:scale(.2)}60%{opacity:1;transform:scale(1.18)}100%{opacity:1;transform:scale(1)}}@keyframes budpress-avatar-out{from{opacity:1;transform:scale(1)}to{opacity:0;transform:scale(.2)}}`}</style>
  );
}

type InteractAction = 'like' | 'comment' | 'repost' | 'save' | 'share' | 'profile_open' | 'cover';

// ─── Main PostCard ────────────────────────────────────────────────────────────
export interface PostCardProps {
  post: Post;
  communityId?: string;
  /**
   * When the console is engaging as a gym, the repost ribbon shows the
   * gym's identity (logo + name + tier badge) instead of the acting
   * staff member's.
   */
  gymActor?: {
    name: string;
    logo_url?: string;
    is_verified?: boolean;
    tier?: 'regular' | 'midlevel' | 'executive';
  } | null;
  /** Extra control rendered next to the view counter (e.g. community Join). */
  headerAction?: ReactNode;
  /** Extra content rendered at the bottom-left of the card (e.g. community tag). */
  footerSlot?: ReactNode;
  onComment?: (postId: string) => void;
  /** Remove this card from the surrounding list (block). */
  onRemove?: (postId: string) => void;
  /** Remove every card by this author from the surrounding list (mute). */
  onRemoveAuthor?: (username: string) => void;
  /** Optional override for like action (e.g. community posts use messagingApi) */
  onLike?: (postId: string) => void;
  /** Optional override for repost action */
  onRepost?: (postId: string) => void;
  /** Optional override for save action */
  onSave?: (postId: string) => void;
  /** Optional override for react action */
  onReact?: (postId: string, reaction: string) => void;
  /** Disable view/focus recording (previews must not inflate metrics). */
  trackView?: boolean;
}

export function PostCard({ post: initialPost, onComment, onRemove, onRemoveAuthor, onLike, onRepost, onSave, onReact, communityId, gymActor, headerAction, footerSlot, trackView = true }: PostCardProps) {
  const navigate = useNavigate();
  const handedness = useHandednessStore((s) => s.handedness);
  const [post, setPost] = useState(initialPost);
  // Engagement reflects the post itself; reposts are logged properties on the
  // original post, not separate rows.
  const engagementSource = post;
  const engagementId = post.id;
  // Sync post prop to internal state when parent re-renders with updated data
  useEffect(() => {
    setPost(initialPost);
    setIsSaved(initialPost.is_saved ?? false);
    setSaveCount(initialPost.save_count ?? 0);
    setUserReaction(initialPost.user_reaction ? toEmoji(initialPost.user_reaction) : null);
    setReactionCounts(initialPost.reaction_counts || {});
    setIsRepostedByMe(initialPost.is_reposted_by_me ?? false);
  }, [initialPost]);
  const [isSaved, setIsSaved] = useState(post.is_saved ?? false);
  const [saveCount, setSaveCount] = useState<number | undefined>(
    (engagementSource as { save_count?: number }).save_count ?? post.save_count,
  );
  const [reactionCounts, setReactionCounts] = useState(
    (engagementSource as { reaction_counts?: Record<string, number> }).reaction_counts || {},
  );
  const [userReaction, setUserReaction] = useState<string | null>(() => {
    const r = (engagementSource as { user_reaction?: string | null }).user_reaction;
    return r ? toEmoji(r) : null;
  });
  const [showReactionPicker, setShowReactionPicker] = useState(false);
  const [repostCount, setRepostCount] = useState(
    (engagementSource as { repost_count?: number }).repost_count || 0,
  );
  const [isRepostedByMe, setIsRepostedByMe] = useState(post.is_reposted_by_me ?? false);
  const [shareCount, setShareCount] = useState(post.share_count ?? 0);
  const [viewCount, setViewCount] = useState(post.view_count ?? 0);
  const [showShareSheet, setShowShareSheet] = useState(false);
  const [shareAnchor, setShareAnchor] = useState<{ top: number; left: number; bottom: number } | null>(null);
    const [heartPop, setHeartPop] = useState<{ show: boolean; x: number; y: number } | null>(null);
  const longPressTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const longPressFired = useRef(false);

  // ── Flag explanation ("See why") ──────────────────────────────────
  const [flagExplanation, setFlagExplanation] = useState<string | null>(null);
  const [explanationLoading, setExplanationLoading] = useState(false);
  const [showExplanation, setShowExplanation] = useState(false);

  const handleSeeWhy = useCallback(async () => {
    const flagIds = post.flag_ids;
    if (!flagIds || flagIds.length === 0) return;
    setExplanationLoading(true);
    try {
      const result = await moderationApi.getExplanation(flagIds[0]);
      setFlagExplanation(result?.ai_explanation ?? result?.content_preview ?? 'No explanation available.');
      setShowExplanation(true);
    } catch {
      setFlagExplanation('Could not load the explanation.');
      setShowExplanation(true);
    } finally {
      setExplanationLoading(false);
    }
    }, [post.flag_ids]);

  // ── Bud Press: viewer avatar overlay, menu, view recording, focus analytics ──

  const { toast } = useToast();
  const viewerAvatar = useAuthStore((s) => s.profile?.avatar_url);
  const viewerName = useAuthStore((s) => s.profile?.display_name);
  // The repost ribbon compares against the id the server sends for the
  // viewer — the profile's user id — with the account id as a fallback.
  const viewerUserId = useAuthStore((s) => s.profile?.user_id ?? s.user?.id ?? null);
  const [menuOpen, setMenuOpen] = useState(false);
  const [menuView, setMenuView] = useState<'main' | 'report' | 'block'>('main');
  const [selectedReason, setSelectedReason] = useState<string>('spam');
  const [reportDesc, setReportDesc] = useState('');
  const [menuBusy, setMenuBusy] = useState(false);
  const [hiddenByMe, setHiddenByMe] = useState(false);
  const [dismissed, setDismissed] = useState(false);
  const menuRef = useRef<HTMLDivElement>(null);
  const menuButtonRef = useRef<HTMLButtonElement>(null);
  const cardRef = useRef<HTMLElement | null>(null);
  const focusStartRef = useRef<number | null>(null);

  const interact = useCallback((action: InteractAction, extra?: Record<string, unknown>) => {
    track('feed.post_interact', {
      surface: 'feed',
      object_type: 'post',
      object_id: post.id,
      properties: { action, ...extra },
    });
  }, [post.id]);

  // Focus analytics: single IntersectionObserver per card, no per-frame work.
  // Reports feed.post_focus (bucketed) when the card hides or unmounts.
  useEffect(() => {
    const el = cardRef.current;
    if (!trackView || !el || typeof IntersectionObserver === 'undefined') return;
    const report = () => {
      if (focusStartRef.current == null) return;
      const durationMs = Date.now() - focusStartRef.current;
      focusStartRef.current = null;
      if (durationMs >= 500) {
        track('feed.post_focus', {
          surface: 'feed',
          object_type: 'post',
          object_id: post.id,
          properties: { duration_ms: durationMs, duration_bucket: bucketFocusDuration(durationMs) },
        });
      }
    };
    const obs = new IntersectionObserver((entries) => {
      if (entries[0].isIntersecting) focusStartRef.current = Date.now();
      else report();
    }, { threshold: 0.5 });
    obs.observe(el);
    return () => {
      report();
      obs.disconnect();
    };
  }, [post.id, trackView]);

  // Header view counter: record on real focus (in-view + active). The media
  // carousel records the same post id on playback — the hook dedupes per
  // session, and both paths update the shared count.
  const handleViewRecorded = useCallback((n: number) => setViewCount(n), []);
  const recordRef = useRecordPostView(post.id, { active: true, onRecorded: handleViewRecorded, communityId, disabled: !trackView });
  const setCardRefs = useCallback((node: HTMLElement | null) => {
    cardRef.current = node;
    recordRef(node as unknown as HTMLDivElement | null);
  }, [recordRef]);

  // Menu: close on outside-click / Escape.
  useEffect(() => {
    if (!menuOpen) return;
    const onDown = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        setMenuOpen(false);
        setMenuView('main');
      }
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setMenuOpen(false);
        setMenuView('main');
        menuButtonRef.current?.focus();
      }
    };
    document.addEventListener('mousedown', onDown);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('mousedown', onDown);
      document.removeEventListener('keydown', onKey);
    };
  }, [menuOpen]);

  // Move focus into the menu when it opens / switches views.
  useEffect(() => {
    if (menuOpen) menuRef.current?.querySelector<HTMLElement>('[role="menuitem"], [role="menuitemradio"]')?.focus();
  }, [menuOpen, menuView]);

  const onMenuKeyDown = (e: React.KeyboardEvent) => {
    if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp') return;
    e.preventDefault();
    const items = Array.from(
      menuRef.current?.querySelectorAll<HTMLElement>('[role="menuitem"], [role="menuitemradio"]') ?? [],
    ).filter((el) => !el.hasAttribute('disabled'));
    if (items.length === 0) return;
    const i = items.indexOf(document.activeElement as HTMLElement);
    const next = e.key === 'ArrowDown' ? (i + 1) % items.length : (i - 1 + items.length) % items.length;
    items[next]?.focus();
  };

  const closeMenu = useCallback(() => {
    setMenuOpen(false);
    setMenuView('main');
  }, []);

  const likeCount = totalReactions(reactionCounts);

  /** One-tap toggles 💪 (optimistic w/ rollback). Long-press opens the picker. */
  const togglePump = async () => {
    const prevCounts = reactionCounts;
    const prevReaction = userReaction;
    const next = nextReactionState(reactionCounts, userReaction, '💪');
    setReactionCounts(next.counts);
    setUserReaction(next.userReaction);
    interact('like');
    if (onLike) {
      onLike(engagementId);
      return;
    }
    try {
      if (next.removed) await feedApi.unreact(engagementId);
      else await feedApi.react(engagementId, '💪');
    } catch {
      setReactionCounts(prevCounts);
      setUserReaction(prevReaction);
    }
  };

  const handleReact = async (emojiStr: string) => {
    const emoji = toEmoji(emojiStr);
    setShowReactionPicker(false);
    interact('like', emoji === '💪' ? undefined : { reaction: emoji });
    // Community likes are stored in a dedicated table; always route 💪 there
    // so a post can never be both "liked" and "reacted 💪" after a refresh.
    if (emoji === '💪' && onLike) {
      const prevReaction = userReaction;
      if (prevReaction && prevReaction !== '💪' && onReact) {
        onReact(engagementId, prevReaction);
      }
      const next = nextReactionState(reactionCounts, prevReaction, '💪');
      setReactionCounts(next.counts);
      setUserReaction(next.userReaction);
      onLike(engagementId);
      return;
    }
    if (emoji === userReaction) {
      const prevCounts = reactionCounts;
      setUserReaction(null);
      setReactionCounts(prev => {
        const next = { ...prev };
        if (next[emoji] > 1) next[emoji]--;
        else delete next[emoji];
        return next;
      });
      try {
        if (onReact) {
          onReact(engagementId, emoji);
        } else {
          await feedApi.unreact(engagementId);
        }
      } catch {
        setUserReaction(emoji);
        setReactionCounts(prevCounts);
      }
      return;
    }
    const prevCounts = reactionCounts;
    const prevReaction = userReaction;
    const next = nextReactionState(reactionCounts, userReaction, emoji);
    setReactionCounts(next.counts);
    setUserReaction(next.userReaction);
    try {
      if (onReact) {
        onReact(engagementId, emoji);
      } else {
        await feedApi.react(engagementId, emoji);
      }
    } catch {
      setReactionCounts(prevCounts);
      setUserReaction(prevReaction);
    }
  };

  const startLongPress = () => {
    longPressFired.current = false;
    if (longPressTimer.current) clearTimeout(longPressTimer.current);
    longPressTimer.current = setTimeout(() => {
      longPressFired.current = true;
      setShowReactionPicker(true);
    }, 450);
  };
  const cancelLongPress = () => {
    if (longPressTimer.current) { clearTimeout(longPressTimer.current); longPressTimer.current = null; }
  };
  useEffect(() => cancelLongPress, []);

  const handleSave = async () => {
    const prev = isSaved;
    const prevCount = saveCount;
    setIsSaved(!prev);
    if (saveCount !== undefined) setSaveCount(Math.max(0, saveCount + (prev ? -1 : 1)));
    interact('save');
    if (onSave) {
      onSave(engagementId);
      return;
    }
    try {
      if (prev) await feedApi.unsave(engagementId);
      else await feedApi.save(engagementId);
    } catch {
      setIsSaved(prev);
      if (prevCount !== undefined) setSaveCount(prevCount);
    }
  };

  const handleRepost = async (e?: React.MouseEvent) => {
    e?.stopPropagation();
    // Optimistic update
    const wasReposted = isRepostedByMe;
    setIsRepostedByMe(!wasReposted);
    setRepostCount(c => wasReposted ? Math.max(0, c - 1) : c + 1);
    interact('repost');
    if (onRepost) {
      onRepost(engagementId);
      return;
    }
    try {
      const res = await feedApi.repost(post.id);
      if (res.data) {
        setRepostCount(res.data.repost_count);
        setIsRepostedByMe(res.data.action === 'reposted');
      }
    } catch {
      // Rollback on error
      setIsRepostedByMe(wasReposted);
      setRepostCount(c => wasReposted ? c + 1 : Math.max(0, c - 1));
    }
  };

  const handleDoubleClick = (e: React.MouseEvent<HTMLDivElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    setHeartPop(null);
    requestAnimationFrame(() => {
      setHeartPop({ show: true, x: e.clientX - rect.left, y: e.clientY - rect.top });
    });
    setTimeout(() => setHeartPop(null), 700);
    // Double-tap always likes with 💪 (no-op if already the active reaction).
    if (userReaction !== '💪') void handleReact('💪');
  };

  const displayPost = post;
  const displayAuthor = displayPost.author_data;

  const handleComment = () => {
    interact('comment');
    // The sheet itself lives in the parent (Feed / fullscreen / profile):
    // opening it is the focus signal. Submit tracking needs CommentSheet
    // instrumentation (follow-up — that file is outside this workstream).
    track('feed.comment_focus', {
      surface: 'feed',
      object_type: 'post',
      object_id: displayPost.id,
    });
    onComment?.(displayPost.id);
  };

  const _openProfile = (username?: string) => {
    if (!username) return;
    interact('profile_open');
    navigate(`/${username}`);
  };

  /** "Not interested": hide + swap the card for an inline undo row. The card
   *  is only removed on success — a 404 (backend still landing) keeps it. */
  const handleHide = async () => {
    closeMenu();
    if (menuBusy) return;
    setMenuBusy(true);
    try {
      await feedApi.hidePost(post.id);
      setHiddenByMe(true);
      toast('success', "Not interested — we'll show you fewer posts like this.");
    } catch (err) {
      toast('error', serverMessage(err, 'Could not hide this post.'));
    } finally {
      setMenuBusy(false);
    }
  };

  const handleUnhide = async () => {
    try {
      await feedApi.unhidePost(post.id);
      setHiddenByMe(false);
      toast('success', 'Post restored to your feed.');
    } catch (err) {
      toast('error', serverMessage(err, 'Could not restore this post.'));
    }
  };

  const handleReportSubmit = async () => {
    if (menuBusy) return;
    setMenuBusy(true);
    try {
      let targetUser = displayAuthor?.user_id;
      if (!targetUser && displayAuthor?.username) {
        try {
          const prof = await profilesApi.getProfile(displayAuthor.username);
          targetUser = prof.data?.user_id ?? displayAuthor.username;
        } catch {
          targetUser = displayAuthor.username;
        }
      }
      if (!targetUser) throw new Error('unknown author');
      await feedApi.submitReport({
        target_user: targetUser,
        reason: selectedReason,
        description: `Post ${post.id}${reportDesc.trim() ? ` — ${reportDesc.trim()}` : ''}`,
        content_url: canonicalPostUrl(post),
      });
      closeMenu();
      setReportDesc('');
      toast('success', 'Thanks — our team will review this post.');
    } catch (err) {
      toast('error', serverMessage(err, 'Could not submit your report.'));
    } finally {
      setMenuBusy(false);
    }
  };

  const handleBlock = async () => {
    const username = displayAuthor?.username;
    if (!username || menuBusy) return;
    setMenuBusy(true);
    try {
      await profilesApi.block(username);
      closeMenu();
      setDismissed(true);
      onRemove?.(post.id);
      toast('success', `Blocked @${username}.`);
    } catch (err) {
      toast('error', serverMessage(err, `Could not block @${username}.`));
    } finally {
      setMenuBusy(false);
    }
  };

  /** "Don't suggest this creator": mute + drop every card by this author. */
  const handleMute = async () => {
    const username = displayAuthor?.username;
    if (!username || menuBusy) return;
    setMenuBusy(true);
    try {
      await feedApi.muteAuthor(username);
      closeMenu();
      setDismissed(true);
      onRemoveAuthor?.(username);
      toast('success', `Muted @${username} — you'll see fewer posts from them.`);
    } catch (err) {
      // Mute endpoint may 404 while the backend lands — keep the cards.
      toast('error', serverMessage(err, `Could not mute @${username}.`));
    } finally {
      setMenuBusy(false);
    }
  };

  if (dismissed) return null;

  if (hiddenByMe) {
    return (
      <article
        id={`post-${post.id}`}
        className="flex items-center gap-2 bg-buddy-surface rounded-2xl border border-buddy-surface-raised p-4 text-sm text-buddy-text-secondary"
      >
        <EyeOff size={15} className="shrink-0" />
        <span>Post hidden. We&rsquo;ll show you fewer like this.</span>
        <button
          onClick={() => void handleUnhide()}
          className="ml-auto inline-flex items-center gap-1 text-buddy-green font-semibold hover:underline shrink-0"
        >
          <Undo2 size={13} /> Undo
        </button>
      </article>
    );
  }

  return (
    <article
      id={`post-${post.id}`}
      ref={setCardRefs}
      className={`flex gap-1 bg-buddy-surface rounded-2xl ${post.is_repost ? 'border-buddy-green/60 drop-shadow-[0_0_15px_rgba(0,200,150,0.4)]' : 'border-buddy-surface-raised hover:border-buddy-green/20'} transition-colors select-none flex-col`}
    >
      {/* Repost ribbon: shown when the viewer has reposted this post. Persistent
       * (does not auto-hide); reposts are logged properties of the post, never
       * separate rows, so this renders on the original post itself. */}
      {isRepostedByMe && (
        <div
          key="repost-ribbon"
          className="animate-in slide-in-from-top-2 fade-in duration-300 flex items-center gap-2 px-4 py-2 bg-buddy-green/10 border-l-4 border-buddy-green text-xs"
        >
          <AvatarPopStyle />
          <div className="flex items-center -space-x-2 flex-shrink-0">
            {(post.reposters || [])
              .filter((r: any) => !viewerUserId || r.user_id !== viewerUserId)
              .slice(0, 3)
              .map((reposter: any, idx: number) => (
                <Avatar key={reposter.user_id || idx} src={reposter.avatar_url} alt={reposter.display_name} size="xs" className="ring-2 ring-buddy-green/30" style={{ zIndex: 3 - idx }} verificationStatus={reposter.verification_status} />
              ))}
            {gymActor ? (
              <span
                data-testid="repost-viewer-avatar"
                title={gymActor.name}
                className="inline-flex items-center justify-center w-6 h-6 rounded-full overflow-hidden ring-2 ring-buddy-green z-4 bg-buddy-surface-raised"
              >
                {gymActor.logo_url
                  ? <img src={gymActor.logo_url} alt="" className="w-full h-full object-cover" />
                  : <Dumbbell size={12} className="text-buddy-green" />}
              </span>
            ) : (
              <span
                data-testid="repost-viewer-avatar"
                title={viewerName || 'You'}
                className="inline-flex origin-center z-4"
              >
                <Avatar src={viewerAvatar} alt={viewerName || 'You'} size="xs" className="ring-2 ring-buddy-green" />
              </span>
            )}
            {(post.reposters || []).filter((r: any) => !viewerUserId || r.user_id !== viewerUserId).length > 3 && (
              <div className="w-6 h-6 rounded-full bg-buddy-surface-raised text-[10px] font-bold flex items-center justify-center ring-2 ring-buddy-green/30">
                +{(post.reposters || []).filter((r: any) => !viewerUserId || r.user_id !== viewerUserId).length - 3}
              </div>
            )}
          </div>
          <div className="flex-1 min-w-0 flex items-center gap-1.5">
            <Repeat2 size={13} className="text-buddy-green shrink-0" />
            <span className="font-semibold text-buddy-green flex items-center gap-1 min-w-0">
              <span className="truncate">{gymActor?.name ?? 'You'} reposted</span>
              {gymActor && gymActor.is_verified && (
                <VerifiedGymBadge verified={gymActor.is_verified} tier={gymActor.tier ?? 'regular'} size="sm" className="shrink-0" />
              )}
            </span>
          </div>
        </div>
      )}

      <div className={`flex gap-1 ${handedness === 'left' ? 'flex-row-reverse' : ''}`}>
        {/* Main content — left 88% */}
        <div onDoubleClick={handleDoubleClick} className="relative flex-1 min-w-0 p-4 pt-3">
                    {/* Pinned banner */}
          {post.is_pinned && (
            <div className="flex items-center gap-1.5 text-xs text-buddy-gold font-medium mb-2">
              📌 Pinned post
            </div>
          )}

          {/* Flag / takedown warning + "See why" */}
          {(post.tombstone?.taken_down || (post.flag_ids?.length ?? 0) > 0) && (
            <div className="mb-3 rounded-xl bg-buddy-surface-raised border border-buddy-gold/50 p-3">
              <div className="flex items-start gap-2">
                <Flag size={16} className="text-buddy-gold shrink-0 mt-0.5" />
                <div className="flex-1 min-w-0">
                  {post.tombstone?.taken_down && (
                    <p className="text-xs font-medium text-buddy-gold">
                      This post was taken down by moderators
                      {post.tombstone.reason && (
                        <span className="text-buddy-text-secondary">
                          : {post.tombstone.reason.replaceAll('_', ' ')}
                        </span>
                      )}
                    </p>
                  )}
                  {!post.tombstone?.taken_down && post.flag_ids && post.flag_ids.length > 0 && (
                    <p className="text-xs font-medium text-buddy-gold">
                      This post was flagged for review
                      {post.tombstone?.note && (
                        <span className="text-buddy-text-secondary">
                          : {post.tombstone.note}
                        </span>
                      )}
                    </p>
                  )}
                  {showExplanation && flagExplanation && (
                    <p className="text-xs text-buddy-text-secondary mt-1.5">
                      {flagExplanation}
                    </p>
                  )}
                </div>
                <button
                  onClick={handleSeeWhy}
                  disabled={explanationLoading}
                  className="text-xs font-medium text-buddy-green hover:text-buddy-green/80 disabled:opacity-50 disabled:cursor-not-allowed shrink-0"
                >
                  {explanationLoading ? 'Loading…' : showExplanation ? 'Hide' : 'See why'}
                </button>
              </div>
            </div>
          )}

          {/* Header */}
          <div className="flex items-start gap-2">
            <div className="flex-1 min-w-0">
              <AuthorChip author={displayAuthor} gymData={displayPost.gym_data} />
              <div className="flex items-center gap-1.5 mt-1 ml-[52px] flex-wrap">
                {displayPost.id.startsWith('client:') && (
                  <Clock size={11} className="text-buddy-text-secondary" aria-label="Waiting to publish" />
                )}
                <span className="text-xs text-buddy-text-secondary leading-tight">
                  {formatPostDate(displayPost.created_at)}
                </span>
                {(displayPost as any).gym_tag_name && (
                  <span className="inline-flex items-center gap-1 text-[10px] bg-buddy-green/10 text-buddy-green px-2 py-0.5 rounded-full">
                    <Dumbbell size={9} /> {(displayPost as any).gym_tag_name}
                  </span>
                )}
                {displayPost.location_label && (
                  <span className="inline-flex items-center gap-0.5 text-[10px] text-buddy-text-secondary">
                    <MapPin size={9} /> {displayPost.location_label}
                  </span>
                )}
              </div>
            </div>
            <div className="flex items-center gap-0.5 flex-shrink-0">
              <span
                data-testid="header-views"
                title={`${viewCount} views`}
                aria-label={`${viewCount} views`}
                className="inline-flex items-center gap-1 text-[11px] font-medium tabular-nums text-buddy-text-secondary px-1"
              >
                <Eye size={13} aria-hidden /> {formatCount(viewCount)}
              </span>
              {headerAction}
              <div className="relative" ref={menuRef}>
                <button
                  ref={menuButtonRef}
                  onClick={() => { setMenuView('main'); setMenuOpen((o) => !o); }}
                  className="p-1 rounded-lg hover:bg-buddy-surface-raised text-buddy-text-secondary flex-shrink-0"
                  aria-label="More options"
                  aria-haspopup="menu"
                  aria-expanded={menuOpen}
                >
                  <MoreHorizontal size={16} />
                </button>
                {menuOpen && (
                  <div
                    role="menu"
                    aria-label="Post options"
                    onKeyDown={onMenuKeyDown}
                    className="absolute right-0 top-full mt-1 z-30 w-64 rounded-xl border border-buddy-surface-raised bg-buddy-surface shadow-xl overflow-hidden"
                  >
                    {menuView === 'main' && (
                      <>
                        <button
                          role="menuitem"
                          onClick={() => { closeMenu(); interact('like'); void togglePump(); }}
                          className="flex w-full items-center gap-2.5 px-3.5 py-2.5 text-left text-sm text-buddy-text-primary hover:bg-buddy-surface-raised focus:bg-buddy-surface-raised focus:outline-none"
                        >
                          <Heart size={15} className="shrink-0 text-buddy-text-secondary" />
                          {userReaction ? 'Unlike' : 'Like'}
                        </button>
                        <button
                          role="menuitem"
                          onClick={() => void handleHide()}
                          disabled={menuBusy}
                          className="flex w-full items-center gap-2.5 px-3.5 py-2.5 text-left text-sm text-buddy-text-primary hover:bg-buddy-surface-raised focus:bg-buddy-surface-raised focus:outline-none disabled:opacity-50"
                        >
                          <EyeOff size={15} className="shrink-0 text-buddy-text-secondary" />
                          Not interested
                        </button>
                        <button
                          role="menuitem"
                          onClick={() => setMenuView('report')}
                          className="flex w-full items-center gap-2.5 px-3.5 py-2.5 text-left text-sm text-buddy-text-primary hover:bg-buddy-surface-raised focus:bg-buddy-surface-raised focus:outline-none"
                        >
                          <Flag size={15} className="shrink-0 text-buddy-text-secondary" />
                          Report
                        </button>
                        <button
                          role="menuitem"
                          onClick={() => setMenuView('block')}
                          className="flex w-full items-center gap-2.5 px-3.5 py-2.5 text-left text-sm text-buddy-text-primary hover:bg-buddy-surface-raised focus:bg-buddy-surface-raised focus:outline-none"
                        >
                          <Ban size={15} className="shrink-0 text-buddy-text-secondary" />
                          Block @{displayAuthor?.username}
                        </button>
                        <button
                          role="menuitem"
                          onClick={() => void handleMute()}
                          disabled={menuBusy}
                          className="flex w-full items-center gap-2.5 px-3.5 py-2.5 text-left text-sm text-buddy-text-primary hover:bg-buddy-surface-raised focus:bg-buddy-surface-raised focus:outline-none disabled:opacity-50"
                        >
                          <VolumeX size={15} className="shrink-0 text-buddy-text-secondary" />
                          Don&rsquo;t suggest this creator
                        </button>
                      </>
                    )}
                    {menuView === 'report' && (
                      <div className="p-3">
                        <p id={`report-heading-${post.id}`} className="text-sm font-semibold text-buddy-text-primary mb-2">
                          Why are you reporting this?
                        </p>
                        <div role="radiogroup" aria-labelledby={`report-heading-${post.id}`} className="max-h-44 overflow-y-auto space-y-0.5 mb-2">
                          {REPORT_REASONS.map((r) => (
                            <button
                              key={r.value}
                              role="menuitemradio"
                              aria-checked={selectedReason === r.value}
                              onClick={() => setSelectedReason(r.value)}
                              className={`flex w-full items-center gap-2 px-2.5 py-1.5 rounded-lg text-left text-[13px] focus:outline-none ${
                                selectedReason === r.value
                                  ? 'bg-buddy-green/10 text-buddy-green font-medium'
                                  : 'text-buddy-text-primary hover:bg-buddy-surface-raised focus:bg-buddy-surface-raised'
                              }`}
                            >
                              <span aria-hidden className={`w-3.5 h-3.5 rounded-full border flex items-center justify-center shrink-0 ${selectedReason === r.value ? 'border-buddy-green' : 'border-buddy-text-secondary'}`}>
                                {selectedReason === r.value && <span className="w-1.5 h-1.5 rounded-full bg-buddy-green" />}
                              </span>
                              {r.label}
                            </button>
                          ))}
                        </div>
                        <textarea
                          value={reportDesc}
                          onChange={(e) => setReportDesc(e.target.value)}
                          placeholder="Details (optional)"
                          rows={2}
                          aria-label="Report details"
                          className="w-full bg-buddy-surface-raised rounded-lg px-3 py-2 text-[13px] text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-1 focus:ring-buddy-green/40 resize-none"
                        />
                        <div className="flex gap-2 mt-2">
                          <button
                            onClick={() => setMenuView('main')}
                            className="flex-1 py-2 rounded-lg text-[13px] font-medium text-buddy-text-secondary hover:bg-buddy-surface-raised transition-colors"
                          >
                            Back
                          </button>
                          <button
                            onClick={() => void handleReportSubmit()}
                            disabled={menuBusy}
                            className="flex-1 py-2 rounded-lg text-[13px] font-bold bg-buddy-green text-[#04241A] hover:bg-buddy-green/90 transition-colors disabled:opacity-50"
                          >
                            {menuBusy ? 'Sending…' : 'Submit report'}
                          </button>
                        </div>
                      </div>
                    )}
                    {menuView === 'block' && (
                      <div className="p-4">
                        <p className="text-sm font-semibold text-buddy-text-primary">
                          Block @{displayAuthor?.username}?
                        </p>
                        <p className="text-xs text-buddy-text-secondary mt-1">
                          You won&rsquo;t see their posts or messages anymore.
                        </p>
                        <div className="flex gap-2 mt-3">
                          <button
                            onClick={() => setMenuView('main')}
                            className="flex-1 py-2 rounded-lg text-[13px] font-medium text-buddy-text-secondary hover:bg-buddy-surface-raised transition-colors"
                          >
                            Cancel
                          </button>
                          <button
                            onClick={() => void handleBlock()}
                            disabled={menuBusy}
                            className="flex-1 py-2 rounded-lg text-[13px] font-bold bg-buddy-red text-white hover:opacity-90 transition-opacity disabled:opacity-50"
                          >
                            {menuBusy ? 'Blocking…' : 'Block'}
                          </button>
                        </div>
                      </div>
                    )}
                  </div>
                )}
              </div>
            </div>
          </div>

          {/* Body — masked client-side when the profanity filter is on */}
          {displayPost.body && (
            <p className="mt-2 text-sm text-buddy-text-primary whitespace-pre-wrap">
              <HashtagText text={isProfanityFilterEnabled() ? maskProfanity(displayPost.body) : displayPost.body} />
            </p>
          )}

          {/* Rich content */}
          {(displayPost.post_type === 'workout_log' || displayPost.post_type === 'countdown') && displayPost.workout_log_data && <WorkoutLogCard data={displayPost.workout_log_data as Record<string, unknown>} />}
          {displayPost.post_type === 'poll' && (displayPost as any).poll && <PollCard poll={(displayPost as any).poll} postId={displayPost.id} />}

          {/* Media — X/IG-style gate. Moderation state lives on the wrapper
              post (reposts are moderated on creation); media comes from the
              original when this is a repost. */}
          <MediaGallery
            post={displayPost}
            blurred={isSensitive(post)}
            kind={sensitiveKind(post)}
            postId={displayPost.id}
            onViewRecorded={handleViewRecorded}
            onInteract={(a) => interact(a)}
          />

          {/* Map */}
          {displayPost.location_lat != null && displayPost.location_lng != null && (
            <PostMap lat={displayPost.location_lat} lng={displayPost.location_lng} label={displayPost.location_label} />
          )}

          {footerSlot}

          {/* Heart pop overlay */}
          {heartPop?.show && (
            <span
              className="absolute pointer-events-none text-3xl select-none animate-heart-pop"
              style={{ left: heartPop.x, top: heartPop.y }}
            >
              💪
            </span>
          )}
        </div>

        {/* Side action bar — right column */}
        <div
          onClick={e => e.stopPropagation()}
          className={`flex flex-col items-center justify-center gap-0.5 py-4 border-buddy-surface min-w-[52px] ${
            handedness === 'left' ? 'pl-2 border-r' : 'pr-2 border-l'
          }`}
        >
          {/* Like — one-tap toggles 💪, long-press opens other reactions */}
          <div
            className="relative flex flex-col items-center"
            onPointerDown={startLongPress}
            onPointerUp={cancelLongPress}
            onPointerLeave={cancelLongPress}
          >
            <RailAction
              label={userReaction ? `Liked with ${userReaction}` : 'Like with flexed biceps'}
              title="Tap to 💪 · long-press for more reactions"
              count={likeCount}
              active={!!userReaction}
              testId="rail-like"
              onClick={() => {
                // A completed long-press already opened the picker; skip the tap.
                if (longPressFired.current) { longPressFired.current = false; return; }
                void togglePump();
              }}
              onContextMenu={(e) => { e.preventDefault(); setShowReactionPicker(true); }}
              icon={<Heart size={RAIL_ICON_SIZE} className={userReaction ? 'fill-current' : undefined} />}
            />

            {/* Reaction picker popup */}
            {showReactionPicker && (
              <>
                <div className="fixed inset-0 z-10" onClick={() => setShowReactionPicker(false)} />
                <div className="absolute right-full top-0 mr-2 z-20 shadow-2xl max-h-[80vh] overflow-y-auto">
                  <EmojiPicker
                    theme={Theme.DARK}
                    emojiStyle={EmojiStyle.APPLE}
                    onEmojiClick={(emojiData) => void handleReact(emojiData.emoji)}
                    lazyLoadEmojis
                    searchDisabled
                    skinTonesDisabled
                    width={320}
                    height={350}
                  />
                </div>
              </>
            )}
          </div>

          {/* Comment */}
          <RailAction
            label="Comments"
            icon={<MessageCircle size={RAIL_ICON_SIZE} />}
            count={displayPost.comment_count || 0}
            testId="rail-comment"
            onClick={() => handleComment()}
          />

          {/* Repost */}
          <div title={isRepostedByMe ? 'Tap to undo repost' : 'Repost'}>
            <RailAction
              label={isRepostedByMe ? 'Undo repost' : 'Repost'}
              icon={<Repeat2 size={RAIL_ICON_SIZE} />}
              count={repostCount}
              active={isRepostedByMe}
              activeClassName="text-buddy-electric"
              testId="rail-repost"
              onClick={handleRepost}
            />
          </div>

          {/* Save */}
          <RailAction
            label={isSaved ? 'Unsave' : 'Save'}
            icon={isSaved ? <BookmarkCheck size={RAIL_ICON_SIZE} /> : <Bookmark size={RAIL_ICON_SIZE} />}
            count={saveCount}
            active={isSaved}
            testId="rail-save"
            onClick={() => void handleSave()}
          />

          {/* Share */}
          <RailAction
            label="Share"
            icon={<Share2 size={RAIL_ICON_SIZE} />}
            count={shareCount}
            testId="rail-share"
            onClick={(e) => {
              const r = (e.currentTarget as HTMLElement).getBoundingClientRect();
              setShareAnchor({ top: r.top, left: r.left, bottom: r.bottom });
              setShowShareSheet(true);
              interact('share');
            }}
          />

        </div>
      </div>

      {showShareSheet && (
        <PostShareSheet
          post={post}
          isOpen={showShareSheet}
          communityId={communityId}
          onClose={() => { setShowShareSheet(false); setShareAnchor(null); }}
          isSaved={isSaved}
          onToggleSave={() => void handleSave()}
          isReposted={isRepostedByMe}
          onRepost={() => void handleRepost()}
          onShared={setShareCount}
          anchorRect={shareAnchor}
        />
      )}
    </article>
  );
}
