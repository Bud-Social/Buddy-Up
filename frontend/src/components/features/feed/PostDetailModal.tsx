import { useState, useEffect, useRef } from 'react';
import {
  X, Heart, MessageCircle, Repeat2, Bookmark, BookmarkCheck,
  Send, MoreHorizontal, ChevronLeft, ChevronRight,
  BarChart2,
} from 'lucide-react';
import { Avatar } from '@/components/ui/Avatar';
import { feedApi } from '@/api';
import { formatPostDate } from '@/utils/formatDate';
import type { Post, Comment } from '@/types';
import EmojiPicker, { Theme, EmojiStyle } from 'emoji-picker-react';
import { EmojiImg } from '@/utils/emojiUtils';
import { RichText } from '@/components/ui/RichText';
import { useNavigate } from 'react-router-dom';
import { useAuthStore } from '@/store/authStore';

interface PostDetailModalProps {
  post: Post;
  onClose: () => void;
  onUpdate?: (post: Post) => void;
}

function MediaSlider({ urls }: { urls: string[] }) {
  const [idx, setIdx] = useState(0);
  if (!urls.length) return null;
  const url = urls[idx];
  const isVideo = /\.(mp4|mov|webm)/i.test(url);
  const isAudio = /\.(mp3|wav|ogg|m4a)/i.test(url);

  return (
    <div className="relative bg-black flex-shrink-0" style={{ maxHeight: '60vh' }}>
      {isVideo ? (
        <video src={url} controls autoPlay muted loop className="w-full h-full object-contain" style={{ maxHeight: '60vh' }} />
      ) : isAudio ? (
        <div className="p-6 flex items-center justify-center min-h-[120px]">
          <audio src={url} controls className="w-full" />
        </div>
      ) : (
        <img src={url} alt="" className="w-full object-contain" style={{ maxHeight: '60vh' }} loading="lazy" />
      )}
      {urls.length > 1 && (
        <>
          <button
            onClick={() => setIdx(i => Math.max(0, i - 1))}
            disabled={idx === 0}
            className="absolute left-2 top-1/2 -translate-y-1/2 p-1.5 bg-black/60 rounded-full text-white disabled:opacity-30 hover:bg-black/80 transition-all"
          >
            <ChevronLeft size={18} />
          </button>
          <button
            onClick={() => setIdx(i => Math.min(urls.length - 1, i + 1))}
            disabled={idx === urls.length - 1}
            className="absolute right-2 top-1/2 -translate-y-1/2 p-1.5 bg-black/60 rounded-full text-white disabled:opacity-30 hover:bg-black/80 transition-all"
          >
            <ChevronRight size={18} />
          </button>
          <div className="absolute bottom-2 left-1/2 -translate-x-1/2 flex gap-1">
            {urls.map((_, i) => (
              <button key={i} onClick={() => setIdx(i)}
                className={`w-1.5 h-1.5 rounded-full transition-all ${i === idx ? 'bg-white w-3' : 'bg-white/40'}`} />
            ))}
          </div>
        </>
      )}
    </div>
  );
}

function CommentRow({ comment, onReply }: { comment: Comment; onReply: (id: string) => void }) {
  const navigate = useNavigate();
  return (
    <div className="flex gap-2 group">
      <button onClick={() => navigate(`/${comment.author_data?.username}`)} className="flex-shrink-0 mt-0.5">
        <Avatar src={comment.author_data?.avatar_url} alt={comment.author_data?.display_name || ''} size="xs" />
      </button>
      <div className="flex-1 min-w-0">
        <div className="bg-buddy-surface-raised rounded-xl px-3 py-2">
          <button
            onClick={() => navigate(`/${comment.author_data?.username}`)}
            className="text-xs font-semibold hover:text-buddy-green transition-colors"
          >
            {comment.author_data?.display_name}
          </button>
          <p className="text-sm leading-relaxed mt-0.5 break-words"><RichText text={comment.body} /></p>
          {comment.media_url && comment.media_type === 'voice' && (
            <audio src={comment.media_url} controls className="mt-2 w-full h-9" />
          )}
          {comment.media_url && comment.media_type === 'video' && (
            <video src={comment.media_url} controls className="mt-2 max-h-48 w-full rounded-lg bg-black" />
          )}
          {comment.media_url && comment.media_type !== 'voice' && comment.media_type !== 'video' && (
            <img
              src={comment.media_url}
              alt={comment.media_type === 'gif' ? 'GIF' : comment.media_type === 'sticker' ? 'Sticker' : 'Comment attachment'}
              className="mt-2 max-h-48 rounded-lg object-cover"
              loading="lazy"
            />
          )}
        </div>
        <div className="flex items-center gap-3 mt-1 px-1">
          <span className="text-[10px] text-buddy-text-secondary">{formatPostDate(comment.created_at)}</span>
          <button
            onClick={() => onReply(comment.id)}
            className="text-[10px] font-semibold text-buddy-text-secondary hover:text-buddy-green transition-colors"
          >
            Reply
          </button>
        </div>
      </div>
    </div>
  );
}

