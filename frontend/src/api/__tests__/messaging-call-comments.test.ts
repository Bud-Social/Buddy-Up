import { describe, expect, it, vi, beforeEach } from 'vitest';
import { apiClient } from '@/api/client';
import {
  messagingApi,
  isServerConfirmedVideoSwitch,
  threadRootId,
  buildFeedCommentPayload,
  buildCommunityCommentPayload,
  buildReplyPayload,
} from '@/api/messaging';

vi.mock('@/api/client', () => ({
  apiClient: { post: vi.fn(), get: vi.fn() },
}));

const postMock = apiClient.post as unknown as ReturnType<typeof vi.fn>;
const getMock = apiClient.get as unknown as ReturnType<typeof vi.fn>;

beforeEach(() => {
  vi.clearAllMocks();
  postMock.mockResolvedValue({ data: { success: true, data: { status: 'received' } } });
  getMock.mockResolvedValue({ data: { success: true, data: { status: 'ready', recording_url: 'https://example.com/rec.webm' } } });
});

describe('call switch REST helper', () => {
  it('posts {accept} to the conversation switch endpoint', async () => {
    postMock.mockResolvedValue({ data: { success: true, data: { call_type: 'video', accepted: true } } });
    await messagingApi.switchCallType('convo-1', true);
    expect(postMock).toHaveBeenCalledWith(
      '/messaging/conversations/convo-1/calls/session/switch/',
      { accept: true },
    );
    await messagingApi.switchCallToVideo('convo-1', false);
    expect(postMock).toHaveBeenCalledWith(
      '/messaging/conversations/convo-1/calls/session/switch/',
      { accept: false },
    );
  });

  it('confirms a video switch only from a server-confirmed session type', () => {
    expect(isServerConfirmedVideoSwitch({ data: { call_type: 'video', accepted: true } })).toBe(true);
    expect(isServerConfirmedVideoSwitch({ call_type: 'video' })).toBe(true);
    expect(isServerConfirmedVideoSwitch({ data: { call_type: 'audio', accepted: false } })).toBe(false);
    expect(isServerConfirmedVideoSwitch({ data: { call_type: 'video', accepted: false } })).toBe(false);
    expect(isServerConfirmedVideoSwitch(null)).toBe(false);
    expect(isServerConfirmedVideoSwitch(undefined)).toBe(false);
    expect(isServerConfirmedVideoSwitch({})).toBe(false);
  });
});

describe('call recording helpers', () => {
  it('starts/stops egress recording on the session endpoint and unwraps the payload', async () => {
    postMock.mockResolvedValueOnce({ data: { success: true, data: { status: 'recording', recording_url: null } } });
    const started = await messagingApi.startCallRecording('sess-1');
    expect(postMock).toHaveBeenCalledWith('/messaging/calls/session/sess-1/recording/', { action: 'start' });
    expect(started).toEqual({ status: 'recording', recording_url: null });

    postMock.mockResolvedValueOnce({ data: { success: true, data: { recording_status: 'ready', recording_url: 'https://example.com/a.webm' } } });
    const stopped = await messagingApi.stopCallRecording('sess-1');
    expect(postMock).toHaveBeenCalledWith('/messaging/calls/session/sess-1/recording/', { action: 'stop' });
    expect(stopped).toEqual({ status: 'ready', recording_url: 'https://example.com/a.webm' });
  });

  it('polls recording status via GET', async () => {
    const st = await messagingApi.getCallRecording('sess-1');
    expect(getMock).toHaveBeenCalledWith('/messaging/calls/session/sess-1/recording/');
    expect(st.recording_url).toBe('https://example.com/rec.webm');
  });
});

describe('comment report flow', () => {
  it('posts {reason} to the feed comment report endpoint', async () => {
    const res = await messagingApi.reportFeedComment('post-9', 'comment-3', 'spam');
    expect(postMock).toHaveBeenCalledWith(
      '/feed/posts/post-9/comments/comment-3/report/',
      { reason: 'spam' },
    );
    expect(res.data).toEqual({ status: 'received' });
  });
});

describe('reply payload builder', () => {
  it('flattens reply-to-reply to the thread root', () => {
    expect(threadRootId({ id: 'root' })).toBe('root');
    expect(threadRootId({ id: 'reply-1', parent_id: 'root' })).toBe('root');
    expect(threadRootId({ id: 'reply-2', reply_to_id: 'root' })).toBe('root');
    expect(threadRootId(null)).toBe('');
  });

  it('text-only reply carries body + root parent and no media fields', () => {
    const payload = buildFeedCommentPayload({
      target: { id: 'reply-1', parent_id: 'root-1' },
      body: '  nice one  ',
    });
    expect(payload).toEqual({ body: 'nice one', parent_id: 'root-1' });
    expect(payload).not.toHaveProperty('media_type');
    expect(payload).not.toHaveProperty('media_url');
    expect(payload).not.toHaveProperty('sticker_pack');
  });

  it('media-only reply carries the root parent and media, with no body field', () => {
    const payload = buildFeedCommentPayload({
      target: { id: 'root-1' },
      body: '',
      media: { media_type: 'image', media_url: 'https://example.com/x.png', sticker_pack: '' },
    });
    expect(payload).toEqual({
      parent_id: 'root-1',
      media_type: 'image',
      media_url: 'https://example.com/x.png',
    });
    expect(payload).not.toHaveProperty('body');
  });

  it('text + media reply carries both, with sticker_pack only when set', () => {
    const withPack = buildReplyPayload({
      target: { id: 'r', reply_to_id: 'root' },
      body: 'this one',
      media: { media_type: 'sticker', media_url: 'https://example.com/s.webm', sticker_pack: 'video' },
      parentKey: 'reply_to_id',
    });
    expect(withPack).toEqual({
      body: 'this one',
      reply_to_id: 'root',
      media_type: 'sticker',
      media_url: 'https://example.com/s.webm',
      sticker_pack: 'video',
    });
  });

  it('community payloads use reply_to_id as the parent key', () => {
    const payload = buildCommunityCommentPayload({
      target: { id: 'reply-1', reply_to_id: 'root-2' },
      media: { media_type: 'gif', media_url: 'https://example.com/g.gif' },
    });
    expect(payload).toEqual({
      reply_to_id: 'root-2',
      media_type: 'gif',
      media_url: 'https://example.com/g.gif',
    });
  });
});
