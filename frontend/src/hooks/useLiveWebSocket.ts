import { useEffect, useRef, useCallback, useState } from 'react';
import { useAuthStore } from '@/store/authStore';

export interface ChatMessage {
  user_id: string | null;
  display_name: string;
  avatar_url: string;
  message: string;
  timestamp: number;
  /** 'join' marks a system line ("X joined the live") rendered centered and muted. */
  system?: string | null;
  gift?: {
    tx_id: string;
    artifact_type: string;
    quantity: number;
    sender_id: string;
    sender_name: string;
    total: number;
  };
  reply_data?: {
    message: string;
    sender_name: string;
    user_id: string;
  };
  priority?: boolean;
}

export interface Reaction {
  user_id: string;
  display_name: string;
  emoji: string;
  timestamp: number;
}

export interface CohostEvent {
  user_id: string;
  username?: string;
  display_name?: string;
  avatar_url?: string;
  action?: string;
  media_permission_updated?: boolean;
  /** For live_cohost_response events: 'approve' | 'deny' | 'decline'. */
  decision?: 'approve' | 'deny' | 'decline';
}

export interface LivePoll {
  poll_id: string;
  question: string;
  options: string[];
  duration_seconds: number;
  dispatched_at: string | null;
  ends_at: string | null;
  tally?: number[];
  total_votes?: number;
  your_vote?: number | null;
}

export type GiftTotals = Record<string, number>;

export interface LiveWebSocketEvent {
  type: 'live_chat' | 'live_reaction' | 'live_viewer_count' | 'live_gift' | 'connected'
    | 'live_cohost_invite' | 'live_cohost_request' | 'live_cohost_response' | 'live_cohost_removed'
    | 'live_poll' | 'live_poll_update' | 'live_feedback_pin'
    | 'live_ended' | 'live_moderated' | 'live_gift_refund';
  data: any;
}

import { currentWsBase, rotateWsBase } from '@/config/endpoints';

export interface LiveEndedEvent {
  live_id: string;
  ended_at?: string;
  replay_saved?: boolean;
}

export interface LiveModeratedEvent {
  user_id: string;
  username?: string;
  action: 'mute' | 'unmute' | 'remove';
}

export interface LiveGiftRefundEvent {
  live_id: string;
  tx_id: string;
  sender_id: string;
  sender_name?: string;
  artifact_type: string;
  quantity: number;
}

