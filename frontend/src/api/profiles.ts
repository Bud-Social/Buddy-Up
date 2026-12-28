import { apiClient } from './client';
import type { ApiResponse, Profile, Post } from '@/types';
import type { BuddyLive } from '@/types/live';
import type { Routine, UserCountdown } from '@/types/countdowns';
import type { Community } from './messaging';

/** Bare DRF page shape (`{next, previous, results}`) still returned by the
 * list views that were never wrapped in the API envelope. */
interface Paginated<T> {
  next: string | null;
  previous: string | null;
  results: T[];
}

/** Every caller in this app reads these list endpoints as `{success, data}`,
 * but `buddies/`, `followers/` and `following/` return a bare DRF page — so
 * `res.data` was `undefined` and follow lists always rendered empty. Normalize
 * both shapes at the API boundary so no caller has to know which it got. */
function normalizeList<T>(
  raw: ApiResponse<T[]> | Paginated<T> | T[] | undefined | null,
): ApiResponse<T[]> {
  if (Array.isArray(raw)) {
    return { success: true, data: raw as T[], message: '', errors: null, pagination: null };
  }
  if (raw && Array.isArray((raw as Paginated<T>).results)) {
    const page = raw as Paginated<T>;
    return {
      success: true,
      data: page.results,
      message: '',
      errors: null,
      pagination: { count: page.results.length, next: page.next, previous: page.previous },
    };
  }
  const env = raw as ApiResponse<T[]> | undefined | null;
  if (env && Array.isArray(env.data)) return env;
  return { success: true, data: [] as T[], message: '', errors: null, pagination: null };
}

export interface DiscoverTrending {
  hashtags: { tag: string; count: number }[];
  posts: Post[];
  discussions?: Post[];
  communities?: Community[];
  lives?: BuddyLive[];
  meal_plans?: Record<string, unknown>[];
  challenges?: Record<string, unknown>[];
  offers: { type: 'discount_code' | 'free_event'; data: any }[];
}

export type RecommendationFeedback = 'not_interested' | 'irrelevant' | 'already_connected' | 'helpful';

export const BUDDY_INTENTS = [
  'walk', 'run', 'gym', 'hike', 'live_cohost', 'trainer', 'coach', 'book_club', 'friend',
] as const;

export const BUDDY_MODES = ['virtual', 'hybrid', 'in_person', 'neighbourhood'] as const;

export const BUDDY_VISIBILITY = ['public', 'buddies', 'hidden'] as const;

export const BUDDY_GOALS = [
  'weight_loss', 'muscle_gain', 'endurance', 'get_faster',
  'stay_consistent', 'learn_sport', 'rehabilitation', 'have_fun',
] as const;

export interface BuddySearchProfile {
  intents: string[];
  display_name: string;
  custom_intent: string;
  modes: string[];
  bio: string;
  goals: string[];
  age_band: string;
  photos: string[];
  neighbourhood: string;
  latitude: number | null;
  longitude: number | null;
  search_radius_km: number | null;
  available_now: boolean;
  available_until: string | null;
  pace: string;
  visibility: string;
  incognito: boolean;
  match_count?: number;
  /**
   * Whether the account already holds a date of birth. When it does, the
   * age band is derived from it and nobody is asked for it again.
   */
  has_birthday?: boolean;
}

export interface NearbyBuddy {
  profile: Profile;
  distance_km: number | null;
  display_name: string;
  intents: string[];
  custom_intent: string;
  modes: string[];
  bio: string;
  goals: string[];
  age_band: string;
  photos: string[];
  available_now: boolean;
  liked_by_me: boolean;
  liked_me: boolean;
  explanation: string;
}

/** A rating one person gave a meetup. */
export interface BuddyMeetupRating {
  id: string;
  rater_username?: string;
  rater_display_name?: string;
  rater_avatar_url?: string;
  score?: number;
  note?: string;
  rated_at?: string;
  visible_at?: string;
  /**
   * False while the rating is still waiting for the other person — the
   * score and the note are not sent until then.
   */
  revealed?: boolean;
  /** True when the rating exists but has not been revealed yet. */
  pending?: boolean;
}

/** A meetup with a buddy, and how it went. */
export interface BuddyMeetup {
  id: string;
  state: 'planned' | 'met' | 'cancelled';
  scheduled_at: string | null;
  place: string;
  note: string;
  created_at: string;
  met_at: string | null;
  partner_username: string | null;
  partner_display_name: string | null;
  partner_avatar_url: string | null;
  ratings: BuddyMeetupRating[];
  /** The average of the ratings the viewer may see. */
  average_score: number | null;
  rating_count: number;
  my_rating: BuddyMeetupRating | null;
  can_rate: boolean;
}

/** Result of one interest ("like") toggle. */
export interface BuddyInterestResult {
  liked: boolean;
  username: string;
  liked_me: boolean;
}

export interface BuddyInterests {
  received: Profile[];
  sent: Profile[];
}

/**
 * Another user's buddy-search card. Deliberately has no latitude/longitude —
 * the server never discloses another user's coordinates. `distance_km` is
 * only present when the caller supplied both lat and lng.
 */
