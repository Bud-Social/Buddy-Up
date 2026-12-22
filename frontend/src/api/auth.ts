import { apiClient } from './client';
import type { ApiResponse, User, Profile } from '@/types';

export interface RegisterPayload {
  email: string; phone?: string; password: string; dob: string;
  username?: string; display_name?: string;
  /**
   * `role` is deliberately absent and must stay absent.
   *
   * `RegisterSerializer.validate_role` refuses anything but `user`, so a
   * professional role cannot be self-declared at signup any more. Trainer and
   * practitioner standing is granted when a verification decision is approved
   * by two members of staff, and the route that starts it is
   * `POST /verification/category-applications/`.
   */
  accepted_terms: boolean; accepted_privacy: boolean; accepted_guidelines: boolean; is_16_plus: boolean;
  guardian_name?: string; guardian_email?: string; guardian_phone?: string;
}

export interface LoginPayload { email: string; password: string; remember_me?: boolean; reactivate?: boolean; }

export interface TokenResponse { access: string; refresh: string; user: User; profile: Profile; }

export interface OnboardingPayload {
  primary_goal: string[]; activity_level: string; preferred_workouts: string[];
  dietary_preference: string; preferred_time: string; discovery_source?: string;
  terms_version?: string;
  marketing_consent?: boolean;
  display_name?: string;
  username?: string;
  location_city?: string;
  bio?: string;
  new_password?: string;
}

export interface RegisterResponse {
  registration_token: string;
  email: string;
  user_id: string;
  message: string;
}

export interface LoginInitResponse {
  require_otp: boolean;
  login_token: string;
  masked_email: string;
}

export interface SocialPasswordChallenge {
  require_password: boolean;
  login_token: string;
  masked_email: string;
  has_password: boolean;
}

/** Returned by Google/Apple login when a brand-new account must be activated
 *  by email before it can be used. ``activation_token`` is deliberately NOT
 *  included here — it is delivered out-of-band via email. The client simply
 *  routes the user to /activate so they can click the link. */
export interface SocialActivationRequired {
  require_activation: true;
  email: string;
  message: string;
}

export interface LoginOTPResponse extends TokenResponse {
  new_device?: boolean;
}

export interface TOTPChallengeResponse extends TokenResponse {}

export interface TOTPSetupResponse {
  secret: string;
  provisioning_uri: string;
  qr_code: string;
}

export interface TOTPChallengeInitResponse {
  require_totp: boolean;
  temp_token: string;
}

export interface PolicyVersionMeta {
  version: string;
  updated_at: string;
}

export interface ConsentStatus {
  consent_log: Record<string, unknown>;
  requires_parental_coowner: boolean;
  guardian_verified: boolean;
  policies: Record<string, { current_version: string; accepted_version: string; up_to_date: boolean; updated_at: string }>;
}

/** Step-up proof for passkey revoke/re-verify. Field names mirror the backend
 * PasskeyRevokeSerializer exactly: `password` | `code` | `recovery_code`. */
export interface PasskeyProof {
  password?: string;
  code?: string;
  recovery_code?: string;
}

export interface PasskeyInfo {
  id: number;
  device_name: string;
  created_at: string;
  last_verified_at: string | null;
  expires_at: string | null;
  revoked_at: string | null;
}

export interface ExportStatus {
  ready: boolean;
  created_at: string | null;
  filename: string | null;
}

