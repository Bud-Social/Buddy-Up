/**
 * CallRoom – full-screen audio/video call surface, shared by the Messages
 * screens, mirroring the Flutter call room: a 1:1 call (voice or video) puts
 * the other person on a large stage with yourself as a small tappable overlay
 * you tap to swap; three or more people get equal tiles in a grid (first six)
 * with the rest in a scroll strip below; a screen-share tile takes the main
 * stage. Primary controls are Mute · Video/switch · Add buddy · Snapshot ·
 * Record · End; chat-on-screen, audio output and screen share sit in the
 * overflow. Recording is server-side egress (POST …/recording/), not a local
 * screen capture.
 */
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import type { RefObject } from 'react';
import {
  Mic, MicOff, Video, VideoOff, PhoneOff, Users, X,
  Monitor, MonitorOff, UserPlus,
  MoreVertical, Circle, Camera, Type, Captions, Phone,
  RefreshCw, Volume2, Loader2, Download, Share2,
} from 'lucide-react';
import { Avatar } from '@/components/ui/Avatar';
import { Button } from '@/components/ui/Button';
import { apiClient } from '@/api/client';
import { messagingApi } from '@/api/messaging';
import { profilesApi } from '@/api/profiles';
import { useAuthStore } from '@/store/authStore';
import { useToast } from '@/components/ui/Toast';
import { playRingback, playRingtone, playFaintChime } from '@/lib/ringtone';
import { callLayout } from '@/lib/callLayout';
import type { RemoteCallEvent } from '@/hooks/useLiveKitCall';

export type CallTile = {
  identity: string;
  name: string;
  avatarUrl: string;
  isLocal: boolean;
  /** Opaque LocalParticipant | RemoteParticipant – attach tracks in the UI. */
  participant: unknown;
  isAudioEnabled: boolean;
  isVideoEnabled: boolean;
  isScreenSharing: boolean;
};

type LkCallState = 'idle' | 'calling' | 'ringing' | 'connecting' | 'in_call' | 'ended';

type Recordable = {
  mic: MediaStreamTrack | null;
  camera: MediaStreamTrack | null;
  screen: MediaStreamTrack | null;
  remoteTracks: MediaStreamTrack[];
};

/** Server egress recording state for one call session. */
export interface CallRecordingStatus {
  status: string | null;
  recordingUrl: string | null;
}

function recordingPayload(raw: unknown): { status?: string | null; recording_url?: string | null } {
  const env = raw as { data?: { status?: string | null; recording_url?: string | null }; status?: string | null; recording_url?: string | null } | null;
  if (!env || typeof env !== 'object') return {};
  return env.data && typeof env.data === 'object' ? env.data : env;
}

export function isRecordingStatus(status: string | null | undefined): boolean {
  if (!status) return false;
  const s = status.trim().toLowerCase();
  // NB: 'not_recorded' contains "record" — it must not read as recording.
  return s === 'recording' || s === 'active' || s === 'running' || s === 'started'
    || s === 'in_progress' || (s.startsWith('record') && s !== 'not_recorded' && s !== 'recorded');
}

/**
 * Start/stop server-side egress recording for the session. Prefers a
 * `messagingApi` helper when one exists (partial mocks / future API layer),
 * otherwise posts to the recording endpoint with the shared api client:
 *   POST /messaging/calls/session/{id}/recording/  { action: 'start'|'stop' }
 *   GET  /messaging/calls/session/{id}/recording/  → { status, recording_url }
 */
async function callRecordingApi(
  sessionId: string,
  action: 'start' | 'stop' | 'status',
): Promise<CallRecordingStatus> {
  const api = messagingApi as unknown as Record<string, unknown>;
  const named = action === 'status'
    ? (api.getCallRecording ?? api.getRecordingStatus)
    : action === 'start'
      ? (api.startCallRecording ?? api.startRecording)
      : (api.stopCallRecording ?? api.stopRecording);
  let payload: unknown;
  if (typeof named === 'function') {
    payload = await (named as (id: string, a?: string) => Promise<unknown>)(sessionId, action === 'status' ? undefined : action);
  } else if (action === 'status') {
    const res = await apiClient.get(`/messaging/calls/session/${sessionId}/recording/`);
    payload = res.data;
  } else {
    const res = await apiClient.post(`/messaging/calls/session/${sessionId}/recording/`, { action });
    payload = res.data;
  }
  const data = recordingPayload(payload);
  return { status: data.status ?? null, recordingUrl: data.recording_url ?? null };
}

export interface CallRoomProps {
  callState: LkCallState;
  callType: 'audio' | 'video';
  cameraError: string | null;
  tiles: CallTile[];
  myUserId: string;
  remoteCallEvent: RemoteCallEvent | null;
  publishCallEvent: (e: Omit<RemoteCallEvent, 'at'>) => boolean;
  mediaSnapshot: () => Recordable | null;
  /** LiveKit call session id — the server egress recording is keyed by it. */
  sessionId?: string | null;
  identityName: string;
  identityAvatar: string;
  isCallee: boolean;
  switchRequestFrom: string | null;
  switchPending: boolean;
  onRequestVideoSwitch: () => void;
  onAcceptSwitch: () => void;
  onDeclineSwitch: () => void;
  onAccept: () => void;
  onDecline: () => void;
  onHangUp: () => void;
  onToggleMute: () => void;
  onToggleCamera: () => void;
  onToggleScreenShare: () => void;
  /** Flip front/rear camera or cycle webcams on a multi-camera device. */
  onSwitchCamera: () => void;
  /** Audio outputs the device exposes, for the in-call picker. */
  listAudioOutputs: () => Promise<MediaDeviceInfo[]>;
  /** Route call audio to the chosen output. */
  onSelectAudioOutput: (deviceId: string) => Promise<boolean>;
  onAddBuddy: (buddyUserId: string) => void;
}

function activeVideoTrack(tile: CallTile): { track: MediaStreamTrack | null; kind: 'screen' | 'camera' } {
  const p = tile.participant as {
    getTrackPublication?: (src: string) => { track?: { mediaStreamTrack?: MediaStreamTrack } } | undefined;
  } | null;
  if (!p?.getTrackPublication) return { track: null, kind: 'camera' };
  const screen = p.getTrackPublication('screen_share')?.track?.mediaStreamTrack ?? null;
  if (screen && tile.isScreenSharing) return { track: screen, kind: 'screen' };
  const cam = p.getTrackPublication('camera')?.track?.mediaStreamTrack ?? null;
  return { track: cam, kind: 'camera' };
}

