import { useNavigate } from 'react-router-dom';
import { Monitor } from 'lucide-react';
import { Logo } from '@/components/ui/Logo';
import { Button } from '@/components/ui/Button';

/**
 * Shown by AdminGuard when a staff member opens the console on a phone or
 * tablet. The admin console is desktop-only by policy; the server remains the
 * permission boundary, this is the client-side device gate.
 */
export default function AdminDesktopOnly() {
  const navigate = useNavigate();
  return (
    <div className="min-h-screen bg-buddy-black flex items-center justify-center px-4">
      <div className="w-full max-w-md text-center">
        <div className="flex justify-center mb-6">
          <Logo size="md" type="icon" />
        </div>
        <div className="mx-auto w-14 h-14 rounded-2xl bg-buddy-green/10 text-buddy-green flex items-center justify-center mb-5">
          <Monitor size={26} />
        </div>
        <h1 className="font-display text-2xl font-extrabold text-buddy-text-primary mb-2">
          Admin is desktop only
        </h1>
        <p className="text-sm text-buddy-text-secondary mb-6">
          For security, the admin console is only available on a laptop or
          desktop browser. Open this page on a larger screen to manage the
          platform.
        </p>
        <Button variant="secondary" className="w-full" onClick={() => navigate('/feed')}>
          Back to BuddyUp
        </Button>
      </div>
    </div>
  );
}
