export type LiveType = 'open_sweat' | 'buddy_circle' | 'gym_live' | 'pt_session_live' | 'random_drop' | 'practitioner_live' | 'audio';
export type PipShape = 'circle' | 'rounded' | 'square' | 'rectangle' | 'fit' | 'fill';
export type LiveMediaMode = 'audio_only' | 'host_video' | 'speaker_stage' | 'everyone_av';
export type LiveStatus = 'scheduled' | 'live' | 'ended';

export interface AgoraCredentials {
  app_id: string;
  channel: string;
  token: string | null;
}

export interface LiveKitCredentials {
  /** Always `livekit` for the BuddyUp-operated SFU; kept explicit for rollout flags. */
  provider?: 'livekit';
  url: string;
  room: string;
  token: string;
  can_publish: boolean;
  configured?: boolean;
  error?: string | null;
}

export interface LiveCredentials {
  agora: AgoraCredentials;
  livekit: LiveKitCredentials;
}

export interface BuddyLive {
  id: string;
  host: {
    user_id: string;
    username: string;
    display_name: string;
    avatar_url: string;
  };
  title: string;
  live_type: LiveType;
  media_mode?: LiveMediaMode;
  can_publish_media?: boolean;
  audience_note?: string;
  category: string;
  access: string;
  artifact_fee: Record<string, number> | null;
  /** Fee for members — gym lives only. null/absent = free for members. */
  member_fee_artifacts?: Record<string, number> | null;
  /** Fee for non-members — gym lives only. */
  non_member_fee_artifacts?: Record<string, number> | null;
  gym_id: string | null;
  /** Set when the live belongs to a community rather than a gym. */
  community_id?: string | null;
  community_name?: string;
  status: LiveStatus;
  started_at: string | null;
  ended_at: string | null;
  viewer_peak: number;
  /** Current viewer count (from the serializer); falls back to the peak. */
  viewer_count?: number;
  /** Durable gift totals (from the settled ledger), available for ended lives. */
  gift_totals?: Record<string, number>;
  replay_url: string;
  replay_saved: boolean;
  mux_playback_id?: string;
  recording_status: string;
  mux_status: string;
  mux_processing_error?: string;
  recording_archive_key?: string;
  scheduled_for: string | null;
  is_recurring: boolean;
  equipment_list: string[];
  has_rsvped?: boolean;
  rsvp_reminder_minutes?: number | null;
  rsvp_count?: number;
  recording_consent?: 'auto_record' | 'opt_out';
  content_rating: 'general' | 'mature';
  created_at: string;
}

export interface CoHost {
  user_id: string;
  display_name: string;
  avatar_url: string;
}

export interface GiftInfo {
  tx_id: string;
  artifact_type: string;
  quantity: number;
  sender_id: string;
  sender_name: string;
  total: number;
}

export interface AttendeeInfo {
  id: string;
  displayName: string;
  avatarUrl: string;
  isSpeaking: boolean;
  hasMicOn: boolean;
  hasVideoOn: boolean;
  isLocal: boolean;
  audioLevel: number;
}

export interface LiveRoomData {
  credentials: LiveCredentials;
  live_type: string;
  media_mode?: LiveMediaMode;
  audience_note?: string;
  title: string;
  host_name: string;
  host_user_id: string;
  host_avatar: string;
  status: string;
  viewer_count?: number;
  co_hosts?: CoHost[];
}