export function PostDetailModal({ post: initialPost, onClose }: PostDetailModalProps) {
  const navigate = useNavigate();
  const [post, setPost] = useState<Post>(initialPost);
  const [comments, setComments] = useState<Comment[]>([]);
  const [commentText, setCommentText] = useState('');
  const [replyingTo, setReplyingTo] = useState<string | null>(null);
  const [showEmojiPicker, setShowEmojiPicker] = useState(false);
  const [showReactionPicker, setShowReactionPicker] = useState(false);
  const [isSaved, setIsSaved] = useState(post.is_saved ?? false);
  const [userReaction, setUserReaction] = useState(post.user_reaction);
  const [reactionCounts, setReactionCounts] = useState(post.reaction_counts || {});
  const [commentSubmitting, setCommentSubmitting] = useState(false);
  const [commentError, setCommentError] = useState<string | null>(null);
  const profile = useAuthStore((s) => s.profile);
  const currentUser = useAuthStore((s) => s.user);
  const commentInputRef = useRef<HTMLInputElement>(null);

  const totalReactions = Object.values(reactionCounts).reduce((a, b) => a + b, 0);
  const reactionsArr = Object.entries(reactionCounts).filter(([, c]) => c > 0).sort((a, b) => b[1] - a[1]);
  const topReactions = reactionsArr.slice(0, 3);
  const remainingCount = reactionsArr.slice(3).reduce((s, [, c]) => s + c, 0);

  const displayPost = post;
  const displayAuthor = displayPost.author_data;

  useEffect(() => {
    feedApi.getComments(post.id)
      .then(res => setComments(res.data || []))
      .catch(() => setCommentError('Could not load comments.'));
  }, [post.id]);

  // Close on Escape
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  const handleReact = async (emojiStr: string) => {
    setShowReactionPicker(false);
    try {
      if (userReaction === emojiStr) {
        await feedApi.unreact(post.id);
        setUserReaction(null);
        setReactionCounts(prev => {
          const next = { ...prev };
          if (next[emojiStr] > 1) next[emojiStr]--;
          else delete next[emojiStr];
          return next;
        });
      } else {
        await feedApi.react(post.id, emojiStr);
        setReactionCounts(prev => {
          const next = { ...prev };
          if (userReaction && next[userReaction]) {
            if (next[userReaction] > 1) next[userReaction]--;
            else delete next[userReaction];
          }
          next[emojiStr] = (next[emojiStr] || 0) + 1;
          return next;
        });
        setUserReaction(emojiStr);
      }
    } catch {}
  };

  const handleComment = async () => {
    const text = commentText.trim();
    if (!text || commentSubmitting) return;
    setCommentSubmitting(true);
    setCommentError(null);
    const parentId = replyingTo;
    const tempId = `temp-${Date.now()}`;
    const optimistic: Comment = {
      id: tempId,
      post_id: post.id,
      author_data: {
        user_id: profile?.user_id ?? currentUser?.id ?? '',
        username: profile?.username ?? '',
        display_name: profile?.display_name ?? 'You',
        avatar_url: profile?.avatar_url ?? '',
      },
      author_id: profile?.user_id ?? currentUser?.id ?? '',
      body: text,
      parent_id: parentId,
      is_anonymous: false,
      reply_count: 0,
      reaction_counts: {},
      user_reaction: null,
      created_at: new Date().toISOString(),
    };
    setComments(prev => [...prev, optimistic]);
    setPost(prev => ({ ...prev, comment_count: (prev.comment_count || 0) + 1 }));
    try {
      const res = await feedApi.comment(post.id, { body: text, parent_id: parentId || undefined });
      const saved = (res as { data?: Comment })?.data;
      setComments(prev => prev.map((c) => (c.id === tempId && saved ? saved : c)));
      setCommentText('');
      setReplyingTo(null);
    } catch (err: any) {
      // Roll back the optimistic comment; the typed text stays in the input.
      setComments(prev => prev.filter((c) => c.id !== tempId));
      setPost(prev => ({ ...prev, comment_count: Math.max(0, (prev.comment_count || 1) - 1) }));
      setCommentError(
        err?.response?.data?.message || err?.response?.data?.detail || 'Could not post your comment. Your text is still here — try again.',
      );
    } finally {
      setCommentSubmitting(false);
    }
  };

  const handleSave = async () => {
    setIsSaved(s => !s);
    try { await feedApi.save(post.id); } catch {}
  };

  return (
    <div
      className="fixed inset-0 z-50 bg-black/85 flex items-center justify-center p-2 md:p-4"
      onClick={onClose}
    >
      <div
        className="relative bg-buddy-surface rounded-2xl overflow-hidden flex flex-col md:flex-row w-full max-w-4xl max-h-[95vh] shadow-2xl"
        style={{ minHeight: '400px' }}
        onClick={e => e.stopPropagation()}
      >
        {/* Close button */}
        <button
          onClick={onClose}
          className="absolute top-3 right-3 z-20 p-1.5 rounded-full bg-buddy-black/70 text-white hover:bg-buddy-black transition-colors md:hidden"
        >
          <X size={18} />
        </button>
        <button
          onClick={onClose}
          className="absolute -top-10 right-0 z-20 p-1.5 rounded-full bg-buddy-black/70 text-white hover:bg-buddy-black transition-colors hidden md:flex items-center gap-1"
        >
          <X size={18} />
        </button>

        {/* Left: Media (if any) */}
        {(displayPost.media_urls && displayPost.media_urls.length > 0) ? (
          <div className="md:w-1/2 bg-black flex items-center justify-center flex-shrink-0">
            <MediaSlider urls={displayPost.media_urls} />
          </div>
        ) : null}

        {/* Right: Content + Comments */}
        <div className={`flex flex-col flex-1 overflow-hidden ${displayPost.media_urls?.length ? '' : 'w-full'}`}>
          {/* Header */}
          <div className="flex items-center gap-3 px-4 py-3 border-b border-buddy-surface-raised flex-shrink-0">
            <>
              <button onClick={() => { navigate(`/${displayAuthor?.username}`); onClose(); }}>
                <Avatar src={displayAuthor?.avatar_url} alt={displayAuthor?.display_name || ''} size="sm" />
              </button>
              <div className="flex-1 min-w-0">
                <button
                  onClick={() => { navigate(`/${displayAuthor?.username}`); onClose(); }}
                  className="font-semibold text-sm hover:text-buddy-green transition-colors block truncate"
                >
                  {displayAuthor?.display_name}
                </button>
                <p className="text-xs text-buddy-text-secondary">
                  @{displayAuthor?.username} · {formatPostDate(displayPost.created_at)}
                </p>
              </div>
              <button className="p-1 text-buddy-text-secondary hover:text-buddy-text-primary flex-shrink-0">
                <MoreHorizontal size={18} />
              </button>
            </>
          </div>

          {/* Body text */}
          <div className="flex-1 overflow-y-auto px-4 py-3 space-y-4" style={{ minHeight: 0 }}>
            {displayPost.body && (
              <div className="flex gap-2">
                <button onClick={() => { navigate(`/${displayAuthor?.username}`); onClose(); }} className="flex-shrink-0">
                  <Avatar src={displayAuthor?.avatar_url} alt="" size="xs" />
                </button>
                <div className="bg-buddy-surface-raised rounded-xl px-3 py-2 flex-1">
                  <button
                    onClick={() => { navigate(`/${displayAuthor?.username}`); onClose(); }}
                    className="text-xs font-semibold hover:text-buddy-green transition-colors"
                  >
                    {displayAuthor?.display_name}
                  </button>
                  <p className="text-sm leading-relaxed mt-0.5 break-words whitespace-pre-wrap">{displayPost.body}</p>
                </div>
              </div>
            )}

            {/* Media for mobile (when layout is stacked) */}
            {(displayPost.media_urls && displayPost.media_urls.length > 0) && (
              <div className="md:hidden">
                <MediaSlider urls={displayPost.media_urls} />
              </div>
            )}

            {/* Poll */}
            {(displayPost as any).poll && (
              <div className="bg-buddy-surface-raised rounded-xl p-4 border border-buddy-surface">
                <div className="flex items-center gap-2 mb-3">
                  <BarChart2 size={14} className="text-buddy-electric" />
                  <p className="text-sm font-medium">{(displayPost as any).poll.question}</p>
                </div>
              </div>
            )}

            {/* Comments */}
            <div className="space-y-3 pb-2">
              {comments.map(c => (
                <CommentRow key={c.id} comment={c} onReply={(id) => {
                  setReplyingTo(id);
                  commentInputRef.current?.focus();
                }} />
              ))}
              {comments.length === 0 && (
                <p className="text-sm text-center text-buddy-text-secondary py-4">No comments yet. Be the first!</p>
              )}
            </div>
          </div>

          {/* Action bar */}
          <div className="border-t border-buddy-surface-raised flex-shrink-0">
            <div className="flex items-center justify-between px-4 py-2">
              {/* Reactions */}
              <div className="flex items-center gap-1">
                {/* React */}
                <div className="relative">
                  <button
                    onClick={() => setShowReactionPicker(p => !p)}
                    className={`flex items-center gap-1 p-2 rounded-lg transition-all ${userReaction ? 'text-buddy-green' : 'text-buddy-text-secondary hover:text-buddy-green'}`}
                  >
                    <Heart size={22} className={userReaction ? 'fill-buddy-green' : ''} />
                  </button>
                  {showReactionPicker && (
                    <>
                      <div className="fixed inset-0 z-30" onClick={() => setShowReactionPicker(false)} />
                      <div className="absolute bottom-full left-0 mb-2 z-40 shadow-2xl">
                        <EmojiPicker
                          theme={Theme.DARK}
                          emojiStyle={EmojiStyle.APPLE}
                          onEmojiClick={(emojiData) => handleReact(emojiData.emoji)}
                          lazyLoadEmojis
                          searchDisabled={false}
                          skinTonesDisabled
                          height={350}
                        />
                      </div>
                    </>
                  )}
                </div>

                {/* Comment */}
                <button
                  onClick={() => commentInputRef.current?.focus()}
                  className="p-2 text-buddy-text-secondary hover:text-buddy-green transition-colors"
                >
                  <MessageCircle size={22} />
                </button>

                {/* Repost */}
                <button className="p-2 text-buddy-text-secondary hover:text-buddy-electric transition-colors">
                  <Repeat2 size={22} />
                </button>
              </div>

              {/* Save */}
              <button onClick={handleSave} className={`p-2 transition-colors ${isSaved ? 'text-buddy-green' : 'text-buddy-text-secondary hover:text-buddy-green'}`}>
                {isSaved ? <BookmarkCheck size={22} /> : <Bookmark size={22} />}
              </button>
            </div>

            {/* Reactions summary */}
            {totalReactions > 0 && (
              <div className="px-4 pb-2 flex items-center gap-1.5">
                <div className="flex -space-x-1">
                  {topReactions.map(([emoji]) => (
                    <EmojiImg key={emoji} emoji={emoji} size={18} className="z-10 rounded-full" />
                  ))}
                </div>
                <span className="text-xs font-medium text-buddy-text-secondary">
                  {totalReactions} reaction{totalReactions !== 1 ? 's' : ''}
                  {remainingCount > 0 && ` (+${remainingCount} more)`}
                </span>
              </div>
            )}

            {/* Post date */}
            <div className="px-4 pb-1">
              <span className="text-[11px] text-buddy-text-secondary">{formatPostDate(displayPost.created_at)}</span>
            </div>

            {commentError && (
              <div role="alert" className="px-3 pt-2 text-xs text-buddy-red">{commentError}</div>
            )}

            {/* Comment input */}
            <div className="border-t border-buddy-surface-raised px-3 py-2 flex items-center gap-2">
              {replyingTo && (
                <div className="flex items-center gap-1 text-xs text-buddy-green bg-buddy-green/10 px-2 py-1 rounded-full">
                  Replying
                  <button onClick={() => setReplyingTo(null)} className="ml-1 hover:text-red-400 transition-colors">
                    <X size={10} />
                  </button>
                </div>
              )}
              <div className="relative flex-shrink-0">
                <button
                  onClick={() => setShowEmojiPicker(p => !p)}
                  className="text-buddy-text-secondary hover:text-buddy-green transition-colors p-1"
                >
                  😊
                </button>
                {showEmojiPicker && (
                  <>
                    <div className="fixed inset-0 z-30" onClick={() => setShowEmojiPicker(false)} />
                    <div className="absolute bottom-full left-0 mb-2 z-40 shadow-2xl">
                      <EmojiPicker
                        theme={Theme.DARK}
                        emojiStyle={EmojiStyle.APPLE}
                        onEmojiClick={(emojiData) => {
                          setCommentText(t => t + emojiData.emoji);
                        }}
                        lazyLoadEmojis
                        height={300}
                      />
                    </div>
                  </>
                )}
              </div>
              <input
                ref={commentInputRef}
                type="text"
                value={commentText}
                onChange={e => setCommentText(e.target.value)}
                onKeyDown={e => { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); handleComment(); } }}
                placeholder="Add a comment..."
                className="flex-1 bg-transparent text-sm outline-none placeholder:text-buddy-text-secondary/50 min-w-0"
              />
              <button
                onClick={handleComment}
                disabled={!commentText.trim() || commentSubmitting}
                className="text-buddy-green font-semibold text-sm disabled:opacity-30 transition-all hover:text-buddy-green/80 flex-shrink-0"
              >
                <Send size={18} />
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
