import { useState } from 'react';
import { Link } from 'react-router-dom';
import { ShieldCheck, X } from 'lucide-react';

import { useAuthStore } from '@/store/authStore';

const DISMISS_KEY = 'bu_teen_banner_dismissed';

/**
 * A quiet, dismissible notice for 16-17 accounts.
 *
 * It reflects the server's persisted `is_adult`, never a client claim, and only
 * explains that the account is on the restricted pipeline. It is not a
 * control: the restrictions are enforced by the API, not by hiding things here.
 */
export function TeenModeBanner() {
  const profile = useAuthStore((s) => s.profile);
  const [dismissed, setDismissed] = useState(() => {
    try {
      return window.sessionStorage.getItem(DISMISS_KEY) === '1';
    } catch {
      return false;
    }
  });

  if (!profile || profile.is_adult !== false || dismissed) return null;

  return (
    <div className="mx-4 mt-3 flex items-start gap-3 rounded-xl border border-buddy-green/25 bg-buddy-green/5 px-4 py-3 text-sm">
      <ShieldCheck size={18} className="mt-0.5 flex-shrink-0 text-buddy-green" />
      <p className="flex-1 text-buddy-text-secondary">
        Teen account: you see content reviewed as safe for 16–17, and some features may be
        limited by your guardian.{' '}
        <Link to="/teen-safety" className="text-buddy-green hover:underline">
          Learn more
        </Link>
      </p>
      <button
        type="button"
        aria-label="Dismiss teen mode notice"
        onClick={() => {
          try {
            window.sessionStorage.setItem(DISMISS_KEY, '1');
          } catch {
            // Storage unavailable: still hide it for this view.
          }
          setDismissed(true);
        }}
        className="text-buddy-text-secondary hover:text-buddy-text-primary"
      >
        <X size={16} />
      </button>
    </div>
  );
}
