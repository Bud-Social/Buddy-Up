/**
 * Where onboarding sends the user once it finishes.
 *
 * An explicit `next` is honoured when it is a safe in-app path — a 16–17
 * sign-up passes `/settings/family` (set by VerifyRegistrationOtp) so a minor
 * ends on guardian linking instead of the feed. Anything missing, looping
 * back into auth, or leaving the app falls back to the feed walkthrough.
 *
 * Mirrors `onboardingFinishLocation` in the Flutter app.
 */
export function onboardingFinishLocation(next: string | null | undefined): string {
  const usable =
    typeof next === 'string' &&
    next.startsWith('/') &&
    !next.startsWith('/onboarding') &&
    !next.startsWith('/login') &&
    !next.startsWith('/signup');
  return usable ? next : '/feed?walkthrough=1';
}
