export type UserRole = 'user' | 'trainer' | 'practitioner' | 'distributor';
export type VerificationStatus = 'none' | 'email' | 'id' | 'trainer' | 'practitioner' | 'distributor' | 'shop' | 'gym' | 'gym_owner' | 'shop_owner' | 'delivery_partner';
export type PrivacyLevel = 'public' | 'private';
export type ContentRating = 'general' | 'mature';

export interface User {
  id: string;
  email: string;
  email_verified: boolean;
  phone?: string;
  phone_verified: boolean;
  is_adult: boolean;
  totp_enabled?: boolean;
  has_password?: boolean;
  is_staff: boolean;
  created_at: string;
}

export interface Profile {
  user_id: string;
  /** Persisted age flag from the account (false = 16-17 / not verified adult). */
  is_adult?: boolean;
  username: string;
  display_name: string;
  bio: string;
  avatar_url: string;
  cover_url: string;
  pronouns: string;
  location_city: string;
  location_country: string;
  location_consent?: boolean;
  device_name?: string;
  external_link?: string;
  content_rating?: ContentRating;
  is_anonymous_posting?: boolean;
  is_buddy?: boolean;
  buddy_status?: string;
  is_following?: boolean;
  role: UserRole;
  verification_status: VerificationStatus;
  privacy_level: PrivacyLevel;
  preferences?: {
    primary_goal?: string[];
    activity_level?: string;
    preferred_workouts?: string[];
    dietary_preference?: string;
    preferred_time?: string;
    custom_interests?: string;
  };
  onboarding_completed?: boolean;
  terms_accepted_at?: string | null;
  marketing_consent?: boolean;
  streak_days: number;
  artifact_balance: Record<string, number>;
  buddy_count: number;
  following_count: number;
  follower_count: number;
  gym_count: number;
  post_count: number;
  show_active_status: boolean;
  /**
   * Private preference: when True (the default) the app offers a routine after
   * the same activity repeats on three separate days. Only the owner's own
   * `/profiles/me/` response includes it.
   */
  auto_routines_enabled?: boolean;
}
