/**
 * Base URLs for the API and WebSocket, with a deployed fallback.
 *
 * Vercel sets `VITE_API_BASE_URL` and `VITE_API_BASE_URL_2` (and the WS pair).
 * The first is the primary; the second is only used when the first cannot be
 * reached at all. A 4xx/5xx from the primary is a real answer and never
 * triggers failover -- retrying a rejected login on another host would just
 * hide the error.
 */

const trim = (value: string | undefined) => (value || '').trim().replace(/\/+$/, '');

const dedupe = (values: string[]) => [...new Set(values.filter(Boolean))];

/** Primary first, then the deployed fallback; duplicates collapse. */
export const resolveBaseUrls = (
  primary: string | undefined,
  secondary: string | undefined,
  fallback: string,
): string[] => dedupe([trim(primary) || fallback, trim(secondary)]);

// The Northflank deployment is the failover for the Vercel-configured primary.
// The `_2` env vars override these, so a deployment can repoint the fallback
// without a code change.
export const DEFAULT_FAILOVER_API = 'https://north-backend.buddyupfit.com/api/v1';
export const DEFAULT_FAILOVER_WS = 'wss://north-backend.buddyupfit.com';

export const API_BASE_URLS: string[] = resolveBaseUrls(
  import.meta.env.VITE_API_BASE_URL,
  import.meta.env.VITE_API_BASE_URL_2 || DEFAULT_FAILOVER_API,
  'http://localhost:8002/api/v1',
);

export const WS_BASE_URLS: string[] = resolveBaseUrls(
  import.meta.env.VITE_WS_BASE_URL,
  import.meta.env.VITE_WS_BASE_URL_2 || DEFAULT_FAILOVER_WS,
  'ws://localhost:8002',
);

export const API_BASE_URL = API_BASE_URLS[0];
export const WS_BASE_URL = WS_BASE_URLS[0];

/** True when the error is "nothing answered", not an HTTP response. */
export const isConnectionError = (error: unknown): boolean => {
  const candidate = error as { response?: unknown; code?: string; message?: string };
  if (!candidate) return false;
  if (candidate.response) return false;
  return (
    candidate.code === 'ERR_NETWORK' ||
    candidate.code === 'ECONNABORTED' ||
    candidate.code === 'ETIMEDOUT' ||
    /network error|failed to fetch|timeout/i.test(candidate.message || '')
  );
};

/** The next candidate the caller has not tried, or null. */
export const nextBase = (candidates: string[], tried: Iterable<string>): string | null => {
  const seen = new Set(tried);
  return candidates.find((url) => !seen.has(url)) ?? null;
};

/** The next base URL the caller has not tried, or null. */
export const nextApiBase = (tried: Iterable<string>): string | null =>
  nextBase(API_BASE_URLS, tried);

// ── WebSocket base ──────────────────────────────────────────────────────
// Sockets rotate on a *handshake* failure (close before open). Once a socket
// opens, the index stays put: a mid-call drop is a network blip, not a reason
// to move everyone to the other deployment.
let wsIndex = 0;

export const currentWsBase = () => WS_BASE_URLS[wsIndex] ?? WS_BASE_URL;

export const rotateWsBase = () => {
  if (wsIndex + 1 < WS_BASE_URLS.length) wsIndex += 1;
  return currentWsBase();
};