export function useLiveWebSocket(liveId: string | undefined) {
  const wsRef = useRef<WebSocket | null>(null);
  const accessToken = useAuthStore((s) => s.accessToken);
  const reconnectTimeoutRef = useRef<ReturnType<typeof setTimeout>>();
  const retryCountRef = useRef(0);
  const maxRetries = 10;
  const [isConnected, setIsConnected] = useState(false);
  const [chatMessages, setChatMessages] = useState<ChatMessage[]>([]);
  const [reactions, setReactions] = useState<Reaction[]>([]);
  const [viewerCount, setViewerCount] = useState(0);
  const [giftTotals, setGiftTotals] = useState<GiftTotals>({});
  const [lastGift, setLastGift] = useState<ChatMessage['gift'] | null>(null);
  const [cohostEvents, setCohostEvents] = useState<CohostEvent[]>([]);
  const [currentPoll, setCurrentPoll] = useState<LivePoll | null>(null);
  const [feedbackPinned, setFeedbackPinned] = useState(false);
  const [endedEvent, setEndedEvent] = useState<LiveEndedEvent | null>(null);
  const [moderationEvents, setModerationEvents] = useState<LiveModeratedEvent[]>([]);
  const [giftRefunds, setGiftRefunds] = useState<LiveGiftRefundEvent[]>([]);

  const connect = useCallback(() => {
    if (!liveId || !accessToken) return;

    // SECURITY: token rides in Sec-WebSocket-Protocol (['bearer', token]) —
    // never in the query string, which leaks into logs/proxies/referrers.
    const url = `${currentWsBase()}/ws/live/${liveId}/`;
    const ws = new WebSocket(url, ['bearer', accessToken]);
    let opened = false;
    wsRef.current = ws;

    ws.onopen = () => {
      opened = true;
      setIsConnected(true);
      retryCountRef.current = 0;
    };

    ws.onmessage = (event) => {
      try {
        const msg: LiveWebSocketEvent = JSON.parse(event.data);

        switch (msg.type) {
          case 'connected':
            if ('viewer_count' in msg.data) {
              setViewerCount((msg.data as { viewer_count: number }).viewer_count);
            }
            break;

          case 'live_chat':
            setChatMessages((prev) => [...prev.slice(-99), msg.data as ChatMessage]);
            break;

          case 'live_reaction':
            if (msg.data && 'emoji' in msg.data) {
              setReactions((prev) => [...prev.slice(-19), msg.data as Reaction]);
              setTimeout(() => {
                setReactions((prev) => prev.filter((r) => r.timestamp !== (msg.data as Reaction).timestamp));
              }, 3000);
            }
            break;

          case 'live_viewer_count':
            if ('count' in msg.data) {
              setViewerCount((msg.data as { count: number }).count);
            }
            break;

          case 'live_gift':
            if (msg.data && 'totals' in msg.data) {
              setGiftTotals((msg.data as { totals: GiftTotals }).totals);
            }
            if (msg.data && 'gift' in msg.data) {
              // Gifts sent via the left-rail buttons (or chat) must animate
              // for every viewer, not just the sender.
              setLastGift((msg.data as { gift: ChatMessage['gift'] }).gift);
            }
            break;

          case 'live_cohost_invite':
          case 'live_cohost_request':
          case 'live_cohost_response':
          case 'live_cohost_removed': {
            const raw = msg.data as CohostEvent;
            setCohostEvents((prev) => [...prev.slice(-19), {
              ...raw,
              action: msg.type.replace('live_cohost_', ''),
              decision: raw.action as CohostEvent['decision'] | undefined,
            }]);
            break;
          }

          case 'live_poll':
            if (msg.data && 'poll_id' in msg.data) {
              setCurrentPoll({
                poll_id: String(msg.data.poll_id),
                question: String(msg.data.question ?? ''),
                options: Array.isArray(msg.data.options) ? msg.data.options.map(String) : [],
                duration_seconds: Number(msg.data.duration_seconds ?? 60),
                dispatched_at: msg.data.dispatched_at ?? null,
                ends_at: msg.data.ends_at ?? null,
                tally: undefined,
                total_votes: 0,
                your_vote: null,
              });
            }
            break;

          case 'live_poll_update':
            if (msg.data && 'poll_id' in msg.data) {
              setCurrentPoll((prev) => prev && prev.poll_id === String(msg.data.poll_id)
                ? { ...prev, tally: msg.data.tally ?? prev.tally, total_votes: msg.data.total_votes ?? prev.total_votes }
                : prev);
            }
            break;

          case 'live_feedback_pin':
            setFeedbackPinned(Boolean(msg.data?.pinned));
            break;

          case 'live_ended':
            setEndedEvent((msg.data ?? {}) as LiveEndedEvent);
            break;

          case 'live_moderated': {
            const m = (msg.data ?? {}) as LiveModeratedEvent;
            setModerationEvents((prev) => [...prev.slice(-19), m]);
            break;
          }

          case 'live_gift_refund': {
            const refund = (msg.data ?? {}) as LiveGiftRefundEvent;
            setGiftRefunds((prev) => [...prev.slice(-19), refund]);
            // Keep the visible totals in sync with the durable ledger.
            if (refund.artifact_type) {
              setGiftTotals((prev) => {
                const next = { ...prev };
                const current = Number(next[refund.artifact_type] ?? 0);
                const qty = Number(refund.quantity ?? 0);
                if (current - qty > 0) next[refund.artifact_type] = current - qty;
                else delete next[refund.artifact_type];
                return next;
              });
            }
            break;
          }
        }
      } catch {}
    };

    ws.onclose = () => {
      setIsConnected(false);
      if (wsRef.current !== ws) return;
      // A handshake that never completed may mean this deployment is down.
      if (!opened) rotateWsBase();
      retryCountRef.current += 1;
      if (retryCountRef.current <= maxRetries) {
        const delay = Math.min(1000 * Math.pow(2, retryCountRef.current - 1), 30000);
        reconnectTimeoutRef.current = setTimeout(connect, delay);
      }
    };

    ws.onerror = () => {
      ws.close();
    };
  }, [liveId, accessToken]);

  useEffect(() => {
    connect();
    return () => {
      clearTimeout(reconnectTimeoutRef.current);
      wsRef.current?.close();
      wsRef.current = null;
    };
  }, [connect]);

  const sendChat = useCallback((message: string, gift?: { artifact_type: string; quantity: number }, replyTo?: ChatMessage | null) => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      const data: Record<string, unknown> = { message };
      if (gift) data.gift = gift;
      if (replyTo) {
        data.reply_to = {
          message: replyTo.message,
          sender_name: replyTo.display_name,
          user_id: replyTo.user_id,
        };
      }
      wsRef.current.send(JSON.stringify({ type: 'chat', data }));
    }
  }, []);

  const sendReaction = useCallback((emoji: string) => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      wsRef.current.send(JSON.stringify({
        type: 'reaction',
        data: { emoji },
      }));
    }
  }, []);

  const sendGift = useCallback((artifact_type: string, quantity: number) => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      wsRef.current.send(JSON.stringify({
        type: 'gift',
        data: { artifact_type, quantity },
      }));
    }
  }, []);

  const sendCohostEvent = useCallback((type: 'cohost_invite' | 'cohost_request' | 'cohost_response' | 'cohost_removed', data: Record<string, unknown>) => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      wsRef.current.send(JSON.stringify({ type, data }));
    }
  }, []);

  const sendFeedbackPin = useCallback((pinned: boolean) => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      wsRef.current.send(JSON.stringify({ type: 'feedback_pin', data: { pinned } }));
    }
  }, []);

  return {
    isConnected,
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
    sendCohostEvent,
    sendFeedbackPin,
  };
}
