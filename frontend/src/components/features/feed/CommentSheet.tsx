import { useState, useEffect, useCallback, useRef } from 'react';
import { X, Send, Heart, Flag, MoreHorizontal, UserPlus, MessageCircle, Smile, Image as ImageIcon, Video as VideoIcon, Link2, Mic, Square } from 'lucide-react';
import EmojiPicker, { Theme, EmojiStyle } from 'emoji-picker-react';
import { Button } from '@/components/ui/Button';
import { Avatar } from '@/components/ui/Avatar';
import { VerifiedGymBadge } from '@/components/gym/VerifiedGymBadge';
import { RichText } from '@/components/ui/RichText';
import { feedApi } from '@/api';
import {
  messagingApi, buildFeedCommentPayload, threadRootId, COMMENT_REPORT_REASONS,
  type CommentReportReason,
} from '@/api/messaging';
import { useToast } from '@/components/ui/Toast';
import { gymFeedApi } from '@/api/gyms';
import { profilesApi } from '@/api/profiles';
import { track } from '@/lib/analytics';
import { isProfanityFilterEnabled, maskProfanity } from '@/lib/profanity';
import { useVoiceRecorder } from '@/hooks/useVoiceRecorder';
import { CustomAudioPlayer } from '@/components/chat/CustomAudioPlayer';
import { useAuthStore } from '@/store/authStore';
import { formatPostDate } from '@/utils/formatDate';
import type { GifSearchResult } from '@/api/feed';
import type { Comment } from '@/types';

type CommentMediaState = {
  type: 'image' | 'video' | 'gif' | 'sticker' | 'voice';
  url: string;
  stickerPack?: string;
};

const commentErrorMessage = (err: any, fallback: string) =>
  err?.response?.data?.message || err?.response?.data?.detail || err?.message || fallback;

function payloadForMedia(media: CommentMediaState | null | undefined) {
  if (!media) return {};
  return {
    media_type: media.type,
    media_url:
      media.type === 'sticker'
        ? media.stickerPack === 'video'
          ? media.url
          : ''
        : media.url,
    sticker_pack: media.type === 'sticker' ? media.stickerPack ?? 'emoji' : '',
  };
}

interface CommentSheetProps {
  postId: string;
  isOpen: boolean;
  onClose: () => void;
  communityId?: string;
  /** When set, this sheet acts as the given gym (comments post as the gym). */
  gymSlug?: string;
  gymName?: string;
}

const LIKE_REACTION = '❤️';

const likeCount = (comment: Comment) => comment.reaction_counts?.[LIKE_REACTION] || 0;

