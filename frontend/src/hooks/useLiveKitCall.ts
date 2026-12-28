/**
 * useLiveKitCall – multi-party audio/video calls for conversations,
 * powered by the self-hosted LiveKit SFU.
 *
 * Flow:
 *   join(conversationId, type)  → POST /calls/session/ (membership-checked,
 *                                 short-lived token) → connect room, publish media
 *   leave()                     → DELETE /calls/session/ (server ends session
 *                                 when last participant leaves)
 *
 * Participants are exposed as opaque objects so UI components can attach
 * tracks without importing livekit-client statically (keeps chunks lean).
 */
import { useCallback, useEffect, useRef, useState } from 'react';
import { messagingApi } from '@/api/messaging';
import { useAuthStore } from '@/store/authStore';

import type { CallSessionCredentials, CallParticipantInfo } from '@/api/messaging';

/**
 * Call phases, mirroring the Flutter client:
 * idle → calling (outgoing ringing) → connecting (accepted, joining the
 * room) → in_call → ended. Incoming ringing uses 'ringing'; accepting a
 * call enters at 'connecting'.
 */
export type LkCallState = 'idle' | 'calling' | 'ringing' | 'connecting' | 'in_call' | 'ended';

/** Events other participants publish over the room's data channel. */
export interface RemoteCallEvent {
  kind: 'text' | 'caption';
  text: string;
  from: string;
  final?: boolean;
  at: number;
}

/** Minimal shape of a livekit participant we hand to the UI (opaque). */
export interface CallTile {
  identity: string;
  name: string;
  avatarUrl: string;
  isLocal: boolean;
  /** Opaque LocalParticipant | RemoteParticipant – attach tracks in the UI. */
  participant: unknown;
  isAudioEnabled: boolean;
  isVideoEnabled: boolean;
  isScreenSharing: boolean;
}

/** How long a video-switch request stays "pending" before it clears itself. */
export const VIDEO_SWITCH_PENDING_TIMEOUT_MS = 30_000;

/** Minimal shape of a LiveKit track publication we inspect for the switch. */
export interface LocalTrackPublicationLike {
  source?: string;
  kind?: string;
  track?: { kind?: string } | null;
}

/**
 * True when a *local* publication is a camera video track. Screen-share
 * publications also carry kind "video", so the source wins when present:
 * only the camera flips an audio call into a video call.
 */
export function isLocalVideoPublication(pub: LocalTrackPublicationLike | null | undefined): boolean {
  if (!pub) return false;
  if (pub.source === 'camera') return true;
  if (pub.source === 'screen_share' || pub.source === 'screen_share_audio') return false;
  return pub.kind === 'video' || pub.track?.kind === 'video';
}

/** The call type after a local track publishes: a camera track promotes to video. */
export function nextCallTypeAfterLocalTrack(
  current: 'audio' | 'video',
  pub: LocalTrackPublicationLike | null | undefined,
): 'audio' | 'video' {
  return isLocalVideoPublication(pub) ? 'video' : current;
}

/**
 * Timeout fallback for a pending voice→video switch (Flutter parity): the
 * pending flag always clears, but if our camera actually published while we
 * waited the call is video for real and the type promotes instead of
 * snapping back to the audio controls.
 */
export function nextCallTypeAfterSwitchTimeout(
  current: 'audio' | 'video',
  localCameraPublished: boolean,
): 'audio' | 'video' {
  return localCameraPublished ? 'video' : current;
}

/** Data-channel topic every client publishes call text/captions under. */
export const CALL_EVENTS_TOPIC = 'call-events';

/**
 * The frozen in-call text payload: {kind:'text', text, from, final, at}.
 * `from` is the sender's display name so the other client (Flutter renders
 * `map['from']` verbatim) shows a name, never a bare participant id.
 */
export function buildCallTextPayload(opts: {
  text: string;
  from: string;
  final?: boolean;
  at?: number;
}): { kind: 'text'; text: string; from: string; final: boolean; at: number } {
  return {
    kind: 'text',
    text: opts.text.trim().slice(0, 300),
    from: opts.from.trim() || 'You',
    final: opts.final ?? true,
    at: opts.at ?? Date.now(),
  };
}

/**
 * Parse a remote data-channel payload into a call event, tolerating the
 * Flutter-shaped frame ({kind,text,from,final,at} — plus an optional
 * `topic:'call-events'` field some senders include). Returns null for
 * anything that is not a text/caption event on our topic.
 */
