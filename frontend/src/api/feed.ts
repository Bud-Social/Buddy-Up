import type { AxiosProgressEvent } from 'axios';
import { apiClient } from './client';
import type { ApiResponse, Post, Comment, CreatorInsightItem, CreatorInsightSummary } from '@/types';
import type { SharedDraft } from '@/types/draft';

export type FeedTab = 'for_you' | 'following' | 'videos' | 'videos_following' | 'communities';

/** A sound available in the create studio's sound picker. */
export interface Sound {
  id: string;
  name: string;
  artist: string;
  audio_url: string;
  duration_ms: number;
  source: string;
  license: string;
  usage_count: number;
}

export type SoundOrdering = 'trending' | 'recent';

/** One GIF result from GET /feed/comments/gif-search/. */
export interface GifSearchResult {
  preview_url: string;
  gif_url: string;
  title?: string;
}

/** Envelope-unwrapped GIF search payload (configured may be false). */
export interface GifSearchResponse {
  configured: boolean;
  results: GifSearchResult[];
}

/** Cloudinary-style signed upload parameters from POST /uploads/sign/. */
export interface SignUploadData {
  cloud_name: string;
  api_key: string;
  timestamp: number;
  signature: string;
  folder: string;
  resource_type: 'image' | 'video';
  eager?: string;
  upload_url: string;
}

