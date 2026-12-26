import { useEffect, useState } from 'react';
import { adminPortalApi, type MyCapabilities } from '@/api/adminPortal';

/**
 * The signed-in staff member's role and scopes, fetched once per page load.
 *
 * The console's navigation and the console home cards use this to hide areas
 * the role cannot open, instead of showing everything and answering clicks
 * with a 403. Until the request resolves (or if it fails) `can()` returns true
 * for every scope: the backend still enforces, and hiding the whole console on
 * a flaky capabilities call would be worse than an extra 403.
 */
let capabilitiesPromise: Promise<MyCapabilities | null> | null = null;

function loadCapabilities(): Promise<MyCapabilities | null> {
  capabilitiesPromise ??= adminPortalApi
    .getMyCapabilities()
    .then((res) => res?.data ?? null)
    .catch(() => {
      // Do not cache a failure: the next mount may have a working session.
      capabilitiesPromise = null;
      return null;
    });
  return capabilitiesPromise;
}

/** Test hook: forget the cached capabilities between cases. */
export function resetCapabilitiesCache(): void {
  capabilitiesPromise = null;
}

export function useAdminCapabilities() {
  const [capabilities, setCapabilities] = useState<MyCapabilities | null>(null);

  useEffect(() => {
    let cancelled = false;
    loadCapabilities().then((value) => {
      if (!cancelled) setCapabilities(value);
    });
    return () => {
      cancelled = true;
    };
  }, []);

  const scopes = capabilities?.scopes ? new Set(capabilities.scopes) : null;
  const can = (scope?: string): boolean => !scope || scopes === null || scopes.has(scope);

  return { capabilities, can };
}