export interface UserBuddySearchProfile extends Omit<BuddySearchProfile, 'latitude' | 'longitude' | 'display_name'> {
  username: string;
  display_name: string;
  avatar_url: string;
  liked_by_me: boolean;
  liked_me: boolean;
  is_buddy: boolean;
  can_message: boolean;
  distance_km?: number | null;
}

export interface ProfileRecommendation {
  profile: Profile;
  match_score: number | null;
  explanation: { code: string; text: string };
}

/** Kinds the visitor shared-content endpoint can return. */
export type SharedContentKind = 'countdowns' | 'routines' | 'activities';

/** Row shape for `kind=activities` (linked from a post the viewer may see). */
export interface SharedActivity {
  id: string;
  activity_type: string;
  source: string | null;
  started_at: string | null;
  duration_seconds: number | null;
  distance_meters: number | null;
  avg_pace: number | null;
  calories_burned: number | null;
  steps: number | null;
  notes: string | null;
}

/** The row type returned for a given shared-content kind. */
export type SharedContentRow<K extends SharedContentKind> =
  K extends 'countdowns' ? UserCountdown : K extends 'routines' ? Routine : SharedActivity;

export const profilesApi = {
  getProfile: (username: string) =>
    apiClient.get<ApiResponse<Profile>>(`/profiles/${username}/`).then((r) => r.data),

  getMyProfile: () =>
    apiClient.get<ApiResponse<Profile>>('/profiles/me/').then((r) => r.data),

  updateProfile: (data: Partial<Profile>) =>
    apiClient.patch<ApiResponse<Profile>>('/profiles/me/', data).then((r) => r.data),

  locationConsent: (payload: {
    location_consent: boolean;
    location_city?: string;
    location_country?: string;
    device_name?: string;
  }) =>
    apiClient.post<ApiResponse<Profile>>('/feed/location-consent/', payload).then((r) => r.data),

  checkUsername: (username: string) =>
    apiClient.get<ApiResponse<{ available: boolean; reason: string | null }>>('/profiles/check-username/', { params: { username } }).then((r) => r.data),

  changeUsername: (username: string) =>
    apiClient.post<ApiResponse<Profile>>('/profiles/change-username/', { username }).then((r) => r.data),

  updateInterests: (payload: {
    primary_goal?: string[]; activity_level?: string; preferred_workouts?: string[];
    dietary_preference?: string; preferred_time?: string; custom_interests?: string;
  }) =>
    apiClient.post<ApiResponse<Profile>>('/auth/onboarding/', {
      terms_version: '2026-08-v1', ...payload,
    }).then((r) => r.data),

  sendBuddyRequest: (username: string) =>
    apiClient.post<ApiResponse<{ status: string }>>(`/profiles/${username}/buddy/`).then((r) => r.data),

  acceptBuddyRequest: (username: string) =>
    apiClient.post<ApiResponse<{ status: string }>>(`/profiles/${username}/buddy/accept/`).then((r) => r.data),

  declineBuddyRequest: (username: string) =>
    apiClient.post<ApiResponse<null>>(`/profiles/${username}/buddy/decline/`).then((r) => r.data),

  removeBuddy: (username: string) =>
    apiClient.delete(`/profiles/${username}/buddy/`).then((r) => r.data),

  follow: (username: string) =>
    apiClient.post<ApiResponse<null>>(`/profiles/${username}/follow/`).then((r) => r.data),

  unfollow: (username: string) =>
    apiClient.delete(`/profiles/${username}/follow/`).then((r) => r.data),

  block: (username: string) =>
    apiClient.post<ApiResponse<null>>(`/profiles/${username}/block/`).then((r) => r.data),

  unblock: (username: string) =>
    apiClient.delete(`/profiles/${username}/block/`).then((r) => r.data),

  getBuddies: (username: string) =>
    apiClient
      .get<ApiResponse<Profile[]> | Paginated<Profile>>(`/profiles/${username}/buddies/`)
      .then((r) => normalizeList(r.data)),

  getPendingRequests: () =>
    apiClient.get<ApiResponse<Profile[]>>('/profiles/pending-requests/').then((r) => r.data),

  getFollowers: (username: string) =>
    apiClient
      .get<ApiResponse<Profile[]> | Paginated<Profile>>(`/profiles/${username}/followers/`)
      .then((r) => normalizeList(r.data)),

  getFollowing: (username: string) =>
    apiClient
      .get<ApiResponse<Profile[]> | Paginated<Profile>>(`/profiles/${username}/following/`)
      .then((r) => normalizeList(r.data)),

  getBlocked: () =>
    apiClient.get<ApiResponse<Profile[]>>('/profiles/blocked/').then((r) => r.data),

  ping: (username: string, message?: string) =>
    apiClient.post<ApiResponse<{ ping_id: string }>>(`/profiles/${username}/ping/`, { message }).then((r) => r.data),

  searchProfiles: (params: { q: string; limit?: number; role?: string; location?: string }) =>
    apiClient.get<ApiResponse<Profile[]>>('/profiles/search/', { params }).then((r) => r.data),

  getRecommendations: (limit = 20) =>
    apiClient.get<ApiResponse<ProfileRecommendation[]>>('/profiles/recommendations/', { params: { limit } })
      .then((r) => r.data),

  sendRecommendationFeedback: (targetUserId: string, feedback: RecommendationFeedback) =>
    apiClient.post<ApiResponse<{ target_user_id: string; feedback: RecommendationFeedback }>>(
      '/profiles/recommendations/feedback/',
      { target_user_id: targetUserId, feedback },
    ).then((r) => r.data),

  getDiscoverTrending: () =>
    apiClient.get<ApiResponse<DiscoverTrending>>('/profiles/discover/trending/').then((r) => r.data),

  getSearchProfile: () =>
    apiClient.get<ApiResponse<BuddySearchProfile>>('/profiles/me/search-profile/').then((r) => r.data),

  // ── Meetups with a buddy ────────────────────────────────────────────────
  /** Every meetup I am part of. */
  listMeetups: () =>
    apiClient.get<ApiResponse<BuddyMeetup[]>>('/profiles/buddies/meetups/').then((r) => r.data.data),

  getMeetup: (id: string) =>
    apiClient.get<ApiResponse<BuddyMeetup>>(`/profiles/buddies/meetups/${id}/`).then((r) => r.data.data),

  /** Plan a meetup with someone. */
  createMeetup: (payload: {
    username: string;
    scheduled_at?: string | null;
    place?: string;
    note?: string;
  }) =>
    apiClient
      .post<ApiResponse<BuddyMeetup>>('/profiles/buddies/meetups/', payload)
      .then((r) => r.data.data),

  /** Mark a meetup as met, or cancel it. */
  markMeetup: (id: string, action: 'met' | 'cancelled' = 'met') =>
    apiClient
      .post<ApiResponse<BuddyMeetup>>(`/profiles/buddies/meetups/${id}/status/`, { action })
      .then((r) => r.data.data),

  /** Rate a meetup — a score out of five, and optionally a note. */
  rateMeetup: (id: string, score: number, note?: string) =>
    apiClient
      .post<ApiResponse<BuddyMeetup>>(`/profiles/buddies/meetups/${id}/rate/`, { score, note })
      .then((r) => r.data.data),

  getUserSearchProfile: (username: string, coords?: { lat?: number; lng?: number }) =>
    apiClient
      .get<ApiResponse<UserBuddySearchProfile>>(`/profiles/${username}/search-profile/`, {
        params: coords?.lat != null && coords.lng != null ? { lat: coords.lat, lng: coords.lng } : {},
      })
      .then((r) => r.data),

  /** One-way "like" on someone's buddy-search profile. POST sets, DELETE clears. */
  likeBuddy: (username: string) =>
    apiClient.post<ApiResponse<BuddyInterestResult>>(`/profiles/${username}/interest/`).then((r) => r.data),

  unlikeBuddy: (username: string) =>
    apiClient.delete<ApiResponse<BuddyInterestResult>>(`/profiles/${username}/interest/`).then((r) => r.data),

  /** Who liked you, and who you liked. */
  getBuddyInterests: () =>
    apiClient.get<ApiResponse<BuddyInterests>>('/profiles/interests/').then((r) => r.data),

  updateSearchProfile: (payload: Partial<BuddySearchProfile>) =>
    apiClient.put<ApiResponse<BuddySearchProfile>>('/profiles/me/search-profile/', payload).then((r) => r.data),

  getNearbyBuddies: (params: {
    intent?: string; mode?: string; lat?: number; lng?: number;
    radius_km?: number; now?: boolean;
  }) =>
    apiClient.get<ApiResponse<NearbyBuddy[]>>('/profiles/buddies/nearby/', {
      params: { ...params, now: params.now ? 1 : undefined },
    }).then((r) => r.data),

  getProfilePosts: (username: string) =>
    apiClient.get<ApiResponse<Post[]>>(`/profiles/${username}/posts/`).then((r) => r.data),

  /**
   * Visitor shared content (Activities / Countdowns / Routines tabs).
   * Visibility is enforced by the backend per row — render what comes back
   * as-is, including the owner's own rows on their own profile. Returns the
   * full envelope (like getProfilePosts) so callers can spot the
   * 'This profile is private.' message sent with `data: []` for private
   * profiles seen by non-buddies.
   */
  getSharedContent: <K extends SharedContentKind>(username: string, kind: K) =>
    apiClient
      .get<ApiResponse<SharedContentRow<K>[]>>(`/profiles/${username}/shared/`, {
        params: { kind },
      })
      .then((r) => r.data),

  uploadAvatar: (file: File) => {
    const formData = new FormData();
    formData.append('avatar', file);
    return apiClient.post<ApiResponse<{ avatar_url: string }>>('/profiles/me/avatar/', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    }).then((r) => r.data);
  },

  uploadCover: (file: File) => {
    const formData = new FormData();
    formData.append('cover', file);
    return apiClient.post<ApiResponse<{ cover_url: string }>>('/profiles/me/cover/', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    }).then((r) => r.data);
  },
};
