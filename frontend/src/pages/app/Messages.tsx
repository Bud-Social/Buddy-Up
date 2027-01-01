/**
 * Messages.tsx – Full-featured messaging UI with:
 * - URL-based conversation routing (/messages/:conversationId)
 * - Real-time WebSocket messaging (text, media, voice, polls, location)
 * - File upload with progress
 * - Typing indicators + read receipts
 * - Advanced WebRTC audio/video calls via CallRoom component
 * - Emoji reactions, message reply / delete
 * - Online presence + last seen
 */
import {
  useState, useEffect, useRef, useCallback, useMemo,
} from 'react';
import type { RefObject } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import {
  ArrowLeft, Send, Phone, Video, MoreVertical, Check, CheckCheck,
  X, FileText, Plus, MapPin, BarChart2, Smile, Mic, Search, Calendar, Clock, Download, Forward,
  ChevronLeft, ChevronRight, Palette, Menu, UserCheck, Eye, EyeOff,
  ArrowUpRight, ArrowDownLeft, Camera, Globe, BellOff, Archive, Ban, Flag, CornerUpLeft, Pencil,
} from 'lucide-react';

import { Avatar } from '@/components/ui/Avatar';
import { useToast } from '@/components/ui/Toast';
import { apiClient } from '@/api/client';
import { messagingApi, isServerConfirmedVideoSwitch, threadRootId } from '@/api/messaging';
import { OUTBOX_SYNCED, enqueueOp, storeMedia } from '@/lib/offlineOutbox';
import { resolveLogSyncMode, saveLocalMediaLog } from '@/lib/offlineNotes';
import { profilesApi } from '@/api/profiles';
import { moderationApi } from '@/api/moderation';
import { StoryCreateSheet } from '@/components/features/messaging/StoryCreateSheet';
import type { Conversation, Message as MsgType, LinkPreviewData, CallHistoryEntry, StoryReel } from '@/api/messaging';
import { useAuthStore } from '@/store/authStore';
import { useChatSocket } from '@/hooks/useChatSocket';
import type { ChatEvent } from '@/hooks/useChatSocket';
import { useLiveKitCall, parseIncomingCallPayload } from '@/hooks/useLiveKitCall';
import { ensureMyKeyRegistered, getMyPrivateKey, getPeerPublicKey, decryptE2EBody, isE2EEnvelope, publicKeyFromB64, encryptMessage, type E2EKeyApi } from '@/lib/e2e';
import { useCallStore } from '@/store/callStore';
import { usePresence, formatLastSeen } from '@/hooks/usePresence';
import { AttachmentMenu } from '@/components/chat/AttachmentMenu';
import { VoiceNoteRecorder } from '@/components/chat/VoiceNoteRecorder';
import { CallRoom } from '@/components/chat/CallRoom';
import { CustomAudioPlayer } from '@/components/chat/CustomAudioPlayer';
import DocumentPreview from '@/components/chat/DocumentPreview';
import CameraCapture from '@/components/chat/CameraCapture';
import ChatThemePicker from '@/components/chat/ChatThemePicker';
import { useChatPreferences } from '@/store/chatPreferencesStore';
import { useSidebarStore } from '@/store/sidebarStore';
import { useMediaQuery } from '@/hooks/useMediaQuery';
import { getConversationIdentity, conversationSearchText } from '@/lib/conversationDisplay';
import { RichText } from '@/components/ui/RichText';
import { EmojiImg } from '@/utils/emojiUtils';
import EmojiPickerLib, { Theme, EmojiStyle } from 'emoji-picker-react';

// Quick emoji picker options
const QUICK_EMOJIS = ['❤️', '😂', '😮', '😢', '👍', '👎', '🔥', '💪'];



