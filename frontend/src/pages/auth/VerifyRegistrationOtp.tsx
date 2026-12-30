import { useState, useEffect } from 'react';
import { useNavigate, useSearchParams, Link } from 'react-router-dom';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Card } from '@/components/ui/Card';
import { authApi } from '@/api';
import { useAuthStore } from '@/store/authStore';
import { Mail } from 'lucide-react';

export default function VerifyRegistrationOtp() {
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const setTokens = useAuthStore((s) => s.setTokens);
  const setUser = useAuthStore((s) => s.setUser);

  const regToken = searchParams.get('token') || '';
  const email = searchParams.get('email') || '';
  const activationMode = searchParams.get('activation') === 'true';
  const deliveryFailed = searchParams.get('delivery') === 'failed';
  const fromLogin = searchParams.get('reason') === 'unverified';
  const freshOtp = searchParams.get('fresh') === '1';

  const [otp, setOtp] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState('');
  const [resending, setResending] = useState(false);
  const [cooldown, setCooldown] = useState(0);

  useEffect(() => {
    if (cooldown > 0) {
      const t = setInterval(() => setCooldown((c) => c - 1), 1000);
      return () => clearInterval(t);
    }
  }, [cooldown]);

  const handleVerify = async (e: React.FormEvent) => {
    e.preventDefault();
    setError('');
    setIsLoading(true);
    try {
      const res = await authApi.verifyRegistrationOtp(regToken, otp);
      setTokens(res.data.access, res.data.refresh);
      setUser(res.data.user, res.data.profile);
      // A 16–17 sign-up ends setup on guardian linking, not the feed —
      // mirroring the app's redirect for minors.
      navigate(
        res.data.user?.is_adult === false
          ? '/onboarding?next=/settings/family'
          : '/onboarding',
      );
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Verification failed. Please try again.');
    } finally {
      setIsLoading(false);
    }
  };

  const handleResend = async () => {
    setResending(true);
    try {
      if (activationMode) {
        await authApi.resendActivation(email);
      } else {
        await authApi.resendRegistrationOtp(regToken, 'email');
      }
      setCooldown(60);
    } catch {
      setError('Failed to resend OTP. Please try again.');
    } finally {
      setResending(false);
    }
  };

  return (
    <div className="min-h-screen flex items-center justify-center px-4 bg-buddy-black">
      <Card className="w-full max-w-md p-8 bg-buddy-surface">
        <h1 className="font-display text-3xl font-extrabold text-center mb-2">
          {activationMode ? 'Check Your Email' : <>Verify Your <span className="text-buddy-green">Email</span></>}
        </h1>
        <p className="text-buddy-text-secondary text-center mb-6">
          {activationMode
            ? <>We've sent an activation link to <strong className="text-buddy-text-primary">{email}</strong>. Click the link in the email to activate your account, then return here to log in.</>
            : <>Enter the 6-digit code sent to <strong className="text-buddy-text-primary">{email}</strong></>}
        </p>

        {fromLogin && !activationMode && (
          <div className="bg-buddy-orange/10 border border-buddy-orange/30 text-buddy-orange rounded-xl p-3 text-sm mb-4">
            <p className="font-semibold">Your account isn't verified yet.</p>
            <p className="mt-0.5 text-buddy-text-secondary">
              {freshOtp
                ? 'Your previous code had expired, so we sent a fresh OTP to your email.'
                : 'Enter the OTP we already emailed you — it\'s still valid, or tap Resend for a new one.'}
            </p>
          </div>
        )}

        {activationMode && (
          <div
            className={`rounded-xl p-4 mb-4 text-center border ${
              deliveryFailed
                ? 'bg-buddy-orange/10 border-buddy-orange/30 text-buddy-orange'
                : 'bg-buddy-green/10 border-buddy-green/30 text-buddy-green'
            }`}
          >
            <Mail className="w-10 h-10 mx-auto mb-2" />
            <p className="font-semibold">
              {deliveryFailed ? "We couldn't send the email" : 'Check your inbox'}
            </p>
            <p className="mt-1 text-sm text-buddy-text-secondary">
              {deliveryFailed
                ? <>The activation email to <strong>{email}</strong> could not be delivered. Tap "Resend Activation Link" below to try again.</>
                : <>We've sent an activation link to <strong>{email}</strong>. Click the link to activate your account, then return to log in.</>}
            </p>
          </div>
        )}

        {error && <div className="bg-buddy-red/10 border border-buddy-red/30 text-buddy-red rounded-xl p-3 text-sm mb-4">{error}</div>}

        {!activationMode && (
          <form onSubmit={handleVerify} className="space-y-4">
            <Input
              label="OTP Code"
              value={otp}
              onChange={(e) => setOtp(e.target.value.replace(/\D/g, '').slice(0, 6))}
              placeholder="000000"
              maxLength={6}
              required
              helperText="Check your email for the 6-digit code"
            />
            <Button type="submit" isLoading={isLoading} disabled={otp.length !== 6} className="w-full" size="lg">
              Verify Email
            </Button>
          </form>
        )}

        <div className="mt-4 text-center">
          <button
            onClick={handleResend}
            disabled={cooldown > 0 || resending}
            className="text-sm text-buddy-green hover:text-buddy-green-deep disabled:text-buddy-text-secondary/50 disabled:cursor-not-allowed"
          >
            {cooldown > 0 ? `Resend in ${cooldown}s` : resending ? 'Sending...' : activationMode ? 'Resend Activation Link' : 'Resend OTP'}
          </button>
        </div>

        <div className="mt-6 pt-6 border-t border-buddy-surface-raised text-center text-sm">
          <Link to="/login" className="text-buddy-text-secondary hover:text-buddy-green">
            Back to Login
          </Link>
        </div>
      </Card>
    </div>
  );
}