export const authApi = {
  register: (data: RegisterPayload) =>
    apiClient.post<ApiResponse<RegisterResponse>>('/auth/register/', data).then((r) => r.data),

  /** Re-send the activation link. The server answers identically for an
   *  unknown email, so this never reveals whether an account exists. */
  resendActivation: (email: string) =>
    apiClient.post<ApiResponse<null>>('/auth/resend-activation/', { email }).then((r) => r.data),

  verifyRegistrationOtp: (registration_token: string, otp: string) =>
    apiClient.post<ApiResponse<TokenResponse>>('/auth/verify-registration-otp/', { registration_token, otp }).then((r) => r.data),

  activateAccount: (activation_token: string) =>
    apiClient.post<ApiResponse<{ require_otp: boolean; login_token: string; masked_email: string; message: string }>>('/auth/activate/', { activation_token }).then((r) => r.data),

  login: (data: LoginPayload) =>
    apiClient.post<ApiResponse<LoginInitResponse>>('/auth/login/', data).then((r) => r.data),

  verifyLoginOtp: (
    login_token: string,
    otp?: string,
    opts?: { password?: string; remember_me?: boolean },
  ) =>
    apiClient
      .post<ApiResponse<LoginOTPResponse | TOTPChallengeInitResponse>>(
        '/auth/verify-login-otp/',
        { login_token, otp, password: opts?.password, remember_me: opts?.remember_me },
      )
      .then((r) => r.data),

  totpChallenge: (temp_token: string, code: string) =>
    apiClient.post<ApiResponse<TOTPChallengeResponse>>('/auth/totp/challenge/', { temp_token, code }).then((r) => r.data),

  setupTotp: () =>
    apiClient.get<ApiResponse<TOTPSetupResponse>>('/auth/totp/setup/').then((r) => r.data),

  verifyTotp: (secret: string, code: string) =>
    apiClient.post<ApiResponse<null>>('/auth/totp/verify/', { secret, code }).then((r) => r.data),

  disableTotp: (password: string) =>
    apiClient.post<ApiResponse<null>>('/auth/totp/disable/', { password }).then((r) => r.data),

  logout: () => apiClient.post('/auth/logout/').then((r) => r.data),
  refreshToken: (refresh: string) => apiClient.post<ApiResponse<{ access: string; refresh?: string }>>('/auth/token/refresh/', { refresh }).then((r) => r.data),
  verifyOtp: (otp: string, channel: 'email' | 'phone') => apiClient.post<ApiResponse<null>>('/auth/verify-otp/', { otp, channel }).then((r) => r.data),
  resendOtp: (channel: 'email' | 'phone') => apiClient.post<ApiResponse<null>>('/auth/resend-otp/', { channel }).then((r) => r.data),
  resendRegistrationOtp: (registration_token: string, channel: 'email' | 'phone') =>
    apiClient.post<ApiResponse<null>>('/auth/resend-registration-otp/', { registration_token, channel }).then((r) => r.data),
  completeOnboarding: (data: OnboardingPayload) => apiClient.post<ApiResponse<Profile>>('/auth/onboarding/', data).then((r) => r.data),

  /** Authenticated DOB submission (social signups / age setup). */
  socialAgeSetup: (date_of_birth: string) =>
    apiClient.post<ApiResponse<{ profile: Profile; age: number; is_adult: boolean }>>(
      '/auth/social/age-setup/',
      { date_of_birth },
    ).then((r) => r.data),
  forgotPassword: (email: string) => apiClient.post<ApiResponse<null>>('/auth/forgot-password/', { email }).then((r) => r.data),
  resetPassword: (email: string, token: string, new_password: string) => apiClient.post<ApiResponse<null>>('/auth/reset-password/', { email, token, new_password }).then((r) => r.data),
  googleLogin: (credential: string, dataAccessConsent?: boolean) =>
    apiClient.post<ApiResponse<TokenResponse | SocialPasswordChallenge | SocialActivationRequired>>('/auth/google/', {
      credential,
      // Explicit data-access consent (set by the GoogleConsentGate modal).
      ...(dataAccessConsent ? { data_access_consent: true } : {}),
    }).then((r) => r.data),
  appleLogin: (access_token: string) => apiClient.post<ApiResponse<TokenResponse>>('/auth/apple/', { access_token }).then((r) => r.data),

  changePassword: (current_password: string, new_password: string) =>
    apiClient.post<ApiResponse<null>>('/auth/change-password/', { current_password, new_password }).then((r) => r.data),

  passwordStatus: () =>
    apiClient.get<ApiResponse<{ has_password: boolean }>>('/auth/set-password/').then((r) => r.data),
  setPassword: (new_password: string, current_password?: string) =>
    apiClient.post<ApiResponse<{ has_password: boolean }>>(
      '/auth/set-password/',
      current_password ? { new_password, current_password } : { new_password },
    ).then((r) => r.data),

  deactivateAccount: () =>
    apiClient.post<ApiResponse<{ reactivatable_until: string }>>('/auth/deactivate/').then((r) => r.data),

  deleteAccount: (confirm: string, current_password: string) =>
    apiClient.post<ApiResponse<{ hard_deletion_scheduled: string }>>('/auth/delete/', { confirm, current_password }).then((r) => r.data),

  exportData: () =>
    apiClient.post<ApiResponse<null>>('/auth/export-data/').then((r) => r.data),

  exportStatus: () =>
    apiClient.get<ApiResponse<ExportStatus>>('/auth/export-data/status/').then((r) => r.data),

  getSessions: () =>
    apiClient.get<ApiResponse<Array<{ id: string; device_name: string; ip_address: string; location: string; last_active: string; created_at: string; is_current: boolean }>>>('/auth/sessions/').then((r) => r.data),

  revokeSession: (id: string | number) =>
    apiClient.delete<ApiResponse<{ revoked: boolean }>>(`/auth/sessions/${id}/`).then((r) => r.data),

  // ── Passkeys (WebAuthn) management ──────────────────────────────────────
  listPasskeys: () =>
    apiClient.get<ApiResponse<PasskeyInfo[]>>('/auth/passkeys/').then((r) => r.data),

  renamePasskey: (id: number, device_name: string) =>
    apiClient.patch<ApiResponse<{ id: number; device_name: string }>>(`/auth/passkeys/${id}/rename/`, { device_name }).then((r) => r.data),

  revokePasskey: (id: number, proof: PasskeyProof) =>
    apiClient.post<ApiResponse<null>>(`/auth/passkeys/${id}/revoke/`, proof).then((r) => r.data),

  reverifyPasskey: (id: number, proof: PasskeyProof) =>
    apiClient.post<ApiResponse<{ id: number; expires_at: string }>>(`/auth/passkeys/${id}/reverify/`, proof).then((r) => r.data),

  logoutAllSessions: () =>
    apiClient.post<ApiResponse<null>>('/auth/logout-all/').then((r) => r.data),

  verifyAge: (date_of_birth: string) =>
    apiClient.post<ApiResponse<{ age: number; is_adult: boolean; is_16_plus: boolean; dob_hash: string }>>('/auth/verify-age/', { date_of_birth }).then((r) => r.data),

  getPolicyVersions: () =>
    apiClient.get<ApiResponse<Record<string, PolicyVersionMeta>>>('/auth/policies/').then((r) => r.data),

  getConsentStatus: () =>
    apiClient.get<ApiResponse<ConsentStatus>>('/auth/consent-status/').then((r) => r.data),
};