function LocationCard({ lat, lng, label, isMine }: { lat: number; lng: number; label: string; isMine: boolean }) {
  const [showPopup, setShowPopup] = useState(false);
  const [mapLoaded, setMapLoaded] = useState(false);
  // Static map providers die; a single composed tile from CARTO (which allows
  // hotlinking over HTTPS) is the stable primitive. The pin overlay below marks
  // the spot inside the tile.
  const zoom = 15;
  const tileCount = 2 ** zoom;
  const tileX = Math.floor(((lng + 180) / 360) * tileCount);
  const tileY = Math.floor(
    ((1 - Math.log(Math.tan((lat * Math.PI) / 180) + 1 / Math.cos((lat * Math.PI) / 180)) / Math.PI) / 2) *
      tileCount,
  );
  const staticUrl = `https://a.basemaps.cartocdn.com/rastertiles/voyager/${zoom}/${tileX}/${tileY}.png`;
  
  const googleMapsUrl = `https://www.google.com/maps/search/?api=1&query=${lat},${lng}`;
  const appleMapsUrl = `http://maps.apple.com/?q=${lat},${lng}`;

  return (
    <div className="relative inline-block w-56">
      <button 
        onClick={(e) => { e.stopPropagation(); setShowPopup(!showPopup); }} 
        className="block w-full group/loc text-left"
      >
        <div className="h-28 bg-gradient-to-br from-gray-700 to-gray-800 relative overflow-hidden rounded-t-lg">
          {!mapLoaded && <div className="absolute inset-0 flex items-center justify-center text-white/40 text-xs">Loading map...</div>}
          <div className="absolute inset-0 bg-cover bg-center" style={{ backgroundImage: `url(${staticUrl})` }} onLoad={() => setMapLoaded(true)} onError={(e) => { (e.target as HTMLDivElement).style.display = 'none'; setMapLoaded(true); }}>
            <div className="absolute inset-0 flex items-center justify-center">
              <MapPin size={24} className="text-white/60" />
            </div>
          </div>
          <div className="absolute inset-x-0 bottom-0 h-8 bg-gradient-to-t from-black/60 to-transparent" />
          <div className="absolute bottom-1.5 right-2 text-[9px] text-white/90 font-medium">Tap to open map</div>
        </div>
        <div className={`flex items-center gap-2 px-3 py-2 ${isMine ? 'bg-black/5 text-[#04241A]' : 'bg-buddy-surface-raised text-buddy-text-primary'}`}>
          <MapPin size={14} className={isMine ? 'text-[#04241A]/70' : 'text-buddy-green'} />
          <span className="text-xs truncate">{label}</span>
        </div>
      </button>

      {showPopup && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center p-4 bg-black/40 backdrop-blur-sm" onClick={(e) => { e.stopPropagation(); setShowPopup(false); }}>
          <div className="bg-white dark:bg-buddy-surface shadow-2xl rounded-2xl overflow-hidden z-[110] border border-black/10 dark:border-white/10 text-sm w-64 flex flex-col animate-in fade-in zoom-in-95" onClick={e => e.stopPropagation()}>
            <div className="px-4 py-3 border-b border-black/5 dark:border-white/5 font-semibold text-center text-buddy-text-primary">
              Open Map
            </div>
            <a 
              href={googleMapsUrl} target="_blank" rel="noreferrer" 
              className="block w-full px-4 py-3 hover:bg-black/5 dark:hover:bg-white/5 text-center text-buddy-black dark:text-white"
              onClick={() => setShowPopup(false)}
            >
              Google Maps
            </a>
            <a 
              href={appleMapsUrl} target="_blank" rel="noreferrer" 
              className="block w-full px-4 py-3 hover:bg-black/5 dark:hover:bg-white/5 border-t border-black/5 dark:border-white/5 text-center text-buddy-black dark:text-white"
              onClick={() => setShowPopup(false)}
            >
              Apple Maps
            </a>
            <button 
              className="w-full px-4 py-3 hover:bg-black/5 dark:hover:bg-white/5 border-t border-black/5 dark:border-white/5 text-center text-buddy-text-secondary font-medium"
              onClick={(e) => { e.stopPropagation(); setShowPopup(false); }}
            >
              Cancel
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

function PollCard({ msg, isMine }: { msg: MsgType; isMine: boolean }) {
  const [localVote, setLocalVote] = useState<number | null>(null);
  const pollData = msg.metadata?.poll as { question: string; options: { text: string; votes: number }[] };
  if (!pollData) return null;

  const opts = pollData.options ?? [];
  const totalVotes = opts.reduce((s, o, i) => s + o.votes + (localVote === i ? 1 : 0), 0);

  return (
    <div className="p-3 w-64">
      <div className="flex items-center gap-1.5 mb-2">
        <BarChart2 size={13} className={isMine ? 'text-[#04241A]/60' : 'text-buddy-text-secondary'} />
        <span className={`text-[10px] font-bold tracking-wider ${isMine ? 'text-[#04241A]/60' : 'text-buddy-text-secondary'}`}>POLL</span>
      </div>
      <p className="font-semibold text-sm mb-3 leading-snug">{pollData.question}</p>
      
      {opts.map((opt, oi) => {
        const votesForOption = opt.votes + (localVote === oi ? 1 : 0);
        const pct = totalVotes > 0 ? Math.round((votesForOption / totalVotes) * 100) : 0;
        const hasVotedThis = localVote === oi;
        
        return (
          <button 
            key={oi}
            onClick={async (e) => {
              e.stopPropagation();
              if (localVote !== null) return; // Prevent double voting locally
              setLocalVote(oi);
              try {
                await messagingApi.reactToMessage(msg.id, `poll:${oi}`);
              } catch {
                setLocalVote(null); // Revert on failure
              }
            }}
            className={`w-full text-left px-4 py-2.5 rounded-xl text-sm font-semibold border-2 transition-all mb-2 relative overflow-hidden flex justify-between items-center ${
              hasVotedThis 
                ? isMine ? 'bg-[#04241A] text-white border-[#04241A]' : 'bg-buddy-green text-[#04241A] border-buddy-green shadow-sm'
                : isMine 
                  ? 'bg-black/5 border-black/10 hover:border-black/20 text-[#04241A]' 
                  : 'bg-buddy-surface border-buddy-surface-raised hover:border-buddy-text-secondary/20 text-buddy-text-primary'
            }`}
          >
            {/* Progress Bar Background */}
            {totalVotes > 0 && (
              <div
                className={`absolute inset-y-0 left-0 transition-all duration-700 ease-out ${
                  hasVotedThis ? (isMine ? 'bg-black/15' : 'bg-buddy-black/10') : isMine ? 'bg-buddy-black/10' : 'bg-buddy-green/20'
                }`}
                style={{ width: `${pct}%` }}
              />
            )}
            <span className="relative z-10">{opt.text}</span>
            {totalVotes > 0 && (
              <span className={`relative z-10 text-xs ${hasVotedThis ? 'opacity-100' : 'opacity-70'}`}>
                {pct}%
              </span>
            )}
          </button>
        );
      })}
      
      {totalVotes > 0 && (
        <p className="text-[10px] opacity-60 mt-2 text-right font-medium">{totalVotes} vote{totalVotes !== 1 ? 's' : ''}</p>
      )}
    </div>
  );
}

function ConversationSkeleton() {
  return (
    <div className="flex-1 overflow-y-hidden divide-y divide-buddy-surface/40 animate-pulse">
      {Array.from({ length: 7 }).map((_, i) => (
        <div key={i} className="flex items-center gap-3 px-4 py-3.5">
          <div className="w-10 h-10 rounded-full bg-buddy-surface shrink-0" />
          <div className="flex-1 min-w-0 space-y-2">
            <div className="flex items-center justify-between">
              <div className="h-3.5 w-28 bg-buddy-surface rounded-full" />
              <div className="h-2.5 w-10 bg-buddy-surface rounded-full" />
            </div>
            <div className="h-3 w-44 bg-buddy-surface rounded-full" />
          </div>
        </div>
      ))}
    </div>
  );
}

function _MessageSkeleton() {
  const isMine = Math.random() > 0.5;
  return (
    <div className={`flex ${isMine ? 'justify-end' : 'justify-start'} animate-pulse px-4 py-2`}>
      <div className={`flex flex-col ${isMine ? 'items-end' : 'items-start'}`}>
        <div className={`rounded-2xl p-4 ${isMine ? 'rounded-br-sm' : 'rounded-bl-sm'} bg-buddy-surface/60`}
          style={{ width: `${120 + Math.random() * 160}px` }}>
          <div className="h-3 w-3/4 bg-buddy-surface rounded-full mb-2" />
          <div className="h-3 w-1/2 bg-buddy-surface rounded-full" />
        </div>
      </div>
    </div>
  );
}

/**
 * Composer emoji picker — the same Apple-style (emoji-picker-react) picker the
 * post composer uses, so every surface shares one emoji look.
 *
 * Stays open for consecutive emoji input: it only closes when the user taps
 * the emoji toggle again, clicks a separate place (outside click), or sends
 * the message.
 */
function MessageEmojiPicker({ onPick, onClose, anchorRef }: {
  onPick: (emoji: string) => void;
  onClose: () => void;
  anchorRef: RefObject<HTMLElement | null>;
}) {
  const panelRef = useRef<HTMLDivElement>(null);
  const lastPickAt = useRef(0);

  useEffect(() => {
    const onDown = (e: MouseEvent | TouchEvent) => {
      if (Date.now() - lastPickAt.current < 400) return; // ignore picks inside the panel
      if (panelRef.current?.contains(e.target as Node)) return;
      if (anchorRef.current?.contains(e.target as Node)) return; // toggle handles itself
      onClose();
    };
    document.addEventListener('mousedown', onDown);
    document.addEventListener('touchstart', onDown);
    return () => {
      document.removeEventListener('mousedown', onDown);
      document.removeEventListener('touchstart', onDown);
    };
  }, [onClose, anchorRef]);

  return (
    <div ref={panelRef} className="absolute bottom-full left-0 mb-2 z-50" data-testid="message-emoji-picker">
      <EmojiPickerLib
        theme={Theme.DARK}
        emojiStyle={EmojiStyle.APPLE}
        lazyLoadEmojis
        searchDisabled
        skinTonesDisabled
        previewConfig={{ showPreview: false }}
        width="100%"
        height={360}
        onEmojiClick={(emojiData) => {
          lastPickAt.current = Date.now();
          onPick(emojiData.emoji);
        }}
      />
    </div>
  );
}

export interface MessagesProps {
  /** 'discovery' narrows the list to buddy-search chats and enables promotion. */
  scope?: 'all' | 'discovery';
}

/**
 * Fold the server's authoritative copy of a message into the list.
 *
 * Every outgoing message is rendered optimistically under a `temp_` id, then
 * swapped — never appended — for the real one. `tempId` is null when the
 * optimistic entry is already gone (the WS echo got there first, or a re-fetch
 * replaced it), so both arrival orders converge on exactly one bubble:
 *
 *   - server copy not present yet → replace the optimistic entry in place
 *   - server copy already present  → drop the optimistic entry, append nothing
 *
 * Returning `prev` unchanged when neither applies keeps the real-id guard, which
 * is what makes the REST fallback safe: the endpoint also broadcasts to the
 * conversation group, so the echo and the HTTP response race each other.
 */
function reconcileMessage(prev: MsgType[], tempId: string | null, incoming: MsgType): MsgType[] {
  if (prev.some((m) => m.id === incoming.id)) {
    return tempId ? prev.filter((m) => m.id !== tempId) : prev;
  }
  const tempIdx = tempId ? prev.findIndex((m) => m.id === tempId) : -1;
  if (tempIdx === -1) return [...prev, incoming];
  const next = [...prev];
  next[tempIdx] = incoming;
  return next;
}

export default function Messages({ scope = 'all' }: MessagesProps = {}) {
  const { conversationId: routeConvoId } = useParams<{ conversationId: string }>();
  const navigate = useNavigate();
  const profile = useAuthStore((s) => s.profile);
  const chatPrefs = useChatPreferences();
  const openMobile = useSidebarStore((s) => s.openMobile);
  const isTablet = useMediaQuery('(min-width: 768px)');
  const { toast } = useToast();
  const isDiscovery = scope === 'discovery';
  const basePath = isDiscovery ? '/buddies/messages' : '/messages';
  const [promoteBusy, setPromoteBusy] = useState(false);
  const [respondBusy, setRespondBusy] = useState(false);
  const [showAcceptConfirm, setShowAcceptConfirm] = useState(false);

  // ── State ──────────────────────────────────────────────────────────────────
  const [conversations, setConversations] = useState<Conversation[]>([]);
  const [activeConvo, setActiveConvo] = useState<Conversation | null>(null);
  const [messages, setMessages] = useState<MsgType[]>([]);
  const [previewFileUrl, setPreviewFileUrl] = useState<{url: string, name: string, mime: string, blobUrl?: string} | null>(null);
  const [lightboxUrl, setLightboxUrl] = useState<string | null>(null);
  const [conversationListCollapsed, setConversationListCollapsed] = useState(false);
  const [attachmentFilter, setAttachmentFilter] = useState('');
  const [forwardModalConvId, setForwardModalConvId] = useState<string | null>(null);
  const [showForwardModal, setShowForwardModal] = useState(false);
  const [linkPreviews, setLinkPreviews] = useState<Record<string, LinkPreviewData>>({});
  const [body, setBody] = useState('');
  const [isLoading, setIsLoading] = useState(true);
  const [typingUsers, setTypingUsers] = useState<Record<string, string>>({});
  const [isTyping, setIsTyping] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [messagesLoading, setMessagesLoading] = useState(false);
  // Tab bar on the conversations panel: messages / communities / calls / stories.
  const [listTab, setListTab] = useState<'messages' | 'archived' | 'communities' | 'calls' | 'stories'>('messages');
  const [archivedOnly, setArchivedOnly] = useState(false);
  const [communityConvos, setCommunityConvos] = useState<Conversation[]>([]);
  const [communityLoading, setCommunityLoading] = useState(false);
  const [callHistory, setCallHistory] = useState<CallHistoryEntry[] | null>(null);
  const [callHistoryLoading, setCallHistoryLoading] = useState(false);
  const [storyReels, setStoryReels] = useState<StoryReel[] | null>(null);
  const [storyReelsLoading, setStoryReelsLoading] = useState(false);
  const [storyViewer, setStoryViewer] = useState<{ reelIndex: number; storyIndex: number } | null>(null);
  const [storyCreateOpen, setStoryCreateOpen] = useState(false);
  // Selection mode for bulk conversation actions (long-press / select toggle).
  const [selectedConvoIds, setSelectedConvoIds] = useState<Set<string>>(new Set());
  const [isSelectingConvs, setIsSelectingConvs] = useState(false);
  // Message multi-select for bulk delete/forward.
  const [selectedMsgIds, setSelectedMsgIds] = useState<Set<string>>(new Set());
  const [isSelectingMsgs, setIsSelectingMsgs] = useState(false);
  const [bulkForwardOpen, setBulkForwardOpen] = useState(false);

  const toggleConvoSelected = useCallback((id: string) => {
    setSelectedConvoIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id); else next.add(id);
      return next;
    });
  }, []);

  const enterConvoSelection = useCallback((id: string) => {
    setIsSelectingConvs(true);
    setSelectedConvoIds(new Set([id]));
  }, []);

  const exitConvoSelection = useCallback(() => {
    setSelectedConvoIds(new Set());
    setIsSelectingConvs(false);
  }, []);

  const toggleMsgSelected = useCallback((id: string) => {
    setSelectedMsgIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id); else next.add(id);
      return next;
    });
  }, []);

  const enterMsgSelection = useCallback((id: string) => {
    setIsSelectingMsgs(true);
    setSelectedMsgIds(new Set([id]));
  }, []);

  const exitMsgSelection = useCallback(() => {
    setSelectedMsgIds(new Set());
    setIsSelectingMsgs(false);
  }, []);

  const bulkDeleteMessages = useCallback(async (forEveryone: boolean) => {
    const ids = Array.from(selectedMsgIds);
    for (const id of ids) {
      try { await messagingApi.deleteMessage(id, forEveryone); }
      catch { /* continue */ }
    }
    // Remove deleted messages from the local thread.
    setMessages((prev) => prev.filter((m) => !ids.includes(m.id)));
    setSelectedMsgIds(new Set());
  }, [selectedMsgIds]);

  // Bulk forward: forward every selected message to a chosen conversation.
  const bulkForwardTo = useCallback(async (targetId: string) => {
    const ids = Array.from(selectedMsgIds);
    for (const id of ids) {
      try { await messagingApi.forwardMessage(id, targetId); }
      catch { /* continue with remaining */ }
    }
    setSelectedMsgIds(new Set());
    setBulkForwardOpen(false);
    toast('success', `${ids.length} message${ids.length === 1 ? '' : 's'} forwarded.`);
  }, [selectedMsgIds]);
  // Local "seen" set so the story ring shows unread state without a server flag.
  const [seenStories, setSeenStories] = useState<Set<string>>(() => {
    try { return new Set(JSON.parse(localStorage.getItem('buddyup-seen-stories') ?? '[]') as string[]); }
    catch { return new Set(); }
  });

  const [mediaFile, setMediaFile] = useState<File | null>(null);
  const [mediaPreviewUrl, setMediaPreviewUrl] = useState<string | null>(null);
  const [viewOnce, setViewOnce] = useState(false);
  const [isUploading, setIsUploading] = useState(false);
  const [uploadProgress, setUploadProgress] = useState(0);
  const [replyTo, setReplyTo] = useState<MsgType | null>(null);
  const [showOptionsId, setShowOptionsId] = useState<string | null>(null);
  const [showEmojiPickerId, setShowEmojiPickerId] = useState<string | null>(null);
  const [showAttachMenu, setShowAttachMenu] = useState(false);
  const [showVoiceRecorder, setShowVoiceRecorder] = useState(false);
  const [showCamera, setShowCamera] = useState(false);
  const [showThemePicker, setShowThemePicker] = useState(false);
  const [showEmojiInput, setShowEmojiInput] = useState(false);
  const [loadedImages, setLoadedImages] = useState<Set<string>>(new Set());
  const [viewOnceOpenId, setViewOnceOpenId] = useState<string | null>(null);
  const [viewOnceUrl, setViewOnceUrl] = useState<string | null>(null);
  const viewOnceTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const [showConvoMenu, setShowConvoMenu] = useState(false);
  const [renaming, setRenaming] = useState(false);
  const [convoPrefBusy, setConvoPrefBusy] = useState(false);

  const updateConversationPreference = useCallback(async (
    data: { is_archived?: boolean; is_muted?: boolean; is_pinned?: boolean },
    message: string,
  ) => {
    if (!activeConvo) return;
    setConvoPrefBusy(true);
    try {
      const res = await messagingApi.updateConversationPreferences(activeConvo.id, data);
      if (res.data) {
        const updated = res.data as Conversation;
        setConversations((prev) => prev.map((c) => (c.id === updated.id ? updated : c)));
        setActiveConvo(updated);
        if (data.is_archived) navigate(basePath);
      }
      toast('success', message);
    } catch {
      toast('error', 'Could not update the conversation.');
    } finally {
      setConvoPrefBusy(false);
      setShowConvoMenu(false);
    }
  }, [activeConvo, basePath, navigate, toast]);

  const openViewOnce = useCallback(async (msg: MsgType) => {
    // Consume first: the server hands over the media URL only on the first open.
    let url = msg.media_url;
    try {
      const res = await messagingApi.markViewOnceOpened(msg.id);
      if (res.data?.media_url) url = res.data.media_url;
    } catch { /* keep the optimistic URL if the API is unreachable */ }
    setViewOnceUrl(url);
    setViewOnceOpenId(msg.id);
    setMessages((prev) => prev.map((m) => (
      m.id === msg.id ? { ...m, view_once_opened_at: new Date().toISOString() } : m
    )));
    if (viewOnceTimer.current) clearTimeout(viewOnceTimer.current);
    viewOnceTimer.current = setTimeout(() => {
      setViewOnceOpenId(null);
      setViewOnceUrl(null);
    }, 15000);
  }, []);
  const [isDragOver, setIsDragOver] = useState(false);
  const [uploadError, setUploadError] = useState<string | null>(null);
  const [showNewGroupModal, setShowNewGroupModal] = useState(false);
  const [newGroupName, setNewGroupName] = useState('');
  const [newGroupUsers, setNewGroupUsers] = useState<string>('');
  const [kbHeight, setKbHeight] = useState(0);

  useEffect(() => {
    const vv = window.visualViewport;
    if (!vv) return;
    const onResize = () => {
      const delta = window.innerHeight - vv.height;
      setKbHeight(delta > 0 ? delta : 0);
    };
    vv.addEventListener('resize', onResize);
    return () => vv.removeEventListener('resize', onResize);
  }, []);

  const linkPreviewsRef = useRef(linkPreviews);
  linkPreviewsRef.current = linkPreviews;

  useEffect(() => {
    const urlRegex = /https?:\/\/[^\s]+/g;
    messages.forEach((msg) => {
      if (msg.message_type === 'text' && msg.body) {
        const matches = msg.body.match(urlRegex);
        if (matches) {
          matches.forEach(async (url) => {
            if (linkPreviewsRef.current[url]) return;
            try {
              const data = await messagingApi.linkPreview(url);
              setLinkPreviews((prev) => ({ ...prev, [url]: data }));
            } catch {}
          });
        }
      }
    });
  }, [messages]);

  const messagesEndRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLTextAreaElement>(null);
  const emojiToggleRef = useRef<HTMLButtonElement>(null);
  const typingTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const activeConvoRef = useRef<Conversation | null>(null);
  activeConvoRef.current = activeConvo;
  const attachmentFilterRef = useRef(attachmentFilter);
  attachmentFilterRef.current = attachmentFilter;

  // ── Derived: "other" participant (1-on-1 chats) ────────────────────────────
  const other = useMemo(() => {
    if (!activeConvo || activeConvo.is_group) return null;
    return activeConvo.participants_data.find((p) => p.user_id !== profile?.user_id) ?? activeConvo.participants_data[0] ?? null;
  }, [activeConvo, profile?.user_id]);

  /**
   * Accept/Decline belong to the RESPONDER — the participant who did *not* ask.
   *
   * `promotion_requested_by` is the asker's user_id, so the requester recognises
   * themselves by it matching their own id and is left with just the pending chip.
   * The viewer's id comes from the auth store (already used above for message
   * ownership and the "other participant" lookup) — no extra fetch.
   *
   * A pending promotion whose `promotion_requested_by` is null/unknown is treated as
   * answerable: the controls show, and the respond endpoint remains the authority —
   * it 403s the requester and the server's message is surfaced verbatim via toast.
   */
  const canRespondToPromotion = useMemo(() => {
    if (!isDiscovery) return false;
    if (!activeConvo) return false;
    if (activeConvo.promotion_status !== 'pending') return false;
    if (!activeConvo.promotion_id) return false;
    return activeConvo.promotion_requested_by !== profile?.user_id;
  }, [isDiscovery, activeConvo, profile?.user_id]);

  // ── Derived: display identity (group/community uses its own name + avatar) ──
  const activeIdentity = useMemo(
    () => (activeConvo ? getConversationIdentity(activeConvo, profile?.user_id, profile?.username) : null),
    [activeConvo, profile?.user_id],
  );

  // ── Presence ───────────────────────────────────────────────────────────────
  const partnerIds = useMemo(() => (other?.user_id ? [other.user_id] : []), [other?.user_id]);
  const presence = usePresence(partnerIds);
  const presenceInfo = useMemo(() => (other?.user_id ? presence[other.user_id] ?? null : null), [other?.user_id, presence]);

  const typingNames = Object.values(typingUsers);

  // Resolve effective chat theme
  const convTheme = activeConvo ? chatPrefs.perConversationThemes[activeConvo.id] : null;
  const effectiveBg = convTheme?.background || chatPrefs.background;
  const effectiveSenderColor = convTheme?.senderBubbleColor || chatPrefs.senderBubbleColor;
  const effectiveReceiverColor = convTheme?.receiverBubbleColor || chatPrefs.receiverBubbleColor;

  // ── WS Event handler ───────────────────────────────────────────────────────
  const sendReadRef = useRef<(id?: string) => void>(() => {});
  const lkLeaveRef = useRef<(() => Promise<void>) | null>(null);

  // ── Multi-party calls (LiveKit SFU) ────────────────────────────────────────
  const {
    callState, callType, tiles, cameraError, callError, myUserId, sessionId,
    remoteCallEvent, publishCallEvent, mediaSnapshot, setCameraEnabled,
    switchPending: lkSwitchPending, beginVideoSwitch, clearVideoSwitchPending,
    acceptVideoSwitch: lkAcceptVideoSwitch,
    join: joinCall, leave: leaveCall,
    toggleMute: lkToggleMute, toggleCamera: lkToggleCamera, toggleScreenShare: lkToggleScreenShare,
    switchCamera: lkSwitchCamera, listAudioOutputs, setAudioOutput,
  } = useLiveKitCall(activeConvo?.id ?? null);

  useEffect(() => {
    if (callError) toast('error', callError);
  }, [callError, toast]);
  const handleChatEvent = useCallback((event: ChatEvent) => {
    if (event.type === 'message') {
      const msg = event as unknown as MsgType & { type: string };
      // E2E: decrypt before reconciling/appending. My own echo shows the client
      // plaintext mirror; others' is decrypted with their public key.
      if (msg.is_encrypted) {
        prepareIncoming(msg).then((decrypted) => {
          setMessages((prev) => {
            if (prev.find((m) => m.id === decrypted.id)) return prev;
            if (decrypted.sender_id === profile?.user_id) {
              // Own E2E echo: reconcile the optimistic temp with the plaintext mirror.
              const tempId = pendingE2ETempRef.current.length
                ? pendingE2ETempRef.current[pendingE2ETempRef.current.length - 1]
                : prev.find((m) => m.id.startsWith('temp_') && m.sender_id === decrypted.sender_id && m.message_type === decrypted.message_type)?.id ?? null;
              if (tempId) {
                const plain = ownE2EPlainRef.current.get(tempId);
                const withPlain = plain ? { ...decrypted, body: plain, is_encrypted: false } : decrypted;
                if (plain) ownE2EPlainRef.current.set(decrypted.id, plain);
                if (plain) pendingE2ETempRef.current = pendingE2ETempRef.current.filter((t) => t !== tempId);
                return reconcileMessage(prev, tempId, withPlain);
              }
              return [...prev, decrypted];
            }
            return [...prev, decrypted];
          });
          if (activeConvoRef.current && decrypted.conversation_id === activeConvoRef.current.id && decrypted.sender_id !== profile?.user_id) {
            sendReadRef.current(decrypted.id);
          }
        });
        return;
      }
      setMessages((prev) => {
        // Already have this exact message (by real ID) — skip
        if (prev.find((m) => m.id === msg.id)) return prev;

        // If it's our own message echoed back, replace the matching optimistic temp entry
        if (msg.sender_id === profile?.user_id) {
          const tempId = prev.find(
            (m) =>
              m.id.startsWith('temp_') &&
              m.sender_id === msg.sender_id &&
              m.message_type === msg.message_type &&
              m.body === msg.body,
          )?.id ?? null;
          if (tempId) return reconcileMessage(prev, tempId, msg);
        }

        return [...prev, msg];
      });
      if (
        activeConvoRef.current &&
        msg.conversation_id === activeConvoRef.current.id &&
        msg.sender_id !== profile?.user_id
      ) {
        sendReadRef.current(msg.id);
      }
      return;
    }
    // View-once consumed by the recipient: the sender sees "Opened" (and a
    // tombstone) instantly, without waiting for a refetch. The payload is
    // flat ({conversation_id, message_id, view_once_opened_at}); a nested
    // `data` envelope is tolerated.
    {
      const raw = event as unknown as {
        type?: string;
        conversation_id?: string;
        message_id?: string;
        view_once_opened_at?: string | null;
        data?: { conversation_id?: string; message_id?: string; view_once_opened_at?: string | null };
      };
      if (raw.type === 'view_once_opened') {
        const openedAt = raw.view_once_opened_at ?? raw.data?.view_once_opened_at ?? null;
        const messageId = raw.message_id ?? raw.data?.message_id;
        const convoId = raw.conversation_id ?? raw.data?.conversation_id;
        if (messageId && (!convoId || convoId === activeConvoRef.current?.id)) {
          setMessages((prev) => prev.map((m) => (
            m.id === messageId
              ? { ...m, view_once_opened_at: openedAt ?? new Date().toISOString() }
              : m
          )));
        }
        return;
      }
    }
    if (event.type === 'typing_start' && event.user_id !== profile?.user_id) {
      setTypingUsers((prev) => ({ ...prev, [event.user_id]: event.display_name }));
      return;
    }
    if (event.type === 'typing_stop') {
      setTypingUsers((prev) => {
        const n = { ...prev };
        delete n[event.user_id];
        return n;
      });
      return;
    }
    if (event.type === 'read' && event.reader_id !== profile?.user_id) {
      setMessages((prev) =>
        prev.map((m) => (m.sender_id === profile?.user_id ? { ...m, is_read: true } : m)),
      );
      return;
    }
    if (event.type === 'react') {
      setMessages((prev) =>
        prev.map((m) => (m.id === event.message_id ? { ...m, reactions: event.reactions } : m)),
      );
      return;
    }
    // Legacy WebRTC relay events are no longer used for calls (LiveKit now);
    // still surface a remote hang-up so stale UI never lingers.
    if (event.type === 'call_end' || event.type === 'call_decline') {
      void lkLeaveRef.current?.();
    }
    if (event.type === 'call_switch_request') {
      // The consumer stamps the sender's identity at the top level; the
      // sender's own payload rides under `data`. Tolerate either.
      const evt = event as unknown as {
        from_display_name?: string;
        from_username?: string;
        data?: { from_display_name?: string; from_username?: string };
      };
      setSwitchRequestFrom(
        evt.from_display_name || evt.data?.from_display_name
        || evt.from_username || evt.data?.from_username || 'Someone',
      );
      return;
    }
    if (event.type === 'call_switch_response') {
      // Relayed shape: {type, data:{accepted}, call_type} — `accepted` is
      // nested under `data` (reading it top-level meant an app-side accept
      // never flipped this client to video).
      const evt = event as unknown as { accepted?: boolean; data?: { accepted?: boolean } };
      const accepted = evt.data?.accepted ?? evt.accepted;
      // Accepted: enable the camera and flip callType to 'video' (the hook
      // does both, clearing its pending timeout); state stays in_call.
      if (accepted) {
        if (lkAcceptVideoSwitch) void lkAcceptVideoSwitch();
        else void setCameraEnabled(true);
      }
      clearVideoSwitchPending?.();
      setSwitchPending(false);
      return;
    }
    if (event.type === 'call_switched_to_video') {
      // Server-confirmed switch (REST accept broadcast): flip + clear pending.
      if (lkAcceptVideoSwitch) void lkAcceptVideoSwitch();
      else void setCameraEnabled(true);
      clearVideoSwitchPending?.();
      setSwitchPending(false);
      setSwitchRequestFrom(null);
    }
  }, [profile?.user_id, setCameraEnabled, lkAcceptVideoSwitch, clearVideoSwitchPending]);

  const { sendMessage, sendTypingStart, sendTypingStop, sendRead, sendReact, sendCallSignal } = useChatSocket({
    conversationId: activeConvo?.id ?? null,
    onEvent: handleChatEvent,
  });

  useEffect(() => { sendReadRef.current = sendRead; }, [sendRead]);

  // ── E2E (1:1 text) wiring ─────────────────────────────────────────────────
  // Outgoing 1:1 text is encrypted to the peer (ciphertext on the wire/server);
  // incoming E2E text is decrypted on receipt. My own E2E messages display a
  // client-side plaintext mirror (the sender can't decrypt its own box). Media,
  // groups, forward/reaction-on-encrypted and forward secrecy are not E2E in v1.
  const e2ePrivRef = useRef<Uint8Array | null>(null);
  const peerPubRef = useRef<Map<string, string>>(new Map()); // username -> publicKeyB64
  const ownE2EPlainRef = useRef<Map<string, string>>(new Map()); // id(temp|server)->plaintext for my E2E
  const pendingE2ETempRef = useRef<string[]>([]); // tempIds I sent E2E (own-echo reconcile)
  const e2eApiRef = useRef<E2EKeyApi>({
    registerKey: async (keyId, publicKey) => { await messagingApi.registerE2EKey(keyId, publicKey); },
    getPublicKey: async (username) => {
      const r: any = await messagingApi.getE2EKey(username);
      if (!r) return null;
      return ('public_key' in r ? r : r.data) ?? null;
    },
  });

  useEffect(() => {
    let cancelled = false;
    (async () => {
      const kp = await ensureMyKeyRegistered(e2eApiRef.current);
      if (cancelled) return;
      if (kp) e2ePrivRef.current = kp.privateKey;
    })().catch(() => { /* E2E unavailable; fall back to plaintext */ });
    return () => { cancelled = true; };
  }, []);

  const isOneOnOne = useCallback(
    (convo: Conversation | null | undefined) => !!convo && !convo.is_group && (convo.participants_data?.length ?? 0) === 2,
    [],
  );

  const otherParticipant = useCallback((convo: Conversation | null) => {
    if (!convo) return null;
    return convo.participants_data?.find((p) => p.user_id !== profile?.user_id) ?? null;
  }, [profile?.user_id]);

  const getPeerPubB64 = useCallback(async (username: string): Promise<string | null> => {
    const cached = peerPubRef.current.get(username);
    if (cached) return cached;
    try {
      const pub: any = await messagingApi.getE2EKey(username);
      const data = pub && 'public_key' in pub ? pub : pub?.data;
      if (data?.public_key) { peerPubRef.current.set(username, data.public_key); return data.public_key; }
    } catch { /* noop */ }
    return null;
  }, []);

  // Preload the peer's E2E public key for the open 1:1 so sending can encrypt
  // synchronously and incoming messages can be decrypted.
  useEffect(() => {
    if (!activeConvo || !isOneOnOne(activeConvo)) return;
    const other = otherParticipant(activeConvo);
    if (!other?.username) return;
    let cancelled = false;
    (async () => {
      const pubB64 = await getPeerPubB64(other.username);
      if (cancelled || !pubB64) return;
      peerPubRef.current.set(other.username, pubB64);
    })().catch(() => { /* noop */ });
    return () => { cancelled = true; };
  }, [activeConvo?.id, isOneOnOne, otherParticipant, getPeerPubB64]);

  // Decrypt an incoming message for display (1:1 E2E text; own via plaintext mirror).
  const prepareIncoming = useCallback(async (msg: MsgType): Promise<MsgType> => {
    if (!msg.is_encrypted || msg.message_type !== 'text') return msg;
    if (msg.sender_id === profile?.user_id) {
      const plain = ownE2EPlainRef.current.get(msg.id);
      if (plain) return { ...msg, body: plain, is_encrypted: false };
      return msg;
    }
    const username = msg.sender_data?.username;
    const priv = e2ePrivRef.current;
    if (username && priv) {
      const pubB64 = await getPeerPubB64(username);
      if (pubB64) {
        const plain = await decryptE2EBody(msg.body, priv, publicKeyFromB64(pubB64));
        if (plain != null) return { ...msg, body: plain, is_encrypted: false };
      }
    }
    return { ...msg, body: '🔒 Encrypted message', is_encrypted: true };
  }, [profile?.user_id, getPeerPubB64]);

  const decryptList = useCallback(async (list: MsgType[]): Promise<MsgType[]> => {
    if (!list.some((m) => m.is_encrypted)) return list;
    return Promise.all(list.map((m) => prepareIncoming(m)));
  }, [prepareIncoming]);

  // Requesting is a socket signal + a pending flag (Flutter parity); the
  // REST switch call happens when the other side answers (accept/decline),
  // which is what flips the session server-side for everyone.
  const requestVideoSwitch = useCallback(() => {
    setSwitchPending(true);
    // The hook owns the pending timeout so a stale "waiting…" clears itself.
    beginVideoSwitch?.();
    sendCallSignal('call_switch_request', {
      from_user_id: profile?.user_id,
      from_username: profile?.username,
      from_display_name: profile?.display_name,
      from_avatar_url: profile?.avatar_url ?? '',
    }, 'audio');
  }, [profile?.user_id, profile?.username, profile?.display_name, profile?.avatar_url, sendCallSignal, beginVideoSwitch]);

  // REST-driven switch (Flutter parity): the accept/decline POSTs to
  // /calls/session/switch/ are what flip the session server-side and
  // broadcast `call_switched_to_video` to every participant. The socket
  // response resolves the other client's pending state. Locally we flip
  // callType on the server-confirmed switch; if that POST fails, enabling
  // the camera still flips via the localTrackPublished path in the hook.
  const acceptVideoSwitch = useCallback(async () => {
    const convoId = activeConvo?.id;
    setSwitchRequestFrom(null);
    setSwitchPending(false);
    sendCallSignal('call_switch_response', { accepted: true }, 'audio');
    let confirmed = false;
    if (convoId) {
      try {
        const res = await messagingApi.switchCallToVideo(convoId, true);
        confirmed = isServerConfirmedVideoSwitch(res);
      } catch { /* fall through to the camera-publication path */ }
    }
    if (confirmed && lkAcceptVideoSwitch) void lkAcceptVideoSwitch();
    else void setCameraEnabled(true);
    clearVideoSwitchPending?.();
  }, [activeConvo, sendCallSignal, setCameraEnabled, lkAcceptVideoSwitch, clearVideoSwitchPending]);

  const declineVideoSwitch = useCallback(async () => {
    const convoId = activeConvo?.id;
    setSwitchRequestFrom(null);
    setSwitchPending(false);
    sendCallSignal('call_switch_response', { accepted: false }, 'audio');
    if (convoId) {
      try { await messagingApi.switchCallToVideo(convoId, false); } catch { /* socket response already sent */ }
    }
    clearVideoSwitchPending?.();
  }, [activeConvo, sendCallSignal, clearVideoSwitchPending]);

  const addBuddyToCall = useCallback((buddyUserId: string) => {
    if (!activeConvo) return;
    messagingApi.addCallBuddy(activeConvo.id, buddyUserId)
      .then(() => toast('success', 'Ringing them…'))
      .catch(() => toast('error', 'Could not add them — are you still in the call?'));
  }, [activeConvo, toast]);

  const startCall = useCallback((type: 'audio' | 'video') => { void joinCall(type); }, [joinCall]);
  const hangUp = useCallback(() => { void leaveCall(); }, [leaveCall]);
  const [switchRequestFrom, setSwitchRequestFrom] = useState<string | null>(null);
  const [switchPending, setSwitchPending] = useState(false);
  const [callAgainFor, setCallAgainFor] = useState<{ name: string } | null>(null);
  const [joinableSession, setJoinableSession] = useState<{ call_type: 'audio' | 'video' } | null>(null);

  // Accepted an incoming invite from the overlay → join that conversation's room.
  const acceptedInvite = useCallStore((s) => s.acceptedInvite);
  const setAcceptedInvite = useCallStore((s) => s.setAcceptedInvite);
  useEffect(() => {
    if (!acceptedInvite || !activeConvo) return;
    // Tolerate invites whose session id is absent (add-buddy rings) and
    // alternate field spellings (see parseIncomingCallPayload).
    const normalized = parseIncomingCallPayload(acceptedInvite);
    const convoId = normalized?.conversation_id ?? acceptedInvite.conversation_id;
    if (convoId !== activeConvo.id) return;
    const type = normalized?.call_type ?? acceptedInvite.call_type;
    setAcceptedInvite(null);
    // Incoming accept: join as the callee (connecting) rather than starting a
    // fresh outgoing ring, so we don't re-ring or flash the caller state.
    void joinCall(type, { isIncoming: true });
  }, [acceptedInvite, activeConvo, joinCall, setAcceptedInvite]);

  // The hook owns the pending timeout; mirror its clear into the screen's
  // local pending flag so a stale "waiting…" can never linger here.
  useEffect(() => {
    if (!lkSwitchPending) setSwitchPending(false);
  }, [lkSwitchPending]);

  useEffect(() => { lkLeaveRef.current = leaveCall; }, [leaveCall]);

  // The backend ended the session (e.g. the last other participant left) —
  // leave the room too, instead of holding an empty channel open.
  const remoteEnd = useCallStore((s) => s.remoteEnd);
  const setRemoteEnd = useCallStore((s) => s.setRemoteEnd);
  useEffect(() => {
    if (!remoteEnd || !activeConvo) return;
    if (remoteEnd.conversation_id !== activeConvo.id) return;
    setRemoteEnd(null);
    if (callState !== 'idle') void leaveCall();
  }, [remoteEnd, activeConvo, callState, leaveCall, setRemoteEnd]);

  // Show a Join pill when a call is live in this conversation but you are not in it.
  useEffect(() => {
    setJoinableSession(null);
    if (!activeConvo || callState !== 'idle') return;
    // Optional: partial API mocks in tests may not implement this.
    const fetchActive = (messagingApi as { getActiveCallSession?: typeof messagingApi.getActiveCallSession })
      .getActiveCallSession;
    if (typeof fetchActive !== 'function') return;
    let alive = true;
    fetchActive.call(messagingApi, activeConvo.id)
      .then((res) => {
        const data = (res as unknown as { data?: { call_type?: 'audio' | 'video' } | null })?.data;
        if (alive && data) setJoinableSession({ call_type: data.call_type === 'video' ? 'video' : 'audio' });
      })
      .catch(() => {});
    return () => { alive = false; };
  }, [activeConvo?.id, callState]); // eslint-disable-line react-hooks/exhaustive-deps

  // ── Fetch conversations ────────────────────────────────────────────────────
  const fetchConversations = useCallback(async () => {
    try {
      // Buddy chats have their own inbox; the server decides what is in it.
      // Keep the common request shape compact (and compatible with native
      // clients/mocks); only send the archived flag when it is actually used.
      const kind = isDiscovery ? 'buddy' : 'main';
      const res = archivedOnly
        ? await messagingApi.getConversations(kind, true)
        : await messagingApi.getConversations(kind);
      const next = res.data ?? [];
      // Defensive: never render the same conversation twice.
      setConversations(Array.from(new Map(next.map((c) => [c.id, c])).values()));
    } catch { /* silent */ }
    finally { setIsLoading(false); }
  }, [isDiscovery, archivedOnly]);

  // Bulk conversation preference update (pin/unpin/mute/archive) across a
  // selection. Loops per conversation (the API is per-conversation) and
  // refreshes the list so the new preferences render immediately.
  const bulkUpdateConvoPreferences = useCallback(async (
    ids: string[], patch: { is_archived?: boolean; is_muted?: boolean; is_pinned?: boolean },
  ) => {
    for (const id of ids) {
      try {
        // Per-conversation API (the helper above is bound to activeConvo).
        await messagingApi.updateConversationPreferences(id, patch);
      } catch { /* continue with remaining */ }
    }
    await fetchConversations();
  }, [fetchConversations]);

  // Rename a group conversation (owner/admin-only on the backend). 1:1 names
  // always reflect the partner's profile and are not user-settable.
  const renameGroup = useCallback(async (newName: string) => {
    if (!activeConvo?.is_group || !newName.trim() || newName.trim() === activeConvo.group_name) return;
    try {
      const res = await messagingApi.renameConversation(activeConvo.id, newName.trim());
      const updated = res.data as Conversation;
      setConversations((prev) => prev.map((c) => (c.id === updated.id ? updated : c)));
      setActiveConvo(updated);
      setRenaming(false);
      toast('success', 'Group renamed.');
    } catch {
      toast('error', 'Could not rename group.');
    }
  }, [activeConvo]);

  useEffect(() => {
    fetchConversations();
    const interval = setInterval(() => { if (!activeConvoRef.current) fetchConversations(); }, 15000);
    return () => clearInterval(interval);
  }, [fetchConversations]);

  // The story strip lives on the messages tab, so fetch it once on mount;
  // the tab bodies below refetch lazily when opened. Optional call: partial
  // API mocks in tests may not implement it.
  useEffect(() => {
    const fetchStories = (messagingApi as { getStories?: typeof messagingApi.getStories }).getStories;
    if (typeof fetchStories !== 'function') return;
    setStoryReelsLoading(true);
    fetchStories.call(messagingApi)
      .then((res) => setStoryReels(res.data ?? []))
      .catch(() => setStoryReels([]))
      .finally(() => setStoryReelsLoading(false));
  }, []);

  useEffect(() => {
    const api = messagingApi as unknown as {
      getConversations?: typeof messagingApi.getConversations;
      getCallHistory?: typeof messagingApi.getCallHistory;
    };
    if (listTab === 'communities' && communityConvos.length === 0 && !communityLoading && typeof api.getConversations === 'function') {
      setCommunityLoading(true);
      api.getConversations.call(messagingApi, 'communities')
        .then((res) => {
          const next = res.data ?? [];
          setCommunityConvos(Array.from(new Map(next.map((c) => [c.id, c])).values()));
        })
        .catch(() => setCommunityConvos([]))
        .finally(() => setCommunityLoading(false));
    }
    if (listTab === 'calls' && callHistory === null && !callHistoryLoading && typeof api.getCallHistory === 'function') {
      setCallHistoryLoading(true);
      api.getCallHistory.call(messagingApi)
        .then((res) => setCallHistory(res.data ?? []))
        .catch(() => setCallHistory([]))
        .finally(() => setCallHistoryLoading(false));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [listTab]);

  const markStorySeen = useCallback((storyId: string) => {
    setSeenStories((prev) => {
      const next = new Set(prev);
      next.add(storyId);
      try { localStorage.setItem('buddyup-seen-stories', JSON.stringify([...next])); } catch { /* quota */ }
      return next;
    });
  }, []);

  const openReel = useCallback((reelIndex: number) => {
    setStoryViewer({ reelIndex, storyIndex: 0 });
  }, []);

  // Mark the open story as seen, and auto-advance every 5s.
  useEffect(() => {
    if (!storyViewer) return;
    const reel = storyReels?.[storyViewer.reelIndex];
    const story = reel?.stories[storyViewer.storyIndex];
    if (!story) return;
    markStorySeen(story.id);
    const t = window.setTimeout(() => {
      setStoryViewer((cur) => {
        if (!cur) return cur;
        const r = storyReels?.[cur.reelIndex];
        if (!r) return null;
        if (cur.storyIndex + 1 < r.stories.length) return { ...cur, storyIndex: cur.storyIndex + 1 };
        const nextReel = cur.reelIndex + 1;
        return nextReel < (storyReels?.length ?? 0) ? { reelIndex: nextReel, storyIndex: 0 } : null;
      });
    }, 5000);
    return () => window.clearTimeout(t);
  }, [storyViewer, storyReels, markStorySeen]);

  const openConversation = useCallback(async (convo: Conversation, pushUrl = true) => {
    const switching = activeConvoRef.current?.id !== convo.id;
    setActiveConvo(convo);
    if (switching) {
      setMessages([]);
      setMessagesLoading(true);
      setTypingUsers({});
      setReplyTo(null);
      setMediaFile(null);
      setMediaPreviewUrl(null);
      setSelectedMsgIds(new Set());
      setIsSelectingMsgs(false);
    }
    if (pushUrl) navigate(`${basePath}/${convo.id}`, { replace: false });
    try {
      const res = await messagingApi.getMessages(convo.id);
      if (activeConvoRef.current?.id === convo.id) {
        void decryptList(res.data ?? []).then(setMessages);
        messagingApi.markRead(convo.id).catch(() => {});
      }
    } catch { /* silent */ }
    finally { if (switching) setMessagesLoading(false); }
  }, [navigate, basePath]);

  const closeConversation = useCallback(() => {
    setActiveConvo(null);
    navigate(basePath, { replace: false });
  }, [navigate, basePath]);

  // Returning to the tab/window refetches the open conversation's messages,
  // so server-side updates made elsewhere (e.g. a view-once being consumed,
  // which clears its media) land as tombstones instead of stale media.
  useEffect(() => {
    const refetchOnReturn = () => {
      const convo = activeConvoRef.current;
      if (!convo) return;
      messagingApi.getMessages(convo.id, undefined, attachmentFilterRef.current || undefined)
        .then((res) => {
          if (activeConvoRef.current?.id === convo.id) void decryptList(res.data ?? []).then(setMessages);
        })
        .catch(() => { /* keep the current list */ });
    };
    const onVisible = () => { if (document.visibilityState === 'visible') refetchOnReturn(); };
    document.addEventListener('visibilitychange', onVisible);
    window.addEventListener('focus', refetchOnReturn);
    window.addEventListener(OUTBOX_SYNCED, refetchOnReturn);
    return () => {
      document.removeEventListener('visibilitychange', onVisible);
      window.removeEventListener('focus', refetchOnReturn);
      window.removeEventListener(OUTBOX_SYNCED, refetchOnReturn);
    };
  }, []);

  // Auto-open from URL param (:conversationId)
  useEffect(() => {
    if (!conversations.length || !routeConvoId) return;
    if (activeConvo?.id === routeConvoId) return;
    const found = conversations.find((c) => c.id === routeConvoId);
    if (found) openConversation(found, false);
  }, [conversations, routeConvoId, activeConvo?.id, openConversation]);

  // While a promotion is pending it is answered somewhere else (the requester waits
  // on the other side of the thread), so poll the active conversation until it
  // resolves into a confirmation (or a decline).
  useEffect(() => {
    if (!isDiscovery || activeConvo?.promotion_status !== 'pending') return;
    const id = activeConvo.id;
    const timer = setInterval(async () => {
      try {
        const res = await messagingApi.getConversation(id);
        if (!res.data) return;
        setActiveConvo(res.data);
        setConversations((prev) => prev.map((c) => (c.id === id ? res.data as Conversation : c)));
      } catch { /* silent */ }
    }, 15000);
    return () => clearInterval(timer);
  }, [isDiscovery, activeConvo?.id, activeConvo?.promotion_status]);

  // Scroll to bottom
  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages, typingUsers]);

  // ── Input / typing ─────────────────────────────────────────────────────────
  const handleInput = (e: React.ChangeEvent<HTMLTextAreaElement>) => {
    setBody(e.target.value);
    if (!isTyping) { setIsTyping(true); sendTypingStart(); }
    if (typingTimerRef.current) clearTimeout(typingTimerRef.current);
    typingTimerRef.current = setTimeout(() => { setIsTyping(false); sendTypingStop(); }, 2500);
  };

  // Auto-grow the textarea to fit its content, up to a cap.
  useEffect(() => {
    const el = inputRef.current;
    if (!el) return;
    el.style.height = 'auto';
    el.style.height = Math.min(el.scrollHeight, 128) + 'px';
  }, [body]);

  // ── File staging ───────────────────────────────────────────────────────────
  const stageFile = useCallback((file: File) => {
    setMediaFile(file);
    if (file.type.startsWith('image/') || file.type.startsWith('video/')) {
      setMediaPreviewUrl(URL.createObjectURL(file));
    } else {
      setMediaPreviewUrl(null);
    }
    setShowAttachMenu(false);
  }, []);

  const clearMediaFile = useCallback(() => {
    if (mediaPreviewUrl) URL.revokeObjectURL(mediaPreviewUrl);
    setMediaFile(null);
    setMediaPreviewUrl(null);
    setViewOnce(false);
  }, [mediaPreviewUrl]);

  // ── Send ───────────────────────────────────────────────────────────────────
  const sendTextOrMedia = useCallback(async (opts?: {
    body?: string;
    message_type?: string;
    media_url?: string;
    media_mime?: string;
    file_name?: string;
    metadata?: Record<string, unknown>;
    view_once?: boolean;
    /** Keep on this device only (log sync mode override from the caller). */
    localOnly?: boolean;
    /** Local file backing an opts-provided media_url (voice notes). */
    localFile?: File;
  }) => {
    if (!activeConvoRef.current) return;

    const text = opts?.body ?? body.trim();
    const msgType = opts?.message_type ?? 'text';
    let mediaUrl = opts?.media_url ?? '';
    let mediaMime = opts?.media_mime ?? '';
    let fileName = opts?.file_name ?? '';
    const syncMode = resolveLogSyncMode(opts?.localOnly ? 'offline' : null);

    const currentFile = mediaFile;
    let queuedUploadTempId: string | null = null;
    if (currentFile && !mediaUrl) {
      if (syncMode === 'offline') {
        // Device-only: skip the upload entirely; the bubble previews the
        // local object URL and the direct-queue branch below records it.
        queuedUploadTempId = `temp_${Date.now()}`;
        mediaUrl = URL.createObjectURL(currentFile);
        mediaMime = currentFile.type;
        fileName = currentFile.name;
        clearMediaFile();
      } else {
        setIsUploading(true); setUploadProgress(10);
        setUploadError(null);
      try {
        setUploadProgress(40);
        const up = await messagingApi.uploadAttachment(currentFile);
        setUploadProgress(90);
        mediaUrl = up.data.url;
        mediaMime = up.data.mime;
        fileName = up.data.file_name;
        setUploadProgress(100);
        if (syncMode === 'hybrid' && profile?.user_id) {
          try {
            const mediaId = await storeMedia(currentFile);
            saveLocalMediaLog({
              targetType: 'chat_message',
              targetId: activeConvoRef.current.id,
              kind: msgType,
              mediaId,
              filename: fileName,
              clientId: queuedUploadTempId ?? `temp_${Date.now()}`,
              mode: 'hybrid',
              mime: mediaMime,
              body: text,
              tempId: queuedUploadTempId ?? undefined,
            });
          } catch { /* retention is best-effort */ }
        }
      } catch (err: any) {
        // Offline: park the file + upload in the outbox and continue with a
        // placeholder URL; the optimistic bubble below gets a clock and the
        // chained send resolves the real URL when the upload replays.
        const status = (err as { response?: { status?: number } })?.response?.status;
        const unreachable =
          !(err as { response?: unknown })?.response ||
          (status !== undefined && (status >= 500 || status === 408 || status === 429));
        const ownerId = profile?.user_id;
        if (unreachable && ownerId) {
          try {
            queuedUploadTempId = `temp_${Date.now()}`;
            const placeholder = `client:upload-${queuedUploadTempId}`;
            const mediaId = await storeMedia(currentFile);
            await enqueueOp({
              ownerId,
              kind: 'message.media_upload',
              method: 'POST',
              path: '/messaging/upload/',
              body: { _file_field: 'file' },
              tempId: placeholder,
              mediaId,
              dedupeKey: `message.media_upload:${queuedUploadTempId}`,
            });
            mediaUrl = placeholder;
            mediaMime = currentFile.type;
            fileName = currentFile.name;
          } catch {
            queuedUploadTempId = null;
          }
        }
        if (!queuedUploadTempId) {
          const msg = err?.response?.data?.message || err?.message || 'Upload failed';
          console.error('[Messages] Upload failed', msg, err);
          setUploadError(msg);
          setIsUploading(false); setUploadProgress(0);
          clearMediaFile();
          return;
        }
      } finally {
        setIsUploading(false); setUploadProgress(0);
        clearMediaFile();
      }
      }
    }

    if (!text && !mediaUrl && msgType === 'text') return;

    let finalType = msgType;
    if (mediaMime.startsWith('image/') && finalType === 'text') finalType = 'photo';
    else if (mediaMime.startsWith('video/') && finalType === 'text') finalType = 'video';
    else if (mediaMime.startsWith('audio/') && finalType === 'text') finalType = 'voice';
    else if (mediaMime && !mediaMime.startsWith('image/') && !mediaMime.startsWith('video/') && !mediaMime.startsWith('audio/') && finalType === 'text') finalType = 'document';

    const onceFlag = opts?.view_once ?? (viewOnce && finalType !== 'text');

    setBody('');
    setShowEmojiInput(false);
    if (isTyping) { setIsTyping(false); sendTypingStop(); }
    if (typingTimerRef.current) clearTimeout(typingTimerRef.current);

    // Flatten reply-to-reply to the thread root: replying to a reply
    // attaches to the root message, never to the intermediate reply.
    const rootReplyId = replyTo ? (threadRootId(replyTo) || replyTo.id) : '';
    const rootReplyMsg = replyTo && rootReplyId && rootReplyId !== replyTo.id
      ? (messages.find((m) => m.id === rootReplyId) ?? null)
      : replyTo;

    // Optimistic message
    const tempId = queuedUploadTempId ?? `temp_${Date.now()}`;
    const optimisticMsg: MsgType = {
      id: tempId,
      conversation_id: activeConvoRef.current.id,
      sender_id: profile?.user_id ?? '',
      message_type: finalType,
      body: text,
      media_url: mediaUrl,
      media_mime: mediaMime,
      file_name: fileName,
      reply_to_id: rootReplyId || null,
      metadata: opts?.metadata ?? {},
      view_once: onceFlag,
      view_once_opened_at: null,
      is_read: false,
      deleted_for: [],
      sender_data: {
        user_id: profile?.user_id ?? '',
        username: profile?.username ?? '',
        display_name: profile?.display_name ?? '',
        avatar_url: profile?.avatar_url ?? '',
        verification_status: profile?.verification_status ?? '',
        role: profile?.role ?? 'user',
      },
      reply_data: rootReplyMsg ? {
        id: rootReplyMsg.id,
        body: rootReplyMsg.body,
        sender_name: rootReplyMsg.sender_data.display_name,
        message_type: rootReplyMsg.message_type,
        media_url: rootReplyMsg.media_url,
      } : (replyTo?.reply_data ?? null),
      reactions: {},
      created_at: new Date().toISOString(),
    };

    setMessages((prev) => [...prev, optimisticMsg]);
    setReplyTo(null);

    const convoId = activeConvoRef.current.id;
    // Captured before the await: a conversation switch mid-flight clears the
    // list, and the response must not be spliced back into the wrong thread.
    const outgoing = {
      body: text,
      message_type: finalType,
      media_url: mediaUrl,
      media_mime: mediaMime,
      file_name: fileName,
      reply_to_id: rootReplyId || undefined,
      metadata: { ...(opts?.metadata ?? {}), client_temp_id: tempId },
      view_once: onceFlag || undefined,
    };

    if (onceFlag) setViewOnce(false);

    // E2E: encrypt 1:1 text before it goes out (synchronous when the peer key is
// cached); keep a plaintext mirror for my own bubble. Non-1:1 / media /
// view-once stay plaintext (documented v1 limits).
    if (finalType === 'text' && !mediaUrl && !onceFlag && e2ePrivRef.current && activeConvo) {
      const other = otherParticipant(activeConvo);
      const myPriv = e2ePrivRef.current;
      const peerB64 = other?.username ? peerPubRef.current.get(other.username) : undefined;
      if (peerB64) {
        const envelope = await encryptMessage(
          text,
          myPriv,
          publicKeyFromB64(peerB64),
          '',
        );
        if (envelope) {
          outgoing.body = envelope;
          ownE2EPlainRef.current.set(tempId, text);
          pendingE2ETempRef.current.push(tempId);
        }
      }
    }

    if (syncMode === 'offline') {
      const ownerId2 = profile?.user_id;
      if (ownerId2) {
        const blobFile = currentFile ?? opts?.localFile;
        let mediaId = '';
        if (blobFile) {
          try {
            mediaId = await storeMedia(blobFile);
          } catch { /* blob store unavailable: text still kept locally */ }
        }
        saveLocalMediaLog({
          targetType: 'chat_message',
          targetId: convoId,
          kind: finalType,
          mediaId,
          filename: fileName,
          clientId: tempId,
          mode: 'offline',
          mime: mediaMime,
          body: text,
          durationMs: (opts?.metadata?.duration_ms as number | undefined),
          tempId,
          metadata: opts?.metadata,
        });
        setMessages((prev) => prev.map((m) =>
          m.id === tempId ? { ...m, metadata: { ...m.metadata, queued_offline: true } } : m,
        ));
        return;
      }
    }

    if (mediaUrl.startsWith('client:upload-')) {
      const ownerId2 = profile?.user_id;
      if (ownerId2) {
        await enqueueOp({
          ownerId: ownerId2,
          kind: 'message.send',
          method: 'POST',
          path: `/messaging/conversations/${convoId}/messages/`,
          body: outgoing,
          dedupeKey: `message.send:${tempId}`,
        });
        setMessages((prev) => prev.map((m) =>
          m.id === tempId ? { ...m, metadata: { ...m.metadata, queued_offline: true } } : m,
        ));
        return;
      }
    }

    if (sendMessage(outgoing)) return; // socket carried it; the echo reconciles

    // The socket isn't OPEN — the access token may still be booting, or we're
    // mid-reconnect. Sending is never dropped: POST to the endpoint the socket
    // itself would have used, then swap the optimistic bubble for the server's
    // copy. Both transports publish to the conversation group, so the echo and
    // the HTTP response can arrive in either order; reconcileMessage collapses
    // that race onto one bubble.
    try {
      const res = await messagingApi.sendMessage(convoId, outgoing);
      if (activeConvoRef.current?.id !== convoId) return;
      if (res.data) setMessages((prev) => reconcileMessage(prev, tempId, res.data));
      else setMessages((prev) => prev.filter((m) => m.id !== tempId));
    } catch (err: any) {
      if (activeConvoRef.current?.id !== convoId) return;
      // Offline: park the send in the outbox and keep the bubble with a
      // clock until it syncs. The thread refetches when the outbox drains.
      const ownerId = profile?.user_id;
      const status = (err as { response?: { status?: number } })?.response?.status;
      const unreachable =
        !(err as { response?: unknown })?.response ||
        (status !== undefined && (status >= 500 || status === 408 || status === 429));
      let queued = false;
      if (ownerId && unreachable && finalType === 'text' && !mediaUrl) {
        try {
          await enqueueOp({
            ownerId,
            kind: 'message.send',
            method: 'POST',
            path: `/messaging/conversations/${convoId}/messages/`,
            body: outgoing,
            dedupeKey: `message.send:${tempId}`,
          });
          queued = true;
        } catch {
          queued = false;
        }
      }
      if (queued) {
        setMessages((prev) => prev.map((m) =>
          m.id === tempId ? { ...m, metadata: { ...m.metadata, queued_offline: true } } : m,
        ));
        return;
      }
      setMessages((prev) => prev.filter((m) => m.id !== tempId));
      console.error('[Messages] REST send failed', err);
      toast('error', err?.response?.data?.message || err?.message || 'Message not sent.');
    }
  }, [body, mediaFile, isTyping, replyTo, messages, sendMessage, sendTypingStop, profile, clearMediaFile, toast, viewOnce]);

  const handleVoiceNoteSend = useCallback(async (blob: Blob, duration: number, once: boolean) => {
    setShowVoiceRecorder(false);
    if (!activeConvoRef.current) return;
    setIsUploading(true);
    try {
      const file = new File([blob], `voice_${Date.now()}.webm`, { type: blob.type });
      const up = await messagingApi.uploadAttachment(file);
      // Routed through the shared composer so a voice note gets the same
      // optimistic bubble + REST fallback as every other message type.
      await sendTextOrMedia({
        body: '',
        message_type: 'voice',
        media_url: up.data.url,
        media_mime: up.data.mime,
        file_name: up.data.file_name,
        metadata: { duration_ms: duration },
        view_once: once,
      });
      setViewOnce(false);
    } catch (err: any) {
      const offlineOwner = profile?.user_id;
      if (resolveLogSyncMode(null) === 'offline' && offlineOwner) {
        try {
          const file = new File([blob], `voice_${Date.now()}.webm`, { type: blob.type });
          await sendTextOrMedia({
            body: '',
            message_type: 'voice',
            media_url: URL.createObjectURL(file),
            media_mime: blob.type || 'audio/webm',
            file_name: file.name,
            metadata: { duration_ms: duration },
            view_once: once,
            localOnly: true,
            localFile: file,
          });
        } catch { /* storage refused: drop silently like before */ }
      } else {
      const status = (err as { response?: { status?: number } })?.response?.status;
      const unreachable =
        !(err as { response?: unknown })?.response ||
        (status !== undefined && (status >= 500 || status === 408 || status === 429));
      const ownerId = profile?.user_id;
      if (unreachable && ownerId) {
        try {
          const file = new File([blob], `voice_${Date.now()}.webm`, { type: blob.type });
          const tempId = `temp_${Date.now()}`;
          const placeholder = `client:upload-${tempId}`;
          const mediaId = await storeMedia(file);
          await enqueueOp({
            ownerId,
            kind: 'message.media_upload',
            method: 'POST',
            path: '/messaging/upload/',
            body: { _file_field: 'file' },
            tempId: placeholder,
            mediaId,
            dedupeKey: `message.media_upload:${tempId}`,
          });
          await sendTextOrMedia({
            body: '',
            message_type: 'voice',
            media_url: placeholder,
            media_mime: blob.type || 'audio/webm',
            file_name: file.name,
            metadata: { duration_ms: duration },
            view_once: once,
          });
        } catch { /* storage refused: drop silently like before */ }
      }
      }
    }
    finally { setIsUploading(false); }
  }, [sendTextOrMedia, profile]);

  const handleLocationShare = useCallback((loc: { lat: number; lng: number; label: string; mapUrl: string }) => {
    sendTextOrMedia({ body: loc.label, message_type: 'location', media_url: loc.mapUrl, metadata: { lat: loc.lat, lng: loc.lng, label: loc.label } });
  }, [sendTextOrMedia]);

  const handlePollSend = useCallback((poll: { question: string; options: string[] }) => {
    sendTextOrMedia({
      body: poll.question,
      message_type: 'poll',
      metadata: { poll: { question: poll.question, options: poll.options.map((o) => ({ text: o, votes: 0 })) } },
    });
  }, [sendTextOrMedia]);

  const handleEventSend = useCallback((event: { eventId: string; title: string; description: string; startTime: string; endTime: string; location: string; eventType: string }) => {
    sendTextOrMedia({
      body: event.title,
      message_type: 'event',
      metadata: {
        event: {
          eventId: event.eventId,
          title: event.title,
          description: event.description,
          startTime: event.startTime,
          endTime: event.endTime,
          location: event.location,
          eventType: event.eventType,
        },
      },
    });
  }, [sendTextOrMedia]);

  const handleDelete = async (msgId: string, forEveryone = false) => {
    try {
      await messagingApi.deleteMessage(msgId, forEveryone);
      setMessages((prev) =>
        forEveryone
          ? prev.filter((m) => m.id !== msgId)
          : prev.map((m) =>
              m.id === msgId ? { ...m, deleted_for: [...(m.deleted_for ?? []), profile?.user_id as string] } : m,
            ),
      );
    } catch { /* silent */ }
    setShowOptionsId(null);
  };

  // ── Filtered conversations ─────────────────────────────────────────────────
  const filteredConvos = useMemo(() => {
    // The server already put each conversation in the right inbox, so the
    // list is used as it comes; only the search narrows it.
    if (!searchQuery.trim()) return conversations;
    const q = searchQuery.toLowerCase();
    return conversations.filter((c) => conversationSearchText(c).includes(q));
  }, [conversations, searchQuery]);

  /** Ask the other participant to make this discovery chat a buddy relationship. */
  const promoteConversation = async () => {
    if (!activeConvo || promoteBusy) return;
    setPromoteBusy(true);
    try {
      const res = await messagingApi.promoteConversation(activeConvo.id);
      const pending: Conversation = {
        ...activeConvo,
        promotion_status: res.data?.status ?? 'pending',
        promotion_id: res.data?.id ?? activeConvo.promotion_id ?? null,
        // We are the requester, so mark it now: the Accept/Decline pair must not
        // appear on our own thread. /promote/ echoes the caller's own id.
        promotion_requested_by: res.data?.requested_by ?? profile?.user_id ?? null,
      };
      setActiveConvo(pending);
      setConversations((prev) => prev.map((c) => (c.id === pending.id ? pending : c)));
      toast('success', `Buddy request sent — waiting on @${other?.username ?? 'them'}.`);
    } catch (err) {
      const e = err as { response?: { data?: { message?: string } } } | null;
      toast('error', e?.response?.data?.message || 'Could not send the buddy request.');
    } finally {
      setPromoteBusy(false);
    }
  };

  /**
   * Answer a pending buddy request. Only the responder ever reaches this — the
   * header renders the pair behind `canRespondToPromotion`, which compares
   * `promotion_requested_by` against the viewer's own id. The endpoint stays the
   * authority: it 403s the requester (e.g. if the payload and the row disagree) and
   * the server's message is surfaced verbatim.
   */
  const respondToPromotion = async (accept: boolean) => {
    const promotionId = activeConvo?.promotion_id;
    if (!activeConvo || !promotionId || respondBusy) return;
    setRespondBusy(true);
    setShowAcceptConfirm(false);
    try {
      const res = await messagingApi.respondToPromotion(promotionId, accept);
      const settled: Conversation = {
        ...activeConvo,
        promotion_status: res.data?.status ?? (accept ? 'accepted' : 'declined'),
      };
      setActiveConvo(settled);
      setConversations((prev) => prev.map((c) => (c.id === settled.id ? settled : c)));
      toast(
        'success',
        accept
          ? `You and @${other?.username ?? 'them'} are now buddies.`
          : 'Buddy request declined.',
      );
      // Re-read so `origin` flips to 'buddy' (and `promoted_at` lands) on accept.
      try {
        const fresh = await messagingApi.getConversation(activeConvo.id);
        if (fresh.data) {
          setActiveConvo(fresh.data);
          setConversations((prev) => prev.map((c) => (c.id === fresh.data.id ? fresh.data as Conversation : c)));
        }
      } catch { /* the optimistic state above still stands */ }
    } catch (err) {
      const e = err as { response?: { data?: { message?: string } } } | null;
      toast('error', e?.response?.data?.message || (
        accept ? 'Could not accept the buddy request.' : 'Could not decline the buddy request.'
      ));
    } finally {
      setRespondBusy(false);
    }
  };

  // Determine if I'm the callee (received the call)

  // ── RENDER ─────────────────────────────────────────────────────────────────
  return (
    <div
      className={`flex overflow-hidden bg-buddy-black md:h-[calc(100dvh-3rem)] lg:h-dvh ${activeConvo ? 'h-[100dvh]' : 'h-[calc(100dvh-8rem)]'}`}
      style={{ paddingBottom: activeConvo ? 0 : kbHeight }}
    >
      {/* Advanced Call Room overlay */}
      {callState !== 'idle' && (
        <CallRoom
          callState={callState}
          callType={callType}
          cameraError={cameraError}
          tiles={tiles}
          myUserId={myUserId}
          remoteCallEvent={remoteCallEvent}
          publishCallEvent={publishCallEvent}
          mediaSnapshot={mediaSnapshot}
          sessionId={sessionId}
          identityName={activeIdentity?.name ?? 'Conversation'}
          identityAvatar={activeIdentity?.avatarUrl ?? ''}
          isCallee={callState === 'ringing'}
          switchRequestFrom={switchRequestFrom}
          switchPending={lkSwitchPending || switchPending}
          onRequestVideoSwitch={requestVideoSwitch}
          onAcceptSwitch={acceptVideoSwitch}
          onDeclineSwitch={declineVideoSwitch}
          onAccept={() => { void joinCall(callType, { isIncoming: true }); }}
          onDecline={hangUp}
          onHangUp={hangUp}
          onToggleMute={() => { void lkToggleMute(); }}
          onToggleCamera={() => { void lkToggleCamera(); }}
          onToggleScreenShare={lkToggleScreenShare}
          onSwitchCamera={() => { void lkSwitchCamera(); }}
          listAudioOutputs={listAudioOutputs}
          onSelectAudioOutput={setAudioOutput}
          onAddBuddy={addBuddyToCall}
        />
      )}

      {/* Story viewer */}
      <StoryCreateSheet
        isOpen={storyCreateOpen}
        onClose={() => setStoryCreateOpen(false)}
        onStoryPosted={() => {
          const fetchStories = (messagingApi as { getStories?: typeof messagingApi.getStories }).getStories;
          if (typeof fetchStories !== 'function') return;
          fetchStories.call(messagingApi)
            .then((res) => setStoryReels(res.data ?? []))
            .catch(() => {});
        }}
      />
      {storyViewer && (() => {
        const reel = storyReels?.[storyViewer.reelIndex];
        const story = reel?.stories[storyViewer.storyIndex];
        if (!reel || !story) return null;
        const progress = (storyViewer.storyIndex + 1) / reel.stories.length;
        const goPrev = () => setStoryViewer((cur) => {
          if (!cur) return cur;
          if (cur.storyIndex > 0) return { ...cur, storyIndex: cur.storyIndex - 1 };
          return cur.reelIndex > 0 ? { reelIndex: cur.reelIndex - 1, storyIndex: (storyReels?.[cur.reelIndex - 1]?.stories.length ?? 1) - 1 } : cur;
        });
        const goNext = () => setStoryViewer((cur) => {
          if (!cur) return cur;
          const r = storyReels?.[cur.reelIndex];
          if (!r) return null;
          if (cur.storyIndex + 1 < r.stories.length) return { ...cur, storyIndex: cur.storyIndex + 1 };
          const nextReel = cur.reelIndex + 1;
          return nextReel < (storyReels?.length ?? 0) ? { reelIndex: nextReel, storyIndex: 0 } : null;
        });
        return (
          <div className="fixed inset-0 z-[110] bg-black flex flex-col select-none">
            {/* Progress bars */}
            <div className="absolute top-2 left-2 right-2 flex gap-1 z-10">
              {reel.stories.map((_, i) => (
                <div key={i} className="flex-1 h-0.5 rounded-full bg-white/25 overflow-hidden">
                  <div
                    className="h-full bg-white rounded-full transition-all duration-300"
                    style={{ width: i < storyViewer.storyIndex ? '100%' : i === storyViewer.storyIndex ? `${Math.round(progress * 100)}%` : '0%' }}
                  />
                </div>
              ))}
            </div>
            {/* Reel header */}
            <div className="absolute top-5 left-3 right-3 flex items-center gap-2 z-10">
              <Avatar src={reel.user.avatar_url} alt={reel.user.display_name} size="sm" className="ring-1 ring-white/30" />
              <div className="min-w-0">
                <p className="text-xs font-semibold text-white truncate">{reel.user.display_name}</p>
                <p className="text-[10px] text-white/60">{new Date(story.created_at).toLocaleString([], { month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit' })}</p>
              </div>
              <button onClick={() => setStoryViewer(null)} className="ml-auto p-2 text-white/80 hover:text-white" aria-label="Close stories">
                <X size={22} />
              </button>
            </div>
            {/* Story body */}
            <button className="absolute left-0 top-0 bottom-0 w-1/3 z-10" onClick={goPrev} aria-label="Previous story" />
            <button className="absolute right-0 top-0 bottom-0 w-1/3 z-10" onClick={goNext} aria-label="Next story" />
            <div className="absolute inset-0 flex items-center justify-center bg-black">
              <div className="h-full max-h-full aspect-[9/16] flex items-center justify-center bg-black">
                {story.media_urls[0] ? (
                  /\.(mp4|webm|mov)(\?|$)/i.test(story.media_urls[0]) ? (
                    <video src={story.media_urls[0]} autoPlay playsInline className="w-full h-full object-contain" />
                  ) : (
                    <img src={story.media_urls[0]} alt="" className="w-full h-full object-contain" />
                  )
                ) : (
                  <div className="flex h-full w-full items-center justify-center bg-gradient-to-br from-buddy-green/30 to-buddy-black px-8">
                    <p className="text-xl font-bold text-white text-center">{story.body}</p>
                  </div>
                )}
              </div>
            </div>
            {story.media_urls[0] && story.body && (
              <p className="absolute bottom-10 inset-x-4 text-sm text-white text-center bg-black/40 rounded-xl px-3 py-2">{story.body}</p>
            )}
          </div>
        );
      })()}

      {/* Call-back dialog for call-log bubbles */}
      {callAgainFor && (
        <div className="fixed inset-0 z-[60] bg-black/70 flex items-center justify-center p-6" onClick={() => setCallAgainFor(null)}>
          <div className="bg-buddy-surface border border-buddy-surface-raised rounded-2xl p-6 w-full max-w-xs text-center space-y-4" onClick={(e) => e.stopPropagation()}>
            <p className="text-base font-semibold text-buddy-text-primary">Call back?</p>
            <p className="text-xs text-buddy-text-secondary">Start a new call with {callAgainFor.name} from here.</p>
            <div className="grid grid-cols-2 gap-2">
              <button onClick={() => { startCall('audio'); setCallAgainFor(null); }}
                className="flex flex-col items-center gap-1.5 rounded-2xl bg-buddy-green text-[#04241A] py-4 hover:bg-buddy-green-deep transition-colors">
                <Phone size={20} />
                <span className="text-xs font-bold">Voice call</span>
              </button>
              <button onClick={() => { startCall('video'); setCallAgainFor(null); }}
                className="flex flex-col items-center gap-1.5 rounded-2xl bg-buddy-surface-raised text-buddy-text-primary border border-buddy-green/30 py-4 hover:bg-buddy-surface transition-colors">
                <Video size={20} />
                <span className="text-xs font-bold">Video call</span>
              </button>
            </div>
            <button onClick={() => setCallAgainFor(null)} className="text-xs text-buddy-text-secondary py-1">Cancel</button>
          </div>
        </div>
      )}

      {/* Sidebar */}
      <div className={`relative flex flex-col border-r border-buddy-surface shrink-0 transition-all duration-300 ${
        activeConvo ? 'hidden md:flex' : 'flex'
      } ${conversationListCollapsed ? 'w-0 md:w-0 overflow-hidden' : 'w-full md:w-80 lg:w-96'}`}>
        <div className="p-4 border-b border-buddy-surface">
          <div className="flex items-center justify-between mb-3">
            <div className="flex items-center gap-2">
              <button 
                onClick={() => isTablet ? setConversationListCollapsed(true) : openMobile()}
                className="p-1 -ml-1 text-buddy-text-secondary hover:text-buddy-text-primary lg:hidden"
                title="Open menu"
              >
                <Menu size={24} />
              </button>
              <h1 className="text-xl font-bold font-display">{isDiscovery ? 'Buddy chats' : 'Messages'}</h1>
            </div>
            {isDiscovery ? (
              <button onClick={() => navigate('/buddies/find')} className="p-2 bg-buddy-surface hover:bg-buddy-surface-raised rounded-full text-buddy-green transition-colors" title="Find a buddy">
                <Plus size={18} />
              </button>
            ) : (
              <button onClick={() => setShowNewGroupModal(true)} className="p-2 bg-buddy-surface hover:bg-buddy-surface-raised rounded-full text-buddy-green transition-colors" title="New Group">
                <Plus size={18} />
              </button>
            )}
          </div>

          {/* Tab bar: messages / archived / communities / calls / stories */}
          <div className="grid grid-cols-5 rounded-full bg-buddy-surface p-1 mb-3">
            {([
              { key: 'messages', label: 'Messages' },
              { key: 'archived', label: 'Archived' },
              { key: 'communities', label: 'Community' },
              { key: 'calls', label: 'Calls' },
              { key: 'stories', label: 'Stories' },
            ] as const).map(({ key, label }) => (
              <button
                key={key}
                onClick={() => { setListTab(key); setArchivedOnly(key === 'archived'); }}
                aria-pressed={listTab === key}
                className={`text-[11px] font-semibold rounded-full py-1.5 transition-colors ${
                  listTab === key ? 'bg-buddy-green text-[#04241A] shadow-sm' : 'text-buddy-text-secondary hover:text-buddy-text-primary'
                }`}
              >
                {label}
              </button>
            ))}
          </div>

          {listTab !== 'stories' && (
            <div className="flex items-center gap-2 bg-buddy-surface rounded-2xl px-3 py-2">
              <Search size={15} className="text-buddy-text-secondary shrink-0" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder={listTab === 'calls' ? 'Search calls...' : listTab === 'communities' ? 'Search communities...' : 'Search conversations...'}
                className="flex-1 bg-transparent text-sm focus:outline-none text-buddy-text-primary placeholder:text-buddy-text-secondary/50"
              />
            </div>
          )}

          {/* Story strip — buddies and people you follow, newest first */}
          {!isDiscovery && listTab === 'messages' && (
            <div className="flex gap-3 overflow-x-auto scrollbar-hide mt-3 pb-1 -mx-1 px-1">
              <button onClick={() => setStoryCreateOpen(true)} className="flex flex-col items-center gap-1 shrink-0 w-16" aria-label="Add your story">
                <span className="p-[2.5px] rounded-full bg-buddy-surface-raised border-2 border-dashed border-buddy-green/50">
                  <Avatar src={profile?.avatar_url || ''} alt="Add your story" size="md" className="ring-2 ring-buddy-black" />
                </span>
                <span className="text-[9px] text-buddy-green truncate w-full text-center">Your story</span>
              </button>
              {storyReels?.map((reel, i) => {
                const unread = reel.stories.some((s) => !seenStories.has(s.id));
                return (
                  <button key={reel.user.user_id} onClick={() => openReel(i)} className="flex flex-col items-center gap-1 shrink-0 w-16">
                    <span className={`p-[2.5px] rounded-full ${unread ? 'bg-gradient-to-tr from-buddy-green via-emerald-400 to-lime-300' : 'bg-buddy-surface'}`}>
                      <Avatar src={reel.user.avatar_url} alt={reel.user.display_name} size="md" className="ring-2 ring-buddy-black" />
                    </span>
                    <span className="text-[9px] text-buddy-text-secondary truncate w-full text-center">{reel.user.display_name}</span>
                  </button>
                );
              })}
            </div>
          )}
        </div>

        {listTab === 'calls' ? (
          callHistory === null && callHistoryLoading ? (
            <div className="flex-1 flex items-center justify-center text-buddy-text-secondary text-sm">Loading calls…</div>
          ) : (callHistory ?? []).length === 0 ? (
            <div className="flex-1 flex flex-col items-center justify-center gap-3 p-6 text-center">
              <Phone size={26} className="text-buddy-text-secondary/50" />
              <p className="text-buddy-text-secondary text-sm">No calls yet. Start one from any chat.</p>
            </div>
          ) : (
            <div className="flex-1 overflow-y-auto divide-y divide-buddy-surface/40">
              {(callHistory ?? []).filter((c) => !searchQuery || `${c.conversation_label} ${c.counterpart_name}`.toLowerCase().includes(searchQuery.toLowerCase())).map((call) => {
                const when = new Date(call.created_at);
                const today = when.toDateString() === new Date().toDateString();
                const whenLabel = today ? when.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : when.toLocaleDateString([], { month: 'short', day: 'numeric' });
                const dur = `${Math.floor(call.duration_seconds / 60)}:${String(call.duration_seconds % 60).padStart(2, '0')}`;
                const missed = call.status === 'missed' || call.status === 'declined';
                return (
                  <div
                    key={call.id}
                    role="button"
                    tabIndex={0}
                    onClick={async () => {
                      try {
                        const res = await messagingApi.getConversation(call.conversation_id);
                        if (res.data) openConversation(res.data as Conversation, true);
                      } catch { /* closed or missing */ }
                    }}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' || e.key === ' ') {
                        e.preventDefault();
                        void (async () => {
                          try {
                            const res = await messagingApi.getConversation(call.conversation_id);
                            if (res.data) openConversation(res.data as Conversation, true);
                          } catch { /* ignore */ }
                        })();
                      }
                    }}
                    className="w-full flex items-center gap-3 px-4 py-3 hover:bg-buddy-surface/50 transition-colors text-left cursor-pointer"
                  >
                    <span className={`w-10 h-10 rounded-full flex items-center justify-center shrink-0 ${missed ? 'bg-red-500/15 text-red-400' : 'bg-buddy-green/10 text-buddy-green'}`}>
                      {call.call_type === 'video' ? <Video size={18} /> : <Phone size={18} />}
                    </span>
                    <span className="flex-1 min-w-0">
                      <span className="flex items-center justify-between gap-2">
                        <span className="text-sm font-semibold truncate">{call.counterpart_name || call.conversation_label}</span>
                        <span className="flex items-center gap-2 shrink-0">
                          {call.active_call && (
                            <button
                              onClick={async (e) => {
                                e.stopPropagation();
                                try {
                                  const res = await messagingApi.getConversation(call.conversation_id);
                                  if (res.data) {
                                    openConversation(res.data as Conversation, true);
                                    void startCall(call.active_call!.call_type === 'video' ? 'video' : 'audio');
                                  }
                                } catch { /* conversation closed to us */ }
                              }}
                              className="flex items-center gap-1 text-[10px] font-bold text-[#04241A] bg-buddy-green rounded-full px-2 py-0.5"
                              title="Rejoin the live call"
                            >
                              <Phone size={10} /> Rejoin
                            </button>
                          )}
                          <span className="text-[10px] text-buddy-text-secondary shrink-0">{whenLabel}</span>
                        </span>
                      </span>
                      <span className="flex items-center justify-between gap-2">
                        <span className="text-[11px] text-buddy-text-secondary truncate flex items-center gap-1">
                          {call.is_outgoing ? <ArrowUpRight size={12} /> : <ArrowDownLeft size={12} />}
                          {missed ? (call.status === 'declined' ? 'Declined' : 'Missed') : 'Answered'} · {dur}
                        </span>
                        <span className="text-[10px] text-buddy-text-secondary truncate shrink-0 max-w-[40%]">{call.conversation_label}</span>
                      </span>
                    </span>
                  </div>
                );
              })}
            </div>
          )
        ) : listTab === 'stories' ? (
          <div className="flex-1 overflow-y-auto p-4">
            {storyReelsLoading && !storyReels && (
              <p className="text-center text-buddy-text-secondary text-sm py-10">Loading stories…</p>
            )}
            {!storyReelsLoading && storyReels && storyReels.length === 0 && (
              <div className="flex flex-col items-center justify-center gap-3 py-16 text-center">
                <div className="w-16 h-16 rounded-full bg-buddy-surface flex items-center justify-center">
                  <Camera size={24} className="text-buddy-text-secondary" />
                </div>
                <p className="text-buddy-text-secondary text-sm">No stories right now.<br />Buddies and people you follow show up here.</p>
              </div>
            )}
            {storyReels && storyReels.length > 0 && (
              <div className="grid grid-cols-3 gap-3">
                {storyReels.map((reel, i) => (
                  <button key={reel.user.user_id} onClick={() => openReel(i)} className="relative aspect-[3/4] rounded-2xl overflow-hidden bg-buddy-surface group">
                    <img src={reel.stories[0]?.media_urls?.[0] ?? ''} alt={reel.user.display_name} className="absolute inset-0 w-full h-full object-cover" onError={(e) => { (e.currentTarget as HTMLImageElement).style.opacity = '0'; }} />
                    <span className="absolute inset-0 bg-gradient-to-t from-black/80 via-black/10 to-transparent" />
                    <span className="absolute top-1.5 left-1.5 p-[2px] rounded-full bg-buddy-green">
                      <Avatar src={reel.user.avatar_url} alt={reel.user.display_name} size="xs" className="ring-2 ring-black" />
                    </span>
                    <span className="absolute bottom-1.5 left-2 right-2 text-[10px] font-semibold text-white truncate">{reel.user.display_name}</span>
                  </button>
                ))}
              </div>
            )}
          </div>
        ) : listTab === 'communities' ? (
          communityLoading && communityConvos.length === 0 ? (
            <div className="flex-1 flex items-center justify-center text-buddy-text-secondary text-sm">Loading communities…</div>
          ) : communityConvos.length === 0 ? (
            <div className="flex-1 flex flex-col items-center justify-center gap-3 p-6 text-center">
              <Globe size={26} className="text-buddy-text-secondary/50" />
              <p className="text-buddy-text-secondary text-sm">No communities yet. Join one from the Communities page.</p>
            </div>
          ) : (
            <div className="flex-1 overflow-y-auto divide-y divide-buddy-surface/40">
              {communityConvos.filter((c) => !searchQuery || conversationSearchText(c).includes(searchQuery.toLowerCase())).map((convo) => {
                const isActive = activeConvo?.id === convo.id;
                return (
                  <button
                    key={convo.id}
                    onClick={() => openConversation(convo)}
                    className={`w-full flex items-center gap-3 px-4 py-3.5 hover:bg-buddy-surface/50 transition-colors text-left ${isActive ? 'bg-buddy-surface/60' : ''}`}
                  >
                    <Avatar src={convo.group_avatar_url ?? ''} alt={convo.group_name} size="md" className="rounded-xl" />
                    <span className="flex-1 min-w-0">
                      <span className="flex items-center justify-between gap-2">
                        <span className="text-sm font-semibold truncate">{convo.group_name || 'Community'}</span>
                        <span className="text-[10px] text-buddy-text-secondary shrink-0">{convo.last_message_at ? new Date(convo.last_message_at).toLocaleDateString([], { month: 'short', day: 'numeric' }) : ''}</span>
                      </span>
                      <span className="text-xs text-buddy-text-secondary truncate block">
                        {convo.last_message ? `${convo.last_message.sender_name === profile?.display_name ? 'You: ' : ''}${convo.last_message.body || '📎 Attachment'}` : 'No messages yet'}
                      </span>
                    </span>
                    {convo.unread_count > 0 && (
                      <span className="w-5 h-5 bg-buddy-green text-[#04241A] text-[10px] font-extrabold rounded-full flex items-center justify-center shrink-0">{convo.unread_count > 9 ? '9+' : convo.unread_count}</span>
                    )}
                  </button>
                );
              })}
            </div>
          )
        ) : isLoading ? (
          <ConversationSkeleton />
        ) : filteredConvos.length === 0 ? (
          <div className="flex-1 flex flex-col items-center justify-center gap-3 p-6 text-center">
            <div className="w-16 h-16 rounded-full bg-buddy-surface flex items-center justify-center">
              <Mic size={24} className="text-buddy-text-secondary" />
            </div>
            <p className="text-buddy-text-secondary text-sm">
              {searchQuery
                ? 'No conversations found'
                : isDiscovery
                  ? 'No buddy chats yet. Message someone from Find a buddy to start one.'
                  : 'No conversations yet. Follow someone and say hi!'}
            </p>
          </div>
        ) : (
          <div className="flex-1 overflow-y-auto divide-y divide-buddy-surface/40">
            {isSelectingConvs && selectedConvoIds.size > 0 && (
              <div className="sticky top-0 z-10 flex items-center gap-2 bg-buddy-surface px-4 py-2 border-b border-buddy-surface/60">
                <span className="text-xs font-semibold text-buddy-text-primary">
                  {selectedConvoIds.size} selected
                </span>
                <div className="flex-1" />
                <button
                  onClick={() => bulkUpdateConvoPreferences(Array.from(selectedConvoIds), { is_pinned: true })}
                  className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface/70 text-buddy-text-secondary"
                  title="Pin selected"
                >Pin</button>
                <button
                  onClick={() => bulkUpdateConvoPreferences(Array.from(selectedConvoIds), { is_pinned: false })}
                  className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface/70 text-buddy-text-secondary"
                  title="Unpin selected"
                >Unpin</button>
                <button
                  onClick={() => bulkUpdateConvoPreferences(Array.from(selectedConvoIds), { is_muted: true })}
                  className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface/70 text-buddy-text-secondary"
                  title="Mute selected"
                >Mute</button>
                <button
                  onClick={() => bulkUpdateConvoPreferences(Array.from(selectedConvoIds), { is_archived: true })}
                  className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface/70 text-buddy-text-secondary"
                  title="Archive selected"
                >Archive</button>
                <button
                  onClick={exitConvoSelection}
                  className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface/70 text-buddy-text-secondary"
                >Cancel</button>
              </div>
            )}
            {filteredConvos.map((convo) => {
              const identity = getConversationIdentity(convo, profile?.user_id, profile?.username);
              const name = identity.name;
              const avatarUrl = identity.avatarUrl;
              const isActive = activeConvo?.id === convo.id;
              const isSelected = selectedConvoIds.has(convo.id);

              return (
                <div key={convo.id} className="flex items-center w-full">
                  {isSelectingConvs && (
                    <input
                      type="checkbox"
                      checked={isSelected}
                      onChange={() => toggleConvoSelected(convo.id)}
                      className="ml-4 mr-1 accent-buddy-green"
                      aria-label={`Select ${name}`}
                    />
                  )}
                  <button
                    key={convo.id}
                    onClick={() => isSelectingConvs ? toggleConvoSelected(convo.id) : openConversation(convo)}
                    onContextMenu={(e) => { e.preventDefault(); if (!isSelectingConvs) enterConvoSelection(convo.id); }}
                    className={`flex-1 flex items-center gap-3 px-4 py-3.5 hover:bg-buddy-surface/50 transition-colors text-left ${isActive ? 'bg-buddy-surface/60' : ''} ${isSelected ? 'bg-buddy-primary/10' : ''}`}
                  >
                  <div className="relative shrink-0">
                    <Avatar src={avatarUrl} alt={name} size="md" verificationStatus={identity.verificationStatus} />
                    {!identity.isGroup && identity.partner?.user_id && presence[identity.partner.user_id]?.online && (
                      <span className="absolute bottom-0 right-0 w-2.5 h-2.5 bg-buddy-green rounded-full border-2 border-buddy-black" />
                    )}
                    {convo.unread_count > 0 && (
                      <span className="absolute -top-1 -right-1 w-5 h-5 bg-buddy-green text-[#04241A] text-[10px] font-extrabold rounded-full flex items-center justify-center border-2 border-buddy-black">
                        {convo.unread_count > 9 ? '9+' : convo.unread_count}
                      </span>
                    )}
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center justify-between mb-0.5">
                      <span className="font-semibold text-sm truncate text-buddy-text-primary">
                        {name}
                      </span>
                      <span className="text-[10px] text-buddy-text-secondary shrink-0 ml-1">
                        {convo.last_message_at
                          ? new Date(convo.last_message_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
                          : ''}
                      </span>
                    </div>
                    <p className={`text-xs truncate ${convo.unread_count > 0 ? 'text-buddy-text-primary/80 font-medium' : 'text-buddy-text-secondary'}`}>
                      {convo.last_message
                        ? `${convo.last_message.sender_name === profile?.display_name ? 'You: ' : ''}${convo.last_message.message_type !== 'text' ? `[${convo.last_message.message_type}] ` : ''}${convo.last_message.body || '📎 Attachment'}`
                        : 'Start the conversation'}
                    </p>
                  </div>
                </button>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Conversation list toggle */}
      <button
        onClick={() => setConversationListCollapsed((prev) => !prev)}
        className="hidden md:flex items-center justify-center w-6 bg-buddy-surface hover:bg-buddy-surface-raised border-r border-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary transition-colors shrink-0 cursor-pointer"
        title={conversationListCollapsed ? 'Show conversation list' : 'Hide conversation list'}
      >
        {conversationListCollapsed ? <ChevronRight size={14} /> : <ChevronLeft size={14} />}
      </button>

      {/* Chat Area */}
      {!activeConvo ? (
        <div className="hidden md:flex flex-1 flex-col items-center justify-center gap-4 text-buddy-text-secondary">
          <div className="w-20 h-20 rounded-full bg-buddy-surface flex items-center justify-center">
            <Mic size={32} className="text-buddy-green/60" />
          </div>
          <p className="text-lg font-semibold">Select a conversation</p>
          <p className="text-sm opacity-60">Choose someone to chat with</p>
        </div>
      ) : (
        <div className="flex-1 flex flex-col overflow-hidden relative">

          {/* Header */}
          <div className="flex items-center gap-3 p-3.5 border-b border-buddy-surface bg-buddy-black/90 backdrop-blur-md sticky top-0 z-20 shrink-0">
            {isTablet && conversationListCollapsed && (
              <button
                onClick={() => setConversationListCollapsed(false)}
                className="p-1.5 -ml-1 rounded-xl hover:bg-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary transition-colors lg:hidden"
                title="Show conversations"
              >
                <Menu size={20} />
              </button>
            )}
            <button
              onClick={closeConversation}
              className="p-1.5 rounded-xl hover:bg-buddy-surface text-buddy-text-secondary transition-colors md:hidden"
            >
              <ArrowLeft size={20} />
            </button>
            <div className="relative">
              <Avatar
                src={activeIdentity?.avatarUrl ?? ''}
                alt={activeIdentity?.name ?? 'Conversation'}
                size="md"
                verificationStatus={activeIdentity?.verificationStatus || ''}
                className={other?.username ? 'cursor-pointer' : ''}
                onClick={() => { if (other?.username) navigate(`/${other.username}`); }}
              />
              {presenceInfo?.online && (
                <span className="absolute bottom-0 right-0 w-3 h-3 bg-buddy-green rounded-full border-2 border-buddy-black" />
              )}
            </div>
            <div className="flex-1 min-w-0">
              <h3 className="font-heading font-bold text-sm truncate leading-tight">
                {activeIdentity?.name}
              </h3>
              <p className="text-[11px] truncate leading-tight mt-0.5">
                {typingNames.length > 0 ? (
                  <span className="text-buddy-green font-medium animate-pulse">typing…</span>
                ) : activeIdentity?.isGroup ? (
                  <span className="text-buddy-text-secondary">{activeConvo?.participants_data.length ?? 0} members</span>
                ) : presenceInfo?.online ? (
                  <span className="text-buddy-green">Online</span>
                ) : presenceInfo?.last_seen ? (
                  <span className="text-buddy-text-secondary">{formatLastSeen(presenceInfo.last_seen)}</span>
                ) : (
                  <span className="text-buddy-text-secondary">@{other?.username}</span>
                )}
              </p>
            </div>
            <div className="flex gap-1 shrink-0">
              {isDiscovery && activeConvo.promotion_status === 'accepted' && (
                <span className="self-center inline-flex items-center gap-1 rounded-full bg-buddy-green/15 px-2.5 py-1 text-[11px] font-semibold text-buddy-green">
                  <UserCheck size={12} /> Now buddies
                </span>
              )}
              {isDiscovery && activeConvo.promotion_status !== 'accepted' && activeConvo.promotable && (
                activeConvo.promotion_status === 'pending' ? (
                  <span className="self-center rounded-full bg-buddy-surface px-2.5 py-1 text-[11px] font-medium text-buddy-text-secondary">
                    Buddy request pending
                  </span>
                ) : (
                  <button
                    onClick={() => void promoteConversation()}
                    disabled={promoteBusy}
                    className="self-center inline-flex items-center gap-1.5 rounded-full bg-buddy-green px-3 py-1.5 text-[11px] font-bold text-[#04241A] transition-colors hover:bg-buddy-green-deep disabled:opacity-50"
                  >
                    {promoteBusy ? 'Sending…' : 'Promote to main chat'}
                  </button>
                )
              )}
              {canRespondToPromotion && (
                <>
                  <button
                    onClick={() => void respondToPromotion(false)}
                    disabled={respondBusy}
                    className="self-center rounded-full bg-buddy-surface px-3 py-1.5 text-[11px] font-bold text-buddy-text-primary transition-colors hover:bg-buddy-surface-raised disabled:opacity-50"
                  >
                    Decline
                  </button>
                  <button
                    onClick={() => setShowAcceptConfirm(true)}
                    disabled={respondBusy}
                    className="self-center rounded-full bg-buddy-green px-3 py-1.5 text-[11px] font-bold text-[#04241A] transition-colors hover:bg-buddy-green-deep disabled:opacity-50"
                  >
                    {respondBusy ? 'Working…' : 'Accept'}
                  </button>
                </>
              )}
              <div className="relative">
                <button
                  onClick={() => setShowConvoMenu((v) => !v)}
                  className="p-2 rounded-xl hover:bg-buddy-surface text-buddy-text-secondary hover:text-buddy-green transition-colors"
                  title="Conversation options"
                  aria-label="Conversation options"
                >
                  <MoreVertical size={18} />
                </button>
                {showConvoMenu && (
                  <div className="absolute right-0 top-full z-40 mt-1 w-56 rounded-xl border border-buddy-border bg-buddy-surface p-1 shadow-xl">
                    <button
                      disabled={convoPrefBusy}
                      onClick={() => void updateConversationPreference(
                        { is_pinned: !activeConvo?.is_pinned },
                        activeConvo?.is_pinned ? 'Conversation unpinned.' : 'Conversation pinned.',
                      )}
                      className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-xs text-buddy-text-primary hover:bg-buddy-surface-raised disabled:opacity-50"
                    >
                      <Check size={14} /> {activeConvo?.is_pinned ? 'Unpin conversation' : 'Pin conversation'}
                    </button>
                    <button
                      disabled={convoPrefBusy}
                      onClick={() => void updateConversationPreference(
                        { is_muted: !activeConvo?.is_muted },
                        activeConvo?.is_muted ? 'Conversation unmuted.' : 'Conversation muted.',
                      )}
                      className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-xs text-buddy-text-primary hover:bg-buddy-surface-raised disabled:opacity-50"
                    >
                      <BellOff size={14} /> {activeConvo?.is_muted ? 'Unmute conversation' : 'Mute conversation'}
                    </button>
                    <button
                      disabled={convoPrefBusy}
                      onClick={() => void updateConversationPreference(
                        { is_archived: true }, 'Conversation archived.',
                      )}
                      className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-xs text-buddy-text-primary hover:bg-buddy-surface-raised disabled:opacity-50"
                    >
                      <Archive size={14} /> Archive conversation
                    </button>
                    {activeConvo?.is_group && (
                      <button
                        disabled={convoPrefBusy}
                        onClick={() => {
                          setShowConvoMenu(false);
                          setRenaming(true);
                        }}
                        className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-xs text-buddy-text-primary hover:bg-buddy-surface-raised disabled:opacity-50"
                      >
                        <Pencil size={14} /> Rename group
                      </button>
                    )}
                    {other?.username && (
                      <>
                        <button
                          onClick={() => {
                            setShowConvoMenu(false);
                            void profilesApi.block(other.username).then(() => {
                              toast('success', `@${other.username} blocked.`);
                              navigate(basePath);
                            }).catch(() => toast('error', 'Could not block this user.'));
                          }}
                          className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-xs text-buddy-text-primary hover:bg-buddy-surface-raised"
                        >
                          <Ban size={14} /> Block @{other.username}
                        </button>
                        <button
                          onClick={() => {
                            setShowConvoMenu(false);
                            void moderationApi.createReport({
                              target_user: other.username,
                              reason: 'other',
                              description: 'Reported from a conversation in BuddyUp Fit.',
                            }).then(() => toast('success', 'Report submitted. Thank you.'))
                              .catch(() => toast('error', 'Could not submit the report.'));
                          }}
                          className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-xs text-buddy-text-primary hover:bg-buddy-surface-raised"
                        >
                          <Flag size={14} /> Report conversation
                        </button>
                      </>
                    )}
                  </div>
                )}
              </div>
              <button
                onClick={() => setShowThemePicker(true)}
                className="p-2 rounded-xl hover:bg-buddy-surface text-buddy-text-secondary hover:text-buddy-green transition-colors"
                title="Chat theme"
              >
                <Palette size={18} />
              </button>
              <button
                onClick={() => startCall('audio')}
                disabled={callState !== 'idle'}
                className="p-2 rounded-xl hover:bg-buddy-surface text-buddy-text-secondary disabled:opacity-40 transition-colors"
                title="Voice call"
              >
                <Phone size={18} />
              </button>
              <button
                onClick={() => startCall('video')}
                disabled={callState !== 'idle'}
                className="p-2 rounded-xl hover:bg-buddy-surface text-buddy-text-secondary disabled:opacity-40 transition-colors"
                title="Video call"
              >
                <Video size={18} />
              </button>
              {joinableSession && callState === 'idle' && (
                <button
                  onClick={() => startCall(joinableSession.call_type)}
                  className="flex items-center gap-1.5 rounded-full bg-buddy-green px-3 py-1.5 text-[11px] font-bold text-[#04241A] hover:bg-buddy-green-deep transition-colors"
                  title="A call is live in this conversation"
                >
                  <Phone size={12} /> Join call
                </button>
              )}
            </div>
          </div>

          {/* Attachment filter chips */}
          <div className="flex gap-2 overflow-x-auto px-4 py-2 shrink-0 scrollbar-none">
            {[
              { label: 'All', value: '' },
              { label: 'Photos', value: 'photo' },
              { label: 'Videos', value: 'video' },
              { label: 'Audio', value: 'audio' },
              { label: 'Documents', value: 'document' },
              { label: 'Links', value: 'link' },
              { label: 'Polls', value: 'poll' },
              { label: 'Locations', value: 'location' },
              { label: 'Events', value: 'event' },
              { label: 'Select', value: '__select' },
            ].map((chip) => (
              <button
                key={chip.value}
                onClick={async () => {
                  if (chip.value === '__select') {
                    setSelectedMsgIds(new Set());
                    setIsSelectingMsgs(true);
                    return;
                  }
                  setAttachmentFilter(chip.value);
                  if (activeConvo) {
                    try {
                      const res = await messagingApi.getMessages(activeConvo.id, undefined, chip.value || undefined);
                      void decryptList(res.data ?? []).then(setMessages);
                    } catch {}
                  }
                }}
                className={`shrink-0 px-4 py-1.5 rounded-full text-xs font-medium transition-colors whitespace-nowrap ${
                  attachmentFilter === chip.value
                    ? 'bg-buddy-green text-[#04241A]'
                    : 'bg-buddy-surface text-buddy-text-secondary hover:bg-buddy-surface-raised'
                }`}
              >
                {chip.label}
              </button>
            ))}
          </div>

          {/* Messages */}
          {isSelectingMsgs && (
            <div className="sticky top-0 z-20 flex items-center gap-2 bg-buddy-surface/95 backdrop-blur px-4 py-2 border-b border-buddy-surface/60 shrink-0">
              <span className="text-xs font-semibold text-buddy-text-primary">
                {selectedMsgIds.size} selected
              </span>
              <div className="flex-1" />
              <button
                onClick={() => bulkDeleteMessages(false)}
                className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface-raised text-buddy-text-secondary"
                title="Delete for me"
              >Delete me</button>
              <button
                onClick={() => bulkDeleteMessages(true)}
                className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface-raised text-buddy-text-secondary"
                title="Delete for everyone"
              >Delete all</button>
              <button
                onClick={() => setBulkForwardOpen(true)}
                className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface-raised text-buddy-text-secondary"
                title="Forward selected"
              >Forward</button>
              <button
                onClick={exitMsgSelection}
                className="px-2 py-1 text-xs rounded-lg hover:bg-buddy-surface-raised text-buddy-text-secondary"
              >Cancel</button>
            </div>
          )}
          <div
            className="flex-1 overflow-y-auto px-4 py-4 space-y-1"
            style={{ backgroundColor: effectiveBg || undefined }}
            onClick={() => { setShowOptionsId(null); setShowEmojiPickerId(null); }}
          >
            {messagesLoading ? (
              <div className="py-4 space-y-1 animate-pulse">
                {Array.from({ length: 6 }).map((_, i) => {
                  const mine = i % 3 === 0;
                  const w = 140 + (i * 37) % 160;
                  return (
                    <div key={i} className={`flex ${mine ? 'justify-end' : 'justify-start'} px-4 py-1`}>
                      <div className={`rounded-2xl p-4 ${mine ? 'rounded-br-sm' : 'rounded-bl-sm'} bg-buddy-surface/50`}
                        style={{ width: `${w}px` }}>
                        <div className="h-3 w-3/4 bg-buddy-surface rounded-full mb-2" />
                        <div className="h-3 w-1/2 bg-buddy-surface rounded-full" />
                      </div>
                    </div>
                  );
                })}
              </div>
            ) : messages.length === 0 && (
              <div className="flex flex-col items-center justify-center py-24 gap-4">
                <Avatar src={activeIdentity?.avatarUrl ?? ''} alt={activeIdentity?.name ?? 'User'} size="xl" className="ring-2 ring-buddy-surface" verificationStatus={activeIdentity?.verificationStatus} />
                <div className="text-center">
                  <p className="font-semibold text-buddy-text-primary">{activeIdentity?.name}</p>
                  <p className="text-sm text-buddy-text-secondary mt-1">Say hi to start the conversation! 👋</p>
                </div>
              </div>
            )}

            {messages
              .filter((m) => !(m.deleted_for ?? []).includes(profile?.user_id as string))
              .map((msg, idx, arr) => {
                const isMine = msg.sender_id === profile?.user_id;
                const isTemp = msg.id.startsWith('temp_');
                const prevMsg = idx > 0 ? arr[idx - 1] : null;
                const isGroup = activeConvo.is_group;
                const isSeq = prevMsg?.sender_id === msg.sender_id;
                const isPoll = msg.metadata?.poll != null;
                const isLocation = msg.message_type === 'location';
                const isEvent = msg.message_type === 'event';
                const isCallLog = isEvent && !!(msg.metadata as { call?: unknown })?.call;
                const callMeta = (msg.metadata as { call?: { call_type?: string; status?: string; duration_seconds?: number } })?.call;

                return (
                  <div
                    key={msg.id}
                    className={`flex ${isMine ? 'justify-end' : 'justify-start'} group relative animate-in fade-in duration-200 ${isTemp ? 'opacity-70' : ''} ${isSeq ? 'mt-0.5' : 'mt-3'} ${isSelectingMsgs && selectedMsgIds.has(msg.id) ? 'bg-buddy-primary/10' : ''}`}
                    onDoubleClick={() => setShowEmojiPickerId(showEmojiPickerId === msg.id ? null : msg.id)}
                    onClick={() => { if (isSelectingMsgs) toggleMsgSelected(msg.id); }}
                    onContextMenu={(e) => { e.preventDefault(); if (!isSelectingMsgs) enterMsgSelection(msg.id); }}
                  >
                    {isSelectingMsgs && (
                      <input
                        type="checkbox"
                        checked={selectedMsgIds.has(msg.id)}
                        onChange={() => toggleMsgSelected(msg.id)}
                        className="self-center mr-2 accent-buddy-green"
                        aria-label={`Select message ${msg.id}`}
                      />
                    )}
                    {/* Avatar for other person (non-sequential) — opens their profile */}
                    {!isMine && !isSeq && (
                      <Avatar
                        src={msg.sender_data?.avatar_url}
                        alt={msg.sender_data?.display_name ?? ''}
                        size="xs"
                        className="self-end mr-2 mb-1 shrink-0 cursor-pointer"
                        verificationStatus={msg.sender_data?.verification_status}
                        onClick={() => {
                          const username = msg.sender_data?.username;
                          if (username) navigate(`/${username}`);
                        }}
                      />
                    )}
                    {!isMine && isSeq && <div className="w-8 mr-2 shrink-0" />}

                    <div className={`max-w-[78%] flex flex-col ${isMine ? 'items-end' : 'items-start'}`}>
                      {/* Group sender name */}
                      {!isMine && isGroup && !isSeq && (
                        <button
                          type="button"
                          onClick={() => {
                            const username = msg.sender_data?.username;
                            if (username) navigate(`/${username}`);
                          }}
                          className="text-[11px] text-buddy-green ml-2 mb-1 font-semibold hover:underline"
                        >
                          {msg.sender_data?.display_name}
                        </button>
                      )}

                      {/* Reply context */}
                      {msg.reply_data && (
                        <div className={`mb-2 max-w-[85%] rounded-tl-[10px] rounded-tr-[10px] rounded-br-[10px] rounded-bl-[3px] border-l-[3px] px-2.5 py-2 ${
                          isMine ? 'bg-buddy-black/10 border-buddy-black/30 text-buddy-black' : 'bg-buddy-surface-raised border-buddy-green/40 text-buddy-text-secondary'
                        }`}>
                          <div className="flex items-center gap-1.5 min-w-0">
                            <CornerUpLeft size={12} className={isMine ? 'text-buddy-black/80 shrink-0' : 'text-buddy-green shrink-0'} />
                            <span className={`block truncate text-[11px] font-bold leading-tight ${isMine ? 'text-buddy-black' : 'text-buddy-green'}`}>
                              {msg.reply_data.sender_name === profile?.display_name ? 'You' : msg.reply_data.sender_name}
                            </span>
                          </div>
                          <span className={`mt-[3px] block text-[12px] leading-snug line-clamp-2 whitespace-pre-wrap break-words ${isMine ? 'text-buddy-black/80' : 'text-buddy-text-secondary'}`}>
                            {msg.reply_data.body || '📎 Attachment'}
                          </span>
                        </div>
                      )}

                      {/* Bubble */}
                      <div className="flex items-end gap-1.5 relative">
                        {/* My message options (left of bubble) */}
                        {isMine && !isTemp && (
                          <div className="flex flex-col gap-0.5 opacity-0 group-hover:opacity-100 transition-opacity">
                            <button
                              onClick={(e) => { e.stopPropagation(); setForwardModalConvId(msg.id); setShowForwardModal(true); }}
                              className="p-1 text-buddy-text-secondary hover:text-buddy-green rounded-full"
                              title="Forward"
                            >
                              <Forward size={13} />
                            </button>
                            <button
                              onClick={(e) => { e.stopPropagation(); setShowOptionsId(showOptionsId === msg.id ? null : msg.id); }}
                              className="p-1 text-buddy-text-secondary hover:text-buddy-text-primary rounded-full"
                            >
                              <MoreVertical size={13} />
                            </button>
                          </div>
                        )}

                        <div className={`rounded-[18px] overflow-hidden text-sm ${
                          isMine
                            ? `${effectiveSenderColor ? 'text-[#04241A]' : 'bg-gradient-to-br from-buddy-green to-buddy-green-deep text-[#04241A]'} rounded-br-[5px]`
                            : `${effectiveReceiverColor ? 'text-buddy-text-primary' : 'bg-buddy-surface-raised text-buddy-text-primary'} rounded-bl-[5px]`
                        }`} style={{
                          backgroundColor: isMine
                            ? (effectiveSenderColor || undefined)
                            : (effectiveReceiverColor || undefined),
                          maxWidth: '100%',
                        }}>

                          {/* Location */}
                          {isLocation && (
                            <LocationCard
                              lat={Number(msg.metadata?.lat)}
                              lng={Number(msg.metadata?.lng)}
                              label={msg.body || `${Number(msg.metadata?.lat).toFixed(4)}, ${Number(msg.metadata?.lng).toFixed(4)}`}
                              isMine={isMine}
                            />
                          )}

                          {/* Poll */}
                          {isPoll && !isLocation && (
                            <PollCard msg={msg} isMine={isMine} />
                          )}

                          {/* Call log — tap for a call-back */}
                          {isCallLog && (
                            <button
                              onClick={() => setCallAgainFor({ name: isMine ? 'them' : (msg.sender_data?.display_name ?? 'them') })}
                              className="flex items-center gap-2.5 px-4 py-2.5 text-left"
                              title="Call back"
                            >
                              <span className="w-9 h-9 rounded-full bg-black/10 flex items-center justify-center shrink-0">
                                {callMeta?.call_type === 'video' ? <Video size={16} /> : <Phone size={16} />}
                              </span>
                              <span className="min-w-0">
                                <span className="block text-[13px] font-semibold leading-tight">{msg.body}</span>
                                <span className="block text-[10px] opacity-70 mt-0.5">
                                  {new Date(msg.created_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })} · tap to call back
                                </span>
                              </span>
                            </button>
                          )}

                          {/* Event */}
                          {isEvent && !isLocation && !!msg.metadata?.event && (
                            <div className="p-3 w-64">
                              <div className="flex items-center gap-1.5 mb-2">
                                <Calendar size={13} className={isMine ? 'text-[#04241A]/60' : 'text-buddy-text-secondary'} />
                                <span className={`text-[10px] font-semibold ${isMine ? 'text-buddy-black/60' : 'text-buddy-text-secondary'}`}>EVENT</span>
                              </div>
                              {(() => {
                                const ev = msg.metadata.event as { eventId: string; title: string; description: string; startTime: string; endTime: string; location: string; eventType: string };
                                const startDate = new Date(ev.startTime);
                                const dateStr = startDate.toLocaleDateString([], { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric' });
                                const timeStr = startDate.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
                                const googleCalUrl = `https://www.google.com/calendar/render?action=TEMPLATE&text=${encodeURIComponent(ev.title)}&dates=${startDate.toISOString().replace(/[-:]/g, '').split('.')[0]}Z/${new Date(ev.endTime).toISOString().replace(/[-:]/g, '').split('.')[0]}Z&details=${encodeURIComponent(ev.description)}&location=${encodeURIComponent(ev.location)}`;
                                return (
                                  <>
                                    <p className="font-semibold text-sm mb-1">{ev.title}</p>
                                    <div className="flex items-center gap-1.5 text-xs opacity-80 mb-0.5">
                                      <Calendar size={11} />
                                      <span>{dateStr}</span>
                                    </div>
                                    <div className="flex items-center gap-1.5 text-xs opacity-80 mb-0.5">
                                      <Clock size={11} />
                                      <span>{timeStr}</span>
                                    </div>
                                    <div className="flex items-center gap-1.5 text-xs opacity-80 mb-1">
                                      <MapPin size={11} />
                                      <span className="truncate">{ev.location}</span>
                                    </div>
                                    <a
                                      href={googleCalUrl}
                                      target="_blank"
                                      rel="noreferrer"
                                      className={`inline-flex items-center gap-1 text-[11px] font-medium mt-1 ${
                                        isMine ? 'text-[#04241A]/70' : 'text-buddy-green'
                                      } hover:underline`}
                                      onClick={(e) => e.stopPropagation()}
                                    >
                                      <Calendar size={11} />
                                      Add to Calendar
                                    </a>
                                  </>
                                );
                              })()}
                            </div>
                          )}

                          {/* Media */}
                          {!isLocation && !isPoll && !isEvent && (msg.view_once && msg.view_once_opened_at ? (
                              <div data-testid="view-once-tombstone" className="flex items-center gap-2.5 px-3.5 py-3">
                                <EyeOff size={17} className="opacity-60 shrink-0" />
                                <div>
                                  <p className="text-xs font-semibold text-buddy-text-primary">Opened</p>
                                  <p className="text-[10px] opacity-60">View-once · media no longer available</p>
                                </div>
                              </div>
                            ) : msg.view_once && !isMine ? (
                              <button onClick={() => openViewOnce(msg)} className="flex items-center gap-2.5 px-3.5 py-3 hover:bg-buddy-surface/60 transition-colors text-left">
                                <span className="w-9 h-9 rounded-full bg-buddy-green/15 flex items-center justify-center shrink-0">
                                  <Eye size={18} className="text-buddy-green" />
                                </span>
                                <span className="min-w-0">
                                  <span className="block text-xs font-semibold text-buddy-text-primary">View once</span>
                                  <span className="block text-[10px] text-buddy-text-secondary">Tap to view</span>
                                </span>
                                <span className="text-[9px] font-bold bg-buddy-green text-[#04241A] rounded-full w-5 h-5 flex items-center justify-center shrink-0">1×</span>
                              </button>
                            ) : msg.media_url && (
                            <div className="max-w-full">
                              {msg.message_type === 'photo' ? (
                                <div className="relative group/media">
                                  <div className={`bg-buddy-surface/60 animate-pulse min-h-[160px] ${loadedImages.has(msg.id) ? 'hidden' : ''}`} />
                                  <img
                                    src={msg.media_url}
                                    alt="Photo"
                                    loading="lazy"
                                    className={`max-w-xs w-full object-cover cursor-zoom-in transition-opacity duration-300 hover:scale-[1.02] ${loadedImages.has(msg.id) ? 'opacity-100' : 'opacity-0 absolute inset-0'}`}
                                    style={{ borderRadius: msg.body ? '0' : undefined }}
                                    onClick={() => setLightboxUrl(msg.media_url)}
                                    onLoad={() => setLoadedImages((prev) => new Set(prev).add(msg.id))}
                                    onError={(e) => {
                                      setLoadedImages((prev) => new Set(prev).add(msg.id));
                                      const el = e.currentTarget;
                                      if (el.dataset.fallback !== 'true') {
                                        el.dataset.fallback = 'true';
                                        apiClient.get(msg.media_url, { responseType: 'blob' }).then(r => {
                                          el.src = URL.createObjectURL(new Blob([r.data], { type: String(r.headers['content-type'] || 'image/jpeg') }));
                                          el.classList.add('opacity-100');
                                        }).catch(() => {});
                                      }
                                    }}
                                  />
                                  <button
                                    onClick={(e) => { e.stopPropagation(); setLightboxUrl(msg.media_url); }}
                                    className="absolute top-2 right-2 p-1.5 bg-black/50 hover:bg-black/70 rounded-full opacity-0 group-hover/media:opacity-100 transition-opacity text-white backdrop-blur-sm"
                                    title="View"
                                  >
                                    <Download size={14} />
                                  </button>
                                  {msg.view_once && isMine && (
                                    <span className="absolute bottom-2 left-2 flex items-center gap-0.5 text-[9px] font-bold bg-buddy-black/60 text-buddy-green rounded-full px-1.5 py-0.5"><Eye size={9} /> 1× · {msg.view_once_opened_at ? 'Opened' : 'Not opened'}</span>
                                  )}
                                </div>
                              ) : msg.message_type === 'video' ? (
                                <div className="relative group/media overflow-hidden rounded-[18px]">
                                  <video
                                    src={msg.media_url}
                                    controls
                                    playsInline
                                    preload="metadata"
                                    className="max-w-xs w-full bg-black/10 object-cover rounded-[18px]"
                                    style={{ maxHeight: 300, display: 'block' }}
                                    onError={(e) => {
                                      const el = e.currentTarget;
                                      if (el.dataset.fallback !== 'true') {
                                        el.dataset.fallback = 'true';
                                        apiClient.get(msg.media_url, { responseType: 'blob' }).then(r => {
                                          el.src = URL.createObjectURL(new Blob([r.data], { type: String(r.headers['content-type'] || 'video/mp4') }));
                                        }).catch(() => {});
                                      }
                                    }}
                                  />
                                  <button
                                    onClick={(e) => { e.stopPropagation(); window.open(msg.media_url, '_blank', 'noopener,noreferrer'); }}
                                    className="absolute top-2 right-2 p-1.5 bg-black/60 hover:bg-black/80 rounded-full opacity-0 group-hover/media:opacity-100 transition-opacity text-white backdrop-blur-sm shadow-sm"
                                    title="Download"
                                  >
                                    <Download size={14} />
                                  </button>
                                  {msg.view_once && isMine && (
                                    <span className="absolute bottom-2 left-2 flex items-center gap-0.5 text-[9px] font-bold bg-buddy-black/60 text-buddy-green rounded-full px-1.5 py-0.5"><Eye size={9} /> 1× · {msg.view_once_opened_at ? 'Opened' : 'Not opened'}</span>
                                  )}
                                </div>
                              ) : msg.message_type === 'voice' ? (
                                <div className="px-3 pt-3 pb-3 w-64">
                                  <div className={`flex items-center gap-2 mb-2 ${isMine ? 'text-buddy-black/70' : 'text-buddy-text-secondary'}`}>
                                    <Mic size={12} />
                                    <span className="text-[10px] font-semibold tracking-wide">VOICE NOTE</span>
                                    {msg.view_once && isMine && (
                                      <span className="flex items-center gap-0.5 text-[9px] font-bold text-buddy-green"><Eye size={9} /> 1× · {msg.view_once_opened_at ? 'Opened' : 'Not opened'}</span>
                                    )}
                                    {msg.metadata?.duration_ms ? (
                                      <span className="text-[10px] ml-auto opacity-60">{Math.round((msg.metadata.duration_ms as number) / 1000)}s</span>
                                    ) : null}
                                    <button
                                      onClick={(e) => { e.stopPropagation(); window.open(msg.media_url, '_blank', 'noopener,noreferrer'); }}
                                      className="p-1 hover:text-buddy-green transition-colors ml-auto"
                                      title="Download"
                                    >
                                      <Download size={12} />
                                    </button>
                                  </div>
                                  <CustomAudioPlayer src={msg.media_url} isMine={isMine} />
                                </div>
                              ) : (
                                <div className="flex items-center gap-3 px-3 py-3 w-64">
                                  <div className={`p-2.5 rounded-xl shrink-0 flex items-center justify-center ${isMine ? 'bg-buddy-black/10 text-[#04241A]' : 'bg-buddy-surface-raised text-buddy-green'}`}>
                                    <FileText size={20} strokeWidth={2.5} />
                                  </div>
                                  <div className="flex-1 min-w-0 flex flex-col justify-center">
                                    <p className="truncate text-sm font-semibold">{msg.file_name || 'Document'}</p>
                                    <button 
                                      onClick={async (e) => {
                                        e.stopPropagation();
                                        try {
                                          const response = await apiClient.get(msg.media_url!, { responseType: 'blob' });
                                          const blob = new Blob([response.data], { type: String(response.headers['content-type'] || 'application/octet-stream') });
                                          const blobUrl = URL.createObjectURL(blob);
                                          setPreviewFileUrl({ url: msg.media_url!, name: msg.file_name || 'Document', mime: msg.media_mime || 'application/octet-stream', blobUrl });
                                        } catch {
                                          window.open(msg.media_url!, '_blank', 'noopener,noreferrer');
                                        }
                                      }}
                                      className="text-left text-[11px] font-medium opacity-70 hover:opacity-100 transition-opacity underline-offset-2 hover:underline mt-0.5"
                                    >
                                      Tap to view
                                    </button>
                                  </div>
                                  <button
                                    onClick={async (e) => {
                                      e.stopPropagation();
                                      try {
                                        const r = await apiClient.get(msg.media_url!, { responseType: 'blob' });
                                        const url = URL.createObjectURL(new Blob([r.data], { type: String(r.headers['content-type'] || 'application/octet-stream') }));
                                        const a = document.createElement('a'); a.href = url; a.download = msg.file_name || 'file'; a.click();
                                        URL.revokeObjectURL(url);
                                      } catch {
                                        window.open(msg.media_url!, '_blank', 'noopener,noreferrer');
                                      }
                                    }}
                                    className={`p-2 rounded-full transition-colors shrink-0 ${isMine ? 'hover:bg-buddy-black/10 text-buddy-black' : 'hover:bg-buddy-text-primary/10 text-buddy-text-secondary hover:text-buddy-text-primary'}`}
                                    title="Download"
                                  >
                                    <Download size={16} />
                                  </button>
                                </div>
                              )}
                            </div>
                          ))}

                          {/* Text body */}
                          {!isLocation && !isPoll && msg.body && (
                            <p className="px-3 py-2.5 whitespace-pre-wrap break-words leading-[1.45]"><RichText text={msg.body} /></p>
                          )}

                          {/* Link preview */}
                          {!isLocation && msg.message_type === 'text' && msg.body && (() => {
                            const urlMatch = msg.body.match(/https?:\/\/[^\s]+/);
                            const previewUrl = urlMatch?.[0];
                            const preview = previewUrl ? linkPreviews[previewUrl] : null;
                            return preview ? (
                              <a
                                href={preview.url}
                                target="_blank"
                                rel="noreferrer"
                                className={`block mx-3 mb-2 rounded-xl overflow-hidden border ${isMine ? 'border-buddy-black/20' : 'border-buddy-surface-raised'} hover:opacity-90 transition-opacity`}
                              >
                                {preview.image && (
                                  <img src={preview.image} alt="" className="w-full h-28 object-cover" />
                                )}
                                <div className="p-2.5">
                                  <p className="text-xs font-semibold truncate">{preview.title}</p>
                                  <p className="text-[10px] opacity-60 truncate">{preview.domain}</p>
                                  {preview.description && (
                                    <p className="text-[10px] opacity-70 mt-1 line-clamp-2">{preview.description}</p>
                                  )}
                                </div>
                              </a>
                            ) : null;
                          })()}

                          {/* Timestamp + read receipt */}
                          <div className={`flex items-center justify-end gap-1 px-2.5 pb-1.5 -mt-1 ${isMine ? (effectiveSenderColor ? 'text-buddy-black/50' : 'text-[#04241A]/70') : 'text-buddy-text-secondary/70'}`}>
                            <span className="text-[9px]">
                              {new Date(msg.created_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                            </span>
                            {isMine && (
                              isTemp
                                ? (msg.metadata as { queued_offline?: boolean } | undefined)?.queued_offline
                                  ? <Clock size={10} className="opacity-70" aria-label="Waiting to send" />
                                  : <Check size={10} className="opacity-50" />
                                : msg.is_read
                                  ? <CheckCheck size={10} className={effectiveSenderColor ? 'text-buddy-green' : 'text-[#04241A]'} />
                                  : <Check size={10} />
                            )}
                          </div>
                        </div>

                        {/* Other message actions */}
                        {!isMine && (
                          <div className="flex flex-col gap-0.5 opacity-0 group-hover:opacity-100 transition-opacity">
                            <button
                              onClick={(e) => { e.stopPropagation(); setReplyTo(msg); inputRef.current?.focus(); }}
                              className="p-1 text-buddy-text-secondary hover:text-buddy-text-primary rounded-full text-base"
                            >↩</button>
                            <button
                              onClick={(e) => { e.stopPropagation(); setShowEmojiPickerId(msg.id); }}
                              className="p-1 text-buddy-text-secondary hover:text-buddy-green rounded-full"
                            >
                              <Smile size={13} />
                            </button>
                            <button
                              onClick={(e) => { e.stopPropagation(); setForwardModalConvId(msg.id); setShowForwardModal(true); }}
                              className="p-1 text-buddy-text-secondary hover:text-buddy-green rounded-full"
                              title="Forward"
                            >
                              <Forward size={13} />
                            </button>
                          </div>
                        )}

                        {/* Quick emoji react */}
                        {showEmojiPickerId === msg.id && (
                          <div
                            className={`absolute ${isMine ? 'right-full mr-2' : 'left-full ml-2'} top-0 z-20 bg-buddy-surface-raised border border-buddy-surface rounded-2xl px-2 py-1.5 flex gap-1 shadow-2xl`}
                            onClick={(e) => e.stopPropagation()}
                          >
                            {QUICK_EMOJIS.map((emoji) => (
                              <button
                                key={emoji}
                                onClick={() => { sendReact(msg.id, emoji); setShowEmojiPickerId(null); }}
                                className="hover:scale-125 transition-transform p-0.5"
                              ><EmojiImg emoji={emoji} size={20} /></button>
                            ))}
                          </div>
                        )}

                        {/* Context menu */}
                        {showOptionsId === msg.id && (
                          <div
                            className={`absolute ${isMine ? 'right-0' : 'left-0'} top-full mt-1 z-20 bg-buddy-surface-raised border border-buddy-surface rounded-2xl shadow-2xl p-1 w-52 text-sm`}
                            onClick={(e) => e.stopPropagation()}
                          >
                            <button onClick={() => { setReplyTo(msg); setShowOptionsId(null); inputRef.current?.focus(); }} className="w-full text-left px-3 py-2 rounded-xl hover:bg-buddy-surface text-buddy-text-primary flex items-center gap-2">
                              ↩ Reply
                            </button>
                            <button onClick={() => handleDelete(msg.id, true)} className="w-full text-left px-3 py-2 rounded-xl hover:bg-buddy-surface text-red-400 flex items-center gap-2">
                              Delete for Everyone
                            </button>
                            <button onClick={() => handleDelete(msg.id, false)} className="w-full text-left px-3 py-2 rounded-xl hover:bg-buddy-surface text-buddy-text-secondary flex items-center gap-2">
                              Delete for Me
                            </button>
                          </div>
                        )}
                      </div>

                      {/* Reactions */}
                      {(() => {
                        const displayReactions = Object.entries(msg.reactions ?? {}).filter(([emoji]) => !emoji.startsWith('poll:'));
                        if (displayReactions.length === 0) return null;
                        return (
                          <div className="flex flex-wrap gap-1 mt-1 px-1">
                            {displayReactions.map(([emoji, count]) => (
                              <button
                                key={emoji}
                                onClick={() => sendReact(msg.id, emoji)}
                                className="flex items-center gap-1 bg-buddy-surface rounded-full px-2 py-0.5 text-xs hover:bg-buddy-surface-raised transition-colors"
                              >
                                <EmojiImg emoji={emoji} size={15} /> <span className="opacity-70">{count}</span>
                              </button>
                            ))}
                          </div>
                        );
                      })()}
                    </div>
                  </div>
                );
              })}

            <div ref={messagesEndRef} />
          </div>

          {/* Fixed typing slot directly above the composer: always laid out
              at h-9 (36px, like Flutter's kTypingIndicatorHeight) so the
              composer never jumps when someone starts/stops typing. */}
          <div data-testid="typing-slot" aria-live="polite" className="h-9 shrink-0 bg-buddy-surface px-4 flex items-center gap-2">
            {typingNames.length > 0 && (
              <>
                {(() => {
                  const typerId = Object.keys(typingUsers)[0];
                  const typer = activeConvo.participants_data.find((p) => p.user_id === typerId);
                  return typer ? <Avatar src={typer.avatar_url} alt={typer.display_name} size="xs" className="shrink-0" /> : null;
                })()}
                <span className="flex-1 min-w-0 truncate text-xs text-buddy-text-primary">
                  {typingNames.length === 1 ? `${typingNames[0]} is typing` : `${typingNames.join(', ')} are typing`}
                </span>
                <span className="flex items-center gap-1 shrink-0" aria-hidden="true">
                  <span className="w-1.5 h-1.5 bg-buddy-green rounded-full animate-bounce" style={{ animationDelay: '0ms' }} />
                  <span className="w-1.5 h-1.5 bg-buddy-green rounded-full animate-bounce" style={{ animationDelay: '150ms' }} />
                  <span className="w-1.5 h-1.5 bg-buddy-green rounded-full animate-bounce" style={{ animationDelay: '300ms' }} />
                </span>
              </>
            )}
          </div>

          {/* Input Area */}
          <div
            className={`border-t border-buddy-surface px-3 py-3 shrink-0 relative transition-colors ${isDragOver ? 'bg-buddy-green/10 border-buddy-green' : 'bg-buddy-black'}`}
            onDragOver={(e) => { e.preventDefault(); setIsDragOver(true); }}
            onDragLeave={(e) => { if (e.currentTarget.contains(e.relatedTarget as Node)) return; setIsDragOver(false); }}
            onDrop={(e) => { e.preventDefault(); setIsDragOver(false); const f = e.dataTransfer.files[0]; if (f) stageFile(f); }}
          >
            {/* Reply preview */}
            {replyTo && (
              <div className="flex items-center justify-between bg-buddy-surface rounded-xl px-3 py-1.5 mb-1.5 border-l-4 border-buddy-green">
                <div className="min-w-0">
                  <p className="text-[11px] text-buddy-green font-semibold leading-tight">Replying to {replyTo.sender_data.display_name}</p>
                  <p className="text-xs text-buddy-text-secondary truncate mt-px">{replyTo.body || '📎 Attachment'}</p>
                </div>
                <button onClick={() => setReplyTo(null)} className="p-1 text-buddy-text-secondary hover:text-buddy-text-primary ml-2 shrink-0">
                  <X size={14} />
                </button>
              </div>
            )}

            {/* Media preview */}
            {mediaFile && (
              <div className="flex items-center gap-3 bg-buddy-surface rounded-xl px-3 py-2 mb-2">
                {mediaPreviewUrl && mediaFile.type.startsWith('image/') ? (
                  <img src={mediaPreviewUrl} alt="Preview" className="w-12 h-12 object-cover rounded-lg" />
                ) : mediaPreviewUrl && mediaFile.type.startsWith('video/') ? (
                  <video src={mediaPreviewUrl} className="w-12 h-12 object-cover rounded-lg" />
                ) : (
                  <FileText size={24} className="text-buddy-text-secondary shrink-0" />
                )}
                <div className="flex-1 min-w-0">
                  <p className="text-xs font-medium truncate">{mediaFile.name}</p>
                  <p className="text-[10px] text-buddy-text-secondary">{(mediaFile.size / 1024 / 1024).toFixed(2)} MB</p>
                </div>
                {(mediaFile.type.startsWith('image/') || mediaFile.type.startsWith('video/') || mediaFile.type.startsWith('audio/')) && (
                  <button
                    onClick={() => setViewOnce((v) => !v)}
                    title={viewOnce ? 'View once — tap to turn off' : 'Send as view once'}
                    aria-pressed={viewOnce}
                    className={`shrink-0 flex items-center gap-1 rounded-full px-2.5 py-1.5 text-[10px] font-semibold transition-colors ${viewOnce ? 'bg-buddy-green text-[#04241A]' : 'bg-buddy-black text-buddy-text-secondary border border-buddy-surface-raised'}`}
                  >
                    <Eye size={12} /> 1×
                  </button>
                )}
                <button onClick={clearMediaFile} className="p-1 text-buddy-text-secondary hover:text-red-400 shrink-0">
                  <X size={16} />
                </button>
              </div>
            )}

            {/* Upload progress */}
            {isDragOver && (
              <div className="absolute inset-0 z-30 flex items-center justify-center bg-buddy-green/5 backdrop-blur-[1px] rounded-lg border-2 border-dashed border-buddy-green/50 pointer-events-none">
                <div className="flex flex-col items-center gap-2 text-buddy-green">
                  <FileText size={32} />
                  <span className="text-sm font-semibold">Drop file to attach</span>
                </div>
              </div>
            )}
            {uploadError && (
              <div className="mb-2 flex items-center gap-2 bg-red-500/10 border border-red-500/30 rounded-xl px-3 py-2">
                <span className="text-xs text-red-400 flex-1">{uploadError}</span>
                <button onClick={() => setUploadError(null)} className="text-red-400/70 hover:text-red-400 shrink-0"><X size={14} /></button>
              </div>
            )}
            {isUploading && uploadProgress > 0 && (
              <div className="mb-2 h-1 bg-buddy-surface rounded-full overflow-hidden">
                <div className="h-full bg-buddy-green transition-all duration-300" style={{ width: `${uploadProgress}%` }} />
              </div>
            )}

            {/* Voice recorder */}
            {showVoiceRecorder ? (
              <VoiceNoteRecorder
                viewOnce={viewOnce}
                onToggleViewOnce={() => setViewOnce((v) => !v)}
                onSend={handleVoiceNoteSend}
                onCancel={() => { setShowVoiceRecorder(false); setViewOnce(false); }}
              />
            ) : (
              <div className="flex items-center gap-2">
                {/* Attachment menu */}
                <div className="relative shrink-0">
                  <button
                    onClick={() => setShowAttachMenu((v) => !v)}
                    className="p-2.5 rounded-full bg-buddy-surface hover:bg-buddy-surface-raised text-buddy-text-secondary transition-colors"
                    title="Attach"
                    aria-label="Attach"
                  >
                    <Plus size={20} className={`transition-transform duration-200 ${showAttachMenu ? 'rotate-45 text-buddy-green' : ''}`} />
                  </button>
                  {showAttachMenu && (
                    <AttachmentMenu
                      onFile={stageFile}
                      onLocation={handleLocationShare}
                      onPoll={handlePollSend}
                      onEvent={handleEventSend}
                      onVoiceNote={() => { setShowVoiceRecorder(true); setShowAttachMenu(false); }}
                      onCameraCapture={() => setShowCamera(true)}
                      onClose={() => setShowAttachMenu(false)}
                    />
                  )}
                </div>

                {/* Text input — auto-growing, vertically centered */}
                <div className="flex-1 flex items-center bg-buddy-surface rounded-full px-4 py-1.5 relative">
                  <textarea
                    ref={inputRef}
                    rows={1}
                    value={body}
                    onChange={handleInput}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' && !e.shiftKey) {
                        e.preventDefault();
                        sendTextOrMedia();
                      }
                    }}
                    placeholder="Message..."
                    aria-label="Message"
                    className="flex-1 bg-transparent text-sm leading-6 text-buddy-text-primary placeholder:text-buddy-text-secondary/40 focus:outline-none min-w-0 resize-none overflow-y-auto max-h-32 py-1.5"
                  />
                  <div className="flex items-center gap-0.5 ml-1 shrink-0">
                    <button
                      ref={emojiToggleRef}
                      onClick={() => setShowEmojiInput((v) => !v)}
                      className="p-1.5 rounded-lg text-buddy-text-secondary hover:text-buddy-green hover:bg-buddy-surface transition-colors relative"
                      title="Emoji"
                    >
                      <Smile size={17} />
                    </button>
                    {!body.trim() && !mediaFile && (
                      <button onClick={() => setShowVoiceRecorder(true)} className="p-1.5 rounded-lg text-buddy-text-secondary hover:text-buddy-green hover:bg-buddy-surface transition-colors" title="Record voice note">
                        <Mic size={17} />
                      </button>
                    )}
                  </div>
                  {showEmojiInput && (
                    <MessageEmojiPicker
                      onPick={(emoji) => {
                        setBody((prev) => prev + emoji);
                        inputRef.current?.focus();
                      }}
                      onClose={() => setShowEmojiInput(false)}
                      anchorRef={emojiToggleRef}
                    />
                  )}
                </div>

                {/* Send */}
                <button
                  onClick={() => sendTextOrMedia()}
                  disabled={(!body.trim() && !mediaFile) || isUploading}
                  className="p-2.5 rounded-full bg-buddy-green text-[#04241A] disabled:opacity-40 hover:bg-buddy-green-deep transition-all hover:scale-105 shrink-0"
                >
                  {isUploading
                    ? <div className="w-5 h-5 border-2 border-buddy-black border-t-transparent rounded-full animate-spin" />
                    : <Send size={18} />
                  }
                </button>
              </div>
            )}
          </div>
        </div>
      )}

      {/* New Group Modal */}
      {showNewGroupModal && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center p-4 bg-buddy-black/80 backdrop-blur-sm">
          <div className="bg-buddy-surface-raised w-full max-w-md rounded-2xl p-6 shadow-2xl">
            <div className="flex justify-between items-center mb-4">
              <h2 className="text-lg font-bold font-display">New Group</h2>
              <button onClick={() => setShowNewGroupModal(false)} className="text-buddy-text-secondary hover:text-buddy-text-primary"><X size={20} /></button>
            </div>
            <div className="space-y-4">
              <div>
                <label className="block text-xs font-medium text-buddy-text-secondary mb-1">Group Name</label>
                <input
                  type="text"
                  value={newGroupName}
                  onChange={(e) => setNewGroupName(e.target.value)}
                  className="w-full bg-buddy-surface rounded-xl px-4 py-2.5 text-sm outline-none border border-transparent focus:border-buddy-green"
                  placeholder="E.g., Weekend Warriors"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-buddy-text-secondary mb-1">Participants (comma separated Usernames or IDs)</label>
                <input
                  type="text"
                  value={newGroupUsers}
                  onChange={(e) => setNewGroupUsers(e.target.value)}
                  className="w-full bg-buddy-surface rounded-xl px-4 py-2.5 text-sm outline-none border border-transparent focus:border-buddy-green"
                  placeholder="john_doe, sarah_connor"
                />
                <p className="text-[10px] text-buddy-text-secondary mt-1">Note: You must be buddies or interacting with a professional to message them.</p>
              </div>
              <button
                className="w-full py-2.5 rounded-xl bg-buddy-green text-[#04241A] font-bold text-sm hover:scale-[1.02] transition-transform"
                onClick={async () => {
                  try {
                    const ids = newGroupUsers.split(',').map((s) => s.trim()).filter(Boolean);
                    if (!ids.length) return alert('Enter at least one participant.');
                    const res = await messagingApi.startConversation(ids, newGroupName || undefined);
                    setShowNewGroupModal(false);
                    setNewGroupName('');
                    setNewGroupUsers('');
                    fetchConversations();
                    openConversation(res.data);
                  } catch (e: any) {
                    alert(e.response?.data?.message || 'Failed to create group');
                  }
                }}
              >
                Create Group
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Buddy request acceptance — accepting is mutual consent, so it asks first. */}
      {showAcceptConfirm && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center p-4 bg-buddy-black/80 backdrop-blur-sm">
          <div className="bg-buddy-surface-raised w-full max-w-md rounded-2xl p-6 shadow-2xl">
            <div className="flex justify-between items-center mb-4">
              <h2 className="text-lg font-bold font-display">Accept buddy request?</h2>
              <button onClick={() => setShowAcceptConfirm(false)} aria-label="Close" className="text-buddy-text-secondary hover:text-buddy-text-primary"><X size={20} /></button>
            </div>
            <p className="text-sm text-buddy-text-secondary mb-6">
              You and @{other?.username ?? 'them'} become buddies — each of you can now
              message the other and see full profiles.
            </p>
            <div className="flex gap-3">
              <button
                onClick={() => setShowAcceptConfirm(false)}
                className="flex-1 py-2.5 rounded-xl bg-buddy-surface text-buddy-text-primary font-semibold text-sm transition-colors hover:bg-buddy-surface-raised"
              >
                Not yet
              </button>
              <button
                onClick={() => void respondToPromotion(true)}
                disabled={respondBusy}
                className="flex-1 py-2.5 rounded-xl bg-buddy-green text-[#04241A] font-bold text-sm transition-colors hover:bg-buddy-green-deep disabled:opacity-50"
              >
                Accept request
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Forward Modal */}
      {showForwardModal && forwardModalConvId && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center p-4 bg-buddy-black/80 backdrop-blur-sm" onClick={() => setShowForwardModal(false)}>
          <div className="bg-buddy-surface-raised w-full max-w-md rounded-2xl p-6 shadow-2xl" onClick={(e) => e.stopPropagation()}>
            <div className="flex justify-between items-center mb-4">
              <h2 className="text-lg font-bold font-display">Forward Message</h2>
              <button onClick={() => setShowForwardModal(false)} className="text-buddy-text-secondary hover:text-buddy-text-primary"><X size={20} /></button>
            </div>
            <div className="max-h-80 overflow-y-auto space-y-1">
              {conversations
                .filter((c) => c.id !== activeConvo?.id)
                .map((convo) => {
                  const identity = getConversationIdentity(convo, profile?.user_id, profile?.username);
                  return (
                    <button
                      key={convo.id}
                      onClick={async () => {
                        try {
                          await messagingApi.forwardMessage(forwardModalConvId, convo.id);
                          setShowForwardModal(false);
                          setForwardModalConvId(null);
                        } catch {}
                      }}
                      className="w-full flex items-center gap-3 px-3 py-2.5 rounded-xl hover:bg-buddy-surface transition-colors text-left"
                    >
                      <Avatar src={identity.avatarUrl} alt={identity.name} size="sm" verificationStatus={identity.verificationStatus} />
                      <span className="text-sm font-medium truncate">{identity.name}</span>
                    </button>
                  );
                })}
              {conversations.filter((c) => c.id !== activeConvo?.id).length === 0 && (
                <p className="text-sm text-buddy-text-secondary text-center py-8">No other conversations to forward to.</p>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Bulk forward modal */}
      {bulkForwardOpen && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center p-4 bg-buddy-black/80 backdrop-blur-sm" onClick={() => setBulkForwardOpen(false)}>
          <div className="bg-buddy-surface-raised w-full max-w-md rounded-2xl p-6 shadow-2xl" onClick={(e) => e.stopPropagation()}>
            <div className="flex justify-between items-center mb-4">
              <h2 className="text-lg font-bold font-display">Forward {selectedMsgIds.size} message{selectedMsgIds.size === 1 ? '' : 's'}</h2>
              <button onClick={() => setBulkForwardOpen(false)} className="text-buddy-text-secondary hover:text-buddy-text-primary"><X size={20} /></button>
            </div>
            <div className="max-h-80 overflow-y-auto space-y-1">
              {conversations
                .filter((c) => c.id !== activeConvo?.id)
                .map((convo) => {
                  const identity = getConversationIdentity(convo, profile?.user_id, profile?.username);
                  return (
                    <button
                      key={convo.id}
                      onClick={() => void bulkForwardTo(convo.id)}
                      className="w-full flex items-center gap-3 px-3 py-2.5 rounded-xl hover:bg-buddy-surface transition-colors text-left"
                    >
                      <Avatar src={identity.avatarUrl} alt={identity.name} size="sm" verificationStatus={identity.verificationStatus} />
                      <span className="text-sm font-medium truncate">{identity.name}</span>
                    </button>
                  );
                })}
              {conversations.filter((c) => c.id !== activeConvo?.id).length === 0 && (
                <p className="text-sm text-buddy-text-secondary text-center py-8">No other conversations to forward to.</p>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Photo Lightbox */}
      {lightboxUrl && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center bg-black/90 backdrop-blur-sm" onClick={() => setLightboxUrl(null)}>
          <button onClick={() => setLightboxUrl(null)} className="absolute top-4 right-4 p-2 text-white/80 hover:text-white rounded-full bg-black/40 hover:bg-black/60 transition-all z-10">
            <X size={24} />
          </button>
          <a href={lightboxUrl} target="_blank" rel="noreferrer" className="absolute top-4 left-4 p-2 text-white/80 hover:text-white rounded-full bg-black/40 hover:bg-black/60 transition-all z-10" title="Download">
            <Download size={20} />
          </a>
          <img
            src={lightboxUrl}
            alt="Photo"
            className="max-h-[90vh] max-w-[90vw] object-contain rounded-2xl shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          />
        </div>
      )}

      {/* View-once overlay — photo/video/voice open exactly one time */}
      {viewOnceOpenId && (() => {
        const m = messages.find((msg) => msg.id === viewOnceOpenId);
        if (!m) return null;
        const onceUrl = viewOnceUrl ?? m.media_url;
        const body = (
          <>
            {m.message_type === 'photo' && (
              <img src={onceUrl} alt="View-once photo" className="max-h-[85vh] max-w-[92vw] object-contain rounded-2xl shadow-2xl" />
            )}
            {m.message_type === 'video' && (
              <video src={onceUrl} autoPlay controls playsInline className="max-h-[85vh] max-w-[92vw] bg-black rounded-2xl" />
            )}
            {m.message_type === 'voice' && (
              <div className="bg-buddy-surface rounded-3xl p-6 w-72">
                <p className="text-[10px] font-bold tracking-wide text-buddy-text-secondary mb-3 flex items-center gap-1.5"><Mic size={12} /> VOICE NOTE · VIEW ONCE</p>
                <CustomAudioPlayer src={onceUrl} isMine={false} />
              </div>
            )}
            {m.message_type !== 'photo' && m.message_type !== 'video' && m.message_type !== 'voice' && (
              <a href={onceUrl} target="_blank" rel="noreferrer" className="text-buddy-green text-sm underline">Open attachment</a>
            )}
          </>
        );
        return (
          <div className="fixed inset-0 z-[100] flex flex-col items-center justify-center bg-black/95 backdrop-blur-sm" onClick={() => { if (viewOnceTimer.current) clearTimeout(viewOnceTimer.current); setViewOnceOpenId(null); setViewOnceUrl(null); }}>
            <button onClick={() => { if (viewOnceTimer.current) clearTimeout(viewOnceTimer.current); setViewOnceOpenId(null); setViewOnceUrl(null); }} className="absolute top-4 right-4 p-2 text-white/80 hover:text-white rounded-full bg-black/40 transition-all z-10">
              <X size={24} />
            </button>
            <p className="absolute top-4 left-1/2 -translate-x-1/2 text-[10px] font-bold tracking-widest text-white/50">VIEW ONCE</p>
            <div onClick={(e) => e.stopPropagation()}>{body}</div>
          </div>
        );
      })()}

      {/* Chat Theme Picker */}
      {showThemePicker && (
        <ChatThemePicker
          conversationId={activeConvo?.id}
          onClose={() => setShowThemePicker(false)}
        />
      )}

      {/* Live Camera Capture */}
      {showCamera && (
        <CameraCapture
          onCapture={(file) => { setShowCamera(false); stageFile(file); }}
          onClose={() => setShowCamera(false)}
        />
      )}

      {/* Document Preview Modal */}
      {previewFileUrl && (
        <DocumentPreview
          url={previewFileUrl.url}
          name={previewFileUrl.name}
          mime={previewFileUrl.mime}
          onClose={() => { if (previewFileUrl.blobUrl) URL.revokeObjectURL(previewFileUrl.blobUrl); setPreviewFileUrl(null); }}
        />
      )}

      {/* Rename group dialog */}
      {renaming && activeConvo?.is_group && (
        <div
          className="fixed inset-0 z-[110] flex items-center justify-center bg-black/60 px-4"
          onClick={() => setRenaming(false)}
        >
          <div
            className="w-full max-w-sm rounded-2xl bg-buddy-surface p-5 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="text-base font-bold text-buddy-text-primary">Rename group</h3>
            <RenameGroupForm
              initialName={activeConvo.group_name ?? ''}
              onCancel={() => setRenaming(false)}
              onSave={renameGroup}
            />
          </div>
        </div>
      )}
    </div>
  );
}

function RenameGroupForm({
  initialName,
  onCancel,
  onSave,
}: {
  initialName: string;
  onCancel: () => void;
  onSave: (name: string) => void;
}) {
  const [name, setName] = useState(initialName);
  const valid = name.trim().length > 0 && name.trim().length <= 100;
  return (
    <div className="mt-3">
      <input
        autoFocus
        value={name}
        maxLength={100}
        onChange={(e) => setName(e.target.value)}
        onKeyDown={(e) => { if (e.key === 'Enter' && valid) onSave(name.trim()); }}
        className="w-full rounded-xl border border-buddy-border bg-buddy-black/40 px-3 py-2 text-sm text-buddy-text-primary outline-none focus:border-buddy-green"
        placeholder="Group name"
      />
      <div className="mt-4 flex justify-end gap-2">
        <button
          onClick={onCancel}
          className="rounded-xl px-3 py-2 text-xs font-semibold text-buddy-text-secondary hover:bg-buddy-surface-raised"
        >
          Cancel
        </button>
        <button
          disabled={!valid}
          onClick={() => onSave(name.trim())}
          className="rounded-xl bg-buddy-green px-4 py-2 text-xs font-bold text-[#04241A] disabled:opacity-40"
        >
          Rename
        </button>
      </div>
    </div>
  );
}