/** Attach a remote participant's mic to a real DOM element.
 *
 * LiveKit does not play remote audio on the web until a track is attached to
 * an element that is still in the document. Detached elements are muted on
 * mobile browsers, which is why the far side can go silent in a video call —
 * the voice grid used ParticipantTile but the video stage had no audio at all.
 */
function useRemoteMic(ref: RefObject<HTMLAudioElement | null>, tile: CallTile) {
  useEffect(() => {
    const el = ref.current;
    if (!el || tile.isLocal) return;
    const p = tile.participant as {
      getTrackPublication?: (src: string) => { track?: { mediaStreamTrack?: MediaStreamTrack } } | undefined;
    } | null;
    const mic = p?.getTrackPublication?.('microphone')?.track?.mediaStreamTrack ?? null;
    if (!mic) return;
    try {
      el.srcObject = new MediaStream([mic]);
      void el.play().catch(() => {});
    } catch { /* noop */ }
    return () => { el.srcObject = null; };
  }, [ref, tile.participant, tile.isLocal, tile.isAudioEnabled]);
}

function RemoteMic({ tile }: { tile: CallTile }) {
  const ref = useRef<HTMLAudioElement>(null);
  useRemoteMic(ref, tile);
  return <audio ref={ref} autoPlay playsInline className="hidden" />;
}

/** One participant tile. Voice = avatar card; video = live video + remote audio. */
function ParticipantTile({ tile, big, shotRef }: {
  tile: CallTile;
  big?: boolean;
  shotRef?: React.MutableRefObject<HTMLVideoElement | null>;
}) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const audioRef = useRef<HTMLAudioElement | null>(null);
  const { track } = activeVideoTrack(tile);
  const showVideo = !!track && (tile.isVideoEnabled || tile.isScreenSharing);
  useRemoteMic(audioRef, tile);

  useEffect(() => {
    const el = videoRef.current;
    if (!el || !track) {
      if (el) el.srcObject = null;
      return;
    }
    try { el.srcObject = new MediaStream([track]); void el.play().catch(() => {}); } catch { /* noop */ }
  }, [track]);

  // Remote mic playback lives in useRemoteMic so the video stage can use the
  // exact same attachment path.
  return (
    <div className="relative bg-buddy-surface rounded-2xl overflow-hidden border border-buddy-surface-raised min-h-0 h-full w-full">
      {showVideo ? (
        <video
          ref={(el) => { videoRef.current = el; if (shotRef) shotRef.current = el; }}
          autoPlay playsInline muted={tile.isLocal}
          className={`absolute inset-0 w-full h-full ${tile.isScreenSharing ? 'object-contain' : 'object-cover'}`} />
      ) : (
        <div className="absolute inset-0 flex flex-col items-center justify-center gap-2 bg-gradient-to-b from-buddy-surface-raised/50 to-buddy-surface">
          <Avatar src={tile.avatarUrl} alt={tile.name} size={big ? 'xl' : 'lg'} className="opacity-80" />
        </div>
      )}
      <div className="absolute bottom-2 left-2 right-2 flex items-center gap-1.5">
        <span className="text-[11px] font-semibold text-buddy-white bg-buddy-black/60 rounded-full px-2 py-0.5 truncate max-w-[70%]">
          {tile.isLocal ? 'You' : tile.name}
          {tile.isScreenSharing ? ' (screen)' : ''}
        </span>
        {!tile.isAudioEnabled && (
          <span className="bg-buddy-black/60 rounded-full p-1"><MicOff size={11} className="text-buddy-red" /></span>
        )}
      </div>
      <audio ref={audioRef} autoPlay playsInline className="hidden" />
    </div>
  );
}

/**
 * Stage video that attaches srcObject exactly once per track — re-renders
 * (tile rebuilds after every LiveKit event) must not re-create the MediaStream
 * or the element visibly flickers.
 */
function StableStageVideo({ tile, className, shotRef }: { tile: CallTile; className: string; shotRef?: React.MutableRefObject<HTMLVideoElement | null> }) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const { track } = activeVideoTrack(tile);

  useEffect(() => {
    const el = videoRef.current;
    if (!el) return;
    if (!track) { el.srcObject = null; return; }
    try { el.srcObject = new MediaStream([track]); void el.play().catch(() => {}); } catch { /* noop */ }
    return () => { el.srcObject = null; };
  }, [track]);

  return (
    <video
      ref={(el) => { videoRef.current = el; if (shotRef) shotRef.current = el; }}
      autoPlay playsInline muted={tile.isLocal}
      className={className}
    />
  );
}

const fmt = (secs: number) => `${Math.floor(secs / 60)}:${String(secs % 60).padStart(2, '0')}`;

