import { describe, expect, it } from 'vitest';
import {
  VIDEO_SWITCH_PENDING_TIMEOUT_MS,
  isLocalVideoPublication,
  nextCallTypeAfterLocalTrack,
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
});
