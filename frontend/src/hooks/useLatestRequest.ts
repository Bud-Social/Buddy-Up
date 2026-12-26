import { useCallback, useRef } from 'react';

/**
 * Guards against out-of-order responses.
 *
 * Call `startRequest()` before a fetch; it returns a predicate that is true
 * only while that fetch is still the newest one. Fast filter changes can
 * otherwise let an older response land last and repaint the panel with data
 * for a range the operator already left.
 *
 * ```ts
 * const startRequest = useLatestRequest();
 * const load = useCallback(() => {
 *   const isLatest = startRequest();
 *   api.get(...).then((res) => { if (isLatest()) setData(res); });
 * }, [startRequest]);
 * ```
 */
export function useLatestRequest(): () => (() => boolean) {
  const id = useRef(0);
  return useCallback(() => {
    const current = ++id.current;
    return () => current === id.current;
  }, []);
}
