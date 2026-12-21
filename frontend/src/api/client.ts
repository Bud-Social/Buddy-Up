import axios, { type AxiosError, type InternalAxiosRequestConfig } from 'axios';
import { useAuthStore } from '@/store/authStore';
import { getDeviceId } from '@/lib/device';
import {
  API_BASE_URL,
  API_BASE_URLS,
  isConnectionError,
  nextApiBase,
} from '@/config/endpoints';

export const apiClient = axios.create({
  baseURL: API_BASE_URL,
  headers: { 'Content-Type': 'application/json', 'X-Device-Id': getDeviceId() },
  // 30s: heavy first-page list queries against a remote database can exceed
  // 15s cold, and a timeout there rendered as "could not load" for pages
  // whose endpoints actually return 200.
  timeout: 30000,
});

let isRefreshing = false;
let failedQueue: Array<{ resolve: (token: string) => void; reject: (error: unknown) => void }> = [];

const processQueue = (error: unknown, token: string | null = null) => {
  failedQueue.forEach((p) => { if (error) p.reject(error); else p.resolve(token!); });
  failedQueue = [];
};

const doRefresh = async (): Promise<string> => {
  const refreshToken = useAuthStore.getState().refreshToken;
  // SECURITY: the web client authenticates the refresh via the httpOnly
  // refresh cookie (backend sets it at login and re-sets it, rotated, on
  // every refresh). A body token is sent ONLY while migrating legacy
  // sessions that still have one in storage — after the first successful
  // refresh the cookie takes over and nothing token-shaped is persisted.
  // X-Device-Id is required for cookie-authenticated refreshes: being a
  // custom header it forces a CORS preflight, which bounds CSRF to the
  // backend's origin allowlist.
  // Try each deployment on a connection failure; a real HTTP answer (401,
  // 400…) ends the search because it is the same answer everywhere.
  let res;
  let lastError: unknown;
  for (const base of API_BASE_URLS) {
    try {
      res = await axios.post(
        `${base}/auth/token/refresh/`,
        refreshToken ? { refresh: refreshToken } : {},
        { withCredentials: true, headers: { 'Content-Type': 'application/json', 'X-Device-Id': getDeviceId() } },
      );
      break;
    } catch (e) {
      lastError = e;
      if (!isConnectionError(e)) throw e;
    }
  }
  if (!res) throw lastError;
  const { access, refresh: newRefresh } = res.data?.data || res.data;
  if (!access) throw new Error('No access token in response');
  // The rotated refresh token (when present — body/migration path) stays in
  // memory only; cookie clients never receive it in the body at all.
  useAuthStore.getState().setTokens(access, newRefresh ?? null);
  return access;
};

/**
 * Refresh the access token. Deduplicated: concurrent callers share one
 * in-flight refresh (the backend rotates refresh tokens, so firing two in
 * parallel would invalidate the first rotation).
 */
export const refreshAccessToken = (): Promise<string> => {
  if (isRefreshing) {
    return new Promise((resolve, reject) => { failedQueue.push({ resolve, reject }); });
  }
  isRefreshing = true;
  return doRefresh()
    .then((access) => { processQueue(null, access); return access; })
    .catch((e) => { processQueue(e, null); throw e; })
    .finally(() => { isRefreshing = false; });
};

/** True when the refresh failed with a definitive client error (session gone). */
export const isAuthRefreshRejection = (e: unknown): boolean => {
  const status = (e as { response?: { status?: number } })?.response?.status;
  return !!status && status >= 400 && status < 500;
};

/**
 * The only two endpoints a staff 2FA enrolment credential may be sent to.
 *
 * Matched on the full request URL rather than trusting the caller to remember,
 * so the credential cannot ride along on an unrelated request even if a future
 * call site forgets. It is a scoped credential with a ten-minute life; the whole
 * value of scoping it is that the scoping is enforced here as well as on the
 * server.
 */
const TOTP_ENROLMENT_PATHS = ['/auth/totp/setup/', '/auth/totp/verify/'];

apiClient.interceptors.request.use((config: InternalAxiosRequestConfig) => {
  const { accessToken, totpEnrolmentToken } = useAuthStore.getState();
  if (accessToken) config.headers.Authorization = `Bearer ${accessToken}`;

  if (totpEnrolmentToken && !accessToken) {
    const url = config.url || '';
    if (TOTP_ENROLMENT_PATHS.some((path) => url.includes(path))) {
      config.headers['X-TOTP-Enrolment-Token'] = totpEnrolmentToken;
    }
  }
  return config;
});

apiClient.interceptors.response.use(
  (r) => r,
  async (error: AxiosError) => {
    const orig = error.config as InternalAxiosRequestConfig & {
      _retry?: boolean;
      _triedBaseUrls?: string[];
    };

    // Connection failure (nothing answered): retry once per deployment.
    // A response -- even a 500 -- is a real answer and is handled below.
    if (isConnectionError(error) && orig) {
      const tried = new Set(orig._triedBaseUrls ?? []);
      tried.add(orig.baseURL || API_BASE_URL);
      const next = nextApiBase(tried);
      if (next) {
        orig._triedBaseUrls = [...tried];
        orig.baseURL = next;
        return apiClient(orig);
      }
    }

    // Never attempt token refresh for the auth flow itself — a failed login
    // must surface its own error ("Invalid credentials"), not a refresh 400.
    const url = orig?.url || '';
    const isAuthFlow = /\/auth\/(login|register|token\/refresh|google|apple|verify-login-otp|verify-registration-otp|totp\/challenge|forgot-password|reset-password|social\/age-setup)\//.test(url);
    if (error.response?.status === 401 && !orig._retry && !isAuthFlow) {
      orig._retry = true;
      try {
        const access = await refreshAccessToken();
        orig.headers.Authorization = `Bearer ${access}`;
        return apiClient(orig);
      } catch (e) {
        // Only a definitive auth rejection (4xx) ends the session — a
        // network hiccup must not log the user out.
        if (isAuthRefreshRejection(e)) {
          useAuthStore.getState()._logout();
        }
        throw error;
      }
    }
    // Consent gate: the backend blocks app APIs until the current policies are
    // accepted. Route the user to onboarding, where the acceptance happens.
    if (error.response?.status === 403) {
      const payload = error.response.data as { data?: { consent_required?: boolean } } | undefined;
      if (payload?.data?.consent_required && !window.location.pathname.startsWith('/onboarding')) {
        window.location.href = '/onboarding';
      }
    }
    throw error;
  },
);