export function CallRoom({
  callState, callType, cameraError, tiles, myUserId,
  remoteCallEvent, publishCallEvent, sessionId,
  identityName, identityAvatar, isCallee,
  switchRequestFrom, switchPending,
  onRequestVideoSwitch, onAcceptSwitch, onDeclineSwitch,
  onAccept, onDecline, onHangUp, onToggleMute, onToggleCamera, onToggleScreenShare,
  onSwitchCamera, listAudioOutputs, onSelectAudioOutput,
  onAddBuddy,
}: CallRoomProps) {
  const { toast } = useToast();
  const username = useAuthStore((s) => s.profile?.username ?? '');
  const profileDisplayName = useAuthStore((s) => s.profile?.display_name ?? '');

  const [showAddPeople, setShowAddPeople] = useState(false);
  const [buddies, setBuddies] = useState<Array<{ user_id: string; username: string; display_name: string; avatar_url: string }>>([]);
  const [buddiesLoading, setBuddiesLoading] = useState(false);
  const [showMore, setShowMore] = useState(false);
  const [showAudio, setShowAudio] = useState(false);
  const [audioOutputs, setAudioOutputs] = useState<MediaDeviceInfo[]>([]);
  const [audioDeviceId, setAudioDeviceId] = useState('');
  const [durationSecs, setDurationSecs] = useState(0);
  const [textMode, setTextMode] = useState(false);
  const [textDraft, setTextDraft] = useState('');
  const [captionsOn, setCaptionsOn] = useState(false);
  const [recording, setRecording] = useState(false);
  const [recordingBusy, setRecordingBusy] = useState(false);
  const [recSecs, setRecSecs] = useState(0);
  const [recordingUrl, setRecordingUrl] = useState<string | null>(null);
  const [liveText, setLiveText] = useState<RemoteCallEvent | null>(null);
  const [liveCaption, setLiveCaption] = useState<RemoteCallEvent | null>(null);
  const [selfFocused, setSelfFocused] = useState(false);
  const recognitionRef = useRef<{ stop: () => void } | null>(null);
  const recordingPollRef = useRef(0);
  const ringStopRef = useRef<(() => void) | null>(null);
  const stageShotRef = useRef<HTMLVideoElement | null>(null);

  const isRinging = callState === 'ringing';
  const isCalling = callState === 'calling';
  const isConnecting = callState === 'connecting';
  const isInCall = callState === 'in_call';
  const localTile = useMemo(() => tiles.find((t) => t.isLocal), [tiles]);
  // In-call text carries the sender's participant id; show their name.
  const liveTextSender = useMemo(() => {
    if (!liveText) return '';
    const tile = tiles.find((t) => t.identity === liveText.from);
    return tile?.name ?? liveText.from;
  }, [liveText, tiles]);
  const liveCaptionSender = useMemo(() => {
    if (!liveCaption) return '';
    const tile = tiles.find((t) => t.identity === liveCaption.from);
    return tile?.name ?? liveCaption.from;
  }, [liveCaption, tiles]);
  const localId = localTile?.identity ?? myUserId;
  // In-call text/captions carry the sender's display name (Flutter renders
  // `from` verbatim), falling back to the LiveKit participant name.
  const myDisplayName = profileDisplayName.trim()
    || (localTile?.name && localTile.name !== 'You' ? localTile.name : '')
    || username
    || 'You';
  const isMuted = localTile ? !localTile.isAudioEnabled : false;
  const isCameraOff = localTile ? !localTile.isVideoEnabled : true;
  const isSharingScreen = tiles.some((t) => t.isLocal && t.isScreenSharing);
  const others = useMemo(() => tiles.filter((t) => t.identity !== localId), [tiles, localId]);

  // Duration timer
  useEffect(() => {
    if (callState !== 'in_call') { setDurationSecs(0); return; }
    const t = setInterval(() => setDurationSecs((v) => v + 1), 1000);
    return () => clearInterval(t);
  }, [callState]);

  // Recording (egress) elapsed timer.
  useEffect(() => {
    if (!recording) return;
    const t = setInterval(() => setRecSecs((v) => v + 1), 1000);
    return () => clearInterval(t);
  }, [recording]);

  // Sync egress recording state for this session (it may have been started
  // by another participant). A 404 before the endpoint exists is silent.
  useEffect(() => {
    if (!sessionId || callState !== 'in_call') return;
    let alive = true;
    callRecordingApi(sessionId, 'status')
      .then((st) => {
        if (!alive) return;
        if (isRecordingStatus(st.status)) setRecording(true);
        if (st.recordingUrl) setRecordingUrl(st.recordingUrl);
      })
      .catch(() => { /* recording status unavailable — controls stay usable */ });
    return () => { alive = false; };
  }, [sessionId, callState]);

  // Ring out / ring back.
  useEffect(() => {
    const active = isCalling || (isRinging && isCallee);
    if (!active) { ringStopRef.current?.(); ringStopRef.current = null; return; }
    try {
      ringStopRef.current = isRinging && isCallee ? playRingtone() : playRingback();
    } catch { /* audio blocked — stay visual */ }
    return () => { ringStopRef.current?.(); ringStopRef.current = null; };
  }, [isCalling, isRinging, isCallee]);

  // A faint chime when someone asks to switch to video.
  useEffect(() => {
    if (switchRequestFrom) playFaintChime();
  }, [switchRequestFrom]);

  // Route room data-channel events into the two overlays.
  useEffect(() => {
    if (!remoteCallEvent) return;
    if (remoteCallEvent.kind === 'text') setLiveText(remoteCallEvent);
    if (remoteCallEvent.kind === 'caption') setLiveCaption(remoteCallEvent);
  }, [remoteCallEvent]);

  // The on-screen text fades on its own.
  useEffect(() => {
    if (!liveText) return;
    const t = window.setTimeout(() => setLiveText(null), 7000);
    return () => window.clearTimeout(t);
  }, [liveText]);
  // Captions fade when the speaker pauses.
  useEffect(() => {
    if (!liveCaption) return;
    const t = window.setTimeout(() => setLiveCaption(null), 5000);
    return () => window.clearTimeout(t);
  }, [liveCaption]);

  // Captions via SpeechRecognition, published over the data channel.
  const toggleCaptions = useCallback(() => {
    if (captionsOn) {
      recognitionRef.current?.stop();
      recognitionRef.current = null;
      setCaptionsOn(false);
      return;
    }
    type Recognition = {
      lang: string; continuous: boolean; interimResults: boolean;
      onresult: (e: { results: ArrayLike<{ 0: { transcript: string }; isFinal: boolean }> }) => void;
      onend: () => void; start: () => void; stop: () => void;
    };
    const SR = (window as unknown as { SpeechRecognition?: new () => Recognition; webkitSpeechRecognition?: new () => Recognition })
      .SpeechRecognition ?? (window as unknown as { webkitSpeechRecognition?: new () => Recognition }).webkitSpeechRecognition;
    if (!SR) { toast('error', 'Captions need Chrome or Safari'); return; }
    const rec = new SR();
    rec.lang = 'en-US';
    rec.continuous = true;
    rec.interimResults = true;
    rec.onresult = (e) => {
      const latest = e.results[e.results.length - 1];
      const text = (latest[0]?.transcript ?? '').trim();
      if (!text) return;
      publishCallEvent({ kind: 'caption', text: text.slice(0, 200), from: myDisplayName, final: latest.isFinal });
      setLiveCaption({ kind: 'caption', text, from: 'You', final: latest.isFinal, at: Date.now() });
    };
    rec.onend = () => setCaptionsOn(false);
    try { rec.start(); setCaptionsOn(true); } catch { toast('error', 'Could not start captions'); }
  }, [captionsOn, publishCallEvent, toast, myDisplayName]);

  // Server-side egress recording: start/stop are POSTs to the session's
  // recording endpoint; the finished file appears as `recording_url`, which
  // we offer for download/share once egress finalises (polling GET briefly,
  // since the server needs a moment after stop).
  const toggleRecording = useCallback(async () => {
    if (!sessionId) {
      toast('error', 'Recording is unavailable until the call connects');
      return;
    }
    if (recordingBusy) return;
    if (recording) {
      setRecordingBusy(true);
      try {
        const stopped = await callRecordingApi(sessionId, 'stop');
        // The server swallows egress errors and answers 200 with the old
        // status — a still-"recording" reply means the stop did not land.
        if (isRecordingStatus(stopped.status)) {
          toast('error', 'Could not stop the recording — try again');
          return;
        }
        setRecording(false);
        setRecSecs(0);
        const token = ++recordingPollRef.current;
        let url = stopped.recordingUrl;
        if (!url) {
          for (let attempt = 0; attempt < 4 && !url && recordingPollRef.current === token; attempt += 1) {
            await new Promise((resolve) => setTimeout(resolve, 2500));
            if (recordingPollRef.current !== token) break;
            try {
              const st = await callRecordingApi(sessionId, 'status');
              url = st.recordingUrl;
              if (url) break;
            } catch { /* still finalising — keep polling */ }
          }
        }
        if (recordingPollRef.current !== token) return;
        if (url) {
          setRecordingUrl(url);
          toast('success', 'Recording saved · Share/Download');
        } else {
          toast('info', 'Recording stopped — it will appear here once processed');
        }
      } catch {
        // Friendly copy only — never surface raw server error text.
        toast('error', 'Could not stop the recording — try again');
      } finally {
        setRecordingBusy(false);
      }
      return;
    }
    setRecordingBusy(true);
    try {
      const started = await callRecordingApi(sessionId, 'start');
      // Only host/initiator may start; a 200 whose status never became
      // "recording" (server-side egress failure) is not a started recording.
      if (started.status !== null && !isRecordingStatus(started.status)) {
        toast('error', 'Could not start recording');
        return;
      }
      recordingPollRef.current += 1;
      setRecordingUrl(null);
      setRecSecs(0);
      setRecording(true);
      toast('success', 'Recording started');
    } catch {
      // Friendly copy only — never surface raw server error text.
      toast('error', 'Could not start recording — try again');
    } finally {
      setRecordingBusy(false);
    }
  }, [recording, recordingBusy, sessionId, toast]);

  const shareRecording = useCallback(async () => {
    if (!recordingUrl) return;
    try {
      if (navigator.share) {
        await navigator.share({ title: 'Bud Calls recording', url: recordingUrl });
        return;
      }
      throw new Error('no-share');
    } catch {
      window.open(recordingUrl, '_blank', 'noopener,noreferrer');
    }
  }, [recordingUrl]);

  // Snapshot of the focused tile, downloaded as PNG with a "Bud Calls"
  // watermark burned into the bottom-right corner before download.
  const takeScreenshot = useCallback(() => {
    const candidate = stageShotRef.current;
    if (!candidate || !candidate.videoWidth) { toast('info', 'Nothing to capture yet'); return; }
    const canvas = document.createElement('canvas');
    canvas.width = candidate.videoWidth;
    canvas.height = candidate.videoHeight;
    const ctx = canvas.getContext('2d');
    ctx?.drawImage(candidate, 0, 0);
    if (ctx) {
      const label = 'Bud Calls';
      const fontSize = Math.max(14, Math.round(canvas.width * 0.035));
      ctx.font = `600 ${fontSize}px sans-serif`;
      const paddingX = fontSize * 0.7;
      const textW = ctx.measureText(label).width;
      const pillW = textW + paddingX * 2;
      const pillH = fontSize * 1.9;
      const x = canvas.width - pillW - fontSize;
      const y = canvas.height - pillH - fontSize;
      ctx.fillStyle = 'rgba(0, 0, 0, 0.55)';
      ctx.beginPath();
      ctx.roundRect(x, y, pillW, pillH, pillH / 2);
      ctx.fill();
      ctx.fillStyle = 'rgb(248, 248, 248)';
      ctx.textBaseline = 'middle';
      ctx.fillText(label, x + paddingX, y + pillH / 2 + 1);
    }
    canvas.toBlob((blob) => {
      if (!blob) {
        toast('error', 'Could not save the snapshot — try again');
        return;
      }
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `buddyup-call-${Date.now()}.png`;
      a.click();
      // Revoke after the click has had a chance to start the download.
      window.setTimeout(() => URL.revokeObjectURL(url), 1000);
      toast('success', 'Snapshot saved');
    }, 'image/png');
  }, [toast]);

  const sendTextOnScreen = useCallback(() => {
    const text = textDraft.trim().slice(0, 140);
    if (!text) return;
    publishCallEvent({ kind: 'text', text, from: myDisplayName });
    setLiveText({ kind: 'text', text, from: 'You', at: Date.now() });
    setTextDraft('');
    setTextMode(false);
  }, [publishCallEvent, textDraft, myDisplayName]);

  // Buddies for the add-people panel.
  useEffect(() => {
    if (!showAddPeople || !username) return;
    setBuddiesLoading(true);
    profilesApi.getBuddies(username)
      .then((resp) => {
        // /profiles/<username>/buddies/ returns a bare paginated envelope.
        const rows = (resp as unknown as { results?: typeof buddies })?.results
          ?? (resp as unknown as { data?: typeof buddies })?.data
          ?? [];
        setBuddies(Array.isArray(rows) ? rows : []);
      })
      .catch(() => setBuddies([]))
      .finally(() => setBuddiesLoading(false));
  }, [showAddPeople, username]);

  if (callState === 'idle') return null;

  const statusLabel = isCalling ? 'Calling…'
    : isRinging && isCallee ? 'Incoming call'
    : isRinging ? 'Ringing…'
    : isConnecting ? 'Connecting…'
    : isInCall ? `${tiles.length} in call`
    : 'Call ended';

  const remoteTiles = others;
  const stage = callLayout(tiles.length, callType);
  const focusTile = selfFocused ? localTile : remoteTiles[0];
  const overlayTile = selfFocused ? remoteTiles[0] : localTile;
  // A screen-share tile takes the main stage; everyone else drops to a strip.
  const sharingTile = tiles.find((t) => t.isScreenSharing) ?? null;
  // Group calls: first six equal tiles in the grid, the rest in a strip below.
  const gridTiles = tiles.slice(0, 6);
  const overflowTiles = tiles.slice(6);

  return (
    <div className="fixed inset-0 z-[100] bg-gradient-to-b from-buddy-black via-buddy-surface to-buddy-black flex flex-col overflow-hidden"
      style={{ paddingLeft: 'env(safe-area-inset-left)', paddingRight: 'env(safe-area-inset-right)' }}>
      <div className="absolute inset-x-0 top-0 h-px bg-gradient-to-r from-transparent via-buddy-green to-transparent" />

      {/* ── PRE-CALL ── */}
      {(isCalling || isRinging || isConnecting || callState === 'ended') && (
        <div className="flex-1 flex flex-col items-center justify-center gap-6 p-8 pt-[calc(2rem+env(safe-area-inset-top))]">
          {isRinging && <div className="absolute w-64 h-64 rounded-full border-2 border-buddy-green/20 animate-ping" />}
          <div className="relative">
            <Avatar src={identityAvatar} alt={identityName} size="xl"
              className="w-32 h-32 ring-4 ring-buddy-green/30 shadow-lg shadow-buddy-green/20" />
            {isRinging && (
              <div className="absolute -bottom-1 -right-1 w-8 h-8 bg-buddy-green rounded-full flex items-center justify-center shadow-lg">
                {callType === 'video' ? <Video size={14} className="text-buddy-black" /> : <Phone size={14} className="text-buddy-black" />}
              </div>
            )}
          </div>
          <div className="text-center">
            <h2 className="text-2xl font-bold font-display text-buddy-text-primary mb-1">{identityName}</h2>
            <p className={`text-sm font-medium ${isRinging ? 'text-buddy-green animate-pulse' : 'text-buddy-text-secondary'}`}>{statusLabel}</p>
            {isConnecting && <Loader2 size={20} className="animate-spin text-buddy-green mt-3 mx-auto" />}
            {tiles.length >= 3 && <p className="text-xs text-buddy-green/80 mt-1">Buddies call</p>}
          </div>
          {callState === 'ended' && <p className="text-buddy-text-secondary text-sm">Call ended</p>}
        </div>
      )}

      {/* ── IN-CALL ── */}
      {isInCall && (
        <div className="flex-1 relative overflow-hidden flex flex-col pt-[calc(1rem+env(safe-area-inset-top))] px-3 pb-2">
          {/* Status bar */}
          <div className="flex items-center gap-2 mb-2 shrink-0">
            <div className="bg-buddy-black/60 text-buddy-white text-xs font-mono px-3 py-1.5 rounded-lg backdrop-blur-sm flex items-center gap-2">
              {isSharingScreen && <Monitor size={12} className="text-buddy-green" />}
              {fmt(durationSecs)}
            </div>
            <div className="bg-buddy-black/60 text-buddy-white/90 text-xs px-3 py-1.5 rounded-lg backdrop-blur-sm flex items-center gap-1.5">
              <Users size={12} />{tiles.length}
            </div>
            <div data-testid="bud-calls-chip" className="bg-buddy-black/60 border border-buddy-green/40 text-buddy-green text-xs font-semibold px-3 py-1.5 rounded-lg backdrop-blur-sm">
              Bud Calls
            </div>
            {cameraError && (
              <div className="bg-buddy-gold/15 border border-buddy-gold/40 rounded-xl px-3 py-1.5 text-xs text-buddy-gold truncate">{cameraError} — audio only</div>
            )}
            {recording && (
              <div data-testid="rec-indicator" className="bg-buddy-red/20 border border-buddy-red/50 rounded-xl px-3 py-1.5 text-xs text-buddy-red flex items-center gap-1.5">
                <span className="w-2 h-2 rounded-full bg-buddy-red animate-pulse" /> REC {fmt(recSecs)}
              </div>
            )}
          </div>

          {/* On-screen text (remote or local) */}
          {liveText && (
            <div className="absolute top-16 left-1/2 -translate-x-1/2 z-20 max-w-[80%] text-center">
              <span className="inline-block bg-buddy-black/80 backdrop-blur px-4 py-2 rounded-2xl text-buddy-text-primary text-sm font-medium border border-buddy-text-primary/10"><span className="text-buddy-text-secondary mr-1.5">{liveTextSender}:</span>{liveText.text}</span>
            </div>
          )}
          {/* Captions */}
          {liveCaption && (
            <div className="absolute bottom-40 left-1/2 -translate-x-1/2 z-20 max-w-[85%]">
              <span className="inline-block bg-buddy-black/80 backdrop-blur px-3 py-1.5 rounded-lg text-buddy-text-primary text-xs border border-buddy-text-primary/10"><span className="text-buddy-text-secondary mr-1.5">{liveCaptionSender}:</span>{liveCaption.text}</span>
            </div>
          )}

          {sharingTile ? (
            /* ── Screen share: the sharer takes the main stage ── */
            <div className="flex-1 min-h-0 flex flex-col gap-2">
              <div className="flex-1 min-h-0">
                <ParticipantTile tile={sharingTile} big shotRef={stageShotRef} />
              </div>
              <div data-testid="share-tile-strip" className="flex gap-2 overflow-x-auto shrink-0 h-28 pb-1">
                {tiles.filter((t) => t.identity !== sharingTile.identity).map((t) => (
                  <div key={t.identity} className="w-40 shrink-0 h-full">
                    <ParticipantTile tile={t} />
                  </div>
                ))}
              </div>
            </div>
          ) : stage === 'group-grid' ? (
            /* ── Group call: equal tiles, first six in the grid, rest in a
               horizontal scroll strip below (no focus/overlay) ── */
            <div className="flex-1 min-h-0 flex flex-col gap-2">
              <div
                className="flex-1 min-h-0 grid gap-2 grid-cols-1 sm:grid-cols-2 lg:grid-cols-3"
                style={{ gridAutoRows: '1fr' }}
                data-testid="group-grid"
              >
                {gridTiles.map((t, i) => (
                  <ParticipantTile key={t.identity} tile={t} shotRef={i === 0 ? stageShotRef : undefined} />
                ))}
              </div>
              {overflowTiles.length > 0 && (
                <div data-testid="group-overflow-strip" className="flex gap-2 overflow-x-auto shrink-0 h-28 pb-1">
                  {overflowTiles.map((t) => (
                    <div key={t.identity} className="w-40 shrink-0 h-full">
                      <ParticipantTile tile={t} />
                    </div>
                  ))}
                </div>
              )}
            </div>
          ) : (
            /* ── 1:1 (voice or video): the other person on a large stage —
               their avatar for voice, live video for video — with yourself
               as a small tappable overlay tile you tap to swap focus ── */
            <div className="flex-1 relative min-h-0 rounded-2xl overflow-hidden border border-buddy-surface-raised bg-buddy-surface">
              {/* Remote speech must be attached to a live element here too —
                  the focused video element only carries the video track. */}
              {remoteTiles.map((t) => <RemoteMic key={t.identity} tile={t} />)}
              {focusTile ? (
                <div className="absolute inset-0">
                  {activeVideoTrack(focusTile).track ? (
                    <StableStageVideo tile={focusTile} shotRef={stageShotRef}
                      className={`absolute inset-0 w-full h-full ${focusTile.isScreenSharing ? 'object-contain' : 'object-cover'}`} />
                  ) : (
                    <div className="absolute inset-0 flex flex-col items-center justify-center gap-3 bg-gradient-to-b from-buddy-surface-raised/50 to-buddy-surface">
                      <Avatar src={focusTile.avatarUrl} alt={focusTile.name} size="xl" className="opacity-80" />
                    </div>
                  )}
                  <div className="absolute bottom-3 left-3 flex items-center gap-1.5">
                    <span className="text-xs font-semibold text-buddy-white bg-buddy-black/60 rounded-full px-2.5 py-1">{focusTile.isLocal ? 'You' : focusTile.name}</span>
                    {!focusTile.isAudioEnabled && <span className="bg-buddy-black/60 rounded-full p-1"><MicOff size={12} className="text-buddy-red" /></span>}
                  </div>
                </div>
              ) : (
                <div className="absolute inset-0 flex flex-col items-center justify-center gap-3 text-buddy-text-secondary bg-gradient-to-b from-buddy-surface-raised/50 to-buddy-surface">
                  <Users size={36} className="opacity-40" /><p className="text-sm">Waiting for others…</p>
                </div>
              )}

              {/* Self / counterpart overlay tile — tap to swap focus */}
              {overlayTile && (
                <button onClick={() => setSelfFocused((v) => !v)}
                  data-testid={overlayTile.isLocal ? 'self-tile' : 'overlay-tile'}
                  aria-label={selfFocused ? 'Back to them' : 'Show me'}
                  className="absolute bottom-3 right-3 w-24 h-32 sm:w-28 sm:h-36 rounded-xl overflow-hidden border-2 border-buddy-green/40 shadow-2xl z-10 bg-buddy-surface-raised"
                  title={selfFocused ? 'Back to them' : 'Show me'}>
                  {activeVideoTrack(overlayTile).track ? (
                    <StableStageVideo tile={overlayTile}
                      className="absolute inset-0 w-full h-full object-cover" />
                  ) : (
                    <div className="absolute inset-0 flex items-center justify-center bg-gradient-to-b from-buddy-surface-raised/50 to-buddy-surface"><Avatar src={overlayTile.avatarUrl} alt="" size="md" /></div>
                  )}
                  <span className="absolute bottom-1 left-1 right-1 text-[9px] font-semibold text-buddy-white bg-buddy-black/60 rounded px-1 truncate">{overlayTile.isLocal ? 'You' : overlayTile.name}</span>
                </button>
              )}
            </div>
          )}
        </div>
      )}

      {/* ── CONTROLS ── */}
      <div className="shrink-0 px-4 pb-[calc(1.25rem+env(safe-area-inset-bottom))] pt-3 relative">
        {switchPending && (
          <div className="absolute -top-10 left-1/2 -translate-x-1/2 z-20 text-[11px] text-buddy-green bg-buddy-black/80 rounded-full px-3 py-1 border border-buddy-green/30 animate-pulse">Waiting for them to switch to video…</div>
        )}

        {/* On-screen text composer */}
        {textMode && (
          <div className="mb-3 flex items-center gap-2 bg-buddy-surface border border-buddy-surface-raised rounded-2xl p-2">
            <Type size={16} className="text-buddy-green shrink-0 ml-1" />
            <input autoFocus value={textDraft} onChange={(e) => setTextDraft(e.target.value)}
              onKeyDown={(e) => { if (e.key === 'Enter') sendTextOnScreen(); }}
              placeholder="Text on screen…" maxLength={140}
              className="flex-1 bg-transparent outline-none text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/60" />
            <button onClick={sendTextOnScreen} className="text-xs font-semibold text-buddy-black bg-buddy-green rounded-lg px-3 py-1.5">Send</button>
            <button onClick={() => setTextMode(false)} className="text-buddy-text-secondary p-1"><X size={14} /></button>
          </div>
        )}

        {/* Overflow: chat on screen, captions, flip camera, audio output, share screen */}
        {showMore && (
          <div className="mb-3 grid grid-cols-3 sm:grid-cols-5 gap-2 bg-buddy-surface border border-buddy-surface-raised rounded-2xl p-3 animate-in fade-in">
            {([
              { icon: Type, label: 'Chat', active: textMode, onClick: () => { setTextMode((v) => !v); setShowMore(false); } },
              { icon: isSharingScreen ? MonitorOff : Monitor, label: isSharingScreen ? 'Stop share' : 'Share screen', active: isSharingScreen, onClick: () => { void onToggleScreenShare(); setShowMore(false); } },
              { icon: Volume2, label: 'Audio output', active: showAudio, onClick: () => { void listAudioOutputs().then((outs) => { setAudioOutputs(outs); setShowAudio(true); setShowMore(false); }); } },
              { icon: Captions, label: 'Captions', active: captionsOn, onClick: () => { toggleCaptions(); setShowMore(false); } },
              ...(callType === 'video' && isInCall
                ? [{ icon: RefreshCw, label: 'Flip cam', active: false, onClick: () => { onSwitchCamera(); setShowMore(false); } }]
                : []),
            ]).map(({ icon: Icon, label, active, onClick }) => (
              <button key={label} onClick={onClick} aria-label={label}
                className={`flex flex-col items-center gap-1.5 rounded-xl py-2.5 transition-colors ${active ? 'bg-buddy-green/15 text-buddy-green' : 'text-buddy-text-secondary hover:bg-buddy-surface-raised hover:text-buddy-text-primary'}`}>
                <Icon size={18} />
                <span className="text-[10px]">{label}</span>
              </button>
            ))}
          </div>
        )}

        {/* Audio output picker (speaker / earpiece / headset / Bluetooth) */}
        {showAudio && (
          <div className="mb-3 bg-buddy-surface border border-buddy-surface-raised rounded-2xl p-3 animate-in fade-in">
            <div className="flex items-center justify-between mb-2">
              <p className="text-sm font-semibold text-buddy-text-primary flex items-center gap-1.5"><Volume2 size={14} /> Audio output</p>
              <button onClick={() => setShowAudio(false)} className="text-buddy-text-secondary p-1"><X size={14} /></button>
            </div>
            {audioOutputs.length === 0 ? (
              <p className="text-xs text-buddy-text-secondary py-2">No output devices reported. Use your phone's volume buttons to route audio.</p>
            ) : (
              <div className="space-y-1">
                {audioOutputs.map((device, index) => {
                  const selected = device.deviceId === audioDeviceId;
                  return (
                    <button
                      key={device.deviceId || `output-${index}`}
                      onClick={() => { void onSelectAudioOutput(device.deviceId).then((ok) => { if (ok) setAudioDeviceId(device.deviceId); setShowAudio(false); toast(ok ? 'success' : 'error', ok ? 'Audio output changed' : 'Could not switch audio output'); }); }}
                      className={`w-full flex items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs transition-colors ${selected ? 'bg-buddy-green/15 text-buddy-green' : 'text-buddy-text-secondary hover:bg-buddy-surface-raised hover:text-buddy-text-primary'}`}
                    >
                      <Volume2 size={14} />
                      <span className="flex-1 truncate">{device.label || `Output ${index + 1}`}</span>
                      {selected && <span className="text-[10px] font-semibold">Current</span>}
                    </button>
                  );
                })}
              </div>
            )}
          </div>
        )}

        {/* Add people panel */}
        {showAddPeople && (
          <div className="mb-3 bg-buddy-surface/95 border border-buddy-surface-raised rounded-2xl p-4 w-full max-w-md mx-auto">
            <div className="flex items-center justify-between mb-2">
              <p className="text-sm font-semibold text-buddy-text-primary flex items-center gap-1.5"><UserPlus size={14} /> Add a buddy</p>
              <button onClick={() => setShowAddPeople(false)} className="text-buddy-text-secondary p-1"><X size={14} /></button>
            </div>
            <p className="text-[11px] text-buddy-text-secondary mb-3">They get a ring with both of your profiles — it shows as a buddies call.</p>
            {buddiesLoading ? (
              <p className="text-xs text-buddy-text-secondary py-3 text-center">Loading buddies…</p>
            ) : buddies.length === 0 ? (
              <p className="text-xs text-buddy-text-secondary py-3 text-center">No buddies yet — match some in Find a Buddy.</p>
            ) : (
              <div className="max-h-48 overflow-y-auto space-y-1.5">
                {buddies.filter((b) => !tiles.some((t) => t.identity === b.user_id)).map((b) => (
                  <button key={b.user_id}
                    onClick={() => { onAddBuddy(b.user_id); setShowAddPeople(false); }}
                    className="w-full flex items-center gap-2.5 rounded-xl px-2.5 py-2 hover:bg-buddy-surface-raised transition-colors text-left">
                    <Avatar src={b.avatar_url} alt={b.display_name} size="sm" />
                    <span className="flex-1 min-w-0">
                      <span className="block text-xs font-semibold text-buddy-text-primary truncate">{b.display_name}</span>
                      <span className="block text-[10px] text-buddy-text-secondary">@{b.username}</span>
                    </span>
                    <span className="text-[10px] font-semibold text-buddy-green bg-buddy-green/10 rounded-full px-2 py-1">Add</span>
                  </button>
                ))}
              </div>
            )}
          </div>
        )}

        {/* Finished egress recording — download / share */}
        {recordingUrl && (
          <div data-testid="recording-ready" className="mb-3 flex items-center gap-2 bg-buddy-surface-raised border border-buddy-green/40 rounded-2xl px-3 py-2.5">
            <Circle size={14} className="text-buddy-green shrink-0" fill="currentColor" />
            <span className="flex-1 min-w-0 text-xs font-semibold text-buddy-text-primary truncate">Recording saved</span>
            <a href={recordingUrl} download="buddy-call-recording" target="_blank" rel="noopener noreferrer"
              className="inline-flex items-center gap-1 rounded-full bg-buddy-green text-buddy-black text-[11px] font-bold px-3 py-1.5 hover:bg-buddy-green-deep transition-colors shrink-0">
              <Download size={12} /> Download
            </a>
            <button onClick={() => void shareRecording()}
              className="inline-flex items-center gap-1 rounded-full bg-buddy-surface text-buddy-text-primary border border-buddy-surface-raised text-[11px] font-semibold px-3 py-1.5 hover:bg-buddy-surface-raised transition-colors shrink-0">
              <Share2 size={12} /> Share
            </button>
            <button onClick={() => setRecordingUrl(null)} aria-label="Dismiss recording" className="text-buddy-text-secondary hover:text-buddy-text-primary p-1 shrink-0"><X size={14} /></button>
          </div>
        )}

        {/* Primary controls: Mute · Video/switch · Add buddy · Snap · Record · End */}
        <div className="flex flex-wrap items-center justify-center gap-2 sm:gap-3">
          {/* Mute */}
          <button onClick={onToggleMute} aria-label={isMuted ? 'Unmute' : 'Mute'}
            className={`w-12 h-12 sm:w-14 sm:h-14 rounded-full flex items-center justify-center transition-all ${isMuted ? 'bg-buddy-green text-buddy-black shadow-lg shadow-buddy-green/30' : 'bg-buddy-surface-raised text-buddy-text-primary hover:bg-buddy-surface'}`}
            title={isMuted ? 'Unmute' : 'Mute'}>
            {isMuted ? <MicOff size={20} /> : <Mic size={20} />}
          </button>

          {/* Video: switch (voice) or camera toggle (video) */}
          {callType === 'audio' && isInCall && (
            <button onClick={onRequestVideoSwitch} disabled={switchPending}
              aria-label={switchPending ? 'Waiting for video switch' : 'Switch to video'}
              className={`w-12 h-12 sm:w-14 sm:h-14 rounded-full flex items-center justify-center transition-all disabled:opacity-60 ${switchPending ? 'bg-buddy-green/15 border border-buddy-green/50 text-buddy-green' : 'bg-buddy-surface-raised text-buddy-text-primary hover:bg-buddy-surface'}`}
              title="Switch to video">
              {switchPending ? <Loader2 size={20} className="animate-spin text-buddy-green" /> : <Video size={20} />}
            </button>
          )}
          {callType === 'video' && isInCall && (
            <button onClick={onToggleCamera}
              aria-label={isCameraOff ? 'Turn camera on' : 'Turn camera off'}
              className={`w-12 h-12 sm:w-14 sm:h-14 rounded-full flex items-center justify-center transition-all ${isCameraOff ? 'bg-buddy-green text-buddy-black shadow-lg shadow-buddy-green/30' : 'bg-buddy-surface-raised text-buddy-text-primary hover:bg-buddy-surface'}`}
              title={isCameraOff ? 'Enable camera' : 'Disable camera'}>
              {isCameraOff ? <VideoOff size={20} /> : <Video size={20} />}
            </button>
          )}

          {isInCall && (
            <button onClick={() => setShowAddPeople((v) => !v)}
              aria-label="Add buddy"
              className={`w-12 h-12 sm:w-14 sm:h-14 rounded-full flex items-center justify-center transition-all ${showAddPeople ? 'bg-buddy-green text-buddy-black' : 'bg-buddy-surface-raised text-buddy-text-primary hover:bg-buddy-surface'}`}
              title="Add a buddy to the call">
              <UserPlus size={18} />
            </button>
          )}
          {isInCall && (
            <button onClick={takeScreenshot}
              aria-label="Snapshot"
              className="w-12 h-12 sm:w-14 sm:h-14 rounded-full flex items-center justify-center bg-buddy-surface-raised text-buddy-text-primary hover:bg-buddy-surface transition-all"
              title="Snapshot">
              <Camera size={18} />
            </button>
          )}
          {isInCall && (
            <button onClick={() => void toggleRecording()} disabled={recordingBusy}
              aria-label={recording ? 'Stop recording' : 'Record call'}
              data-testid="record-button"
              className={`w-12 h-12 sm:w-14 sm:h-14 rounded-full flex items-center justify-center transition-all disabled:opacity-60 ${recording ? 'bg-buddy-red text-buddy-white shadow-lg shadow-buddy-red/40' : 'bg-buddy-surface-raised text-buddy-text-primary hover:bg-buddy-surface'}`}
              title={recording ? 'Stop recording' : 'Record call'}>
              {recordingBusy ? <Loader2 size={18} className="animate-spin" /> : <Circle size={18} fill="currentColor" className={recording ? '' : 'text-buddy-red'} />}
            </button>
          )}

          {/* End */}
          <button onClick={isRinging && isCallee ? onDecline : onHangUp}
            title="End call"
            aria-label="End call"
            className="w-14 h-14 sm:w-16 sm:h-16 rounded-full bg-buddy-red hover:bg-buddy-red/90 flex items-center justify-center shadow-lg shadow-buddy-red/40 transition-all hover:scale-105">
            <PhoneOff size={24} className="text-buddy-white" />
          </button>

          {isInCall && (
            <button onClick={() => setShowMore((v) => !v)} aria-label="More actions"
              className={`w-12 h-12 sm:w-14 sm:h-14 rounded-full flex items-center justify-center transition-all ${showMore ? 'bg-buddy-green text-buddy-black' : 'bg-buddy-surface-raised text-buddy-text-primary hover:bg-buddy-surface'}`}
              title="More actions">
              <MoreVertical size={20} />
            </button>
          )}
        </div>

        {/* Accept / decline incoming */}
        {isRinging && isCallee && (
          <div className="flex items-center justify-center gap-8 mt-5">
            <div className="flex flex-col items-center gap-1.5">
              <button onClick={onDecline} aria-label="Decline call"
                className="w-16 h-16 rounded-full bg-buddy-red/20 border border-buddy-red/40 text-buddy-red hover:bg-buddy-red/30 flex items-center justify-center">
                <PhoneOff size={22} />
              </button>
              <span className="text-xs text-buddy-text-secondary">Decline</span>
            </div>
            <div className="flex flex-col items-center gap-1.5">
              <button onClick={onAccept} aria-label="Accept call"
                className="w-16 h-16 rounded-full bg-buddy-green text-buddy-black flex items-center justify-center shadow-lg shadow-buddy-green/30 hover:bg-buddy-green-deep transition-all hover:scale-105">
                {callType === 'video' ? <Video size={22} /> : <Phone size={22} />}
              </button>
              <span className="text-xs text-buddy-text-secondary">Accept</span>
            </div>
          </div>
        )}

      </div>

      {/* ── Switch-to-video request dialog ── */}
      {switchRequestFrom && (
        <div className="absolute inset-0 z-30 flex items-center justify-center bg-buddy-black/70 backdrop-blur-sm px-6">
          <div className="bg-buddy-surface-raised border border-buddy-surface rounded-2xl p-5 max-w-xs w-full text-center space-y-3 shadow-2xl">
            <Video size={22} className="mx-auto text-buddy-green" />
            <p className="text-sm font-semibold text-buddy-text-primary">{switchRequestFrom} wants to switch to video</p>
            <p className="text-xs text-buddy-text-secondary">Accepting turns the call into a video call for both of you.</p>
            <div className="flex gap-2">
              <Button variant="outline" className="flex-1" onClick={onDeclineSwitch}>Stay voice</Button>
              <Button className="flex-1" onClick={onAcceptSwitch}>Switch</Button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