export const feedApi = {
  getFeed: (tab: FeedTab = 'for_you', cursor?: string, opts?: { excludePostTypes?: string[]; includeGym?: boolean }) =>
    apiClient.get<ApiResponse<Post[]>>('/feed/', {
      params: {
        tab,
        cursor,
        ...(opts?.excludePostTypes?.length ? { exclude_post_types: opts.excludePostTypes.join(',') } : {}),
        ...(opts?.includeGym ? { include_gym: '1' } : {}),
      },
    }).then((r) => r.data),

  getVideoFeed: (variant: 'fyp' | 'following' = 'fyp', cursor?: string) =>
    apiClient
      .get<ApiResponse<Post[]>>('/feed/', { params: { tab: variant === 'following' ? 'videos_following' : 'videos', cursor } })
      .then((r) => r.data),

  getPost: (postId: string) =>
    apiClient.get<ApiResponse<Post>>(`/feed/${postId}/`).then((r) => r.data),

  createPost: (data: FormData, idempotencyKey?: string) =>
    apiClient.post<ApiResponse<Post>>('/feed/create/', data, {
      headers: {
        'Content-Type': 'multipart/form-data',
        ...(idempotencyKey ? { 'Idempotency-Key': idempotencyKey } : {}),
      },
      // Large media payloads routinely exceed the default 15s client timeout;
      // the server may still complete the post, so give uploads real headroom.
      timeout: 120_000,
    }).then((r) => r.data),

  deletePost: (postId: string) =>
    apiClient.delete(`/feed/${postId}/`).then((r) => r.data),

  react: (postId: string, reaction_type: string) =>
    apiClient.post<ApiResponse<Record<string, number>>>(`/feed/${postId}/react/`, { reaction_type }).then((r) => r.data),

  unreact: (postId: string) =>
    apiClient.delete(`/feed/${postId}/react/`).then((r) => r.data),

  reactComment: (postId: string, commentId: string, reaction_type: string) =>
    apiClient.post<ApiResponse<Record<string, number>>>(`/feed/${postId}/comments/${commentId}/react/`, { reaction_type }).then((r) => r.data),

  unreactComment: (postId: string, commentId: string) =>
    apiClient.delete(`/feed/${postId}/comments/${commentId}/react/`).then((r) => r.data),

  getComments: (postId: string) =>
    apiClient.get<ApiResponse<Comment[]>>(`/feed/${postId}/comments/`).then((r) => r.data),

  /**
   * Replies under one comment. The backend route
   * `GET /feed/{post}/comments/{comment}/replies/` was missing until now, so
   * threads could never be loaded from the web client either.
   */
  getCommentReplies: (postId: string, commentId: string) =>
    apiClient
      .get<ApiResponse<Comment[]>>(`/feed/${postId}/comments/${commentId}/replies/`)
      .then((r) => r.data?.data ?? []),

  comment: (postId: string, payload: { body: string; parent_id?: string; media_type?: string; media_url?: string; sticker_pack?: string }) =>
    apiClient.post<ApiResponse<Comment>>(`/feed/${postId}/comments/`, payload).then((r) => r.data),

  /**
   * Upload comment media — image, GIF, video or audio (voice notes).
   * The caller records the returned URL with the matching media_type
   * ('voice' for audio) on the comment itself.
   */
  uploadCommentMedia: (file: File) => {
    const form = new FormData();
    form.append('file', file);
    return apiClient
      .post<ApiResponse<{ url: string; media_type?: string }>>('/feed/comments/media/', form, {
        headers: { 'Content-Type': 'multipart/form-data' },
      })
      .then((r) => ((r.data as ApiResponse<{ url: string; media_type?: string }>)?.data ?? r.data) as { url: string; media_type?: string });
  },

  /**
   * Search GIFs for a comment. Defensive unwrap: the contract is
   * {configured, results:[{preview_url,gif_url,title}]}, whether it
   * arrives at the top level or inside the standard success envelope.
   */
  gifSearch: (q: string): Promise<GifSearchResponse> =>
    apiClient
      .get<any>('/feed/comments/gif-search/', { params: { q } })
      .then((r) => {
        const payload = r.data?.data ?? r.data ?? {};
        const results = Array.isArray(payload.results) ? payload.results : [];
        return {
          configured: payload.configured ?? results.length > 0,
          results,
        } as GifSearchResponse;
      }),

  /**
   * Convert a short video into a sticker comment asset.
   * Returns {media_url, media_type:'sticker'}; rejects with 503 when the
   * converter is unavailable so callers can show its message.
   */
  stickerFromVideo: (file: File): Promise<{ media_url: string; media_type: string }> => {
    const form = new FormData();
    form.append('file', file);
    return apiClient
      .post<any>('/feed/comments/sticker-from-video/', form, {
        headers: { 'Content-Type': 'multipart/form-data' },
      })
      .then((r) => {
        const payload = r.data?.data ?? r.data ?? {};
        return {
          media_url: payload.media_url ?? payload.url ?? '',
          media_type: payload.media_type ?? 'sticker',
        };
      });
  },

  deleteComment: (postId: string, commentId: string) =>
    apiClient.delete(`/feed/${postId}/comments/${commentId}/`).then((r) => r.data),

  repost: (postId: string, quote_body?: string) =>
    apiClient.post<ApiResponse<{ action: 'reposted' | 'unreposted'; repost_count: number }>>(`/feed/${postId}/repost/`, { quote_body }).then((r) => r.data),

  save: (postId: string, collection?: string) =>
    apiClient.post<ApiResponse<null>>(`/feed/${postId}/save/`, { collection }).then((r) => r.data),

  voteOnPoll: (postId: string, optionIds: string[]) =>
    apiClient.post<ApiResponse<any>>(`/feed/${postId}/poll/vote/`, { option_ids: optionIds }).then((r) => r.data),

  pin: (postId: string) =>
    apiClient.post<ApiResponse<{ is_pinned: boolean }>>(`/feed/${postId}/pin/`).then((r) => r.data),

  unsave: (postId: string) =>
    apiClient.delete(`/feed/${postId}/save/`).then((r) => r.data),

  /** Record an outbound share. Returns the authoritative share count. */
  sharePost: (postId: string, channel?: string) =>
    apiClient.post<ApiResponse<{ share_count: number; code: string }>>(
      `/feed/${postId}/share/`,
      channel ? { channel } : {},
    ).then((r) => r.data),

  /** Get community posts. */
  getCommunityPosts: (id: string, cursor?: string) => {
    const url = id === 'all' ? '/communities/posts/' : `/communities/${id}/posts/`;
    return apiClient.get<ApiResponse<Post[]>>(url, { params: { cursor } }).then((r) => r.data);
  },

  /** Download post media (proxy through backend to avoid CORS, adds watermark). */
  downloadPostMedia: (postId: string) =>
    apiClient.get(`/feed/${postId}/download/`, { responseType: 'blob' }).then((r) => r.data),

  /**
   * Compose a branded video card for a post.
   *
   * The browser renders the card chrome; the backend composites the whole
   * clip (with its original audio) into it with ffmpeg. The render takes
   * about as long as the clip, so this starts a job and the caller polls
   * `getVideoShareCard` for the finished file.
   */
  createVideoShareCard: (postId: string, layers: {
    base: Blob;
    over: Blob;
    rect: string;
    radius: number;
  }) => {
    const form = new FormData();
    form.append('base', layers.base, 'base.png');
    form.append('over', layers.over, 'over.png');
    form.append('rect', layers.rect);
    form.append('radius', String(layers.radius));
    return apiClient
      .post<ApiResponse<{ job_id: string; status: string }>>(
        `/feed/${postId}/video-card/`,
        form,
        { headers: { 'Content-Type': 'multipart/form-data' }, timeout: 120000 },
      )
      .then((r) => r.data.data);
  },

  /** Poll a video card job. Resolves with the rendered MP4 once ready. */
  getVideoShareCard: (postId: string, jobId: string) =>
    apiClient
      .get(`/feed/${postId}/video-card/${jobId}/`, { responseType: 'blob', timeout: 120000 })
      .then((r) => r.data as Blob),

  /** Recent sharers, followed-first. Silent-friendly. */
  getPostShares: (postId: string) =>
    apiClient.get<ApiResponse<Array<{
      username: string; display_name: string; avatar_url: string;
      channel: string; shared_at: string; followed_by_viewer: boolean;
    }>>>(`/feed/${postId}/shares/`).then((r) => r.data),

  /** Attribute a tracked-link open (public; recipients may be logged out). */
  openSharedLink: (code: string) =>
    apiClient.post<ApiResponse<{ post_id: string; post_type: string }>>(
      `/s/${code}/open/`, {},
    ).then((r) => r.data),

  /** Record a qualified view (server throttles duplicates). Silent-friendly. */
  recordView: (postId: string) =>
    apiClient.post<ApiResponse<{ view_count: number }>>(`/feed/${postId}/view/`).then((r) => r.data),

  /** Hide a post from the viewer's feed ("Not interested"). Defensive: the
   *  backend may still be landing this — callers must handle 404 by keeping
   *  the card and surfacing the server message. */
  hidePost: (postId: string) =>
    apiClient.post<ApiResponse<{ hidden?: boolean }>>(`/feed/${postId}/hide/`).then((r) => r.data),

  /** Undo a hide (restores the post to the viewer's feed). */
  unhidePost: (postId: string) =>
    apiClient.delete<ApiResponse<{ hidden?: boolean }>>(`/feed/${postId}/hide/`).then((r) => r.data),

  /** Mute a creator ("Don't suggest this creator"). Defensive: may 404 while
   *  the backend lands — callers must not remove cards on failure. */
  muteAuthor: (username: string) =>
    apiClient.post<ApiResponse<null>>(`/profiles/${encodeURIComponent(username)}/mute/`).then((r) => r.data),

  /** Undo a creator mute. */
  unmuteAuthor: (username: string) =>
    apiClient.delete<ApiResponse<null>>(`/profiles/${encodeURIComponent(username)}/unmute/`).then((r) => r.data),

  /** File a moderation report against a user/post. target_user is the author's
   *  user id (fall back to username only if the id is unknown — the server
   *  validates). */
  submitReport: (payload: { target_user: string; reason: string; description?: string; content_url?: string }) =>
    apiClient.post<ApiResponse<{ id?: string }>>('/moderation/reports/', payload).then((r) => r.data),

  /** Owner-only per-post aggregates. May 404 while the backend lands. */
  getCreatorInsights: () =>
    apiClient.get<ApiResponse<{ items: CreatorInsightItem[]; summary?: CreatorInsightSummary }>>('/feed/creator/insights/').then((r) => r.data),

  getSaved: (collection?: string) =>
    apiClient.get<ApiResponse<Post[]>>('/feed/saved/', { params: collection ? { collection } : {} }).then((r) => r.data),

  getDrafts: () =>
    apiClient.get<ApiResponse<unknown[]>>('/feed/drafts/').then((r) => r.data),

  /** One draft, with the source it shares — used to review it in the composer. */
  getDraft: (draftId: string) =>
    apiClient.get<ApiResponse<SharedDraft>>(`/feed/drafts/${draftId}/`).then((r) => r.data.data),

  saveDraft: (data: Record<string, unknown>) =>
    apiClient.post<ApiResponse<unknown>>('/feed/drafts/', data).then((r) => r.data),

  deleteDraft: (draftId: string) =>
    apiClient.delete(`/feed/drafts/${draftId}/`).then((r) => r.data),

  /** Upload composer media immediately so drafts can reference stable URLs. */
  uploadPostMedia: (
    file: File,
    opts?: {
      onProgress?: (progress: { pct: number; loadedBytes: number; totalBytes: number }) => void;
      signal?: AbortSignal;
    },
  ) => {
    const form = new FormData();
    form.append('file', file);
    return apiClient
      .post<ApiResponse<{ url: string; mime: string; file_name: string; size: number }>>(
        '/messaging/upload/',
        form,
        {
          headers: { 'Content-Type': 'multipart/form-data' },
          timeout: 60_000,
          onUploadProgress: (e: AxiosProgressEvent) => {
            if (opts?.onProgress && e.total) {
              opts.onProgress({
                pct: Math.min(100, Math.round((e.loaded / e.total) * 100)),
                loadedBytes: e.loaded,
                totalBytes: e.total,
              });
            }
          },
          ...(opts?.signal ? { signal: opts.signal } : {}),
        },
      )
      .then((r) => r.data);
  },

  /** Request signed Cloudinary upload params (503 ⇒ direct-upload fallback). */
  signUpload: (resource_type: 'image' | 'video', filename: string) =>
    apiClient
      .post<ApiResponse<SignUploadData>>('/uploads/sign/', { resource_type, filename })
      .then((r) => r.data),

  /** In-studio auto-captions: upload the still-editing video for whisper. */
  transcribeStudioMedia: (file: File, opts?: { signal?: AbortSignal }) => {
    const form = new FormData();
    form.append('media', file);
    return apiClient
      .post<ApiResponse<{ segments: Array<{ start_ms: number; end_ms: number; text: string }>; language: string; duration_ms: number }>>(
        '/feed/studio/transcribe/',
        form,
        {
          // apiClient defaults to application/json; without this override,
          // axios serializes FormData to JSON and Django receives no file.
          headers: { 'Content-Type': 'multipart/form-data' },
          signal: opts?.signal,
          timeout: 240_000,
        },
      )
      .then((r) => r.data);
  },

  listSounds: (params?: { q?: string; ordering?: SoundOrdering }) =>
    apiClient.get<ApiResponse<Sound[]>>('/sounds/', { params }).then((r) => r.data),

  createOriginalSound: (payload: { name: string; audio_url: string; duration_ms?: number; original_post?: boolean }) =>
    apiClient.post<ApiResponse<Sound>>('/sounds/', payload).then((r) => r.data),

  /** Count a usage when a sound is selected in the create studio. */
  useSound: (soundId: string) =>
    apiClient.post<ApiResponse<unknown>>(`/sounds/${soundId}/use/`).then((r) => r.data),

  analyzeWorkout: () =>
    apiClient.get<ApiResponse<any>>('/feed/workout/analyze/').then((r) => r.data),

  getHealthInsights: (period: 'weekly' | 'monthly' = 'weekly') =>
    apiClient.get<ApiResponse<any>>('/feed/health-insights/', { params: { period } }).then((r) => r.data),

  analyzeWorkoutForm: (file: File, exercise?: string) => {
    const formData = new FormData();
    formData.append(file.type.startsWith('video/') ? 'video' : 'image', file);
    if (exercise) formData.append('exercise', exercise);
    return apiClient.post<ApiResponse<any>>('/feed/workout-form/', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 120000,
    }).then((r) => r.data);
  },
};

/** Report reasons mirrored from backend ModerationReport.REPORT_REASONS. */
export const REPORT_REASONS = [
  { value: 'spam', label: 'Spam' },
  { value: 'harassment', label: 'Harassment' },
  { value: 'hate_speech', label: 'Hate Speech' },
  { value: 'nudity', label: 'Nudity / Sexual Content' },
  { value: 'adult_ungated', label: 'Adult Content Outside Mature Category' },
  { value: 'violence', label: 'Violence' },
  { value: 'misinformation', label: 'Misinformation' },
  { value: 'impersonation', label: 'Impersonation' },
  { value: 'other', label: 'Other' },
] as const;

export type ReportReason = (typeof REPORT_REASONS)[number]['value'];
