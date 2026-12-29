import { useEffect, useRef, useState, useCallback, useMemo } from 'react';
import { useParams, useNavigate, useBlocker } from 'react-router-dom';
import { PipChatPanel } from '@/components/live/PipChatPanel';
import {
  Mic, MicOff, Video, VideoOff, PhoneOff, Users, Copy, Check,
  MessageCircle, MessageCircleOff, Send,
  LogOut, Shield, Gift, X, Crown, Coins, Headphones,
  Monitor, ChevronDown, PictureInPicture2, UserPlus, Reply,
  MoreVertical, Star, Flag, Flame, Ban, EyeOff, BarChart3,
} from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Avatar } from '@/components/ui/Avatar';
import { ArtifactIcon } from '@/components/ui/ArtifactIcon';
import { livesApi } from '@/api/lives';
import { moderationApi } from '@/api/moderation';
import { profilesApi } from '@/api/profiles';
import { useToast } from '@/components/ui/Toast';
import { track } from '@/lib/analytics';
import { useLiveWebSocket } from '@/hooks/useLiveWebSocket';
import { useAuthStore } from '@/store/authStore';
import { walletApi } from '@/api/wallet';
import { useArtifactStore } from '@/store/artifactStore';
import { useMediaQuery } from '@/hooks/useMediaQuery';
import useSimulatedAttendees from '@/hooks/useSimulatedAttendees';
import VoiceIndicator from '@/components/live/VoiceIndicator';
import type { LiveCredentials, LiveRoomData, BuddyLive, CoHost, AttendeeInfo, PipShape } from '@/types/live';
import type { ChatMessage } from '@/hooks/useLiveWebSocket';

type Provider = 'agora' | 'livekit' | null;
type ConnectionState = 'connecting' | 'connected' | 'failed' | 'disconnected';

const REACTIONS = [
  { emoji: '🔥', label: 'Fire' },
  { emoji: '❤️', label: 'Love' },
  { emoji: '👍', label: 'Thumbs Up' },
  { emoji: '⭐', label: 'Star' },
  { emoji: '😂', label: 'LOL' },
  { emoji: '👏', label: 'Clap' },
  { emoji: '🙌', label: 'Raise Hands' },
  { emoji: '💯', label: '100' },
];

interface FloatingGift {
  id: number;
  artifactType: string;
}