export function parseRemoteCallEvent(
  raw: unknown,
  senderIdentity?: string | null,
): RemoteCallEvent | null {
  if (!raw || typeof raw !== 'object') return null;
  const parsed = raw as Partial<RemoteCallEvent> & { topic?: unknown; at?: unknown };
  if (parsed.topic !== undefined && parsed.topic !== CALL_EVENTS_TOPIC) return null;
  if (parsed.kind !== 'text' && parsed.kind !== 'caption') return null;
  if (typeof parsed.text !== 'string' || !parsed.text.trim()) return null;
  const atNum = typeof parsed.at === 'number' && Number.isFinite(parsed.at)
    ? parsed.at
    : typeof parsed.at === 'string'
      ? Date.parse(parsed.at)
      : NaN;
  return {
    kind: parsed.kind,
    text: parsed.text.slice(0, 300),
    from: String(parsed.from ?? senderIdentity ?? 'Someone') || 'Someone',
    final: Boolean(parsed.final),
    at: Number.isFinite(atNum) ? atNum : Date.now(),
  };
}

/** Normalized incoming-call invite (session id is optional on the add path). */
export interface NormalizedIncomingCall {
  conversation_id: string;
  session_id?: string;
  call_type: 'audio' | 'video';
  from_user_id: string;
  from_username: string;
  from_display_name: string;
  from_avatar_url: string;
  is_buddies_call?: boolean;
  participants?: Array<{
    user_id: string;
    display_name?: string;
    username?: string;
    avatar_url?: string;
  }>;
}

const str = (...vals: unknown[]): string => {
  for (const v of vals) {
    if (typeof v === 'string' && v.trim()) return v;
    if (typeof v === 'number' && Number.isFinite(v)) return String(v);
  }
  return '';
};

/**
 * Tolerate every incoming_call/add payload shape in the wild: a nested
 * `data` envelope or bare fields, `session_id`/`sessionId` (optional — the
 * add-buddy ring may omit it), sender id as `from_user_id`/`user_id`/
 * `fromUserId`, and participant ids as `user_id`/`buddy_user_id`/`id`.
 */
export function parseIncomingCallPayload(raw: unknown): NormalizedIncomingCall | null {
  if (!raw || typeof raw !== 'object') return null;
  const env = raw as Record<string, unknown>;
  const inner = (env.data && typeof env.data === 'object' ? env.data : env) as Record<string, unknown>;
  const conversationId = str(inner.conversation_id, inner.conversationId);
  if (!conversationId) return null;
  const sessionId = str(inner.session_id, inner.sessionId, inner.sessionID);
  const participantsRaw = Array.isArray(inner.participants) ? inner.participants : undefined;
  return {
    conversation_id: conversationId,
    ...(sessionId ? { session_id: sessionId } : {}),
    call_type: inner.call_type === 'video' || inner.callType === 'video' ? 'video' : 'audio',
    from_user_id: str(inner.from_user_id, inner.fromUserId, inner.user_id, inner.userId),
    from_username: str(inner.from_username, inner.fromUsername, inner.username),
    from_display_name: str(inner.from_display_name, inner.fromDisplayName, inner.display_name),
    from_avatar_url: str(inner.from_avatar_url, inner.fromAvatarUrl, inner.avatar_url),
    ...(inner.is_buddies_call || inner.isBuddiesCall ? { is_buddies_call: true } : {}),
    ...(participantsRaw
      ? {
          participants: participantsRaw
            .filter((p): p is Record<string, unknown> => !!p && typeof p === 'object')
            .map((p) => ({
              user_id: str(p.user_id, p.buddy_user_id, p.from_user_id, p.id),
              display_name: str(p.display_name, p.from_display_name),
              username: str(p.username, p.from_username),
              avatar_url: str(p.avatar_url, p.from_avatar_url),
            }))
            .filter((p) => p.user_id),
        }
      : {}),
  };
}

function flagsOf(participant: any): Pick<CallTile, 'isAudioEnabled' | 'isVideoEnabled' | 'isScreenSharing'> {
  const p = participant as {
    isMicrophoneEnabled?: boolean;
    isCameraEnabled?: boolean;
    getTrackPublication?: (src: string) => { isEnabled?: boolean } | undefined;
  };
  return {
    isAudioEnabled: p.isMicrophoneEnabled ?? false,
    isVideoEnabled: p.isCameraEnabled ?? false,
    isScreenSharing:
      !!p.getTrackPublication?.('screen_share')?.isEnabled,
  };
}