export function CommentSheet({ postId, communityId, isOpen, onClose, gymSlug, gymName }: CommentSheetProps) {
  const [comments, setComments] = useState<Comment[]>([]);
  const [body, setBody] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [sort, setSort] = useState<'newest' | 'oldest' | 'top'>('newest');
  const [moreOptionsOpen, setMoreOptionsOpen] = useState<string | null>(null);
  const [replyingTo, setReplyingTo] = useState<string | null>(null);
  const [replyBody, setReplyBody] = useState('');
  const [replyMedia, setReplyMedia] = useState<CommentMediaState | null>(null);
  const [topMedia, setTopMedia] = useState<CommentMediaState | null>(null);
  const [uploadingMedia, setUploadingMedia] = useState(false);
  const [uploadingTopMedia, setUploadingTopMedia] = useState(false);
  const [stickerPickerOpen, setStickerPickerOpen] = useState(false);
  const [commentError, setCommentError] = useState<string | null>(null);
  const [emojiPickerTarget, setEmojiPickerTarget] = useState<'top' | 'reply' | null>(null);
  const [gifPanelTarget, setGifPanelTarget] = useState<'top' | 'reply' | null>(null);
  const [gifQuery, setGifQuery] = useState('');
  const [gifResults, setGifResults] = useState<GifSearchResult[]>([]);
  const [gifConfigured, setGifConfigured] = useState<boolean | null>(null);
  const [gifLoading, setGifLoading] = useState(false);
  const [likedComments, setLikedComments] = useState<Set<string>>(new Set());
  const [reportFor, setReportFor] = useState<string | null>(null);
  // List load state: the sheet used to render "No comments yet" while the
  // first fetch was still in flight, and offered no retry when it failed.
  const [commentsLoading, setCommentsLoading] = useState(false);
  const [listError, setListError] = useState<string | null>(null);
  // Thread replies, keyed by thread-root comment id.
  const [repliesByRoot, setRepliesByRoot] = useState<Record<string, Comment[]>>({});
  const [repliesStatus, setRepliesStatus] = useState<Record<string, 'loading' | 'error' | 'ready'>>({});
  const [expandedThreads, setExpandedThreads] = useState<Set<string>>(new Set());
  const { toast } = useToast();
  const replyFileRef = useRef<HTMLInputElement>(null);
  const replyFileType = useRef<'image' | 'video' | 'gif'>('image');
  const topFileRef = useRef<HTMLInputElement>(null);
  const topFileType = useRef<'image' | 'video' | 'gif'>('image');
  const stickerVideoRef = useRef<HTMLInputElement>(null);
  const scrollRef = useRef<HTMLDivElement>(null);
  const profile = useAuthStore((s) => s.profile);
  const currentUser = useAuthStore((s) => s.user);
  const topVoice = useVoiceRecorder();
  const replyVoice = useVoiceRecorder();

  const fetchComments = useCallback(async () => {
    setCommentsLoading(true);
    setListError(null);
    try {
      let rows: Comment[] = [];
      if (gymSlug && communityId) {
        // Gym identity — comments are listed through the gym endpoint so the
        // acting member's staffed-gym likes are reflected in user_reaction.
        rows = ((await gymFeedApi.listCommunityComments(gymSlug, communityId, postId)) ??
          []) as unknown as Comment[];
      } else if (communityId) {
        rows = (await messagingApi.getPostComments(communityId, postId)) as unknown as Comment[];
      } else {
        const res = await feedApi.getComments(postId);
        rows = res.data || [];
      }
      setComments(rows);
      setLikedComments(new Set(rows.filter((c) => c.user_reaction).map((c) => c.id)));
    } catch {
      setListError('Could not load comments.');
    } finally {
      setCommentsLoading(false);
    }
  }, [communityId, gymSlug, postId]);

  useEffect(() => {
    if (!isOpen) return;
    fetchComments();
  }, [isOpen, postId, communityId, fetchComments]);

  // ── Thread replies ─────────────────────────────────────────────────────
  // Community/gym-community listings already return replies inline (flat,
  // with their reply target), so those threads are grouped locally. The feed
  // lists only top-level rows and needs the replies endpoint.
  const threadsAreInline = Boolean(communityId);

  const threadParentId = (c: Comment): string | null =>
    c.parent_id ??
    ((c as Comment & { reply_to_id?: string | null }).reply_to_id ?? null);

  const loadReplies = useCallback(
    async (rootId: string) => {
      if (threadsAreInline) {
        setRepliesStatus((prev) => ({ ...prev, [rootId]: 'ready' }));
        return;
      }
      setRepliesStatus((prev) => ({ ...prev, [rootId]: 'loading' }));
      try {
        const rows = await feedApi.getCommentReplies(postId, rootId);
        setRepliesByRoot((prev) => ({ ...prev, [rootId]: rows || [] }));
        setRepliesStatus((prev) => ({ ...prev, [rootId]: 'ready' }));
      } catch {
        setRepliesStatus((prev) => ({ ...prev, [rootId]: 'error' }));
      }
    },
    [postId, threadsAreInline],
  );

  const toggleThread = (rootId: string) => {
    const opening = !expandedThreads.has(rootId);
    setExpandedThreads((prev) => {
      const next = new Set(prev);
      if (opening) next.add(rootId);
      else next.delete(rootId);
      return next;
    });
    if (opening && repliesStatus[rootId] !== 'ready') void loadReplies(rootId);
  };

  const repliesFor = (rootId: string): Comment[] => {
    const remote = repliesByRoot[rootId] ?? [];
    const inline = comments.filter((c) => threadParentId(c) === rootId);
    return [...remote, ...inline.filter((r) => !remote.some((s) => s.id === r.id))];
  };

  /// Compact row for a reply inside an expanded thread.
  const renderReplyRow = (r: Comment, rootId: string) => (
    <div key={r.id} className="flex gap-2 relative">
      <Avatar src={r.author_data?.avatar_url} alt={r.author_data?.display_name || 'User'} size="sm" verificationStatus={r.author_data?.verification_status} />
      <div className="flex-1 min-w-0">
        <p className="text-sm">
          <span className="font-medium">{r.author_data?.display_name}</span>
          <span className="text-buddy-text-secondary text-xs ml-1">@{r.author_data?.username}</span>
        </p>
        <p className={`text-sm mt-0.5 cursor-pointer select-text ${r.media_type === 'sticker' ? 'text-2xl leading-tight' : ''}`}
          onDoubleClick={() => toggleCommentLike(r.id)}
        >
          <RichText text={isProfanityFilterEnabled() ? maskProfanity(r.body) : r.body} />
        </p>
        {r.media_url && r.media_type === 'voice' && (
          <div className="mt-2 max-w-xs">
            <CustomAudioPlayer src={r.media_url} isMine={Boolean(profile?.user_id && r.author_id === profile.user_id)} />
          </div>
        )}
        {r.media_url && r.media_type === 'video' && (
          <video src={r.media_url} controls className="mt-2 max-h-60 w-full rounded-lg bg-black" />
        )}
        {r.media_url && r.media_type !== 'video' && r.media_type !== 'voice' && (
          <img src={r.media_url} alt={r.media_type === 'gif' ? 'GIF' : r.media_type === 'sticker' ? 'Sticker' : 'Comment attachment'}
            className="mt-2 max-h-60 rounded-lg object-cover" loading="lazy" />
        )}
        <div className="flex items-center gap-3 mt-1">
          <span className="text-xs text-buddy-text-secondary">{formatPostDate(r.created_at)}</span>
          <button
            onClick={(e) => toggleCommentLike(r.id, e)}
            className={`flex items-center gap-1 text-xs transition-colors ${
              likedComments.has(r.id) ? 'text-buddy-electric' : 'text-buddy-text-secondary hover:text-buddy-electric'
            }`}
            title={likedComments.has(r.id) ? 'Unlike' : 'Like'}
          >
            <Heart size={12} className={`${likedComments.has(r.id) ? 'fill-buddy-electric' : ''}`} />
            <span className="ml-0.5">{likeCount(r)}</span>
          </button>
          <button
            onClick={() => setReplyingTo(rootId)}
            className="text-xs text-buddy-text-secondary hover:text-buddy-text-primary"
          >
            Reply
          </button>
        </div>
      </div>
    </div>
  );

  // Apply a patch to one comment wherever it lives — the top-level list or
  // any loaded reply thread — so likes on a reply render immediately.
  const patchCommentRow = (id: string, patch: (c: Comment) => Comment) => {
    setComments((prev) => prev.map((c) => (c.id === id ? patch(c) : c)));
    setRepliesByRoot((prev) => {
      let changed = false;
      const next: Record<string, Comment[]> = {};
      for (const [key, list] of Object.entries(prev)) {
        const mapped = list.map((c) => (c.id === id ? patch(c) : c));
        if (mapped.some((c, i) => c !== list[i])) changed = true;
        next[key] = mapped;
      }
      return changed ? next : prev;
    });
  };

  // Lock background scroll while the sheet is open
  useEffect(() => {
    if (!isOpen) return;
    const prev = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      document.body.style.overflow = prev;
    };
  }, [isOpen]);

  const makeOptimisticComment = (
    text: string,
    parentId: string | null,
    media: CommentMediaState | null,
    tempId: string,
  ): Comment => {
    const payload = payloadForMedia(media);
    return {
      id: tempId,
      post_id: postId,
      author_data: {
        user_id: profile?.user_id ?? currentUser?.id ?? '',
        username: profile?.username ?? '',
        display_name: profile?.display_name ?? 'You',
        avatar_url: profile?.avatar_url ?? '',
      },
      author_id: profile?.user_id ?? currentUser?.id ?? '',
      body: text || (media?.type === 'sticker' && !media.stickerPack ? media.url : ''),
      parent_id: parentId,
      is_anonymous: false,
      reply_count: 0,
      reaction_counts: {},
      user_reaction: null,
      created_at: new Date().toISOString(),
      media_type: (payload as { media_type?: string }).media_type,
      media_url: (payload as { media_url?: string }).media_url ?? null,
      sticker_pack: (payload as { sticker_pack?: string }).sticker_pack ?? null,
    };
  };

  const handleSubmit = async (override?: { body?: string; media?: CommentMediaState | null }) => {
    const text = override?.body ?? body.trim();
    const media: CommentMediaState | null = override && 'media' in override ? override.media ?? null : topMedia;
    if (!text && !media) return;
    if (uploadingTopMedia && !override) return;
    setIsLoading(true);
    setCommentError(null);
    const tempId = `temp-${Date.now()}`;
    const optimistic = makeOptimisticComment(text, null, media, tempId);
    setComments((prev) => [optimistic, ...prev]);
    setBody('');
    setTopMedia(null);
    try {
      let newComment: Comment | null = null;
      const payload = payloadForMedia(media);
      if (gymSlug && communityId) {
        // Gym identity on a community post — the row is recorded as the gym.
        newComment = await gymFeedApi.commentCommunityPost(gymSlug, communityId, postId, text).then((c) => c as unknown as Comment);
      } else if (communityId) {
        const res = await messagingApi.addPostComment(communityId, postId, text, undefined, media ? payload : undefined);
        // messagingApi already unwraps the envelope; map it to the comment shape.
        newComment = res as unknown as Comment;
      } else if (gymSlug) {
        // Gym identity — the row is recorded as the gym (with the acting
        // staff member kept as the audit trail).
        newComment = await gymFeedApi.comment(gymSlug, { post_id: postId, body: text }).then((c) => c as unknown as Comment);
      } else {
        // Only the fields this submission needs: media-only omits `body`,
        // text-only omits every media field (never the all-fields shape).
        const res = await feedApi.comment(
          postId,
          buildFeedCommentPayload({ body: text, media: media ? payload : undefined }) as unknown as Parameters<typeof feedApi.comment>[1],
        );
        newComment = ((res as unknown as { data?: Comment })?.data ?? (res as unknown as Comment)) as Comment;
      }
      if (newComment && (newComment as Comment).id) {
        const saved = newComment as Comment;
        setComments((prev) => prev.map((c) => (c.id === tempId ? saved : c)));
      }
      setGifPanelTarget(null);
      track('feed.comment_submit', { surface: 'feed', object_type: 'post', object_id: postId });
    } catch (err: any) {
      setComments((prev) => prev.filter((c) => c.id !== tempId));
      setBody(text);
      setTopMedia(media);
      setCommentError(commentErrorMessage(err, 'Could not post your comment. Your text is still here — try again.'));
    } finally { setIsLoading(false); }
  };

  const handleReplySubmit = async (
    commentId: string,
    override?: { body?: string; media?: CommentMediaState | null },
  ) => {
    const media: CommentMediaState | null =
      override && 'media' in override ? override.media ?? null : replyMedia;
    const userText = override?.body ?? replyBody.trim();
    const text = userText || (media?.type === 'sticker' && !media.stickerPack ? media.url : '');
    if ((!userText && !media) || (uploadingMedia && !override)) return;
    const payload = payloadForMedia(media);
    const mediaArg = media ? payload : undefined;
    // Flatten reply-to-reply to the thread root: media/text replies attach
    // to the root comment, whether the user tapped the root or a reply.
    const tapped = comments.find((c) => c.id === commentId) ?? null;
    const rootId = threadRootId(tapped) || commentId;
    const tempId = `temp-${Date.now()}`;
    const optimistic = makeOptimisticComment(text, rootId, media, tempId);
    const showsInline = Boolean(communityId);
    setCommentError(null);
    setComments((prev) => {
      const updated = prev.map((c) => (c.id === rootId ? { ...c, reply_count: (c.reply_count || 0) + 1 } : c));
      // The community endpoint returns replies inline, so show the new
      // reply immediately. Feed comments only list top-level rows — there
      // the optimistic reply is parked in the thread replies state.
      return showsInline ? [optimistic, ...updated] : updated;
    });
    if (!showsInline) {
      // Park the optimistic reply in the thread's replies and open the
      // thread so the row appears without waiting for the fetch.
      setRepliesByRoot((prev) => ({ ...prev, [rootId]: [optimistic, ...(prev[rootId] ?? [])] }));
      setRepliesStatus((prev) => ({ ...prev, [rootId]: 'ready' }));
      setExpandedThreads((prev) => new Set(prev).add(rootId));
    }
    setReplyBody('');
    setReplyMedia(null);
    setReplyingTo(null);
    setGifPanelTarget(null);
    try {
      let newComment: Comment | null = null;
      if (gymSlug && communityId) {
        // Gym identity on a community post — replies are text-only.
        newComment = await gymFeedApi.commentCommunityPost(gymSlug, communityId, postId, text, rootId).then((c) => c as unknown as Comment);
      } else if (communityId) {
        const res = await messagingApi.addPostComment(communityId, postId, text, rootId, mediaArg);
        newComment = res as unknown as Comment;
      } else if (gymSlug) {
        newComment = await gymFeedApi.comment(gymSlug, { post_id: postId, body: text, parent_id: rootId }).then((c) => c as unknown as Comment);
      } else {
        // Media replies must carry parent_id = thread root; text-only and
        // media-only are both valid — builder omits the unneeded fields.
        const res = await feedApi.comment(postId, buildFeedCommentPayload({
          target: tapped ?? { id: commentId },
          // `text` carries the sticker-emoji body for emoji stickers; plain
          // media-only replies pass '' here and the builder omits `body`.
          body: text,
          media: mediaArg,
        }) as unknown as Parameters<typeof feedApi.comment>[1]);
        newComment = ((res as unknown as { data?: Comment })?.data ?? (res as unknown as Comment)) as Comment;
      }
      if (newComment && (newComment as Comment).id) {
        const saved = newComment as Comment;
        if (showsInline) {
          setComments((prev) => prev.map((c) => (c.id === tempId ? saved : c)));
        } else {
          setRepliesByRoot((prev) => ({
            ...prev,
            [rootId]: (prev[rootId] ?? []).map((c) => (c.id === tempId ? saved : c)),
          }));
        }
      }
    } catch (err: any) {
      // Roll back the optimistic reply/count and restore the draft.
      setComments((prev) => {
        const withoutTemp = showsInline ? prev.filter((c) => c.id !== tempId) : prev;
        return withoutTemp.map((c) =>
          c.id === rootId ? { ...c, reply_count: Math.max(0, (c.reply_count || 1) - 1) } : c,
        );
      });
      if (!showsInline) {
        setRepliesByRoot((prev) => ({
          ...prev,
          [rootId]: (prev[rootId] ?? []).filter((c) => c.id !== tempId),
        }));
      }
      setReplyBody(userText);
      setReplyMedia(media);
      setReplyingTo(commentId);
      setCommentError(commentErrorMessage(err, 'Could not post your reply. Your text is still here — try again.'));
    }
  };

  const openReplyFilePicker = (type: 'image' | 'video' | 'gif') => {
    replyFileType.current = type;
    replyFileRef.current?.click();
  };

  const handleReplyFile = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    setUploadingMedia(true);
    setCommentError(null);
    try {
      const res = await feedApi.uploadCommentMedia(file);
      setReplyMedia({ type: replyFileType.current, url: res.url });
    } catch (err: any) {
      setCommentError(commentErrorMessage(err, 'Could not upload that file.'));
    } finally {
      setUploadingMedia(false);
    }
  };

  const openTopFilePicker = (type: 'image' | 'video' | 'gif') => {
    topFileType.current = type;
    topFileRef.current?.click();
  };

  const handleTopFile = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    setUploadingTopMedia(true);
    setCommentError(null);
    try {
      const res = await feedApi.uploadCommentMedia(file);
      setTopMedia({ type: topFileType.current, url: res.url });
    } catch (err: any) {
      setCommentError(commentErrorMessage(err, 'Could not upload that file.'));
    } finally {
      setUploadingTopMedia(false);
    }
  };

  // ── Voice notes ────────────────────────────────────────────────────────
  const attachVoiceNote = async (target: 'top' | 'reply') => {
    const voice = target === 'top' ? topVoice : replyVoice;
    if (!voice.audioBlob) return;
    const setUploading = target === 'top' ? setUploadingTopMedia : setUploadingMedia;
    setUploading(true);
    setCommentError(null);
    try {
      const file = new File([voice.audioBlob], `voice-${Date.now()}.webm`, {
        type: voice.audioBlob.type || 'audio/webm',
      });
      const res = await feedApi.uploadCommentMedia(file);
      const media: CommentMediaState = { type: 'voice', url: res.url };
      if (target === 'top') setTopMedia(media);
      else setReplyMedia(media);
      voice.reset();
    } catch (err: any) {
      setCommentError(commentErrorMessage(err, 'Could not upload your voice note.'));
    } finally {
      setUploading(false);
    }
  };

  const toggleVoiceRecording = async (target: 'top' | 'reply') => {
    const voice = target === 'top' ? topVoice : replyVoice;
    setCommentError(null);
    if (voice.state === 'recording') {
      voice.stop();
      return;
    }
    if (voice.state === 'done') {
      await attachVoiceNote(target);
      return;
    }
    await voice.start();
  };

  // ── GIF search ─────────────────────────────────────────────────────────
  const toggleGifPanel = (target: 'top' | 'reply') => {
    setEmojiPickerTarget(null);
    const opening = gifPanelTarget !== target;
    setGifPanelTarget((prev) => (prev === target ? null : target));
    setGifResults([]);
    setGifConfigured(null);
    setCommentError(null);
    if (opening) {
      // Probe configuration up front (empty query returns the flag).
      void feedApi.gifSearch('')
        .then((res) => setGifConfigured(res.configured))
        .catch(() => setGifConfigured(false));
    }
  };

  const searchGifs = async (e?: React.FormEvent) => {
    e?.preventDefault();
    setGifLoading(true);
    setCommentError(null);
    try {
      const res = await feedApi.gifSearch(gifQuery.trim());
      setGifConfigured(res.configured);
      setGifResults(res.configured ? res.results || [] : []);
    } catch (err: any) {
      setGifConfigured(false);
      setGifResults([]);
      setCommentError(commentErrorMessage(err, 'GIF search failed — you can upload a GIF instead.'));
    } finally {
      setGifLoading(false);
    }
  };

  const postGif = async (gif: GifSearchResult) => {
    const media: CommentMediaState = { type: 'gif', url: gif.gif_url };
    if (gifPanelTarget === 'reply' && replyingTo) {
      await handleReplySubmit(replyingTo, { media });
    } else {
      await handleSubmit({ media });
    }
  };

  // ── Sticker from video (reply media bar) ───────────────────────────────
  const handleStickerVideoFile = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    const parentId = replyingTo;
    if (!parentId) return;
    setUploadingMedia(true);
    setCommentError(null);
    try {
      const res = await feedApi.stickerFromVideo(file);
      if (!res.media_url) throw new Error('No sticker media was returned.');
      await handleReplySubmit(parentId, {
        media: { type: 'sticker', url: res.media_url, stickerPack: 'video' },
      });
    } catch (err: any) {
      const status = err?.response?.status;
      setCommentError(
        status === 503
          ? 'Video stickers are unavailable right now. Try uploading a video instead.'
          : commentErrorMessage(err, 'Could not turn that video into a sticker.'),
      );
    } finally {
      setUploadingMedia(false);
    }
  };

  const STICKER_EMOJIS = ['💪', '🔥', '❤️', '👏', '😂', '🤝', '🏋️', '🥇'];

  const toggleCommentLike = async (commentId: string, e?: React.MouseEvent) => {
    e?.stopPropagation();
    const wasLiked = likedComments.has(commentId);
    setLikedComments((prev) => {
      const next = new Set(prev);
      if (wasLiked) next.delete(commentId); else next.add(commentId);
      return next;
    });
    // Optimistic like count update (applies to top-level rows and any
    // loaded reply thread).
    patchCommentRow(commentId, (c) => {
      if (c.id !== commentId) return c;
      const currentLikes = c.reaction_counts?.[LIKE_REACTION] || 0;
      return { ...c, reaction_counts: { ...c.reaction_counts, [LIKE_REACTION]: wasLiked ? Math.max(0, currentLikes - 1) : currentLikes + 1 } };
    });

    try {
      if (gymSlug && communityId) {
        const res = await gymFeedApi.toggleCommunityCommentLike(gymSlug, communityId, postId, commentId);
        patchCommentRow(commentId, (c) => ({ ...c, reaction_counts: res.reaction_counts, user_reaction: res.user_reaction }));
        setLikedComments((prev) => {
          const next = new Set(prev);
          if (res.is_liked) next.add(commentId); else next.delete(commentId);
          return next;
        });
      } else if (gymSlug) {
        const res = await gymFeedApi.toggleCommentLike(gymSlug, postId, commentId);
        patchCommentRow(commentId, (c) => ({ ...c, reaction_counts: res.reaction_counts, user_reaction: res.user_reaction }));
        setLikedComments((prev) => {
          const next = new Set(prev);
          if (res.is_liked) next.add(commentId); else next.delete(commentId);
          return next;
        });
      } else if (communityId) {
        // Community comments like through the community endpoint (the feed
        // react endpoint 404s for community post ids).
        const res = await messagingApi.toggleCommunityCommentLike(communityId, postId, commentId);
        patchCommentRow(commentId, (c) => ({ ...c, reaction_counts: res.reaction_counts, user_reaction: res.user_reaction }));
        setLikedComments((prev) => {
          const next = new Set(prev);
          if (res.is_liked) next.add(commentId); else next.delete(commentId);
          return next;
        });
      } else {
        // Plain feed comments like through the comment react endpoint.
        const res = wasLiked
          ? await feedApi.unreactComment(postId, commentId)
          : await feedApi.reactComment(postId, commentId, LIKE_REACTION);
        const counts: Record<string, number> = ((res as any)?.data ??
          {}) as Record<string, number>;
        patchCommentRow(commentId, (c) => {
          const merged = { ...(c.reaction_counts || {}) };
          for (const [key, value] of Object.entries(counts)) merged[key] = value;
          return {
            ...c,
            reaction_counts: merged,
            user_reaction: wasLiked ? null : LIKE_REACTION,
          };
        });
        setLikedComments((prev) => {
          const next = new Set(prev);
          if (wasLiked) next.delete(commentId); else next.add(commentId);
          return next;
        });
      }
    } catch {
      // Restore server truth if the request failed.
      fetchComments();
    }
  };

  const handleFollowCommenter = async (username: string) => {
    try {
      await profilesApi.follow(username);
      setMoreOptionsOpen(null);
      track('feed.comment_follow', { object_id: username, properties: { post_id: postId } });
    } catch {}
  };

  const handleReportComment = async (comment: Comment, reason: CommentReportReason) => {
    try {
      if (!communityId && !gymSlug) {
        // Feed comments report through the dedicated comment endpoint.
        await messagingApi.reportFeedComment(postId, comment.id, reason);
      } else {
        await feedApi.submitReport({
          target_user: comment.author_id,
          reason,
          description: `Comment ${comment.id} on post ${postId} — ${comment.body.slice(0, 200)}`,
        });
      }
      toast('success', 'Report received. Thank you.');
      track('feed.comment_report', { object_id: comment.id, properties: { post_id: postId, reason } });
    } catch {
      toast('error', 'Could not submit your report. Please try again.');
    } finally {
      setMoreOptionsOpen(null);
      setReportFor(null);
    }
  };

  const renderEmojiPicker = (target: 'top' | 'reply') => (
    <div className="relative">
      <button
        type="button"
        onClick={() => { setGifPanelTarget(null); setEmojiPickerTarget((prev) => (prev === target ? null : target)); }}
        className="w-7 h-7 rounded-lg bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
        title="Insert emoji"
        aria-label="Insert emoji"
      >
        😊
      </button>
      {emojiPickerTarget === target && (
        <>
          <div className="fixed inset-0 z-30" onClick={() => setEmojiPickerTarget(null)} />
          <div className="absolute bottom-full left-0 mb-2 z-40 shadow-2xl">
            <EmojiPicker
              theme={Theme.DARK}
              emojiStyle={EmojiStyle.APPLE}
              onEmojiClick={(emojiData) => {
                if (target === 'top') setBody((t) => t + emojiData.emoji);
                else setReplyBody((t) => t + emojiData.emoji);
              }}
              lazyLoadEmojis
              height={300}
            />
          </div>
        </>
      )}
    </div>
  );

  const renderVoiceControls = (target: 'top' | 'reply') => {
    const voice = target === 'top' ? topVoice : replyVoice;
    const uploading = target === 'top' ? uploadingTopMedia : uploadingMedia;
    return (
      <div className="flex items-center gap-1.5">
        <button
          type="button"
          onClick={() => void toggleVoiceRecording(target)}
          disabled={uploading}
          className={`w-7 h-7 rounded-lg flex items-center justify-center transition-colors ${
            voice.state === 'recording'
              ? 'bg-buddy-red/15 text-buddy-red animate-pulse'
              : 'bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green'
          }`}
          title={voice.state === 'recording' ? 'Stop recording' : voice.state === 'done' ? 'Use voice note' : 'Record a voice note'}
          aria-label={voice.state === 'recording' ? 'Stop recording voice note' : 'Record a voice note'}
        >
          {voice.state === 'recording' ? <Square size={13} /> : <Mic size={14} />}
        </button>
        {voice.state === 'recording' && (
          <span className="text-[11px] text-buddy-red font-medium">Recording…</span>
        )}
        {voice.state === 'done' && voice.audioUrl && (
          <>
            <audio src={voice.audioUrl} controls className="h-7 w-36" />
            <button
              type="button"
              onClick={() => void attachVoiceNote(target)}
              disabled={uploading}
              className="text-[11px] font-semibold text-buddy-green hover:underline disabled:opacity-50"
            >
              {uploading ? 'Uploading…' : 'Use voice note'}
            </button>
            <button
              type="button"
              onClick={() => voice.reset()}
              className="text-[11px] text-buddy-text-secondary hover:text-buddy-red"
            >
              Discard
            </button>
          </>
        )}
      </div>
    );
  };

  const renderGifPanel = (target: 'top' | 'reply') => {
    if (gifPanelTarget !== target) return null;
    return (
      <div className="mt-2 p-2 bg-buddy-surface rounded-lg border border-buddy-border space-y-2">
        <form onSubmit={searchGifs} className="flex gap-2">
          <input
            value={gifQuery}
            onChange={(e) => setGifQuery(e.target.value)}
            placeholder="Search GIFs…"
            className="flex-1 min-w-0 bg-buddy-surface-raised rounded-lg px-3 py-2 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-1 focus:ring-buddy-green/40"
          />
          <Button size="sm" type="submit" disabled={gifLoading || !gifQuery.trim()}>
            {gifLoading ? 'Searching…' : 'Search GIFs'}
          </Button>
        </form>
        {gifConfigured === false ? (
          <p className="text-[11px] text-buddy-text-secondary">
            GIF search not configured — upload a GIF
          </p>
        ) : gifResults.length > 0 ? (
          <div className="grid grid-cols-3 gap-1.5">
            {gifResults.map((gif) => (
              <button
                key={gif.gif_url}
                type="button"
                onClick={() => void postGif(gif)}
                title={gif.title || 'Post this GIF'}
                className="rounded-lg overflow-hidden hover:ring-2 hover:ring-buddy-green transition-all"
              >
                <img src={gif.preview_url} alt={gif.title || 'GIF'} className="w-full h-20 object-cover" loading="lazy" />
              </button>
            ))}
          </div>
        ) : gifConfigured ? (
          <p className="text-[11px] text-buddy-text-secondary">No GIFs found for “{gifQuery}”.</p>
        ) : null}
      </div>
    );
  };

  // Top-level rows only; replies are threaded under their root.
  const topLevelComments = [...comments].filter((c) => !threadParentId(c));

  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-50 flex flex-col justify-end">
      {/* Backdrop */}
      <div className="absolute inset-0 bg-black/40 backdrop-blur-sm" onClick={onClose} />
      
      {/* Sheet Content */}
      <div className="relative w-full h-[65dvh] bg-buddy-surface rounded-t-3xl flex flex-col shadow-[0_-10px_40px_rgba(0,0,0,0.5)] border-t border-buddy-surface-raised animate-in slide-in-from-bottom duration-300">
        <div className="flex justify-center pt-3 pb-1">
          <div className="w-12 h-1.5 bg-buddy-surface-raised rounded-full" />
        </div>
        
        <div className="flex items-center justify-between px-4 pb-2">
          <h2 className="font-heading font-semibold text-lg">Comments <span className="text-buddy-text-secondary text-sm font-normal ml-1">({comments.length})</span></h2>
          <button onClick={onClose} className="p-1 rounded-lg hover:bg-buddy-surface-raised text-buddy-text-secondary">
            <X size={20} />
          </button>
        </div>
        {gymSlug && (
          <div className="mx-4 mb-2 flex items-center gap-1.5 rounded-lg bg-buddy-green/10 border border-buddy-green/20 px-2.5 py-1.5">
            <MessageCircle size={12} className="text-buddy-green shrink-0" />
            <p className="text-[10px] text-buddy-green">Commenting as <span className="font-semibold">{gymName || gymSlug}</span> — the comment appears as the gym</p>
          </div>
        )}

        <div className="flex gap-2 px-4 py-2 border-b border-buddy-surface-raised">
          {(['newest', 'oldest', 'top'] as const).map((s) => (
            <button key={s} onClick={() => setSort(s)}
              className={`text-xs px-3 py-1.5 rounded-full capitalize transition-colors ${sort === s ? 'bg-buddy-green text-[#04241A] font-medium' : 'text-buddy-text-secondary hover:bg-buddy-surface-raised hover:text-buddy-text-primary'}`}
            >{s}</button>
          ))}
        </div>

        <div className="flex-1 overflow-y-auto px-4 py-3 space-y-4" ref={scrollRef}>
          {commentsLoading && comments.length === 0 ? (
            <div className="space-y-4" aria-label="Loading comments">
              {[0, 1].map((i) => (
                <div key={i} className="flex gap-3">
                  <Avatar src="" alt="" size="sm" />
                  <div className="flex-1 space-y-2">
                    <div className="h-3 w-24 rounded bg-buddy-surface animate-pulse" />
                    <div className="h-3 w-48 rounded bg-buddy-surface animate-pulse" />
                  </div>
                </div>
              ))}
            </div>
          ) : listError ? (
            <div className="text-center py-12 space-y-2">
              <p className="text-buddy-red text-sm">{listError}</p>
              <Button size="sm" onClick={() => void fetchComments()}>Retry</Button>
            </div>
          ) : topLevelComments.length === 0 ? (
            <div className="text-center py-12 text-buddy-text-secondary">No comments yet. Be the first!</div>
          ) : (
            [...topLevelComments]
              .sort((a, b) => {
                if (sort === 'oldest') return a.created_at.localeCompare(b.created_at);
                if (sort === 'top') return likeCount(b) - likeCount(a);
                return b.created_at.localeCompare(a.created_at);
              })
              .map((c) => (
              <div key={c.id} className="flex gap-3 relative group">
                <Avatar src={c.author_data?.avatar_url} alt={c.author_data?.display_name || 'User'} size="sm" verificationStatus={c.author_data?.verification_status} />
                <div className="flex-1 min-w-0">
                  <p className="text-sm">
                    <span className="font-medium">{c.author_data?.display_name}</span>
                    {c.author_data?.is_gym && c.author_data?.is_verified && (
                      <VerifiedGymBadge verified={c.author_data.is_verified} tier={c.author_data.tier ?? 'regular'} size="sm" className="inline-block align-[-2px] ml-1" />
                    )}
                    <span className="text-buddy-text-secondary text-xs ml-1">@{c.author_data?.username}</span>
                  </p>
                  <p className={`text-sm mt-0.5 cursor-pointer select-text ${c.media_type === 'sticker' ? 'text-2xl leading-tight' : ''}`}
                    onDoubleClick={() => toggleCommentLike(c.id)}
                  >
                    <RichText text={isProfanityFilterEnabled() ? maskProfanity(c.body) : c.body} />
                  </p>
                  {c.media_url && c.media_type === 'voice' && (
                    <div className="mt-2 max-w-xs">
                      <CustomAudioPlayer
                        src={c.media_url}
                        isMine={Boolean(profile?.user_id && c.author_id === profile.user_id)}
                      />
                    </div>
                  )}
                  {c.media_url && c.media_type === 'video' && (
                    <video src={c.media_url} controls className="mt-2 max-h-60 w-full rounded-lg bg-black" />
                  )}
                  {c.media_url && c.media_type !== 'video' && c.media_type !== 'voice' && (
                    <img
                      src={c.media_url}
                      alt={c.media_type === 'gif' ? 'GIF' : c.media_type === 'sticker' ? 'Sticker' : 'Comment attachment'}
                      className="mt-2 max-h-60 rounded-lg object-cover"
                      loading="lazy"
                    />
                  )}
                  <div className="flex items-center justify-between mt-2">
                    <div className="flex items-center gap-3">
                      <span className="text-xs text-buddy-text-secondary">{formatPostDate(c.created_at)}</span>
                      {/* Like button — right side of comment text */}
                      <button
                        onClick={(e) => toggleCommentLike(c.id, e)}
                        className={`flex items-center gap-1 text-xs transition-colors ${
                          likedComments.has(c.id) ? 'text-buddy-electric' : 'text-buddy-text-secondary hover:text-buddy-electric'
                        }`}
                        title={likedComments.has(c.id) ? 'Unlike' : 'Like'}
                      >
                        <Heart size={12} className={`${likedComments.has(c.id) ? 'fill-buddy-electric' : ''}`} />
                        <span className="ml-0.5">{likeCount(c)}</span>
                      </button>
                      <button
                        onClick={(e) => { e.stopPropagation(); setReplyingTo(c.id); }}
                        className="text-xs text-buddy-text-secondary hover:text-buddy-text-primary"
                        aria-label="Reply to comment"
                      >
                        <MessageCircle size={12} />
                        <span className="ml-0.5">{c.reply_count || 0}</span>
                      </button>
                      <div className="relative">
                        <button
                          onClick={(e) => { e.stopPropagation(); setMoreOptionsOpen(c.id); setReportFor(null); }}
                          className="w-6 h-6 rounded-lg bg-buddy-surface hover:bg-buddy-surface/80 flex items-center justify-center text-buddy-text-secondary hover:text-buddy-text-primary transition-colors"
                          aria-label="More options"
                        >
                          <MoreHorizontal size={14} />
                        </button>
                        {moreOptionsOpen === c.id && (
                          <div className="absolute right-0 mt-2 w-48 bg-buddy-surface rounded-xl border border-buddy-border shadow-xl py-2 z-50">
                            {reportFor === c.id ? (
                              <>
                                <p className="px-3 py-1.5 text-xs font-semibold text-buddy-text-secondary">Report this comment</p>
                                {COMMENT_REPORT_REASONS.map((r) => (
                                  <button
                                    key={r.value}
                                    onClick={() => { void handleReportComment(c, r.value); }}
                                    className="w-full text-left px-3 py-2 text-sm text-buddy-text-secondary hover:bg-buddy-red/10 hover:text-buddy-red transition-colors"
                                  >
                                    {r.label}
                                  </button>
                                ))}
                                <button
                                  onClick={() => setReportFor(null)}
                                  className="w-full text-left px-3 py-2 text-sm text-buddy-text-secondary hover:bg-buddy-surface-raised transition-colors"
                                >
                                  Back
                                </button>
                              </>
                            ) : (
                              <>
                                <button
                                  onClick={() => { setReplyingTo(c.id); setMoreOptionsOpen(null); }}
                                  className="w-full text-left px-3 py-2 text-sm text-buddy-text-secondary hover:bg-buddy-green/10 hover:text-buddy-green transition-colors flex items-center gap-2"
                                >
                                  <MessageCircle size={14} className="mr-2" /> Reply
                                </button>
                                {c.author_id && (
                                  <button
                                    onClick={() => { handleFollowCommenter(c.author_data?.username || ''); }}
                                    className="w-full text-left px-3 py-2 text-sm text-buddy-text-secondary hover:bg-buddy-green/10 hover:text-buddy-green transition-colors flex items-center gap-2"
                                  >
                                    <UserPlus size={14} className="mr-2" /> Follow {c.author_data?.display_name || 'user'}
                                  </button>
                                )}
                                <button
                                  onClick={() => setReportFor(c.id)}
                                  className="w-full text-left px-3 py-2 text-sm text-buddy-text-secondary hover:bg-buddy-red/10 hover:text-buddy-red transition-colors flex items-center gap-2"
                                >
                                  <Flag size={14} className="mr-2" /> Report Comment
                                </button>
                              </>
                            )}
                          </div>
                        )}
                      </div>
                    </div>
                  </div>

                  {/* Thread replies: "View N replies" toggles the thread. */}
                  {(c.reply_count || 0) > 0 && (
                    <button
                      onClick={() => toggleThread(c.id)}
                      className="mt-1.5 text-xs text-buddy-green hover:underline"
                    >
                      {expandedThreads.has(c.id)
                        ? 'Hide replies'
                        : `View ${c.reply_count} ${c.reply_count === 1 ? 'reply' : 'replies'}`}
                    </button>
                  )}
                  {expandedThreads.has(c.id) && (
                    <div className="mt-2 space-y-3 border-l border-buddy-surface-raised pl-1">
                      {repliesStatus[c.id] === 'loading' && (
                        <div className="flex items-center gap-2 text-xs text-buddy-text-secondary py-1">
                          <span className="h-3 w-3 rounded-full border-2 border-buddy-green border-t-transparent animate-spin" />
                          Loading replies…
                        </div>
                      )}
                      {repliesStatus[c.id] === 'error' && (
                        <div className="flex items-center gap-2 text-xs text-buddy-red py-1">
                          Could not load replies.
                          <button onClick={() => void loadReplies(c.id)} className="underline">Retry</button>
                        </div>
                      )}
                      {repliesFor(c.id).map((r) => renderReplyRow(r, c.id))}
                    </div>
                  )}

                  {/* Reply input */}
                  {replyingTo === c.id && (
                    <div className="mt-2 px-3 py-2 bg-buddy-surface-raised rounded-xl">
                      <div className="flex gap-2 items-end">
                        <div className="flex-1 min-w-0 space-y-1.5">
                          <input
                            type="text"
                            value={replyBody}
                            onChange={(e) => setReplyBody(e.target.value)}
                            placeholder="Write a reply…"
                            className="w-full bg-buddy-surface rounded-lg px-3 py-2 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-1 focus:ring-buddy-green/40"
                            onKeyDown={(e) => e.key === 'Enter' && handleReplySubmit(c.id)}
                          />
                          <input
                            ref={replyFileRef}
                            type="file"
                            className="hidden"
                            onChange={handleReplyFile}
                          />
                          <input
                            ref={stickerVideoRef}
                            type="file"
                            accept="video/*"
                            className="hidden"
                            onChange={handleStickerVideoFile}
                            aria-label="Video sticker"
                          />
                          {renderEmojiPicker('reply')}
                          {!gymSlug && renderVoiceControls('reply')}
                          {!gymSlug && renderGifPanel('reply')}
                          {/* Media attachment bar — gym replies are text-only */}
                          {!gymSlug && (
                          <div className="flex items-center gap-1">
                            <button
                              onClick={() => setStickerPickerOpen((open) => !open)}
                              className="w-6 h-6 rounded-lg bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                              title="Add sticker"
                            >
                              <Smile size={14} />
                            </button>
                            <button
                              onClick={() => openReplyFilePicker('image')}
                              className="w-6 h-6 rounded-lg bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                              title="Add image"
                            >
                              <ImageIcon size={14} />
                            </button>
                            <button
                              onClick={() => openReplyFilePicker('video')}
                              className="w-6 h-6 rounded-lg bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                              title="Add video"
                            >
                              <VideoIcon size={14} />
                            </button>
                            <button
                              onClick={() => openReplyFilePicker('gif')}
                              className="w-6 h-6 rounded-lg bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                              title="Add gif"
                            >
                              <Link2 size={14} />
                            </button>
                            <button
                              type="button"
                              onClick={() => toggleGifPanel('reply')}
                              className="h-6 px-1.5 rounded-lg bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                              title="Search GIFs"
                            >
                              <span className="text-[9px] font-bold leading-none">GIF</span>
                            </button>
                            <button
                              type="button"
                              onClick={() => stickerVideoRef.current?.click()}
                              className="h-6 px-1.5 rounded-lg bg-buddy-surface hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                              title="Turn a video into a sticker"
                            >
                              <span className="text-[10px] font-medium leading-none">Video sticker</span>
                            </button>
                            {uploadingMedia && (
                              <span className="text-[11px] text-buddy-text-secondary">Uploading…</span>
                            )}
                          </div>
                          )}
                          {!gymSlug && stickerPickerOpen && (
                            <div className="flex flex-wrap gap-1 p-2 bg-buddy-surface rounded-lg border border-buddy-border">
                              {STICKER_EMOJIS.map((emoji) => (
                                <button
                                  key={emoji}
                                  onClick={() => { setReplyMedia({ type: 'sticker', url: emoji }); setStickerPickerOpen(false); }}
                                  className="text-xl leading-none hover:scale-110 transition-transform"
                                  title={`Sticker ${emoji}`}
                                >
                                  {emoji}
                                </button>
                              ))}
                            </div>
                          )}
                        </div>
                        <Button size="sm" onClick={() => handleReplySubmit(c.id)} disabled={(!replyBody.trim() && !replyMedia) || uploadingMedia}>
                          Reply
                        </Button>
                        <button
                          onClick={() => { setReplyingTo(null); setReplyMedia(null); setStickerPickerOpen(false); setGifPanelTarget(null); setEmojiPickerTarget(null); replyVoice.reset(); }}
                          className="p-1 text-buddy-text-secondary hover:text-buddy-text-primary"
                        >
                          <X size={14} />
                        </button>
                      </div>
                      {replyMedia && (
                        <div className="mt-1 flex items-center gap-2 px-2 py-1 bg-buddy-green/5 rounded-lg border border-buddy-green/20">
                          <span className="text-xs text-buddy-green">
                            {replyMedia.type === 'sticker' ? `Sticker ${replyMedia.url}` : `${replyMedia.type} attached`}
                          </span>
                          <button
                            onClick={() => setReplyMedia(null)}
                            className="text-xs text-buddy-text-secondary hover:text-buddy-red"
                          >
                            Remove
                          </button>
                        </div>
                      )}
                    </div>
                  )}
                </div>
              </div>
              ))
          )}
        </div>

        {commentError && (
          <div role="alert" className="px-4 py-2 bg-buddy-red/10 border-t border-buddy-red/20 text-buddy-red text-xs">
            {commentError}
          </div>
        )}
        <div className="p-4 border-t border-buddy-surface-raised bg-buddy-surface space-y-2">
          <input
            ref={topFileRef}
            type="file"
            className="hidden"
            onChange={handleTopFile}
          />
          <div className="flex gap-2 items-start">
            {renderEmojiPicker('top')}
            <input
              type="text"
              value={body}
              onChange={(e) => setBody(e.target.value)}
              placeholder="Add a comment…"
              className="flex-1 min-w-0 bg-buddy-surface-raised rounded-xl px-4 py-3 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-1 focus:ring-buddy-green/40"
              onKeyDown={(e) => e.key === 'Enter' && handleSubmit()}
            />
            <Button size="sm" onClick={() => void handleSubmit()} isLoading={isLoading} disabled={(!body.trim() && !topMedia) || uploadingTopMedia}>
              <Send size={14} />
            </Button>
          </div>
          {!gymSlug && (
            <div className="flex items-center gap-2 flex-wrap pl-1">
              {renderVoiceControls('top')}
              <button
                type="button"
                onClick={() => toggleGifPanel('top')}
                className="h-7 px-2 rounded-lg bg-buddy-surface-raised hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                title="Search GIFs"
              >
                <span className="text-[10px] font-bold leading-none">GIF</span>
              </button>
              <button
                type="button"
                onClick={() => openTopFilePicker('image')}
                className="w-7 h-7 rounded-lg bg-buddy-surface-raised hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                title="Add image"
              >
                <ImageIcon size={14} />
              </button>
              <button
                type="button"
                onClick={() => openTopFilePicker('gif')}
                className="w-7 h-7 rounded-lg bg-buddy-surface-raised hover:bg-buddy-green/10 text-buddy-text-secondary hover:text-buddy-green flex items-center justify-center transition-colors"
                title="Upload a GIF"
              >
                <Link2 size={14} />
              </button>
              {uploadingTopMedia && (
                <span className="text-[11px] text-buddy-text-secondary">Uploading…</span>
              )}
            </div>
          )}
          {renderGifPanel('top')}
          {topMedia && (
            <div className="flex items-center gap-2 px-2 py-1 bg-buddy-green/5 rounded-lg border border-buddy-green/20">
              <span className="text-xs text-buddy-green">
                {topMedia.type === 'sticker' ? `Sticker ${topMedia.url}` : `${topMedia.type} attached`}
              </span>
              <button
                type="button"
                onClick={() => setTopMedia(null)}
                className="text-xs text-buddy-text-secondary hover:text-buddy-red"
              >
                Remove
              </button>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