export default function LiveRoom() {
  const { liveId } = useParams<{ liveId: string }>();
  const navigate = useNavigate();
  const profile = useAuthStore((s) => s.profile);
  const myUserId = profile?.user_id || '';

  const [roomData, setRoomData] = useState<LiveRoomData | null>(null);
  const [livePreview, setLivePreview] = useState<BuddyLive | null>(null);
  const [hasLocalSpeakerApproval, setHasLocalSpeakerApproval] = useState(false);
  const isHost = roomData?.host_user_id === myUserId;
  const isCohost = hasLocalSpeakerApproval || !!roomData?.co_hosts?.some((cohost) => cohost.user_id === myUserId);
  const canPublishFromPreview = !!livePreview && (
    livePreview.can_publish_media ?? (
      livePreview.host.user_id === myUserId ||
      livePreview.media_mode === 'everyone_av'
    )
  );
  const canPublishCameraFromPreview = canPublishFromPreview && !!livePreview && (
    livePreview.host.user_id === myUserId ||
    livePreview.media_mode === 'speaker_stage' ||
    livePreview.media_mode === 'everyone_av'
  );
  const [provider, setProvider] = useState<Provider>(null);
  const [connectionState, setConnectionState] = useState<ConnectionState>('disconnected');
  const [error, setError] = useState('');
  const [isMicOn, setIsMicOn] = useState(false);
  const [isCamOn, setIsCamOn] = useState(false);
  const [joinConfirmed, setJoinConfirmed] = useState(false);
  const [joinMicChoice, setJoinMicChoice] = useState(true);
  const [joinCamChoice, setJoinCamChoice] = useState(false);
  const [showEndConfirm, setShowEndConfirm] = useState(false);
  const handledCohostEventRef = useRef<unknown>(null);
  const handledEndedRef = useRef<unknown>(null);
  const [copied, setCopied] = useState(false);
  const [showChat, setShowChat] = useState(false);
  const [chatInput, setChatInput] = useState('');
  const [replyTo, setReplyTo] = useState<ChatMessage | null>(null);
  const [showGiftTotals, setShowGiftTotals] = useState(false);
  const [showRechargePrompt, setShowRechargePrompt] = useState(false);
  const [floatingGifts, setFloatingGifts] = useState<FloatingGift[]>([]);
  const [showGiftPicker, setShowGiftPicker] = useState(false);

  const {
    isConnected: wsConnected,
    chatMessages,
    reactions,
    viewerCount,
    giftTotals,
    lastGift,
    cohostEvents,
    currentPoll,
    setCurrentPoll,
    feedbackPinned,
    endedEvent,
    moderationEvents,
    giftRefunds,
    sendChat,
    sendReaction,
    sendGift,
    sendFeedbackPin,
  } = useLiveWebSocket(liveId);

  // A co-host invite addressed to me is actionable (accept/decline).
  const myPendingInvite = cohostEvents.find(
    (e) => e.action === 'invite' && e.user_id === myUserId
  );

  useToast();

  // ── Live enhancement state ───────────────────────────────────────────────
  const [showReactionPicker, setShowReactionPicker] = useState(false);
  const [showMoreMenu, setShowMoreMenu] = useState(false);
  const [showReportSheet, setShowReportSheet] = useState(false);
  const [reportReason, setReportReason] = useState('spam');
  const [notInterested, setNotInterested] = useState(false);
  const [hostMuted, setHostMuted] = useState(false);
  const [showPollComposer, setShowPollComposer] = useState(false);
  const [pollQuestion, setPollQuestion] = useState('');
  const [pollOptions, setPollOptions] = useState(['', '']);
  const [pollShowAfter, setPollShowAfter] = useState(300);
  const [pollDuration, setPollDuration] = useState(60);
  const [pollCreating, setPollCreating] = useState(false);
  const [nowTick, setNowTick] = useState(Date.now());
  const [feedbackRating, setFeedbackRating] = useState(0);
  const [feedbackComment, setFeedbackComment] = useState('');
  const [feedbackSent, setFeedbackSent] = useState(false);
  const [hostFeedback, setHostFeedback] = useState<{ count: number; average: number; recent: Array<{ rating: number; comment: string; display_name: string; avatar_url: string }> } | null>(null);
  const chatScrollRef = useRef<HTMLDivElement>(null);
  const [unseenWhilePaused, setUnseenWhilePaused] = useState(0);
  const nearBottomRef = useRef(true);
  const prevChatLenRef = useRef(0);

  const artifactBalance = useArtifactStore((s) => s.balance);
  const setArtifactBalance = useArtifactStore((s) => s.setBalance);

  // The artifact store is the room's wallet — nothing else populates it, so
  // the gift picker would always see 0 and every gift attempt would bounce
  // to the recharge prompt. Hydrate it from the wallet on mount and keep it
  // honest after every gift sent.
  useEffect(() => {
    walletApi.getBalance().then((res) => {
      const next = { dumbbell: 0, barbell: 0, burpee: 0, squat: 0, sprint: 0, pr: 0, champion: 0 };
      for (const item of res?.data?.regular_balance ?? []) {
        if (item.artifact_type in next) next[item.artifact_type as keyof typeof next] = item.quantity;
      }
      setArtifactBalance(next);
    }).catch(() => {});
  }, [setArtifactBalance]);

  const refreshArtifactBalance = useCallback(() => {
    walletApi.getBalance().then((res) => {
      const next = { dumbbell: 0, barbell: 0, burpee: 0, squat: 0, sprint: 0, pr: 0, champion: 0 };
      for (const item of res?.data?.regular_balance ?? []) {
        if (item.artifact_type in next) next[item.artifact_type as keyof typeof next] = item.quantity;
      }
      setArtifactBalance(next);
    }).catch(() => {});
  }, [setArtifactBalance]);

  const ARTIFACT_LIST = [
    { type: 'dumbbell', label: 'Dumbbell', value: 0.10 },
    { type: 'barbell', label: 'Barbell', value: 0.50 },
    { type: 'burpee', label: 'Burpee', value: 1.00 },
    { type: 'squat', label: 'Squat', value: 2.50 },
    { type: 'sprint', label: 'Sprint', value: 5.00 },
    { type: 'pr', label: 'PR', value: 10.00 },
    { type: 'champion', label: 'Champion', value: 25.00 },
  ];

  const [selectedGift, setSelectedGift] = useState<{ type: string; qty: number } | null>(null);
  const [showCoHostInput, setShowCoHostInput] = useState(false);
  const [coHostUsername, setCoHostUsername] = useState('');
  const [coHosts] = useState<CoHost[]>([]);

  const isAudioLive = roomData?.media_mode === 'audio_only' || (!roomData?.media_mode && roomData?.live_type === 'audio');
  const canPublishCamera = !!roomData && (
    isHost || roomData.media_mode === 'speaker_stage' || roomData.media_mode === 'everyone_av'
  );
  const [speakerRequests, setSpeakerRequests] = useState<{ user_id: string; username: string; display_name: string; avatar_url: string }[]>([]);
  const [hasRequestedToSpeak, setHasRequestedToSpeak] = useState(false);
  const [cohostToast, setCohostToast] = useState('');

  const showCohostToast = useCallback((message: string) => {
    setCohostToast(message);
    setTimeout(() => setCohostToast(''), 2500);
  }, []);

  // 1-second ticker for poll countdowns and hourglass animations.
  useEffect(() => {
    const t = window.setInterval(() => setNowTick(Date.now()), 1000);
    return () => window.clearInterval(t);
  }, []);

  // A late joiner picks up the poll already on the table.
  useEffect(() => {
    if (!liveId || !wsConnected || currentPoll) return;
    livesApi.getCurrentPoll(liveId).then((resp) => {
      const poll = (resp as unknown as { data: typeof currentPoll })?.data ?? (resp as { data?: typeof currentPoll })?.data;
      if (poll) setCurrentPoll(poll);
    }).catch(() => {});
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [liveId, wsConnected]);

  // The host sees the room's aggregate once the feedback form is pinned.
  useEffect(() => {
    if (!liveId || !feedbackPinned || !isHost) return;
    livesApi.getFeedback(liveId).then((resp) => {
      const data = (resp as unknown as { data?: { count: number; average: number; recent: Array<{ rating: number; comment: string; display_name: string; avatar_url: string }> } }).data;
      if (data && 'count' in data) setHostFeedback(data);
    }).catch(() => {});
  }, [liveId, feedbackPinned, isHost]);

  // Keep the live chat pinned to the newest message as the room updates.
  useEffect(() => {
    const el = chatScrollRef.current;
    if (!el) return;
    el.scrollTop = el.scrollHeight;
    nearBottomRef.current = true;
    setUnseenWhilePaused(0);
    prevChatLenRef.current = chatMessages.length;
  }, [chatMessages]);

  // Re-pin when the panel opens.
  useEffect(() => {
    if (!showChat) return;
    const el = chatScrollRef.current;
    if (el) el.scrollTop = el.scrollHeight;
    prevChatLenRef.current = chatMessages.length;
    nearBottomRef.current = true;
    setUnseenWhilePaused(0);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [showChat]);

  const handleChatScroll = useCallback(() => {
    const el = chatScrollRef.current;
    if (!el) return;
    const distance = el.scrollHeight - el.scrollTop - el.clientHeight;
    const near = distance < 80;
    nearBottomRef.current = near;
    if (near) setUnseenWhilePaused(0);
  }, []);

  const jumpToLatest = useCallback(() => {
    const el = chatScrollRef.current;
    if (!el) return;
    el.scrollTop = el.scrollHeight;
    nearBottomRef.current = true;
    setUnseenWhilePaused(0);
  }, []);

  const createPollNow = useCallback(async () => {
    if (!liveId) return;
    const options = pollOptions.map((o) => o.trim()).filter(Boolean);
    if (!pollQuestion.trim() || options.length < 2 || pollCreating) return;
    setPollCreating(true);
    try {
      await livesApi.createPoll(liveId, {
        question: pollQuestion.trim(),
        options,
        show_after_seconds: pollShowAfter,
        duration_seconds: pollDuration,
      });
      setShowPollComposer(false);
      setPollQuestion('');
      setPollOptions(['', '']);
      showCohostToast(`Poll scheduled ${pollShowAfter >= 60 ? `${Math.round(pollShowAfter / 60)}m` : `${pollShowAfter}s`} into the live`);
    } catch {
      showCohostToast('Could not create the poll');
    } finally {
      setPollCreating(false);
    }
  }, [liveId, pollQuestion, pollOptions, pollShowAfter, pollDuration, pollCreating, showCohostToast]);

  const voteInPoll = useCallback(async (option: number) => {
    if (!liveId || !currentPoll) return;
    try {
      const resp = await livesApi.votePoll(liveId, currentPoll.poll_id, option);
      const data = (resp as unknown as { data?: { tally: number[]; total_votes: number; your_vote: number } }).data;
      if (data) setCurrentPoll({ ...currentPoll, tally: data.tally, total_votes: data.total_votes, your_vote: data.your_vote });
    } catch {
      showCohostToast('Vote did not land — the poll may have closed');
    }
  }, [liveId, currentPoll, setCurrentPoll, showCohostToast]);

  const submitFeedback = useCallback(async () => {
    if (!liveId || feedbackRating < 1 || feedbackSent) return;
    try {
      await livesApi.submitFeedback(liveId, feedbackRating, feedbackComment.trim());
      setFeedbackSent(true);
    } catch {
      showCohostToast('Could not send feedback');
    }
  }, [liveId, feedbackRating, feedbackComment, feedbackSent, showCohostToast]);

  const followHost = useCallback(async () => {
    const hostName = roomData?.host_name;
    if (!hostName) return;
    try {
      await profilesApi.follow(hostName);
      showCohostToast(`Following ${roomData?.host_name}`);
    } catch {
      showCohostToast('Could not follow right now');
    } finally {
      setShowMoreMenu(false);
    }
  }, [roomData?.host_name, showCohostToast]);

  const reportLive = useCallback(async () => {
    if (!liveId || !roomData?.host_name) return;
    try {
      await moderationApi.createReport({
        target_user: roomData.host_user_id ?? '',
        reason: reportReason,
        description: `Reported from the live room: ${roomData.title ?? ''}`.trim(),
        content_url: `/live/${liveId}`,
      });
      showCohostToast('Report sent to moderation');
    } catch {
      showCohostToast('Could not file the report');
    } finally {
      setShowReportSheet(false);
      setShowMoreMenu(false);
    }
  }, [liveId, roomData, reportReason, showCohostToast]);

  const notInterestedNow = useCallback(async () => {
    if (!liveId) return;
    try {
      const resp = await livesApi.toggleNotInterested(liveId);
      const data = (resp as unknown as { data?: { not_interested: boolean } }).data;
      if (data) {
        setNotInterested(data.not_interested);
        showCohostToast(data.not_interested ? 'We will show this live less' : 'Restored to your feed');
      }
    } catch {} finally {
      setShowMoreMenu(false);
    }
  }, [liveId, showCohostToast]);

  const muteHostNow = useCallback(async () => {
    if (!liveId) return;
    try {
      const resp = await livesApi.toggleMuteHost(liveId);
      const data = (resp as unknown as { data?: { muted: boolean } }).data;
      if (data) {
        setHostMuted(data.muted);
        showCohostToast(data.muted ? 'You will not be recommended this host' : 'Recommendations restored');
      }
    } catch {} finally {
      setShowMoreMenu(false);
    }
  }, [liveId, showCohostToast]);

  const [attendees, setAttendees] = useState<AttendeeInfo[]>([]);
  const [isSharingScreen, setIsSharingScreen] = useState(false);
  const screenTrackRef = useRef<unknown>(null);

  const isDesktop = useMediaQuery('(min-width: 1024px)');

  const [pipShape, setPipShape] = useState<PipShape>('circle');
  const [showPipMenu, setShowPipMenu] = useState(false);
  const [showScreenShareToast, setShowScreenShareToast] = useState(false);
  const [showScreenShareBar, setShowScreenShareBar] = useState(true);
  const [focusedSpeakerId, setFocusedSpeakerId] = useState<string | null>(null);
  const [hostRowPinned, setHostRowPinned] = useState(true);
  const videoTrackMap = useRef<Map<string, MediaStreamTrack>>(new Map()).current;
  const screenVideoTrackRef = useRef<MediaStreamTrack | null>(null);
  const localAudioTrackRef = useRef<MediaStreamTrack | null>(null);
  const [pipDragPos, setPipDragPos] = useState<{ x: number; y: number } | null>(null);
  const [isPipActive, setIsPipActive] = useState(false);
  const [showPipChatPanel, setShowPipChatPanel] = useState(false);
  const pipWindowRef = useRef<Window | null>(null);
  const isPipSupported = typeof window !== 'undefined' && 'documentPictureInPicture' in window;

  const PIP_OPTIONS = [
    { value: 'circle', label: 'Circle', preview: 'rounded-full' },
    { value: 'rounded', label: 'Rounded', preview: 'rounded-lg' },
    { value: 'square', label: 'Square', preview: 'rounded-none' },
    { value: 'rectangle', label: 'Rectangle', preview: 'rounded-lg w-full' },
    { value: 'fit', label: 'Fit', preview: 'rounded-lg object-contain' },
    { value: 'fill', label: 'Fill', preview: 'rounded-lg object-cover' },
  ];
  const pipShapeStyles: Record<PipShape, string> = {
    circle: 'w-20 h-20 rounded-full object-cover',
    rounded: 'w-24 h-24 rounded-xl object-cover',
    square: 'w-24 h-24 rounded-none object-cover',
    rectangle: 'w-32 h-24 rounded-xl object-cover',
    fit: 'w-24 h-24 rounded-xl object-contain',
    fill: 'w-24 h-24 rounded-xl object-cover',
  };

  const hostUserIds = useMemo(() => new Set([
    roomData?.host_user_id,
    ...(roomData?.co_hosts?.map((ch) => ch.user_id) || []),
  ].filter(Boolean)), [roomData?.host_user_id, roomData?.co_hosts]);
  const hosts = attendees.filter((a) => hostUserIds.has(a.id));
  const simulatedAttendees = useSimulatedAttendees();
  const allAttendees: AttendeeInfo[] = useMemo(() =>
    connectionState === 'connected' ? [...attendees, ...simulatedAttendees] : attendees,
    [attendees, simulatedAttendees, connectionState]
  );

  // The gallery grid shows remote viewers only: hosts/co-hosts have their own
  // row (or are the local PiP), so rendering them twice is a bug.
  const showHostRow = connectionState === 'connected' && allAttendees.length > 3 && hostRowPinned;
  const gridAttendees: AttendeeInfo[] = useMemo(() =>
    allAttendees.filter((a) => !a.isLocal && (!showHostRow || !hostUserIds.has(a.id))),
    [allAttendees, showHostRow, hostUserIds]);

  const localVideoRef = useRef<HTMLVideoElement>(null);
  const pipRef = useRef<HTMLDivElement>(null);
  const recorderRef = useRef<MediaRecorder | null>(null);
  const recorderChunksRef = useRef<Blob[]>([]);
  const recorderSessionRef = useRef<string | null>(null);
  const chunkIndexRef = useRef(0);
  const chunkIntervalRef = useRef<ReturnType<typeof setInterval>>();

  const remoteContainerRef = useRef<HTMLDivElement>(null);
  const agoraClientRef = useRef<unknown>(null);
  const localTracksRef = useRef<unknown[]>([]);
  const livekitRoomRef = useRef<unknown>(null);
  const chatEndRef = useRef<HTMLDivElement>(null);
  const connectAttemptRef = useRef(0);
  const pipCleanupRef = useRef<(() => void) | null>(null);

  useEffect(() => {
    if (showChat) {
      chatEndRef.current?.scrollIntoView({ behavior: 'smooth' });
    }
  }, [chatMessages, showChat]);

  // T1.6 — Intercept route navigation while connected; show PipChatPanel fallback
  // so the viewer can keep chatting without returning to the full LiveRoom.
  const blocker = useBlocker(
    ({ currentLocation, nextLocation }) =>
      connectionState === 'connected' &&
      !showPipChatPanel &&
      currentLocation.pathname !== nextLocation.pathname
  );

  useEffect(() => {
    if (blocker.state === 'blocked') {
      // Try native PiP first; if unavailable or user is on an audio-only live,
      // fall back to in-page PipChatPanel overlay.
      const videoEl = localVideoRef.current || document.querySelector('video');
      const canNativePip =
        videoEl &&
        'requestPictureInPicture' in videoEl &&
        !isAudioLive &&
        connectionState === 'connected';

      if (canNativePip && videoEl) {
        (videoEl as HTMLVideoElement)
          .requestPictureInPicture()
          .then(() => {
            setIsPipActive(true);
            (videoEl as HTMLVideoElement).addEventListener(
              'leavepictureinpicture',
              () => setIsPipActive(false),
              { once: true }
            );
            blocker.proceed?.();
          })
          .catch(() => {
            // Native PiP rejected — show chat panel fallback
            setShowPipChatPanel(true);
            blocker.reset?.();
          });
      } else {
        // No native PiP support or audio-only — show PipChatPanel
        setShowPipChatPanel(true);
        blocker.reset?.();
      }
    }
  }, [blocker, connectionState, isAudioLive]);

  const addFloatingGift = useCallback((artifactType: string) => {
    const id = Date.now() + Math.random();
    setFloatingGifts((prev) => [...prev, { id, artifactType }]);
    setTimeout(() => {
      setFloatingGifts((prev) => prev.filter((g) => g.id !== id));
    }, 1500);
  }, []);

  // Gifts that arrive over the room socket (left-rail send path) animate
  // for every viewer, not just the sender.
  useEffect(() => {
    if (!lastGift || lastGift.sender_id === myUserId) return;
    addFloatingGift(lastGift.artifact_type);
  }, [lastGift, addFloatingGift, myUserId]);

  const handleArtifactGift = useCallback((artifactType: string) => {
    const bal = artifactBalance[artifactType as keyof typeof artifactBalance] || 0;
    if (bal < 1) {
      setShowRechargePrompt(true);
      return;
    }
    sendGift(artifactType, 1);
    addFloatingGift(artifactType);
    // Re-read the wallet so the picker reflects what is actually left.
    window.setTimeout(refreshArtifactBalance, 800);
  }, [artifactBalance, sendGift, addFloatingGift, refreshArtifactBalance]);

  const openGiftPicker = useCallback(() => {
    setShowGiftPicker(true);
  }, []);

  const selectGiftForChat = useCallback((type: string) => {
    setSelectedGift({ type, qty: 1 });
    setShowGiftPicker(false);
  }, []);

  const sortAttendees = useCallback((list: AttendeeInfo[]) => {
    return [...list].sort((a, b) => {
      if (a.isLocal) return -1;
      if (b.isLocal) return 1;
      if (a.isSpeaking !== b.isSpeaking) return a.isSpeaking ? -1 : 1;
      if (a.hasMicOn !== b.hasMicOn) return a.hasMicOn ? -1 : 1;
      return b.audioLevel - a.audioLevel;
    });
  }, []);

  const handleSpeakerChange = useCallback((speakers: { identity: string; isSpeaking: boolean; audioLevel: number }[]) => {
    setAttendees((prev) => {
      const updated = prev.map((a) => {
        const s = speakers.find((sp) => sp.identity === a.id);
        if (s) return { ...a, isSpeaking: s.isSpeaking, audioLevel: s.audioLevel };
        return { ...a, isSpeaking: false, audioLevel: 0 };
      });
      return sortAttendees(updated);
    });
  }, [sortAttendees]);

  const toggleScreenShare = useCallback(async () => {
    if (isSharingScreen) {
      if (provider === 'livekit') {
        const room = livekitRoomRef.current as { localParticipant: { setScreenShareEnabled: (v: boolean) => Promise<{ track?: { mediaStreamTrack?: MediaStreamTrack } | null }> } } | null;
        await room?.localParticipant.setScreenShareEnabled(false);
      } else if (provider === 'agora') {
        const client = agoraClientRef.current as { unpublish: (t: unknown) => Promise<void> } | null;
        if (screenTrackRef.current && client) {
          await client.unpublish(screenTrackRef.current);
          (screenTrackRef.current as { close?: () => void })?.close?.();
          screenTrackRef.current = null;
        }
      }
      setIsSharingScreen(false);
      screenVideoTrackRef.current = null;
    } else {
      if (provider === 'livekit') {
        const room = livekitRoomRef.current as { localParticipant: { setScreenShareEnabled: (v: boolean) => Promise<{ track?: { mediaStreamTrack?: MediaStreamTrack } | null }> } } | null;
        if (room) {
          const pub = await room.localParticipant.setScreenShareEnabled(true);
          if (pub?.track?.mediaStreamTrack) screenVideoTrackRef.current = pub.track.mediaStreamTrack;
          setIsSharingScreen(true);
          setShowScreenShareToast(true);
          setTimeout(() => setShowScreenShareToast(false), 2000);
          setTimeout(() => {
            if (!screenVideoTrackRef.current) {
              setIsSharingScreen((prev) => {
                if (prev) screenVideoTrackRef.current = null;
                return false;
              });
            }
          }, 5000);
        }
      } else if (provider === 'agora') {
        const { default: AgoraRTC } = await import('agora-rtc-sdk-ng');
        const client = agoraClientRef.current as { publish: (t: unknown) => Promise<void> } | null;
        if (client) {
          const screenTrack = await AgoraRTC.createScreenVideoTrack({}, 'enable');
          screenTrackRef.current = screenTrack;
          screenVideoTrackRef.current = (screenTrack as { mediaStreamTrack?: MediaStreamTrack }).mediaStreamTrack || null;
          await client.publish(screenTrack);
          setIsSharingScreen(true);
          setShowScreenShareToast(true);
          setTimeout(() => setShowScreenShareToast(false), 2000);
        }
      }
    }
  }, [isSharingScreen, provider]);

  const fetchRoomData = useCallback(async () => {
    if (!liveId) return;
    try {
      const res = await livesApi.getLive(liveId);
      setLivePreview(res.data);
      const isHostUser = res.data.host.user_id === myUserId;
      const canPublish = res.data.can_publish_media ?? (
        isHostUser || res.data.media_mode === 'everyone_av' || res.data.media_mode === 'speaker_stage'
      );
      setJoinMicChoice(canPublish);
      setJoinCamChoice(canPublish && isHostUser && res.data.media_mode !== 'audio_only');
      setJoinConfirmed(false);
    } catch {
      setConnectionState('failed');
      setError('Failed to load live details.');
    }
  }, [liveId, myUserId]);

  const admitAndConnect = useCallback(async () => {
    if (!liveId || !livePreview || connectionState === 'connecting') return;
    setError('');
    setConnectionState('connecting');
    try {
      // Admission and any entry fee happen only after the attendee confirms
      // their mic/camera choice.
      await livesApi.joinLive(liveId);
      track('live.joined', { object_type: 'live', object_id: liveId, surface: 'live_room' });
      const res = await livesApi.getLiveCredentials(liveId);
      setRoomData(res.data);
      setJoinConfirmed(true);
    } catch (err: any) {
      setConnectionState('disconnected');
      setError(err?.response?.data?.message || 'Failed to join this live.');
    }
  }, [liveId, livePreview, connectionState]);

  useEffect(() => {
    fetchRoomData();
  }, [fetchRoomData]);

  // Keep pending speaker requests visible to the host while the room is open.
  useEffect(() => {
    if ((!isHost && !isCohost) || !liveId) return;
    const refresh = () => livesApi.getCohostRequests(liveId).then((res) => setSpeakerRequests(res.data || [])).catch(() => {});
    refresh();
    const timer = window.setInterval(refresh, 10000);
    return () => window.clearInterval(timer);
  }, [isHost, isCohost, liveId]);

  // React to realtime cohost events broadcast through the room socket
  useEffect(() => {
    if (cohostEvents.length === 0) return;
    const last = cohostEvents[cohostEvents.length - 1];
    if (!last?.display_name) return;
    if (handledCohostEventRef.current === last) return;
    handledCohostEventRef.current = last;
    if (last.action === 'request') {
      if (isHost || isCohost) {
        showCohostToast(`${last.display_name} requested to speak`);
        livesApi.getCohostRequests(liveId!).then((res) => setSpeakerRequests(res.data || [])).catch(() => {});
      }
    } else if (last.action === 'invite') {
      if (myUserId && last.user_id === myUserId) {
        showCohostToast(`${last.display_name} invited you to co-host`);
      }
    } else if (last.action === 'removed') {
      if (myUserId && last.user_id === myUserId) {
        showCohostToast(`You are no longer a co-host.`);
      }
    } else if (last.action === 'response') {
      if (last.user_id === myUserId) {
        if (last.decision === 'decline') {
          showCohostToast('Your request was denied.');
        } else if (last.media_permission_updated) {
          setHasLocalSpeakerApproval(true);
          showCohostToast('You can speak now. Turn on your mic or camera when ready.');
        } else {
          showCohostToast('You were approved. Rejoin the live to enable media.');
        }
      } else if (isHost || isCohost) {
        if (last.decision === 'decline') {
          showCohostToast(`${last.display_name || last.username} was denied`);
        } else if (last.media_permission_updated) {
          showCohostToast(`${last.display_name || last.username} can now speak`);
        }
      }
    }
  }, [cohostEvents, isHost, isCohost, myUserId, liveId, showCohostToast]);

  // Room-wide moderation + end-of-live + refund events (server-broadcast).
  // (Registered after leaveRoom is defined to avoid a TDZ reference.)

  const joinLiveKit = useCallback(async (creds: LiveCredentials['livekit'], attempt: number) => {
    if (!creds.url || !creds.token) {
      setConnectionState('failed');
      setError('No video provider available.');
      return false;
    }
    try {
      const { Room, VideoPresets } = await import('livekit-client');
      const room = new Room({
        adaptiveStream: true, dynacast: true,
        videoCaptureDefaults: { resolution: VideoPresets.h720.resolution },
        publishDefaults: { videoSimulcastLayers: [VideoPresets.h720, VideoPresets.h360, VideoPresets.h180], videoCodec: 'vp8' },
      });
      livekitRoomRef.current = room;

      room.on('trackSubscribed', (track, _publication, participant) => {
        const mst = track.mediaStreamTrack;
        if (mst) videoTrackMap.set(participant.identity, mst);
        if (track.kind === 'video') {
          const container = document.createElement('div');
          container.id = `remote-lk-${participant.identity}`;
          container.className = 'relative rounded-xl overflow-hidden bg-buddy-surface';
          remoteContainerRef.current?.appendChild(container);
          container.appendChild(track.attach());
        }
        if (track.kind === 'audio') track.attach();
      });
      room.on('trackUnsubscribed', (_track, _publication, participant) => {
        videoTrackMap.delete(participant.identity);
        document.getElementById(`remote-lk-${participant.identity}`)?.remove();
      });

      room.on('participantConnected', (participant) => {
        setAttendees((prev) => sortAttendees([...prev, {
          id: participant.identity,
          displayName: participant.name || participant.identity,
          avatarUrl: participant.metadata || '',
          isSpeaking: false,
          hasMicOn: Array.from(participant.trackPublications.values()).some((p) => p.kind === 'audio' && p.isEnabled),
          hasVideoOn: Array.from(participant.trackPublications.values()).some((p) => p.kind === 'video' && p.isEnabled),
          isLocal: false,
          audioLevel: 0,
        }]));
      });
      room.on('participantDisconnected', (participant) => {
        videoTrackMap.delete(participant.identity);
        document.getElementById(`remote-lk-${participant.identity}`)?.remove();
        setAttendees((prev) => prev.filter((a) => a.id !== participant.identity));
      });
      room.on('connectionStateChanged', (state) => {
        if (state === 'disconnected') setConnectionState('disconnected');
      });

      try {
        await room.connect(creds.url, creds.token);
      } catch (err) {
        if (connectAttemptRef.current !== attempt) {
          room.disconnect();
          return false;
        }
        room.disconnect();
        const msg = err instanceof Error ? err.message : String(err);
        const isAuthError = /401|unauthori[sz]ed|permission|token|invalid/i.test(msg);
        setConnectionState('failed');
        setError(
          isAuthError
            ? 'Live connection could not be authenticated. Please leave and rejoin. If it keeps happening, the live service may need to be reconfigured.'
            : 'Could not connect to the live session. Please check your connection and try again.',
        );
        return false;
      }

      if (connectAttemptRef.current !== attempt) {
        room.disconnect();
        return false;
      }

      let camOk = false;
      let micOk = false;
      if (creds.can_publish) {
        if (joinMicChoice) {
          try {
            await room.localParticipant.setMicrophoneEnabled(true);
            micOk = true;
          } catch {
            // Continue connecting even when the selected microphone is unavailable.
          }
        }
        if (joinCamChoice && !isAudioLive) {
          try {
            await room.localParticipant.setCameraEnabled(true);
            camOk = true;
          } catch {
            // Keep audio or listener access if the camera cannot start.
          }
        }
      }
      setIsCamOn(camOk);
      setIsMicOn(micOk);

      if (connectAttemptRef.current !== attempt) {
        room.disconnect();
        return false;
      }

      if (localVideoRef.current) {
        room.localParticipant.videoTrackPublications.forEach((pub) => {
          if (pub.track) pub.track.attach(localVideoRef.current!);
        });
      }
      room.localParticipant.audioTrackPublications.forEach((pub) => {
        if (pub.track?.kind === 'audio' && pub.track.mediaStreamTrack) {
          localAudioTrackRef.current = pub.track.mediaStreamTrack;
        }
      });

      // Build initial attendee list
      const localAttendee: AttendeeInfo = {
        id: profile?.user_id || 'local',
        displayName: profile?.display_name || 'You',
        avatarUrl: profile?.avatar_url || '',
        isSpeaking: false,
        hasMicOn: micOk,
        hasVideoOn: camOk,
        isLocal: true,
        audioLevel: 0,
      };
      const remoteAttendees: AttendeeInfo[] = Array.from(room.remoteParticipants.values()).map((p) => ({
        id: p.identity,
        displayName: p.name || p.identity,
        avatarUrl: p.metadata || '',
        isSpeaking: false,
        hasMicOn: Array.from(p.trackPublications.values()).some((pub) => pub.kind === 'audio' && pub.isEnabled),
        hasVideoOn: Array.from(p.trackPublications.values()).some((pub) => pub.kind === 'video' && pub.isEnabled),
        isLocal: false,
        audioLevel: 0,
      }));
      setAttendees(sortAttendees([localAttendee, ...remoteAttendees]));

      // Listen for track changes to update mic/video status + capture screen share
      room.on('trackPublished', (publication, participant) => {
        if (participant.isLocal && publication.kind === 'video' && (publication as unknown as { source: string }).source === 'screen_share') {
          const track = publication.track;
          if (track?.mediaStreamTrack) screenVideoTrackRef.current = track.mediaStreamTrack;
        }
        setAttendees((prev) => prev.map((a) =>
          a.id === participant.identity
            ? { ...a, hasMicOn: Array.from(participant.trackPublications.values()).some((p) => p.kind === 'audio' && p.isEnabled), hasVideoOn: Array.from(participant.trackPublications.values()).some((p) => p.kind === 'video' && p.isEnabled) }
            : a
        ));
      });

      // Active speaker detection
      room.on('activeSpeakersChanged', (speakers) => {
        handleSpeakerChange(speakers.map((s) => ({
          identity: s.identity,
          isSpeaking: true,
          audioLevel: s.audioLevel || 0,
        })));
        // Reset non-speakers
        setAttendees((prev) => prev.map((a) => {
          if (speakers.some((s) => s.identity === a.id)) return a;
          return { ...a, isSpeaking: false, audioLevel: 0 };
        }));
      });

      startClientRecording().catch(() => {});

      setConnectionState('connected');
      setProvider('livekit');
      return true;
    } catch {
      setConnectionState('failed');
      setError('Could not connect to live session.');
      return false;
    }
  }, [sortAttendees, handleSpeakerChange, profile, isAudioLive, joinMicChoice, joinCamChoice]);

  const connect = useCallback(async () => {
    if (!roomData || !joinConfirmed) return;
    const creds = roomData.credentials;
    const attempt = ++connectAttemptRef.current;
    setConnectionState('connecting');

    const livekitOk = creds.livekit?.url && creds.livekit?.token;
    if (livekitOk) {
      const ok = await joinLiveKit(creds.livekit, attempt);
      if (connectAttemptRef.current !== attempt) return;
      if (ok) return;
      // joinLiveKit sets a specific failure message (including auth errors).
      return;
    }

    setConnectionState('failed');
    setError(creds.livekit?.error || 'Live video is unavailable. Please try again in a moment.');
  }, [roomData, joinConfirmed, joinLiveKit]);

  useEffect(() => {
    if (roomData && roomData.status !== 'ended' && joinConfirmed) connect();
    return () => {
      connectAttemptRef.current++;
      pipCleanupRef.current?.();
      pipCleanupRef.current = null;
      stopClientRecording();
      leaveRoom();
    };
  }, [roomData, joinConfirmed, connect]);

  const toggleMic = async () => {
    const tracks = localTracksRef.current as Array<{ setEnabled: (v: boolean) => void; muted: boolean }>;
    if (provider === 'agora' && tracks[0]) { tracks[0].setEnabled(!isMicOn); }
    else if (provider === 'livekit') {
      const room = livekitRoomRef.current as { localParticipant: { setMicrophoneEnabled: (v: boolean) => void } } | null;
      await room?.localParticipant.setMicrophoneEnabled(!isMicOn);
    }
    setIsMicOn(!isMicOn);
  };

  const toggleCam = async () => {
    const tracks = localTracksRef.current as Array<{ setEnabled: (v: boolean) => void; muted: boolean }>;
    if (provider === 'agora' && tracks[1]) { tracks[1].setEnabled(!isCamOn); }
    else if (provider === 'livekit') {
      const room = livekitRoomRef.current as { localParticipant: { setCameraEnabled: (v: boolean) => void } } | null;
      await room?.localParticipant.setCameraEnabled(!isCamOn);
    }
    setIsCamOn(!isCamOn);
  };

  const togglePictureInPicture = useCallback(async () => {
    if (pipWindowRef.current) {
      pipWindowRef.current.close();
      pipWindowRef.current = null;
      setIsPipActive(false);
      return;
    }
    if (document.pictureInPictureElement) {
      await document.exitPictureInPicture().catch(() => {});
      setIsPipActive(false);
      return;
    }
    const localStream = localVideoRef.current?.srcObject;
    if ('documentPictureInPicture' in window && localStream) {
      try {
        const pipWin = await (window as unknown as { documentPictureInPicture: { requestWindow: (opts: Record<string, unknown>) => Promise<Window> } }).documentPictureInPicture.requestWindow({
          width: 420, height: 340, copyStyleSheets: true,
        });
        pipWindowRef.current = pipWin;
        setIsPipActive(true);

        pipWin.document.body.innerHTML = `
          <div style="width:100%;height:100%;position:relative;background:#000;display:flex;flex-direction:column;overflow:hidden;">
            <video id="pip-video" autoplay muted playsinline style="flex:1;width:100%;object-fit:contain;min-height:0;"></video>
            <div style="display:flex;justify-content:center;gap:16px;padding:10px 8px;background:rgba(0,0,0,0.85);">
              <button id="pip-mic" style="width:36px;height:36px;border-radius:50%;border:none;cursor:pointer;font-size:16px;display:flex;align-items:center;justify-content:center;background:#1E1E1E;color:#fff;">${isMicOn ? '🎤' : '🔇'}</button>
              <button id="pip-cam" style="width:36px;height:36px;border-radius:50%;border:none;cursor:pointer;font-size:16px;display:flex;align-items:center;justify-content:center;background:#1E1E1E;color:#fff;">${isCamOn ? '📷' : '📵'}</button>
              <button id="pip-fullscreen" style="width:36px;height:36px;border-radius:50%;border:none;cursor:pointer;font-size:16px;display:flex;align-items:center;justify-content:center;background:#1E1E1E;color:#fff;">⛶</button>
            </div>
          </div>
        `;

        const pipVideo = pipWin.document.getElementById('pip-video') as HTMLVideoElement;
        pipVideo.srcObject = localStream;

        pipWin.document.getElementById('pip-mic')!.onclick = toggleMic;
        pipWin.document.getElementById('pip-cam')!.onclick = toggleCam;
        pipWin.document.getElementById('pip-fullscreen')!.onclick = () => {
          pipWin.document.documentElement.requestFullscreen().catch(() => {});
        };

        pipWin.addEventListener('pagehide', () => {
          pipWindowRef.current = null;
          setIsPipActive(false);
        });
        return;
      } catch {
        // Document PiP failed or cancelled, fall through to video PiP
      }
    }

    const videoEl = localVideoRef.current || document.querySelector('video');
    if (videoEl && 'requestPictureInPicture' in videoEl) {
      try {
        await videoEl.requestPictureInPicture();
        setIsPipActive(true);
        videoEl.addEventListener('leavepictureinpicture', () => {
          setIsPipActive(false);
        }, { once: true });
      } catch {
        // Standard PiP rejected
      }
    }
  }, [isMicOn, isCamOn, toggleMic, toggleCam]);

  useEffect(() => {
    const handleBeforeUnload = () => {
      const videoEl = localVideoRef.current || document.querySelector('video');
      if (videoEl && 'requestPictureInPicture' in videoEl && !document.pictureInPictureElement) {
        videoEl.requestPictureInPicture().catch(() => {});
      }
    };
    window.addEventListener('beforeunload', handleBeforeUnload);
    return () => window.removeEventListener('beforeunload', handleBeforeUnload);
  }, []);

  const leaveRoom = useCallback(async (_reason?: string, opts?: { postMessage?: string }) => {
    if (pipWindowRef.current) {
      pipWindowRef.current.close();
      pipWindowRef.current = null;
      setIsPipActive(false);
    }
    if (isSharingScreen) {
      const st = screenTrackRef.current as { stop?: () => void; close?: () => void } | null;
      st?.stop?.();
      st?.close?.();
      screenTrackRef.current = null;
    }
    screenVideoTrackRef.current = null;
    setIsSharingScreen(false);
    if (provider === 'agora') {
      const client = agoraClientRef.current as { leave: () => Promise<void> } | null;
      const tracks = localTracksRef.current as Array<{ stop: () => void; close: () => void }>;
      tracks.forEach((t) => { t.stop(); t.close(); });
      if (client) await client.leave();
    } else if (provider === 'livekit') {
      const room = livekitRoomRef.current as { disconnect: () => void } | null;
      room?.disconnect();
    }
    agoraClientRef.current = null;
    localTracksRef.current = [];
    livekitRoomRef.current = null;
    setAttendees([]);
    setConnectionState('disconnected');
    setProvider(null);
    if (opts?.postMessage) {
      // Briefly show the reason, then take the viewer back to the lives list.
      showCohostToast(opts.postMessage);
      window.setTimeout(() => navigate('/lives'), 900);
    }
  }, [isSharingScreen, navigate, provider, showCohostToast]);

  // Room-wide moderation + end-of-live + refund events (server-broadcast).
  useEffect(() => {
    if (!moderationEvents.length) return;
    const last = moderationEvents[moderationEvents.length - 1];
    if (handledCohostEventRef.current === last) return;
    handledCohostEventRef.current = last;
    if (last.user_id === myUserId) {
      if (last.action === 'remove') {
        void leaveRoom('ended', { postMessage: 'You were removed from this live.' });
      } else if (last.action === 'mute') {
        setIsMicOn(false);
        (livekitRoomRef.current as any)?.localParticipant?.setMicrophoneEnabled?.(false).catch(() => {});
        showCohostToast('You were muted by the host.');
      } else if (last.action === 'unmute') {
        showCohostToast('The host unmuted you. You can turn your mic back on.');
      }
    } else if (isHost || isCohost) {
      const who = last.username || 'A participant';
      if (last.action === 'remove') showCohostToast(`${who} was removed.`);
      else if (last.action === 'mute') showCohostToast(`${who} was muted.`);
      else if (last.action === 'unmute') showCohostToast(`${who} was unmuted.`);
    }
  }, [moderationEvents, myUserId, isHost, isCohost, leaveRoom, showCohostToast]);

  useEffect(() => {
    if (!endedEvent || isHost) return;
    if (handledEndedRef.current === endedEvent) return;
    handledEndedRef.current = endedEvent;
    void leaveRoom('ended', { postMessage: 'This live has ended.' });
  }, [endedEvent, isHost, leaveRoom]);

  useEffect(() => {
    if (!giftRefunds.length) return;
    const last = giftRefunds[giftRefunds.length - 1];
    if (handledCohostEventRef.current === last) return;
    handledCohostEventRef.current = last;
    showCohostToast(`A ${last.artifact_type} gift was refunded.`);
  }, [giftRefunds, showCohostToast]);

  const handleEndLive = async (saveReplay = false) => {
    if (!liveId) return;
    shouldSaveReplayRef.current = saveReplay;
    if (saveReplay) {
      await stopClientRecordingAsync();
    } else {
      await stopClientRecording();
    }
    try { await livesApi.endLive(liveId, saveReplay); } catch {}
    await leaveRoom();
    navigate('/lives');
  };

  const handleLeave = async () => {
    await leaveRoom();
    navigate('/lives');
  };

  const handleCopyLink = () => {
    navigator.clipboard.writeText(window.location.href);
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  };

  const startClientRecording = useCallback(async () => {
    if (!liveId || !livekitRoomRef.current) return;
    try {
      const { Room } = await import('livekit-client');
      const room = livekitRoomRef.current as InstanceType<typeof Room>;
      const publications = Array.from(room.localParticipant.trackPublications.values());
      const videoPub = publications.find((p) => p.kind === 'video');
      const audioPub = publications.find((p) => p.kind === 'audio');
      const tracks: MediaStreamTrack[] = [];
      if (videoPub?.track?.mediaStreamTrack) tracks.push(videoPub.track.mediaStreamTrack);
      if (audioPub?.track?.mediaStreamTrack) tracks.push(audioPub.track.mediaStreamTrack);
      if (!tracks.length) return;

      const mediaStream = new MediaStream(tracks);
      const mimeType = MediaRecorder.isTypeSupported('video/webm;codecs=vp9')
        ? 'video/webm;codecs=vp9'
        : 'video/webm';
      const recorder = new MediaRecorder(mediaStream, { mimeType });
      recorderRef.current = recorder;
      recorderChunksRef.current = [];
      chunkIndexRef.current = 0;
      shouldSaveReplayRef.current = false;

      const res = await livesApi.initClientRecording(liveId);
      recorderSessionRef.current = res.data?.session_id || null;

      recorder.ondataavailable = (e) => {
        if (e.data.size > 0) {
          recorderChunksRef.current.push(e.data);
        }
      };

      recorder.onstop = async () => {
        if (!shouldSaveReplayRef.current) {
          recorderChunksRef.current = [];
          return;
        }
        if (recorderChunksRef.current.length > 0 && liveId) {
          const blob = new Blob(recorderChunksRef.current, { type: mimeType });
          const idx = chunkIndexRef.current++;
          try {
            await livesApi.uploadReplayChunk(liveId, blob, idx);
          } catch {}
          recorderChunksRef.current = [];
        }
        if (liveId) {
          try {
            await livesApi.completeClientReplay(liveId);
          } catch {}
        }
      };

      chunkIntervalRef.current = setInterval(() => {
        if (recorderRef.current?.state === 'recording') {
          recorderRef.current.stop();
          recorderRef.current.start(30000);
        }
      }, 30000);

      recorder.start(30000);
    } catch {}
  }, [liveId]);

  const shouldSaveReplayRef = useRef(false);

  const stopClientRecording = useCallback(async () => {
    clearInterval(chunkIntervalRef.current);
    if (recorderRef.current?.state === 'recording') {
      recorderRef.current.stop();
    }
    recorderRef.current = null;
  }, []);

  const stopClientRecordingAsync = useCallback(async () => {
    clearInterval(chunkIntervalRef.current);
    if (recorderRef.current?.state === 'recording') {
      await new Promise<void>((resolve) => {
        const orig = recorderRef.current!.onstop;
        recorderRef.current!.onstop = async (e: Event) => {
          await (orig as (e: Event) => Promise<void> | void)?.(e);
          recorderRef.current = null;
          resolve();
        };
        recorderRef.current!.stop();
      });
    } else {
      recorderRef.current = null;
    }
  }, []);

  const handleReaction = useCallback((emoji: string) => {
    sendReaction(emoji);
  }, [sendReaction]);

  // Implicit form submission depends on focus routing, which the gift picker
  // breaks — pressing Enter in the input did nothing once a gift was attached.
  // Drive the submit explicitly from the input's own keydown instead.
  const submitChat = () => {
    if (!chatInput.trim() && !selectedGift) return;
    const payload: { message: string; gift?: { artifact_type: string; quantity: number } } = { message: chatInput.trim() };
    if (selectedGift) {
      payload.gift = { artifact_type: selectedGift.type, quantity: selectedGift.qty };
      addFloatingGift(selectedGift.type);
    }
    sendChat(payload.message, payload.gift, replyTo);
    setChatInput('');
    setSelectedGift(null);
    setReplyTo(null);
  };

  const handleSendChat = (e: React.FormEvent) => {
    e.preventDefault();
    submitChat();
  };

  const liveMessages = chatMessages.slice(-15);

  if (!liveId) {
    return <div className="p-4 text-center text-buddy-text-secondary">Invalid live session.</div>;
  }

  return (
    // 100dvh (not h-screen) so the room fits the visible viewport on mobile
    // with the URL bar visible — h-screen overflows and forces scrolling.
    <div className="h-dvh bg-buddy-black flex flex-col">
      {/* HEADER */}
      <header className="flex items-center justify-between px-4 py-3 bg-buddy-black/80 backdrop-blur z-20 shrink-0">
        <div className="flex items-center gap-3">
          {roomData && (
            <>
              <Avatar src={roomData.host_avatar} alt={roomData.host_name} size="sm" />
              <div>
                <h1 className="text-sm font-semibold truncate max-w-[200px]">{roomData.title}</h1>
                <p className="text-xs text-buddy-text-secondary flex items-center gap-1.5">
                  {roomData.host_name}
                  <span className="inline-flex items-center gap-0.5 text-[10px] bg-buddy-green/10 text-buddy-green px-1.5 py-0.5 rounded-full font-medium">
                    <Shield size={10} /> Host
                  </span>
                </p>
              </div>
            </>
          )}
        </div>
        <div className="flex items-center gap-2">
          {/* Collapsible gift totals */}
          {isHost && Object.keys(giftTotals).length > 0 && (
            <div className="relative">
              <button
                onClick={() => setShowGiftTotals(!showGiftTotals)}
                className="flex items-center gap-1 text-xs text-buddy-text-secondary bg-buddy-surface/30 px-2 py-1 rounded-lg hover:bg-buddy-surface/50 transition-colors"
              >
                <div className="flex -space-x-1.5 mr-0.5">
                  {Object.entries(giftTotals).slice(0, 3).map(([k]) => (
                    <span key={k} className="relative">
                      <ArtifactIcon artifact={k} size={12} />
                    </span>
                  ))}
                </div>
                <span className="font-coin font-bold">
                  {Object.values(giftTotals).reduce((a, b) => a + b, 0)}
                </span>
                <Gift size={10} />
              </button>
              {showGiftTotals && (
                <div className="absolute right-0 top-full mt-1 bg-buddy-surface rounded-xl p-2 shadow-xl border border-buddy-surface-raised min-w-[140px] z-30">
                  {Object.entries(giftTotals).map(([k, v]) => (
                    <div key={k} className="flex items-center justify-between gap-2 px-1 py-1 text-xs">
                      <span className="flex items-center gap-1">
                        <ArtifactIcon artifact={k} size={14} />
                        <span className="capitalize text-buddy-text-secondary">{k}</span>
                      </span>
                      <span className="font-coin font-bold">{v}</span>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}
          <button onClick={handleCopyLink} className="p-2 rounded-lg hover:bg-buddy-surface text-buddy-text-secondary">
            {copied ? <Check size={18} /> : <Copy size={18} />}
          </button>
          {(isHost || isCohost) && (
            <button onClick={() => setShowCoHostInput(!showCoHostInput)} className="p-2 rounded-lg hover:bg-buddy-surface text-buddy-text-secondary" title="Manage co-hosts">
              <Crown size={18} />
            </button>
          )}
          <span className="flex items-center gap-1 text-xs text-buddy-text-secondary">
            <Users size={14} /> {viewerCount}
          </span>
          {isPipSupported && connectionState === 'connected' && (
            <button onClick={togglePictureInPicture}
              className={`p-2 rounded-lg transition-colors ${isPipActive ? 'bg-buddy-green text-[#04241A]' : 'hover:bg-buddy-surface text-buddy-text-secondary'}`}
              title={isPipActive ? 'Exit Picture-in-Picture' : 'Picture-in-Picture'}
            ><PictureInPicture2 size={18} /></button>
          )}
          <span className={`flex items-center gap-1 text-xs px-2 py-1 rounded-full ${
            wsConnected ? 'bg-buddy-green/20 text-buddy-green' : 'bg-buddy-red/20 text-buddy-red'
          }`}>
            <span className={`w-1.5 h-1.5 rounded-full ${wsConnected ? 'bg-buddy-green' : 'bg-buddy-red'}`} />
            {wsConnected ? 'Live' : 'Offline'}
          </span>
          {!isHost && (
            <div className="relative">
              <button
                onClick={() => setShowMoreMenu((v) => !v)}
                className="p-2 rounded-full hover:bg-buddy-surface text-buddy-text-primary transition-colors"
                title="More actions"
                aria-label="More actions"
              ><MoreVertical size={18} /></button>
              {showMoreMenu && (
                <div className="absolute right-0 top-full mt-2 z-50 w-60 bg-buddy-surface border border-buddy-surface-raised rounded-2xl shadow-2xl overflow-hidden py-1.5 text-sm text-buddy-text-primary">
                  <button onClick={followHost} className="w-full flex items-center gap-2.5 px-3 py-2.5 hover:bg-buddy-surface-raised">
                    <UserPlus size={16} className="text-buddy-green" /> Follow {roomData?.host_name || 'host'}
                  </button>
                  <button onClick={() => { setShowReportSheet(true); }} className="w-full flex items-center gap-2.5 px-3 py-2.5 hover:bg-buddy-surface-raised">
                    <Flag size={16} className="text-amber-400" /> Report live
                  </button>
                  <button onClick={notInterestedNow} className="w-full flex items-center gap-2.5 px-3 py-2.5 hover:bg-buddy-surface-raised">
                    {notInterested ? <Check size={16} className="text-buddy-green" /> : <EyeOff size={16} className="text-buddy-text-secondary" />}
                    Not interested in this live
                  </button>
                  <button onClick={muteHostNow} className="w-full flex items-center gap-2.5 px-3 py-2.5 hover:bg-buddy-surface-raised">
                    {hostMuted ? <Check size={16} className="text-buddy-green" /> : <Ban size={16} className="text-red-400" />}
                    Never recommend this host
                  </button>
                </div>
              )}
            </div>
          )}
        </div>
      </header>

      {/* CO-HOST INPUT */}
      {showCoHostInput && isHost && (
        <div className="bg-buddy-surface px-4 py-2 flex items-center gap-2 border-b border-buddy-surface-raised shrink-0">
          <input type="text" value={coHostUsername} onChange={(e) => setCoHostUsername(e.target.value)}
            placeholder="Enter username to invite..."
            className="flex-1 bg-buddy-black rounded-lg px-3 py-1.5 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-1 focus:ring-buddy-green/30"
          />
          <button onClick={async () => {
            if (!coHostUsername.trim() || !liveId) return;
            try {
              await livesApi.inviteCohost(liveId, coHostUsername.trim());
              showCohostToast(`Invited @${coHostUsername.trim()} to co-host`);
              setCoHostUsername('');
            } catch {}
          }} className="text-xs bg-buddy-green text-[#04241A] px-3 py-1.5 rounded-lg font-semibold">Invite</button>
          <button onClick={() => setShowCoHostInput(false)} className="text-buddy-text-secondary p-1"><X size={16} /></button>
        </div>
      )}

      {/* SPEAKER REQUESTS — host panel */}
      {(isHost || isCohost) && speakerRequests.length > 0 && (
        <div className="bg-buddy-surface/60 px-4 py-2 border-b border-buddy-surface-raised shrink-0 space-y-1.5">
          <p className="text-xs font-semibold text-buddy-text-secondary flex items-center gap-1.5">
            <Headphones size={12} /> Speaker requests ({speakerRequests.length})
          </p>
          {speakerRequests.map((req) => (
            <div key={req.user_id} className="flex items-center gap-2 bg-buddy-black/40 rounded-lg px-2.5 py-1.5">
              <Avatar src={req.avatar_url} alt={req.display_name} size="sm" />
              <div className="flex-1 min-w-0">
                <p className="text-xs font-medium truncate">{req.display_name}</p>
                <p className="text-[10px] text-buddy-text-secondary">@{req.username}</p>
              </div>
              <button onClick={async () => {
                try {
                  await livesApi.respondToSpeakRequest(liveId!, req.username, 'approve');
                  setSpeakerRequests((prev) => prev.filter((r) => r.user_id !== req.user_id));
                  showCohostToast(`@${req.username} can now speak`);
                } catch {}
              }} className="text-[11px] bg-buddy-green text-[#04241A] px-2.5 py-1 rounded-lg font-semibold">Approve</button>
              <button onClick={async () => {
                try {
                  await livesApi.respondToSpeakRequest(liveId!, req.username, 'deny');
                  setSpeakerRequests((prev) => prev.filter((r) => r.user_id !== req.user_id));
                } catch {}
              }} className="text-[11px] bg-buddy-surface text-buddy-text-secondary px-2.5 py-1 rounded-lg">Deny</button>
            </div>
          ))}
        </div>
      )}

      {/* COHOST TOAST */}
      {cohostToast && (
        <div className="absolute top-16 left-1/2 -translate-x-1/2 z-50 animate-slide-in-down">
          <div className="bg-buddy-green/90 backdrop-blur text-white px-4 py-2 rounded-full text-sm font-semibold flex items-center gap-2 shadow-xl">
            <Crown size={14} /> {cohostToast}
          </div>
        </div>
      )}

      {/* PENDING CO-HOST INVITE — accept/decline (invitee only) */}
      {myPendingInvite && (
        <div className="absolute top-16 left-1/2 -translate-x-1/2 z-50 animate-slide-in-down">
          <div className="bg-buddy-surface border border-buddy-surface-raised text-buddy-text-primary px-4 py-2 rounded-full text-sm font-semibold flex items-center gap-3 shadow-xl">
            <Crown size={14} className="text-buddy-yellow" />
            <span>{myPendingInvite.display_name || myPendingInvite.username} invited you to co-host</span>
            <button onClick={async () => {
              try {
                await livesApi.respondCohostInvite(liveId!, 'accept');
                showCohostToast('You are now a co-host');
              } catch {}
            }} className="bg-buddy-green text-[#04241A] px-2.5 py-1 rounded-full text-xs font-semibold">Accept</button>
            <button onClick={async () => {
              try {
                await livesApi.respondCohostInvite(liveId!, 'decline');
                showCohostToast('Invite declined');
              } catch {}
            }} className="bg-buddy-surface text-buddy-text-secondary px-2.5 py-1 rounded-full text-xs">Decline</button>
          </div>
        </div>
      )}
      {coHosts.length > 0 && (
        <div className="bg-buddy-surface/50 px-4 py-1.5 flex items-center gap-2 overflow-x-auto border-b border-buddy-surface-raised shrink-0">
          <Crown size={12} className="text-buddy-yellow shrink-0" />
          {coHosts.map((ch) => (
            <span key={ch.user_id} className="flex items-center gap-1 text-xs text-buddy-text-secondary bg-buddy-surface px-2 py-0.5 rounded-full shrink-0">
              <Avatar src={ch.avatar_url} alt={ch.display_name} size="sm" />
              {ch.display_name}
            </span>
          ))}
        </div>
      )}

      {/* Screen share indicator bar — pushes tiles down */}
      {isSharingScreen && showScreenShareBar && (
        <div className="shrink-0 bg-buddy-red/90 backdrop-blur px-4 py-1.5 flex items-center justify-between text-white text-xs">
          <span className="flex items-center gap-1.5"><Monitor size={14} /> You are sharing your screen</span>
          <div className="flex items-center gap-2">
            <button onClick={() => setShowScreenShareBar(false)} className="opacity-70 hover:opacity-100">✕</button>
            <button onClick={toggleScreenShare} className="underline font-semibold">Stop Sharing</button>
          </div>
        </div>
      )}
      {/* MAIN CONTENT */}
      <div className="flex-1 relative overflow-hidden">
        {connectionState === 'connecting' && (
          <div className="absolute inset-0 flex items-center justify-center z-10">
            <div className="text-center space-y-4">
              <div className="w-16 h-16 rounded-full border-4 border-buddy-surface border-t-buddy-green animate-spin mx-auto" />
              <p className="text-buddy-text-secondary">Connecting to live session...</p>
            </div>
          </div>
        )}

        {connectionState === 'failed' && (
          <div className="absolute inset-0 flex items-center justify-center z-10">
            <div className="text-center space-y-4">
              <VideoOff size={48} className="mx-auto text-buddy-red" />
              <p className="text-buddy-text-secondary">{error || 'Connection failed.'}</p>
              <div className="flex gap-2 justify-center">
                <Button onClick={() => livePreview ? admitAndConnect() : fetchRoomData()}>Retry</Button>
                <Button variant="outline" onClick={handleLeave}>Leave</Button>
              </div>
            </div>
          </div>
        )}

        {/* VIDEO AREA */}
        <div className="absolute inset-0">
          {livePreview && !joinConfirmed && connectionState !== 'connecting' && (
            <div className="absolute inset-0 z-40 flex items-center justify-center overflow-y-auto bg-buddy-black/85 px-4 py-8 backdrop-blur-sm">
              <div className="w-full max-w-md rounded-2xl border border-buddy-surface-raised bg-buddy-surface p-5 shadow-2xl">
                <p className="text-xs font-bold uppercase tracking-wider text-buddy-green">Before you join</p>
                <h2 className="mt-1 text-xl font-bold text-buddy-text-primary">{livePreview.title}</h2>
                <p className="mt-1 text-sm text-buddy-text-secondary">Hosted by {livePreview.host.display_name}</p>
                <div className="mt-4 rounded-xl bg-buddy-black/50 p-3 text-sm text-buddy-text-secondary">
                  {livePreview.media_mode === 'audio_only' ? 'Audio only · the camera stays off for everyone.' :
                    livePreview.media_mode === 'speaker_stage' ? 'Host video · approved speakers can choose their mic and camera.' :
                    livePreview.media_mode === 'everyone_av' ? 'Everyone may join with a mic, camera, or both.' :
                    'Host video · audience members listen and can request to speak.'}
                </div>
                <p className="mt-4 text-sm font-semibold text-buddy-text-primary">Choose what to turn on when you join</p>
                <div className="mt-2 grid grid-cols-2 gap-2">
                  <button type="button" disabled={!canPublishFromPreview}
                    onClick={() => setJoinMicChoice((value) => !value)}
                    className={`flex items-center justify-center gap-2 rounded-xl border px-3 py-3 text-sm font-semibold disabled:cursor-not-allowed disabled:opacity-45 ${joinMicChoice ? 'border-buddy-green bg-buddy-green/15 text-buddy-green' : 'border-buddy-surface-raised text-buddy-text-secondary'}`}>
                    {joinMicChoice ? <Mic size={17} /> : <MicOff size={17} />} Microphone
                  </button>
                  <button type="button" disabled={!canPublishCameraFromPreview || livePreview.media_mode === 'audio_only'}
                    onClick={() => setJoinCamChoice((value) => !value)}
                    className={`flex items-center justify-center gap-2 rounded-xl border px-3 py-3 text-sm font-semibold disabled:cursor-not-allowed disabled:opacity-45 ${joinCamChoice ? 'border-buddy-green bg-buddy-green/15 text-buddy-green' : 'border-buddy-surface-raised text-buddy-text-secondary'}`}>
                    {joinCamChoice ? <Video size={17} /> : <VideoOff size={17} />} Camera
                  </button>
                </div>
                {livePreview.media_mode === 'host_video' && livePreview.host.user_id !== myUserId && (
                  <p className="mt-2 text-xs text-buddy-text-secondary">You’ll join as a listener. Use “Request to speak” in the room if you’d like to join the stage.</p>
                )}
                {error && <p className="mt-3 text-sm text-buddy-red">{error}</p>}
                <div className="mt-5 flex gap-2">
                  <Button variant="outline" className="flex-1" onClick={handleLeave}>Leave</Button>
                  <Button className="flex-1" onClick={admitAndConnect}>Join live</Button>
                </div>
              </div>
            </div>
          )}
          {roomData?.audience_note?.trim() && (
            <div className="absolute z-20 top-16 left-1/2 -translate-x-1/2 max-w-[min(90vw,36rem)] rounded-xl border border-white/10 bg-buddy-black/75 px-4 py-2.5 text-center shadow-xl backdrop-blur">
              <p className="text-[10px] font-bold uppercase tracking-wider text-buddy-green">Discussion prompt</p>
              <p className="mt-0.5 text-sm text-white">{roomData.audience_note}</p>
            </div>
          )}
          {/* Focused speaker background */}
          <div ref={remoteContainerRef} className="absolute inset-0" />

          {/* LEFT ARTIFACT COLUMN */}
          <div className="absolute left-2 top-1/2 -translate-y-1/2 z-20 flex flex-col gap-1">
            {ARTIFACT_LIST.map((a) => {
              const bal = artifactBalance[a.type as keyof typeof artifactBalance] || 0;
              return (
                <button key={a.type} onClick={() => handleArtifactGift(a.type)}
                  className="flex flex-col items-center gap-0.5 p-1.5 rounded-xl bg-buddy-black/50 backdrop-blur hover:bg-buddy-surface/60 transition-colors min-w-[44px]"
                  title={`${a.label} (${bal})`}
                >
                  <ArtifactIcon artifact={a.type} size={isDesktop ? 22 : 18} />
                  <span className={`text-[9px] font-coin leading-tight ${bal > 0 ? 'text-buddy-green' : 'text-buddy-text-secondary/50'}`}>{bal}</span>
                </button>
              );
            })}
          </div>

          {/* PIP — customizable shape/size, draggable, auto-repositions when screen sharing */}
          {!isPipActive && !isAudioLive && (
          <div ref={pipRef}
            className="absolute z-30"
            style={
              pipDragPos
                ? { left: pipDragPos.x, top: pipDragPos.y, transition: 'none' }
                : { left: isSharingScreen ? undefined : '4rem', right: isSharingScreen ? '0.75rem' : undefined, top: '0.75rem', transition: 'left 0.3s ease, right 0.3s ease, top 0.3s ease' }
            }
          >
            <div className="relative group"
              onMouseDown={(e) => {
                e.preventDefault();
                const rect = pipRef.current?.getBoundingClientRect();
                if (!rect) return;
                const offsetX = e.clientX - rect.left;
                const offsetY = e.clientY - rect.top;
                const onMove = (ev: MouseEvent) => {
                  setPipDragPos({ x: ev.clientX - offsetX, y: ev.clientY - offsetY });
                };
                const onUp = () => {
                  document.removeEventListener('mousemove', onMove);
                  document.removeEventListener('mouseup', onUp);
                  pipCleanupRef.current = null;
                };
                document.addEventListener('mousemove', onMove);
                document.addEventListener('mouseup', onUp);
                pipCleanupRef.current = () => {
                  document.removeEventListener('mousemove', onMove);
                  document.removeEventListener('mouseup', onUp);
                };
              }}
              onTouchStart={(e) => {
                const touch = e.touches[0];
                const rect = pipRef.current?.getBoundingClientRect();
                if (!rect) return;
                const offsetX = touch.clientX - rect.left;
                const offsetY = touch.clientY - rect.top;
                const onMove = (ev: TouchEvent) => {
                  setPipDragPos({ x: ev.touches[0].clientX - offsetX, y: ev.touches[0].clientY - offsetY });
                };
                const onUp = () => {
                  document.removeEventListener('touchmove', onMove);
                  document.removeEventListener('touchend', onUp);
                  pipCleanupRef.current = null;
                };
                document.addEventListener('touchmove', onMove, { passive: true });
                document.addEventListener('touchend', onUp);
                pipCleanupRef.current = () => {
                  document.removeEventListener('touchmove', onMove);
                  document.removeEventListener('touchend', onUp);
                };
              }}
            >
              <video ref={localVideoRef} autoPlay muted playsInline
                className={`${pipShapeStyles[pipShape]} border-2 shadow-lg bg-buddy-surface transition-all duration-200 ${
                  provider && isCamOn ? 'opacity-100 border-buddy-green' : 'opacity-0 pointer-events-none'
                }`}
              />
              <button onClick={() => setShowPipMenu(!showPipMenu)}
                className="absolute -top-1.5 -right-1.5 w-5 h-5 rounded-full bg-buddy-surface border border-buddy-surface-raised flex items-center justify-center text-buddy-text-secondary hover:text-white opacity-0 group-hover:opacity-100 transition-opacity"
              ><ChevronDown size={10} /></button>
            </div>
            {showPipMenu && (
              <div className="absolute top-full left-0 mt-1 bg-buddy-surface rounded-xl p-1.5 shadow-xl border border-buddy-surface-raised z-40 min-w-[130px]">
                {PIP_OPTIONS.map((opt) => (
                  <button key={opt.value}
                    onClick={() => { setPipShape(opt.value as PipShape); setShowPipMenu(false); }}
                    className={`flex items-center gap-2 w-full px-2 py-1.5 rounded-lg text-xs transition-colors ${pipShape === opt.value ? 'bg-buddy-green/20 text-buddy-green' : 'text-buddy-text-secondary hover:text-white hover:bg-buddy-surface-raised'}`}
                  >
                    <div className={`w-5 h-5 border border-current ${opt.preview}`} />
                    {opt.label}
                  </button>
                ))}
              </div>
            )}
          </div>
          )}

          {/* HOST ROW — fixed at top, horizontal scroll */}
          {showHostRow && (
            <div className="absolute top-0 right-0 left-16 z-20 pointer-events-none">
              <div className="flex items-center gap-1.5 px-2 pt-2 overflow-x-auto scrollbar-hide pointer-events-auto">
                {hosts.map((h) => (
                  <button key={h.id} onClick={() => setFocusedSpeakerId(h.id)}
                    className={`flex flex-col items-center gap-0.5 shrink-0 transition-all ${focusedSpeakerId === h.id ? 'scale-110' : 'opacity-70 hover:opacity-100'}`}
                  >
                    <div className={`relative w-11 h-11 rounded-full overflow-hidden border-2 transition-all ${
                      h.isSpeaking ? 'border-buddy-green shadow-lg shadow-buddy-green/30' : 'border-buddy-surface'
                    }`}>
                      {h.avatarUrl ? (
                        <img src={h.avatarUrl} alt={h.displayName} className="w-full h-full object-cover" />
                      ) : (
                        <div className="w-full h-full flex items-center justify-center bg-buddy-surface text-buddy-text-secondary text-xs font-semibold">
                          {h.displayName.charAt(0).toUpperCase()}
                        </div>
                      )}
                    </div>
                    <span className="text-[9px] text-white/70 truncate max-w-[50px] text-center leading-tight">{h.displayName.split(' ')[0]}</span>
                  </button>
                ))}
                <button onClick={() => setHostRowPinned(false)}
                  className="shrink-0 px-1.5 py-0.5 rounded text-[9px] text-white/40 hover:text-white/70 border border-white/10"
                >Unpin</button>
              </div>
            </div>
          )}

          {/* GALLERY GRID — scrollable vertically, below host row */}
          {connectionState === 'connected' && !isAudioLive && (
            <div className={`absolute inset-0 z-10 overflow-y-auto scrollbar-hide ${showHostRow ? 'pt-14' : 'pt-0'} pb-36`}>
              <div className="grid grid-cols-2 md:grid-cols-4 xl:grid-cols-5 gap-1.5 p-1.5 pl-12 auto-rows-[minmax(100px,1fr)]">
                {/* Screen share block (2×2, pinned top-left) */}
                {isSharingScreen && (
                  <div className="col-span-2 row-span-2 rounded-lg overflow-hidden bg-buddy-surface border border-buddy-red/30 flex items-center justify-center text-buddy-text-secondary text-xs">
                    {screenVideoTrackRef.current ? (
                      <video ref={(el) => {
                        if (el && screenVideoTrackRef.current) {
                          if (!(el.srcObject instanceof MediaStream)) {
                            try { el.srcObject = new MediaStream([screenVideoTrackRef.current]); } catch {}
                          }
                        }
                      }} autoPlay muted playsInline className="w-full h-full object-contain" />
                    ) : (
                      <span className="flex flex-col items-center gap-1"><Monitor size={24} /><span>Starting…</span></span>
                    )}
                  </div>
                )}

                {/* Attendee tiles */}
                {gridAttendees.map((att) => (
                  <div key={att.id} onClick={() => setFocusedSpeakerId(att.id)}
                    className={`relative rounded-lg overflow-hidden bg-buddy-surface border transition-all cursor-pointer ${
                      att.isSpeaking ? 'border-buddy-green ring-1 ring-buddy-green/30' : 'border-buddy-surface-raised hover:border-white/20'
                    } ${focusedSpeakerId === att.id ? 'ring-2 ring-buddy-green' : ''}`}
                  >
                    {att.hasVideoOn || videoTrackMap.get(att.id) ? (
                      <video ref={(el) => {
                        if (el && videoTrackMap.has(att.id)) {
                          const existing = el.srcObject instanceof MediaStream;
                          if (!existing) {
                            try { el.srcObject = new MediaStream([videoTrackMap.get(att.id)!]); } catch {}
                          }
                        }
                      }} autoPlay muted playsInline className="w-full h-full object-cover" />
                    ) : (
                      <div className="w-full h-full flex flex-col items-center justify-center gap-1.5 bg-buddy-surface-raised/60">
                        {att.avatarUrl ? (
                          <img src={att.avatarUrl} alt={att.displayName} className="w-14 h-14 rounded-full object-cover ring-2 ring-buddy-surface-raised" />
                        ) : (
                          <div className="w-14 h-14 rounded-full bg-gradient-to-br from-buddy-green/30 to-buddy-electric/20 flex items-center justify-center text-white text-xl font-bold ring-2 ring-buddy-surface-raised">
                            {att.displayName.charAt(0).toUpperCase()}
                          </div>
                        )}
                        <span className="text-[9px] text-white/70 truncate max-w-[80%] text-center font-medium">{att.displayName}</span>
                        {!att.hasMicOn && !att.hasVideoOn ? (
                          <span className="text-[8px] text-buddy-text-secondary/60 bg-buddy-black/40 px-1.5 py-0.5 rounded-full">Listening Only</span>
                        ) : (
                          <span className="text-[8px] text-buddy-text-secondary/60 bg-buddy-black/40 px-1.5 py-0.5 rounded-full">Camera Off</span>
                        )}
                      </div>
                    )}
                    {/* Mic indicator */}
                    {att.hasMicOn && (
                      <span className={`absolute top-1 right-1 w-2.5 h-2.5 rounded-full border border-buddy-black ${att.isSpeaking ? 'bg-buddy-green' : 'bg-buddy-green/50'}`} />
                    )}
                    {/* Name bar */}
                    <div className="absolute bottom-0 left-0 right-0 bg-gradient-to-t from-buddy-black/80 to-transparent px-1.5 py-1">
                      <span className="text-[9px] text-white/80 truncate block">{att.displayName}</span>
                    </div>
                    {isHost && !hosts.some((host) => host.id === att.id) && (
                      <div className="absolute top-1 right-1 flex gap-1">
                        <button title="Mute participant" aria-label={`Mute ${att.displayName}`} onClick={async (event) => {
                          event.stopPropagation();
                          try { await livesApi.moderateParticipant(liveId!, att.id, 'mute'); showCohostToast(`${att.displayName} muted`); } catch { showCohostToast('Could not mute participant'); }
                        }} className="rounded-md bg-black/70 p-1.5 text-white hover:bg-black"><MicOff size={13} /></button>
                        <button title="Remove participant" aria-label={`Remove ${att.displayName}`} onClick={async (event) => {
                          event.stopPropagation();
                          try { await livesApi.moderateParticipant(liveId!, att.id, 'remove'); showCohostToast(`${att.displayName} removed`); } catch { showCohostToast('Could not remove participant'); }
                        }} className="rounded-md bg-black/70 p-1.5 text-white hover:bg-red-700"><LogOut size={13} /></button>
                      </div>
                    )}
                  </div>
                ))}
              </div>
            </div>
          )}

          {/* AUDIO-ONLY PANEL */}
          {connectionState === 'connected' && isAudioLive && (
            <div className="absolute inset-0 z-10 flex flex-col items-center justify-center px-6 pb-24">
              <div className="flex items-end gap-2 h-24 mb-6">
                {[0.6, 1, 0.75, 1.2, 0.5, 0.9, 1.1, 0.65, 1, 0.8, 1.15, 0.55].map((h, i) => (
                  <span key={i}
                    className={`w-1.5 rounded-full bg-gradient-to-t from-buddy-green to-buddy-electric transition-all ${isMicOn ? 'animate-pulse' : 'opacity-30'}`}
                    style={{ height: `${h * 100}%`, animationDelay: `${i * 0.08}s`, animationDuration: '0.9s' }}
                  />
                ))}
              </div>
              <Avatar src={roomData?.host_avatar} alt={roomData?.host_name} size="xl" className="ring-4 ring-buddy-green/30" />
              <p className="mt-4 text-lg font-bold text-white">{roomData?.title}</p>
              <p className="text-sm text-buddy-text-secondary">{roomData?.host_name} • Audio Live</p>
              <p className="mt-2 flex items-center gap-1.5 text-xs text-buddy-green">
                <span className="w-2 h-2 bg-buddy-red rounded-full animate-pulse" /> LIVE
                <span className="text-buddy-text-secondary ml-1">{viewerCount} listening</span>
              </p>
            </div>
          )}

          {/* LIVE CHAT STREAM */}
          {connectionState === 'connected' && (
            <div className="absolute bottom-0 left-0 right-0 z-10 pointer-events-none">
              <div className="max-h-[140px] overflow-y-auto px-4 pt-6 pb-2 bg-gradient-to-t from-buddy-black/80 via-buddy-black/40 to-transparent">
                <div className="flex flex-col-reverse gap-1.5">
                  {[...liveMessages].reverse().map((msg, i) => (
                    msg.system === 'join' ? (
                      <div key={`${msg.timestamp}-${i}`} className="text-center text-[10px] text-white/50">
                        👋 {msg.message}
                      </div>
                    ) : (
                    <div key={`${msg.timestamp}-${i}`} className="flex items-start gap-2 text-sm">
                      <Avatar src={msg.avatar_url} alt={msg.display_name} size="sm" className="shrink-0 mt-0.5" />
                      <div className="flex-1 min-w-0">
                        {msg.reply_data && (
                          <div className="mb-0.5 text-[10px] text-buddy-text-secondary bg-buddy-black/30 rounded px-1.5 py-0.5 truncate max-w-[260px]">
                            ↪ @{msg.reply_data.sender_name}: {msg.reply_data.message}
                          </div>
                        )}
                        <span className="text-xs font-semibold text-white/90 mr-1.5">{msg.display_name}</span>
                        <span className="text-white/80 text-xs break-words">{msg.message}</span>
                        {msg.gift && (
                          <span className="inline-flex items-center gap-1 ml-1 text-buddy-green">
                            <ArtifactIcon artifact={msg.gift.artifact_type} size={12} />
                            <span className="font-coin text-xs">x{msg.gift.quantity}</span>
                          </span>
                        )}
                      </div>
                    </div>
                    )
                  ))}
                </div>
              </div>
            </div>
          )}

          {/* SCREEN SHARE TOAST */}
          {showScreenShareToast && (
            <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 z-50 animate-slide-in-down">
              <div className="bg-buddy-green/90 backdrop-blur text-white px-4 py-2 rounded-full text-sm font-semibold flex items-center gap-2 shadow-xl">
                <Monitor size={16} /> Screen sharing started
              </div>
            </div>
          )}
        </div>

        {/* ACTIVE POLL CARD */}
        {currentPoll && (
          <PollCard poll={currentPoll} nowTick={nowTick} isHost={!!isHost} onVote={voteInPoll} />
        )}

        {/* BOTTOM CONTROLS */}
        {connectionState !== 'connecting' && connectionState !== 'failed' && (
          <div className="absolute bottom-0 left-0 right-0 z-20 flex items-center justify-center gap-3 px-4 py-3 bg-gradient-to-t from-buddy-black/90 via-buddy-black/60 to-transparent">
            <div className="relative flex items-center justify-center">
              <VoiceIndicator audioTrack={localAudioTrackRef.current} isMicOn={isMicOn} />
              <button onClick={toggleMic}
                className={`relative z-10 p-2.5 rounded-full transition-colors ${isMicOn ? 'bg-buddy-surface/80 backdrop-blur text-buddy-text-primary' : 'bg-buddy-red text-white'}`}
              >{isMicOn ? <Mic size={16} className="opacity-80" /> : <MicOff size={16} />}</button>
            </div>

            <div className="relative">
              <button onClick={() => setShowReactionPicker((v) => !v)}
                title="Send a reaction"
                className={`p-2.5 rounded-full transition-colors ${showReactionPicker ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-primary'}`}
              ><Flame size={16} /></button>
              {showReactionPicker && (
                <div className="absolute bottom-full mb-2 left-1/2 -translate-x-1/2 z-50 bg-buddy-black/95 border border-buddy-surface rounded-2xl p-2 shadow-2xl grid grid-cols-4 gap-1.5">
                  {REACTIONS.map(({ emoji, label }) => (
                    <button key={emoji}
                      onClick={() => { handleReaction(emoji); setShowReactionPicker(false); }}
                      title={label}
                      className="p-2 rounded-xl hover:bg-buddy-green/10 text-2xl leading-none transition-colors"
                    >{emoji}</button>
                  ))}
                </div>
              )}
            </div>

            {/* Host: schedule a poll + pin the feedback form */}
            {isHost && (
              <>
                <button onClick={() => setShowPollComposer(true)}
                  className="p-2.5 rounded-full bg-buddy-surface text-buddy-text-primary hover:text-buddy-green transition-colors"
                  title="Schedule a poll for the room"
                ><BarChart3 size={16} /></button>
                <button onClick={() => sendFeedbackPin(!feedbackPinned)}
                  className={`p-2.5 rounded-full transition-colors ${feedbackPinned ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-primary hover:text-buddy-green'}`}
                  title={feedbackPinned ? 'Unpin the feedback form' : 'Pin a feedback form on chat'}
                ><Star size={16} /></button>
              </>
            )}

            {/* Screen share — host/co-host only */}
            {(isHost || roomData?.co_hosts?.some((ch) => ch.user_id === myUserId)) && (
              <button onClick={toggleScreenShare}
                className={`p-2.5 rounded-full transition-colors ${isSharingScreen ? 'bg-buddy-red text-white' : 'bg-buddy-surface text-buddy-text-primary'}`}
                title={isSharingScreen ? 'Stop Sharing' : 'Share Screen'}
              ><Monitor size={16} /></button>
            )}

            <button onClick={() => setShowChat(!showChat)}
              className={`p-2.5 rounded-full transition-colors ${showChat ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-primary'}`}
            >{showChat ? <MessageCircle size={16} /> : <MessageCircleOff size={16} />}</button>

            {isHost ? (
              <button onClick={() => setShowEndConfirm(true)}
                className="p-2.5 rounded-full bg-buddy-red text-white"
              ><PhoneOff size={16} /></button>
            ) : (
              <button onClick={handleLeave}
                className="p-2.5 rounded-full bg-buddy-red/80 text-white"
              ><LogOut size={16} /></button>
            )}

            {/* Request to speak (attendees) */}
            {!isHost && !isCohost && roomData?.media_mode !== 'everyone_av' && (
              <button onClick={async () => {
                if (!liveId || hasRequestedToSpeak || isMicOn) return;
                try {
                  await livesApi.requestToSpeak(liveId);
                  setHasRequestedToSpeak(true);
                  // The backend now broadcasts live_cohost_request itself
                  // (RequestToSpeakView), so no client-side relay is needed.
                  showCohostToast('Request sent to host');
                } catch {}
              }}
                disabled={hasRequestedToSpeak || isMicOn}
                className={`p-2.5 rounded-full transition-colors ${hasRequestedToSpeak ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-primary'} disabled:opacity-50`}
                title={hasRequestedToSpeak ? 'Request sent — waiting for host' : 'Request to speak'}
              >{hasRequestedToSpeak ? <Check size={16} /> : <UserPlus size={16} />}</button>
            )}

            {!isAudioLive && canPublishCamera && (
            <button onClick={toggleCam}
              className={`p-2.5 rounded-full transition-colors ${isCamOn ? 'bg-buddy-surface text-buddy-text-primary' : 'bg-buddy-red text-white'}`}
            >{isCamOn ? <Video size={16} /> : <VideoOff size={16} />}</button>
            )}
          </div>
        )}

        {/* Floating reaction animations */}
        <div className="absolute top-4 left-1/2 -translate-x-1/2 flex flex-wrap gap-2 pointer-events-none z-30">
          {reactions.filter(Boolean).map((r, i) => (
            <span key={`${r.timestamp}-${i}`} className="text-3xl animate-bounce">{r.emoji}</span>
          ))}
        </div>

        {/* CHAT OVERLAY (right panel on desktop, bottom sheet on tablet/phone) */}
        {showChat && (
          <div className={`absolute inset-0 z-40 flex ${isDesktop ? 'justify-end' : 'flex-col justify-end'}`}>
            <div className="flex-1 bg-buddy-black/50" onClick={() => setShowChat(false)} />
            <div className={`flex flex-col bg-buddy-black/95 ${isDesktop ? 'w-80 border-l border-buddy-surface' : 'w-full h-[55vh] border-t border-buddy-surface rounded-t-2xl'}`}>
              {feedbackPinned && (
                <PinnedFeedbackCard
                  isHost={!!isHost}
                  hostFeedback={hostFeedback}
                  feedbackRating={feedbackRating}
                  setFeedbackRating={setFeedbackRating}
                  feedbackComment={feedbackComment}
                  setFeedbackComment={setFeedbackComment}
                  feedbackSent={feedbackSent}
                  onSubmit={submitFeedback}
                />
              )}
              <div className="flex items-center justify-between px-4 py-3 border-b border-buddy-surface shrink-0">
                <h3 className="text-sm font-semibold">Live Chat</h3>
                <div className="flex items-center gap-2">
                  <span className="text-xs text-buddy-text-secondary">{chatMessages.length} messages</span>
                  <button onClick={() => setShowChat(false)} className="text-buddy-text-secondary p-1"><X size={16} /></button>
                </div>
              </div>

              <div ref={chatScrollRef} onScroll={handleChatScroll} className="relative flex-1 overflow-y-auto p-3 space-y-2">
                {chatMessages.length === 0 && (
                  <p className="text-center text-buddy-text-secondary/50 text-sm mt-8">No messages yet. Say hi!</p>
                )}
                {/* Priority (gift-boosted) messages first; Array#sort is
                    stable in modern JS, so the relative order of the rest
                    is preserved. */}
                {[...chatMessages].sort((a, b) => Number(Boolean(b.priority)) - Number(Boolean(a.priority))).map((msg, i) => (
                  msg.system === 'join' ? (
                    <div key={i} className="text-center text-[11px] text-buddy-text-secondary py-1">
                      <span className="bg-buddy-black/60 rounded-full px-2.5 py-1">👋 {msg.message}</span>
                    </div>
                  ) : (
                  <div key={i} className={`flex gap-2 ${msg.user_id === myUserId ? 'flex-row-reverse' : ''} ${msg.priority ? 'bg-buddy-green/5 -mx-3 px-3 py-1.5 rounded-lg border border-buddy-green/20' : ''}`}>
                    <Avatar src={msg.avatar_url} alt={msg.display_name} size="sm" className="shrink-0" />
                    <div className={`max-w-[80%] ${msg.user_id === myUserId ? 'items-end' : ''}`}>
                      <p className="text-xs text-buddy-text-secondary mb-0.5 flex items-center gap-1">
                        {msg.display_name}
                        {msg.gift && <Gift size={10} className="text-buddy-green" />}
                      </p>
                      <div className={`rounded-xl px-3 py-1.5 text-sm ${
                        msg.user_id === myUserId ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface text-buddy-text-primary'
                      }`}>
                        {msg.reply_data && (
                          <div className="mb-1 text-[10px] opacity-70 bg-buddy-black/20 rounded px-1.5 py-0.5 truncate">
                            ↪ @{msg.reply_data.sender_name}: {msg.reply_data.message}
                          </div>
                        )}
                        {msg.message}
                        {msg.gift && (
                          <div className="mt-1 pt-1 border-t border-white/10 text-xs flex items-center gap-1">
                            <ArtifactIcon artifact={msg.gift.artifact_type} size={14} />
                            <span className="font-coin">x{msg.gift.quantity}</span>
                          </div>
                        )}
                      </div>
                      <div className="flex items-center gap-2 mt-0.5">
                        <button onClick={() => { setReplyTo(msg); setShowChat(true); }}
                          className="text-[10px] text-buddy-text-secondary hover:text-buddy-green flex items-center gap-0.5 transition-colors"
                        ><Reply size={10} /> Reply</button>
                        {msg.gift && isHost && (
                          <button onClick={async () => {
                            try {
                              await livesApi.refundGift(liveId!, msg.gift!.tx_id);
                            } catch {}
                          }} className="text-[10px] text-buddy-red/60 hover:text-buddy-red flex items-center gap-0.5">
                            <X size={10} /> Refund
                          </button>
                        )}
                      </div>
                    </div>
                  </div>
                  )
                ))}

                {unseenWhilePaused > 0 && (
                  <button
                    onClick={jumpToLatest}
                    className="sticky bottom-2 left-1/2 -translate-x-1/2 z-10 flex items-center gap-1.5 bg-buddy-green text-[#04241A] text-xs font-semibold rounded-full pl-3 pr-3.5 py-1.5 shadow-lg hover:bg-buddy-green-soft"
                  >
                    <ChevronDown size={13} /> Jump to latest{unseenWhilePaused > 1 ? ` (${unseenWhilePaused})` : ''}
                  </button>
                )}
                <div ref={chatEndRef} className="h-px" />
              </div>

              {replyTo && (
                <div className="px-3 pt-2 flex items-center gap-2 bg-buddy-surface/40 border-t border-buddy-surface">
                  <Reply size={12} className="text-buddy-green shrink-0" />
                  <div className="flex-1 min-w-0 text-xs text-buddy-text-secondary truncate">
                    Replying to <span className="text-buddy-text-primary font-medium">{replyTo.display_name}</span>
                    {replyTo.message && <span className="truncate block text-[11px] opacity-70">{replyTo.message}</span>}
                  </div>
                  <button onClick={() => setReplyTo(null)} className="text-buddy-text-secondary p-0.5"><X size={14} /></button>
                </div>
              )}

              <form onSubmit={handleSendChat} className="p-3 border-t border-buddy-surface flex gap-2 shrink-0">
                {selectedGift ? (
                  <div className="flex items-center gap-1.5 bg-buddy-green/10 rounded-lg px-2 py-1">
                    <ArtifactIcon artifact={selectedGift.type} size={14} />
                    <span className="font-coin text-xs font-bold">x{selectedGift.qty}</span>
                    <button onClick={() => setSelectedGift(null)} className="ml-0.5 text-buddy-text-secondary"><X size={12} /></button>
                  </div>
                ) : (
                  <button type="button" onClick={openGiftPicker}
                    className="p-2 rounded-xl bg-buddy-surface text-buddy-text-secondary hover:text-buddy-green hover:bg-buddy-green/10 transition-colors"
                    title="Attach Gift"
                  ><Gift size={16} /></button>
                )}
                <input type="text" value={chatInput} onChange={(e) => setChatInput(e.target.value)}
                  onKeyDown={(e) => { if (e.key === 'Enter' && !e.nativeEvent.isComposing) { e.preventDefault(); submitChat(); } }}
                  placeholder={selectedGift ? `Gifting ${selectedGift.qty}x ${selectedGift.type}...` : 'Type a message...'}
                  className="flex-1 bg-buddy-surface rounded-xl px-3 py-2 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
                />
                <button type="submit" disabled={!chatInput.trim() && !selectedGift}
                  className="p-2 rounded-xl bg-buddy-green text-[#04241A] disabled:opacity-30"
                ><Send size={16} /></button>
              </form>
            </div>
          </div>
        )}

        {/* INLINE GIFT PICKER (inside chat overlay) */}
        {showGiftPicker && (
          <div className="absolute right-0 bottom-[60px] z-50 bg-buddy-surface rounded-2xl p-4 shadow-2xl border border-buddy-surface-raised w-[85vw] max-w-xs" onClick={() => setShowGiftPicker(false)}>
            <div className="space-y-2" onClick={(e) => e.stopPropagation()}>
              <div className="flex items-center justify-between">
                <h4 className="text-xs font-semibold flex items-center gap-1.5"><Gift size={12} /> Attach Gift</h4>
                <button onClick={() => setShowGiftPicker(false)} className="text-buddy-text-secondary"><X size={14} /></button>
              </div>
              <div className="grid grid-cols-4 gap-1.5">
                {ARTIFACT_LIST.map((a) => {
                  const bal = artifactBalance[a.type as keyof typeof artifactBalance] || 0;
                  return (
                    <button key={a.type}
                      onClick={() => {
                        if (bal < 1) {
                          setShowGiftPicker(false);
                          setShowRechargePrompt(true);
                          return;
                        }
                        selectGiftForChat(a.type);
                      }}
                      className={`flex flex-col items-center gap-0.5 p-1.5 rounded-xl transition-colors ${bal < 1 ? 'opacity-30' : 'hover:bg-buddy-surface-raised'}`}
                    >
                      <ArtifactIcon artifact={a.type} size={20} />
                      <span className="font-coin text-[10px]">{bal}</span>
                    </button>
                  );
                })}
              </div>
              {selectedGift && (
                <div className="flex items-center gap-2 pt-1 border-t border-buddy-surface-raised">
                  <span className="text-[10px] text-buddy-text-secondary">Qty:</span>
                  {[1, 5, 10, 25].map((q) => (
                    <button key={q} onClick={() => setSelectedGift({ ...selectedGift, qty: q })}
                      className={`px-2 py-0.5 rounded-lg text-xs font-semibold transition-colors ${selectedGift.qty === q ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-surface-raised text-buddy-text-secondary'}`}
                    >{q}</button>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}

        {/* FLOATING GIFT ANIMATIONS */}
        <div className="absolute bottom-24 left-1/2 -translate-x-1/2 pointer-events-none z-30">
          {floatingGifts.map((g) => (
            <div key={g.id} className="animate-float-up">
              <ArtifactIcon artifact={g.artifactType} size={32} />
            </div>
          ))}
        </div>

        {/* RECHARGE PROMPT */}
        {showRechargePrompt && (
          <div className="fixed inset-0 z-[70] bg-buddy-black/60 flex items-center justify-center p-4" onClick={() => setShowRechargePrompt(false)}>
            <div className="bg-buddy-surface rounded-2xl p-5 max-w-xs w-full space-y-3" onClick={(e) => e.stopPropagation()}>
              <div className="flex items-center justify-between">
                <h3 className="text-sm font-semibold flex items-center gap-2"><Coins size={16} /> Insufficient Balance</h3>
                <button onClick={() => setShowRechargePrompt(false)} className="text-buddy-text-secondary"><X size={18} /></button>
              </div>
              <p className="text-xs text-buddy-text-secondary">You don't have enough artifacts to send this gift. Recharge your account to continue.</p>
              <Button className="w-full" onClick={() => { setShowRechargePrompt(false); navigate('/marketplace'); }}>
                <Coins size={14} /> Recharge Now
              </Button>
            </div>
          </div>
        )}
      </div>

      {/* T1.8/T1.9 — PiP Chat Panel fallback overlay (shown when native PiP is unavailable / audio-only) */}
      {showPipChatPanel && liveId && (
        <PipChatPanel
          liveId={liveId}
          roomTitle={roomData?.title}
          hostName={roomData?.host_name}
          viewerCount={viewerCount}
          isAudioOnly={isAudioLive}
          messages={chatMessages}
          onSendMessage={(text) => sendChat(text)}
          onSendReaction={(emoji) => sendReaction(emoji)}
          onClose={async () => {
            setShowPipChatPanel(false);
            await leaveRoom();
          }}
        />
      )}

      {/* END CONFIRM */}
      {showEndConfirm && (
        <div className="fixed inset-0 z-[60] bg-buddy-black/80 flex items-center justify-center p-4">
          <div className="bg-buddy-surface rounded-2xl p-6 max-w-sm w-full space-y-4">
            <h2 className="text-lg font-semibold">End this live?</h2>
            <p className="text-sm text-buddy-text-secondary">Do you want to save the recording for replays?</p>
            <div className="flex flex-col gap-2">
              <Button className="w-full" onClick={() => { setShowEndConfirm(false); handleEndLive(true); }}>
                Save Replay & End
              </Button>
              <Button variant="outline" className="w-full" onClick={() => { setShowEndConfirm(false); handleEndLive(false); }}>
                End Without Saving
              </Button>
              <Button variant="ghost" className="w-full" onClick={() => setShowEndConfirm(false)}>
                Cancel
              </Button>
            </div>
          </div>
        </div>
      )}

      {showReportSheet && (
        <div className="fixed inset-0 z-[60] bg-buddy-black/80 flex items-end sm:items-center justify-center sm:p-4">
          <div className="bg-buddy-surface rounded-t-2xl sm:rounded-2xl w-full max-w-md p-5 space-y-4">
            <div className="flex items-center justify-between">
              <h2 className="text-base font-semibold flex items-center gap-2"><Flag size={16} className="text-amber-400" /> Report this live</h2>
              <button onClick={() => setShowReportSheet(false)} className="text-buddy-text-secondary p-1"><X size={18} /></button>
            </div>
            <p className="text-xs text-buddy-text-secondary">Reported lives go to the moderation queue. Choose the closest reason.</p>
            <div className="grid grid-cols-2 gap-2">
              {[
                ['spam', 'Spam'],
                ['harassment', 'Harassment'],
                ['nudity', 'Nudity / Sexual Content'],
                ['violence', 'Violence'],
                ['hate_speech', 'Hate Speech'],
                ['misinformation', 'Misinformation'],
                ['adult_ungated', 'Adult content not marked Mature'],
                ['other', 'Other'],
              ].map(([value, label]) => (
                <button key={value}
                  onClick={() => setReportReason(value)}
                  className={`text-left text-xs rounded-xl border px-3 py-2.5 transition-colors ${reportReason === value ? 'border-buddy-green text-buddy-green bg-buddy-green/10' : 'border-buddy-surface-raised text-buddy-text-primary hover:border-buddy-text-secondary'}`}
                >{label}</button>
              ))}
            </div>
            <Button className="w-full" onClick={reportLive}>Submit report</Button>
          </div>
        </div>
      )}

      {showPollComposer && (
        <div className="fixed inset-0 z-[60] bg-buddy-black/80 flex items-end sm:items-center justify-center sm:p-4">
          <div className="bg-buddy-surface rounded-t-2xl sm:rounded-2xl w-full max-w-md p-5 space-y-4">
            <div className="flex items-center justify-between">
              <h2 className="text-base font-semibold flex items-center gap-2"><BarChart3 size={16} className="text-buddy-green" /> Ask the room</h2>
              <button onClick={() => setShowPollComposer(false)} className="text-buddy-text-secondary p-1"><X size={18} /></button>
            </div>
            <div>
              <label className="text-[11px] font-semibold text-buddy-text-secondary uppercase tracking-wide">Question</label>
              <input value={pollQuestion} onChange={(e) => setPollQuestion(e.target.value)}
                maxLength={200} autoFocus
                placeholder="e.g. Who wants a follow-along set?"
                className="mt-1 w-full bg-buddy-black rounded-xl px-3 py-2.5 text-sm outline-none focus:ring-2 focus:ring-buddy-green/40" />
            </div>
            <div>
              <label className="text-[11px] font-semibold text-buddy-text-secondary uppercase tracking-wide">Options</label>
              <div className="mt-1 space-y-2">
                {pollOptions.map((opt, i) => (
                  <div key={i} className="flex items-center gap-2">
                    <span className="text-[11px] text-buddy-text-secondary w-4">{i + 1}.</span>
                    <input value={opt}
                      onChange={(e) => setPollOptions((prev) => prev.map((o, j) => (j === i ? e.target.value : o)))}
                      maxLength={80}
                      placeholder={`Option ${i + 1}`}
                      className="flex-1 bg-buddy-black rounded-xl px-3 py-2 text-sm outline-none focus:ring-2 focus:ring-buddy-green/40" />
                    {pollOptions.length > 2 && (
                      <button onClick={() => setPollOptions((prev) => prev.filter((_, j) => j !== i))}
                        className="text-buddy-text-secondary hover:text-buddy-red"><X size={16} /></button>
                    )}
                  </div>
                ))}
                {pollOptions.length < 6 && (
                  <button onClick={() => setPollOptions((prev) => [...prev, ''])} className="text-xs text-buddy-green font-semibold px-2 py-1">+ Add option</button>
                )}
              </div>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="text-[11px] font-semibold text-buddy-text-secondary uppercase tracking-wide">Show after</label>
                <div className="mt-1 flex flex-wrap gap-1">
                  {[[120, '2m'], [300, '5m'], [600, '10m'], [1800, '30m']].map(([v, label]) => (
                    <button key={v} onClick={() => setPollShowAfter(v as number)}
                      className={`text-xs rounded-lg px-2.5 py-1.5 ${pollShowAfter === v ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-black text-buddy-text-primary'}`}
                    >{label}</button>
                  ))}
                </div>
              </div>
              <div>
                <label className="text-[11px] font-semibold text-buddy-text-secondary uppercase tracking-wide">Open for</label>
                <div className="mt-1 flex flex-wrap gap-1">
                  {[[30, '30s'], [60, '60s'], [120, '2m'], [180, '3m']].map(([v, label]) => (
                    <button key={v} onClick={() => setPollDuration(v as number)}
                      className={`text-xs rounded-lg px-2.5 py-1.5 ${pollDuration === v ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-black text-buddy-text-primary'}`}
                    >{label}</button>
                  ))}
                </div>
              </div>
            </div>
            <Button className="w-full" disabled={!pollQuestion.trim() || pollOptions.filter((o) => o.trim()).length < 2 || pollCreating} onClick={createPollNow}>
              {pollCreating ? 'Scheduling…' : 'Schedule poll'}
            </Button>
          </div>
        </div>
      )}
    </div>
  );
}


// ─── Poll card shown while an audience poll is open ─────────────────────────
function PollCard({ poll, nowTick, isHost, onVote }: {
  poll: import('@/hooks/useLiveWebSocket').LivePoll;
  nowTick: number;
  isHost: boolean;
  onVote: (option: number) => void;
}) {
  const endsAt = poll.ends_at ? new Date(poll.ends_at).getTime() : null;
  const durationMs = Math.max(1, (poll.duration_seconds ?? 60) * 1000);
  const remainingMs = endsAt ? Math.max(0, endsAt - nowTick) : durationMs;
  const ended = endsAt ? remainingMs <= 0 : false;
  const voted = poll.your_vote != null;
  const tally = poll.tally ?? [];
  const total = poll.total_votes ?? tally.reduce((a, b) => a + b, 0);
  const pct = (i: number) => (total > 0 ? Math.round(((tally[i] ?? 0) / total) * 100) : 0);
  const secsLeft = Math.ceil(remainingMs / 1000);

  return (
    <div className="absolute left-1/2 -translate-x-1/2 bottom-20 z-30 w-[min(92vw,340px)] rounded-2xl border border-buddy-surface bg-buddy-black/95 backdrop-blur p-3.5 shadow-2xl">
      <div className="flex items-center justify-between mb-1.5">
        <p className="text-[10px] font-bold uppercase tracking-wide text-buddy-green flex items-center gap-1.5"><BarChart3 size={11} /> {isHost ? 'Your poll' : 'Live poll'}</p>
        <span className={`text-[10px] tabular-nums ${ended ? 'text-buddy-text-secondary' : 'text-buddy-text-primary'}`}>
          {ended ? 'Closed' : `${secsLeft}s left`}
        </span>
      </div>
      <p className="text-sm font-semibold text-buddy-text-primary leading-snug">{poll.question}</p>

      {/* countdown bar */}
      {!ended && (
        <div className="mt-1.5 h-1 rounded-full bg-buddy-surface overflow-hidden">
          <div className="h-full bg-buddy-green transition-all duration-1000" style={{ width: `${(remainingMs / durationMs) * 100}%` }} />
        </div>
      )}

      <div className="mt-2 space-y-1.5">
        {poll.options.map((opt, i) => {
          const share = pct(i);
          const showResults = voted || ended;
          return showResults ? (
            <div key={i} className={`relative rounded-xl border px-3 py-2 text-xs overflow-hidden ${poll.your_vote === i ? 'border-buddy-green/50' : 'border-buddy-surface'}`}>
              <div className="absolute inset-y-0 left-0 bg-buddy-green/15 transition-all duration-500" style={{ width: `${share}%` }} />
              <div className="relative flex items-center justify-between gap-2">
                <span className="text-buddy-text-primary">{opt}</span>
                <span className="tabular-nums text-buddy-text-secondary">{share}% · {tally[i] ?? 0}</span>
              </div>
            </div>
          ) : (
            <button key={i} onClick={() => onVote(i)}
              className="w-full text-left text-xs rounded-xl border border-buddy-surface bg-buddy-surface/60 px-3 py-2.5 hover:border-buddy-green/50 hover:bg-buddy-green/5 transition-colors text-buddy-text-primary"
            >{opt}</button>
          );
        })}
      </div>
      {total > 0 && (
        <p className="mt-1.5 text-center text-[10px] text-buddy-text-secondary">{total} vote{total === 1 ? '' : 's'}</p>
      )}
    </div>
  );
}

// ─── Feedback form pinned by the host on the chat panel ─────────────────────
function PinnedFeedbackCard({ isHost, hostFeedback, feedbackRating, setFeedbackRating, feedbackComment, setFeedbackComment, feedbackSent, onSubmit }: {
  isHost: boolean;
  hostFeedback: { count: number; average: number; recent: Array<{ rating: number; comment: string; display_name: string; avatar_url: string }> } | null;
  feedbackRating: number;
  setFeedbackRating: (n: number) => void;
  feedbackComment: string;
  setFeedbackComment: (s: string) => void;
  feedbackSent: boolean;
  onSubmit: () => void;
}) {
  return (
    <div className="shrink-0 border-b border-amber-500/20 bg-amber-500/[0.07] px-4 py-2.5 space-y-1.5">
      <div className="flex items-center justify-between">
        <p className="text-[10px] font-bold uppercase tracking-wide text-amber-400 flex items-center gap-1.5"><Star size={11} /> How is the session going?</p>
        {isHost && hostFeedback && (
          <span className="text-[10px] text-buddy-text-secondary tabular-nums">{hostFeedback.count} · avg {hostFeedback.average.toFixed(1)}★</span>
        )}
      </div>

      {isHost ? (
        hostFeedback && hostFeedback.count > 0 ? (
          <div className="max-h-24 overflow-y-auto space-y-1.5">
            {hostFeedback.recent.filter((r) => r.comment).slice(0, 6).map((r, i) => (
              <div key={i} className="flex items-start gap-1.5 text-[11px]">
                <span className="text-amber-400 shrink-0">{'★'.repeat(r.rating)}{'☆'.repeat(5 - r.rating)}</span>
                <span className="text-buddy-text-primary"><span className="text-buddy-text-secondary">{r.display_name}:</span> {r.comment}</span>
              </div>
            ))}
            {hostFeedback.recent.every((r) => !r.comment) && (
              <p className="text-[11px] text-buddy-text-secondary">Ratings only so far — no comments yet.</p>
            )}
          </div>
        ) : (
          <p className="text-[11px] text-buddy-text-secondary">Waiting on the room…</p>
        )
      ) : feedbackSent ? (
        <p className="text-[11px] text-buddy-green flex items-center gap-1.5"><Check size={12} /> Thanks — the host sees your feedback live.</p>
      ) : (
        <div className="flex items-center gap-2">
          <div className="flex items-center gap-0.5">
            {[1, 2, 3, 4, 5].map((n) => (
              <button key={n} onClick={() => setFeedbackRating(n)} className="p-0.5" aria-label={`${n} star${n > 1 ? 's' : ''}`}>
                <Star size={17} className={n <= feedbackRating ? 'fill-amber-400 text-amber-400' : 'text-buddy-text-secondary/40'} />
              </button>
            ))}
          </div>
          <input value={feedbackComment} onChange={(e) => setFeedbackComment(e.target.value)}
            maxLength={200} placeholder="One line… (optional)"
            className="flex-1 min-w-0 bg-buddy-black/60 rounded-lg px-2 py-1 text-[11px] outline-none placeholder:text-buddy-text-secondary/50" />
          <button onClick={onSubmit} disabled={feedbackRating < 1}
            className="shrink-0 text-[10px] font-semibold rounded-lg bg-amber-400/90 text-buddy-black px-2.5 py-1.5 disabled:opacity-30">Send</button>
        </div>
      )}
    </div>
  );
}