export function useLiveKitCall(conversationId: string | null) {
  const profile = useAuthStore((s) => s.profile);

  const [callState, setCallState] = useState<LkCallState>('idle');
  const [callType, setCallType] = useState<'audio' | 'video'>('audio');
  const [tiles, setTiles] = useState<CallTile[]>([]);
  const [cameraError, setCameraError] = useState<string | null>(null);
  const [callError, setCallError] = useState<string | null>(null);
  const [sessionId, setSessionId] = useState<string | null>(null);
  const [remoteCallEvent, setRemoteCallEvent] = useState<RemoteCallEvent | null>(null);
  const [switchPending, setSwitchPending] = useState(false);

  const roomRef = useRef<any>(null);
  const switchTimeoutRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const attemptRef = useRef(0);
  const convoRef = useRef<string | null>(conversationId);
  convoRef.current = conversationId;

  const myUserId = profile?.user_id ?? '';

  const rebuildTiles = useCallback((room: any) => {
    const local = room.localParticipant;
    const next: CallTile[] = [
      {
        identity: String(local.identity),
        name: local.name || 'You',
        avatarUrl: '',
        isLocal: true,
        participant: local,
        ...flagsOf(local),
      },
      ...Array.from(room.remoteParticipants.values()).map((rp: any) => ({
        identity: String(rp.identity),
        name: rp.name || rp.identity,
        avatarUrl: rp.metadata || '',
        isLocal: false,
        participant: rp,
        ...flagsOf(rp),
      })),
    ];
    setTiles(next);
  }, []);

  /** Clear a pending video-switch request (answered, declined, or timed out). */
  const clearVideoSwitchPending = useCallback(() => {
    if (switchTimeoutRef.current) {
      clearTimeout(switchTimeoutRef.current);
      switchTimeoutRef.current = null;
    }
    setSwitchPending(false);
  }, []);

  /** Mark a video switch as awaiting the other side; auto-clears on timeout. */
  const beginVideoSwitch = useCallback(() => {
    setSwitchPending(true);
    if (switchTimeoutRef.current) clearTimeout(switchTimeoutRef.current);
    switchTimeoutRef.current = setTimeout(() => {
      switchTimeoutRef.current = null;
      // Timeout fallback: pending always clears; if the camera published in
      // the meantime the call is genuinely video, so promote the type too.
      const cameraLive = !!roomRef.current?.localParticipant?.isCameraEnabled;
      setCallType((current) => nextCallTypeAfterSwitchTimeout(current, cameraLive));
      setSwitchPending(false);
    }, VIDEO_SWITCH_PENDING_TIMEOUT_MS);
  }, []);

  /**
   * Flip the call to video immediately. The call state is left untouched —
   * an in-progress call stays `in_call`; only the type (and therefore the
   * controls/layout derived from it) changes.
   */
  const promoteToVideoCall = useCallback(() => {
    setCallType('video');
    setCallState((s) => (s === 'in_call' ? 'in_call' : s));
    clearVideoSwitchPending();
  }, [clearVideoSwitchPending]);

  const cleanupRoom = useCallback(() => {
    attemptRef.current += 1;
    try {
      roomRef.current?.disconnect();
    } catch { /* noop */ }
    roomRef.current = null;
    setTiles([]);
    clearVideoSwitchPending();
  }, [clearVideoSwitchPending]);

  // Leave (server-side) when unmounting mid-call.
  useEffect(() => () => {
    const convo = convoRef.current;
    if (roomRef.current && convo) {
      messagingApi.leaveCall(convo).catch(() => {});
    }
    cleanupRoom();
  }, [cleanupRoom]);

  /** Start or join the conversation's call. `isIncoming` = we accepted a
   *  ringing call, so we start in 'connecting' instead of 'calling'. */
  const join = useCallback(async (
    type: 'audio' | 'video',
    opts?: { isIncoming?: boolean },
  ): Promise<boolean> => {
    const convo = convoRef.current;
    if (!convo || roomRef.current) return false;
    setCallType(type);
    clearVideoSwitchPending();
    setCameraError(null);
    setCallError(null);
    setCallState(opts?.isIncoming ? 'connecting' : 'calling');
    const attempt = ++attemptRef.current;

    let creds: CallSessionCredentials;
    try {
      const res = await messagingApi.startOrJoinCall(convo, type);
      creds = res.data as CallSessionCredentials;
    } catch (err: any) {
      setCallError(err?.response?.data?.message || 'Could not start the call. Please try again.');
      setCallState('idle');
      return false;
    }
    if (!creds?.livekit?.url || !creds?.livekit?.token || attempt !== attemptRef.current) {
      setCallError((creds as any)?.livekit?.error || 'Call service is unavailable right now. Please try again later.');
      setCallState('idle');
      return false;
    }
    setSessionId(creds.session_id);

    const { Room, VideoPresets } = await import('livekit-client');
    if (attempt !== attemptRef.current) return false;
    const room = new Room({
      adaptiveStream: true,
      dynacast: true,
      videoCaptureDefaults: { resolution: VideoPresets.h720.resolution },
    });
    roomRef.current = room;

    const onChange = () => rebuildTiles(room);
    // Phase machine (mirrors Flutter): outgoing stays `calling` while alone in
    // the room (ringing). It only moves to `connecting` once a remote joins, and
    // to `in_call` once our transport is up with someone present or remote media
    // flows. Incoming accepts start at `connecting` and promote to `in_call`
    // when connected with a remote / when a remote track arrives.
    const maybeInCall = () => {
      if (attempt !== attemptRef.current) return;
      const hasRemote = room.remoteParticipants.size > 0;
      setCallState((s) => {
        if (s === 'connecting' && hasRemote) return 'in_call';
        if (s === 'calling' && hasRemote) return 'in_call';
        return s;
      });
    };
    const onParticipantConnected = () => {
      onChange();
      if (attempt !== attemptRef.current) return;
      setCallState((s) => (s === 'calling' ? 'connecting' : s));
      maybeInCall();
    };
    const onTrackSubscribed = () => {
      onChange();
      if (attempt !== attemptRef.current) return;
      setCallState((s) => (s === 'connecting' ? 'in_call' : s));
      maybeInCall();
    };
    const onLocalTrackPublished = (publication: LocalTrackPublicationLike) => {
      onChange();
      // Our camera publishing after an accepted voice→video switch flips the
      // call type right away (state stays in_call) so controls/layout switch
      // without waiting for a re-render from elsewhere.
      if (attempt === attemptRef.current && isLocalVideoPublication(publication)) {
        promoteToVideoCall();
      }
    };
    room
      .on('participantConnected', onParticipantConnected)
      .on('participantDisconnected', onChange)
      .on('trackSubscribed', onTrackSubscribed)
      .on('trackUnsubscribed', onChange)
      .on('trackPublished', onChange)
      .on('localTrackPublished', onLocalTrackPublished)
      .on('trackUnpublished', onChange)
      .on('trackMuted', onChange)
      .on('trackUnmuted', onChange)
      .on('dataReceived', (payload: Uint8Array, participant?: { identity?: string }) => {
        try {
          const parsed = JSON.parse(new TextDecoder().decode(payload)) as unknown;
          const event = parseRemoteCallEvent(parsed, participant?.identity);
          if (event) setRemoteCallEvent(event);
        } catch { /* not a call event — ignore */ }
      })
      .on('connected', () => {
        // Connected to the SFU. An outgoing caller with no one else in the room
        // is still ringing — stay in `calling` until a remote joins/subscribes.
        if (attempt !== attemptRef.current) return;
        onChange();
        const hasRemote = room.remoteParticipants.size > 0;
        setCallState((s) => {
          if (s === 'connecting' && hasRemote) return 'in_call';
          // Outgoing (calling) + no remote yet => keep ringing.
          return s;
        });
      })
      .on('connectionStateChanged', (state: string) => {
        if (state === 'disconnected') {
          if (attempt === attemptRef.current) {
            setCallState('ended');
            setTimeout(() => setCallState((s) => (s === 'ended' ? 'idle' : s)), 1500);
          }
        }
      });

    try {
      await room.connect(creds.livekit.url, creds.livekit.token);
    } catch (err) {
      if (attempt === attemptRef.current) {
        const msg = err instanceof Error ? err.message : String(err);
        const isAuthError = /401|unauthori[sz]ed|permission|token|invalid/i.test(msg);
        cleanupRoom();
        setCallError(
          isAuthError
            ? 'Call could not be authenticated. Please retry. If it keeps happening, the call service may need to be reconfigured.'
            : 'Could not connect to the call. Please check your connection and try again.',
        );
        setCallState('idle');
      }
      return false;
    }
    if (attempt !== attemptRef.current) {
      room.disconnect();
      return false;
    }

    // Publish local media. Video calls fall back to audio-only gracefully.
    let micOk = false;
    let camOk = false;
    try {
      if (type === 'video') {
        await room.localParticipant.enableCameraAndMicrophone();
        micOk = true; camOk = true;
      } else {
        await room.localParticipant.setMicrophoneEnabled(true);
        micOk = true;
      }
    } catch (err) {
      const name = (err as { name?: string })?.name;
      if (type === 'video') {
        try {
          await room.localParticipant.setMicrophoneEnabled(true);
          micOk = true;
          camOk = false;
          setCameraError(name === 'NotAllowedError' ? 'Camera permission denied' : 'Camera unavailable');
        } catch {
          setCameraError('Microphone unavailable — joined listen-only');
        }
      } else {
        setCameraError('Microphone unavailable — joined listen-only');
      }
    }

    rebuildTiles(room);
    void camOk; void micOk;
    // Do NOT force in_call: an outgoing caller with no remote participant is
    // still ringing. Promote only when someone is already in the room (e.g.
    // accepting into an active call / rejoin). Otherwise the room events above
    // (participantConnected / trackSubscribed / connected) advance the phase.
    if (room.remoteParticipants.size > 0) {
      setCallState((s) => (s === 'calling' || s === 'connecting' ? 'in_call' : s));
    }

    // Others already in the room see us immediately; ring state resolves there.
    return true;
  }, [cleanupRoom, rebuildTiles, clearVideoSwitchPending, promoteToVideoCall]);

  /** Hang up / leave the current call. */
  const leave = useCallback(async () => {
    const convo = convoRef.current;
    cleanupRoom();
    setCallState('ended');
    setTimeout(() => setCallState((s) => (s === 'ended' ? 'idle' : s)), 1200);
    if (convo) {
      try { await messagingApi.leaveCall(convo); } catch { /* noop */ }
    }
  }, [cleanupRoom]);

  const toggleMute = useCallback(async () => {
    const lp = roomRef.current?.localParticipant;
    if (!lp) return;
    const next = !(lp.isMicrophoneEnabled ?? false);
    try { await lp.setMicrophoneEnabled(next); } catch { /* noop */ }
    rebuildTiles(roomRef.current);
  }, [rebuildTiles]);

  const toggleCamera = useCallback(async () => {
    const lp = roomRef.current?.localParticipant;
    if (!lp) return;
    const next = !(lp.isCameraEnabled ?? false);
    try { await lp.setCameraEnabled(next); } catch { /* noop */ }
    if (next) promoteToVideoCall();
    rebuildTiles(roomRef.current);
  }, [rebuildTiles, promoteToVideoCall]);

  /** Explicitly enable/disable the camera (used by the voice→video switch). */
  const setCameraEnabled = useCallback(async (enabled: boolean) => {
    const lp = roomRef.current?.localParticipant;
    if (!lp) return;
    try {
      await lp.setCameraEnabled(enabled);
      // Enabling the camera (the accepted-switch path) flips the call type
      // immediately; the localTrackPublished handler confirms it afterwards.
      if (enabled) promoteToVideoCall();
    } catch { /* camera refused — stay in the current call type */ }
    rebuildTiles(roomRef.current);
  }, [rebuildTiles, promoteToVideoCall]);

  /**
   * Accept the other side's voice→video switch: enable the camera and flip
   * `callType` to 'video' straight away, clearing any pending request.
   */
  const acceptVideoSwitch = useCallback(async () => {
    await setCameraEnabled(true);
    promoteToVideoCall();
  }, [promoteToVideoCall, setCameraEnabled]);

  const toggleScreenShare = useCallback(async () => {
    const lp = roomRef.current?.localParticipant;
    if (!lp) return;
    const sharing = !!lp.getTrackPublication?.('screen_share');
    try { await lp.setScreenShareEnabled(!sharing); } catch { /* user cancelled */ }
    rebuildTiles(roomRef.current);
  }, [rebuildTiles]);

  /**
   * Flip between the front and rear camera.
   *
   * Phones expose two cameras through `facingMode`. A desktop can have more
   * than one webcam, so there we cycle the enumerated video inputs instead.
   */
  const switchCamera = useCallback(async () => {
    const lp = roomRef.current?.localParticipant;
    const pub = lp?.getTrackPublication?.('camera');
    const track = pub?.track;
    if (!track) return;
    try {
      const devices = await navigator.mediaDevices.enumerateDevices();
      const cameras = devices.filter((d) => d.kind === 'videoinput');
      const settings = track.mediaStreamTrack?.getSettings?.() ?? {};
      // A phone reports facingMode; a desktop reports a deviceId.
      if (settings.facingMode) {
        await track.restartTrack({
          facingMode: settings.facingMode === 'environment' ? 'user' : 'environment',
        });
      } else if (cameras.length > 1) {
        const currentId = settings.deviceId;
        const index = cameras.findIndex((c) => c.deviceId === currentId);
        const next = cameras[(index + 1) % cameras.length];
        await track.restartTrack({ deviceId: next.deviceId });
      }
    } catch { /* device refused — keep the current camera */ }
    rebuildTiles(roomRef.current);
  }, [rebuildTiles]);

  /** Audio outputs the browser/OS exposes (speaker, headset, Bluetooth). */
  const listAudioOutputs = useCallback(async (): Promise<MediaDeviceInfo[]> => {
    try {
      const devices = await navigator.mediaDevices.enumerateDevices();
      return devices.filter((d) => d.kind === 'audiooutput');
    } catch {
      return [];
    }
  }, []);

  /** Route call audio to a chosen output device. */
  const setAudioOutput = useCallback(async (deviceId: string) => {
    const room = roomRef.current;
    if (!room) return false;
    try {
      await room.switchActiveDevice('audiooutput', deviceId);
      return true;
    } catch {
      return false;
    }
  }, []);

  /** Accept an invite that arrived while this conversation wasn't open yet. */
  const acceptRinging = useCallback(async (type: 'audio' | 'video') => {
    await join(type, { isIncoming: true });
  }, [join]);

  /** Publish a call event (on-screen text / captions) to everyone in the room. */
  const publishCallEvent = useCallback((event: Omit<RemoteCallEvent, 'at'>) => {
    const room = roomRef.current;
    if (!room) return false;
    try {
      // Frozen wire shape {kind,text,from,final,at} on topic 'call-events' —
      // exactly what Flutter's sendCallText publishes and renders.
      const payload = event.kind === 'text'
        ? buildCallTextPayload({ text: event.text, from: event.from || 'You', final: event.final })
        : { kind: event.kind, text: event.text.slice(0, 300), from: event.from || 'You', final: Boolean(event.final), at: Date.now() };
      const bytes = new TextEncoder().encode(JSON.stringify(payload));
      void room.localParticipant.publishData(bytes, { reliable: true, topic: CALL_EVENTS_TOPIC });
      return true;
    } catch {
      return false;
    }
  }, []);

  /** A read of the current media streams for recording/snapshotting. */
  const mediaSnapshot = useCallback(() => {
    const room = roomRef.current;
    if (!room) return null;
    const local = room.localParticipant;
    const track = (src: string) => {
      const pub = local.getTrackPublication?.(src);
      return pub?.track?.mediaStreamTrack ?? null;
    };
    const remoteTracks: MediaStreamTrack[] = [];
    for (const rp of Array.from(room.remoteParticipants?.values() ?? [])) {
      for (const pub of Array.from((rp as { getTrackPublications?: () => Array<{ track?: { mediaStreamTrack?: MediaStreamTrack } }> }).getTrackPublications?.() ?? [])) {
        const t = pub?.track?.mediaStreamTrack;
        if (t) remoteTracks.push(t);
      }
    }
    return {
      mic: track('microphone'),
      camera: track('camera'),
      screen: track('screen_share'),
      remoteTracks,
    };
  }, []);

  return {
    callState,
    callType,
    setCallType,
    switchPending,
    beginVideoSwitch,
    clearVideoSwitchPending,
    acceptVideoSwitch,
    promoteToVideoCall,
    tiles,
    cameraError,
    callError,
    sessionId,
    myUserId,
    remoteCallEvent,
    publishCallEvent,
    mediaSnapshot,
    join,
    acceptRinging,
    leave,
    toggleMute,
    toggleCamera,
    toggleScreenShare,
    setCameraEnabled,
    switchCamera,
    listAudioOutputs,
    setAudioOutput,
  };
}

export type { CallParticipantInfo };
