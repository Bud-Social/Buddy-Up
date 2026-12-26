/**
 * Device policy for the admin console: laptops and desktops only.
 *
 * The console grants staff-wide read and write access to every domain, so it
 * is deliberately not offered on phones or tablets. The server stays the real
 * permission boundary (is_staff + scoped roles) — this is the client half of
 * the policy, enforced in AdminGuard and mirrored in the sidebar.
 *
 * Detection is layered because no single signal is reliable:
 * - user agent: phones and tablets identify themselves, except iPadOS 13+
 *   which pretends to be a Macintosh;
 * - touch points: an iPad masquerading as a Mac still reports touch;
 * - viewport width: a last resort for small windows and odd browsers.
 */

/** Below this the console layout is unusable even on a desktop window. */
export const ADMIN_MIN_WIDTH = 768;

const MOBILE_OR_TABLET_UA =
  /Android|iPhone|iPad|iPod|Mobile|Tablet|Silk|Kindle|PlayBook|Windows Phone|webOS|BlackBerry|Opera Mini/i;

export interface AdminDeviceSignals {
  userAgent: string;
  width: number;
  /** navigator.maxTouchPoints. Defaults to 0 for non-browser callers. */
  maxTouchPoints?: number;
}

/** The current browser's signals, safe to call during render. */
export function currentAdminDeviceSignals(): AdminDeviceSignals {
  if (typeof navigator === 'undefined' || typeof window === 'undefined') {
    return { userAgent: '', width: ADMIN_MIN_WIDTH, maxTouchPoints: 0 };
  }
  return {
    userAgent: navigator.userAgent || '',
    width: window.innerWidth || ADMIN_MIN_WIDTH,
    maxTouchPoints: navigator.maxTouchPoints ?? 0,
  };
}

/**
 * True only for a laptop/desktop-sized, non-touch-mobile browser.
 *
 * Chromebooks are laptops and pass (their UA carries "CrOS", not the mobile
 * markers); iPads fail even when they request the desktop site because
 * iPadOS reports a Macintosh UA together with touch points.
 */
export function isAdminDeviceAllowed(signals: AdminDeviceSignals): boolean {
  const { userAgent, width, maxTouchPoints = 0 } = signals;
  if (width < ADMIN_MIN_WIDTH) return false;
  if (MOBILE_OR_TABLET_UA.test(userAgent)) return false;
  // iPadOS 13+ desktop-mode UA: "Macintosh; Intel Mac OS X" + touch.
  if (maxTouchPoints > 1 && /Macintosh/i.test(userAgent)) return false;
  return true;
}
