import { describe, expect, it } from 'vitest';
import {
  VIDEO_SWITCH_PENDING_TIMEOUT_MS,
  CALL_EVENTS_TOPIC,
  buildCallTextPayload,
  isLocalVideoPublication,
  nextCallTypeAfterLocalTrack,
  nextCallTypeAfterSwitchTimeout,
  parseIncomingCallPayload,
  parseRemoteCallEvent,
} from '../useLiveKitCall';

describe('video-switch call-type flip', () => {
  it('flips an audio call to video when the local camera track publishes', () => {
    expect(isLocalVideoPublication({ source: 'camera' })).toBe(true);
    expect(nextCallTypeAfterLocalTrack('audio', { source: 'camera' })).toBe('video');
    expect(nextCallTypeAfterLocalTrack('video', { source: 'camera' })).toBe('video');
  });

  it('does not flip for microphone or screen-share publications', () => {
    expect(isLocalVideoPublication({ source: 'microphone', kind: 'audio' })).toBe(false);
    expect(isLocalVideoPublication({ source: 'screen_share', kind: 'video' })).toBe(false);
    expect(nextCallTypeAfterLocalTrack('audio', { source: 'screen_share', kind: 'video' })).toBe('audio');
    expect(nextCallTypeAfterLocalTrack('audio', { source: 'microphone' })).toBe('audio');
  });

  it('falls back to track kind when no source is reported, and ignores nulls', () => {
    expect(isLocalVideoPublication({ kind: 'video' })).toBe(true);
    expect(isLocalVideoPublication({ track: { kind: 'video' } })).toBe(true);
    expect(isLocalVideoPublication({ kind: 'audio' })).toBe(false);
    expect(isLocalVideoPublication(null)).toBe(false);
    expect(isLocalVideoPublication(undefined)).toBe(false);
    expect(nextCallTypeAfterLocalTrack('audio', null)).toBe('audio');
  });

  it('clears a pending switch request after a bounded timeout', () => {
    expect(VIDEO_SWITCH_PENDING_TIMEOUT_MS).toBeGreaterThan(0);
    expect(VIDEO_SWITCH_PENDING_TIMEOUT_MS).toBeLessThanOrEqual(60_000);
  });

  it('timeout fallback promotes only when the camera actually published', () => {
    expect(nextCallTypeAfterSwitchTimeout('audio', true)).toBe('video');
    expect(nextCallTypeAfterSwitchTimeout('audio', false)).toBe('audio');
    expect(nextCallTypeAfterSwitchTimeout('video', false)).toBe('video');
  });
});

describe('in-call text wire format', () => {
  it('builds the frozen payload {kind,text,from,final,at} with a display-name sender', () => {
    const payload = buildCallTextPayload({ text: '  hello there  ', from: 'Sam Fit ', at: 1234 });
    expect(payload).toEqual({
      kind: 'text',
      text: 'hello there',
      from: 'Sam Fit',
      final: true,
      at: 1234,
    });
    expect(CALL_EVENTS_TOPIC).toBe('call-events');
  });

  it('parses a Flutter-shaped payload, tolerating an extra topic field', () => {
    // Exact shape Flutter's sendCallText publishes, plus a topic field some
    // senders stamp on the frame itself.
    const flutterFrame = {
      kind: 'text',
      text: 'Switching now',
      from: 'Alex Runner',
      final: true,
      at: 1720000000000,
      topic: 'call-events',
    };
    expect(parseRemoteCallEvent(flutterFrame, 'user-123')).toEqual({
      kind: 'text',
      text: 'Switching now',
      from: 'Alex Runner',
      final: true,
      at: 1720000000000,
    });
  });

  it('rejects other topics, unknown kinds, and blank text', () => {
    expect(parseRemoteCallEvent({ kind: 'text', text: 'hi', from: 'A', topic: 'presence' })).toBeNull();
    expect(parseRemoteCallEvent({ kind: 'reaction', text: 'hi', from: 'A' })).toBeNull();
    expect(parseRemoteCallEvent({ kind: 'text', text: '   ', from: 'A' })).toBeNull();
    expect(parseRemoteCallEvent({ kind: 'caption', text: 'hey' }, 'user-9')).toMatchObject({
      kind: 'caption',
      from: 'user-9',
    });
  });
});

describe('parseIncomingCallPayload', () => {
  it('tolerates a missing session id and user_id sender forms (add-buddy ring)', () => {
    const parsed = parseIncomingCallPayload({
      type: 'incoming_call',
      conversation_id: 'convo-1',
      call_type: 'video',
      user_id: 'buddy-9',
      from_display_name: 'Jo',
      is_buddies_call: true,
      participants: [
        { user_id: 'u1', display_name: 'Jo' },
        { buddy_user_id: 'u2', display_name: 'Sam' },
      ],
    });
    expect(parsed).toMatchObject({
      conversation_id: 'convo-1',
      call_type: 'video',
      from_user_id: 'buddy-9',
      from_display_name: 'Jo',
      is_buddies_call: true,
    });
    expect(parsed?.session_id).toBeUndefined();
    expect(parsed?.participants?.map((p) => p.user_id)).toEqual(['u1', 'u2']);
  });

  it('unwraps the data envelope and camelCase sessionId', () => {
    const parsed = parseIncomingCallPayload({
      type: 'event_notification',
      data: {
        conversationId: 'convo-2',
        sessionId: 'sess-2',
        fromUserId: 'u7',
        callType: 'audio',
      },
    });
    expect(parsed).toMatchObject({
      conversation_id: 'convo-2',
      session_id: 'sess-2',
      from_user_id: 'u7',
      call_type: 'audio',
    });
  });

  it('returns null without a conversation id', () => {
    expect(parseIncomingCallPayload({ call_type: 'video' })).toBeNull();
    expect(parseIncomingCallPayload(null)).toBeNull();
    expect(parseIncomingCallPayload('incoming_call')).toBeNull();
  });
});
