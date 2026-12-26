import { useEffect, useState } from 'react';
import {
  currentAdminDeviceSignals,
  isAdminDeviceAllowed,
} from '@/lib/adminDevice';

/**
 * Re-evaluates the admin device policy on resize, so rotating a tablet or
 * narrowing a desktop window updates the guard without a reload.
 */
export function useAdminDeviceAllowed(): boolean {
  const [allowed, setAllowed] = useState(() =>
    isAdminDeviceAllowed(currentAdminDeviceSignals()),
  );

  useEffect(() => {
    const onChange = () =>
      setAllowed(isAdminDeviceAllowed(currentAdminDeviceSignals()));
    window.addEventListener('resize', onChange);
    window.addEventListener('orientationchange', onChange);
    return () => {
      window.removeEventListener('resize', onChange);
      window.removeEventListener('orientationchange', onChange);
    };
  }, []);

  return allowed;
}
