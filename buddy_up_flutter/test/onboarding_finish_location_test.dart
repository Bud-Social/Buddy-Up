import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/auth/onboarding_screen.dart';

/// A 16–17 sign-up arrives at onboarding with `next=/settings/family` and must
/// finish on guardian linking; everything else keeps the feed walkthrough, and
/// no `next` may bounce the user back into the auth flow or off-app.
void main() {
  test('minor sign-up finishes on guardian linking', () {
    expect(onboardingFinishLocation('/settings/family'), '/settings/family');
  });

  test('no next falls back to the feed walkthrough', () {
    expect(onboardingFinishLocation(null), '/feed?walkthrough=1');
    expect(onboardingFinishLocation(''), '/feed?walkthrough=1');
  });

  test('next cannot loop back into auth or leave the app', () {
    expect(onboardingFinishLocation('/onboarding'), '/feed?walkthrough=1');
    expect(onboardingFinishLocation('/login'), '/feed?walkthrough=1');
    expect(onboardingFinishLocation('/signup'), '/feed?walkthrough=1');
    expect(
      onboardingFinishLocation('https://evil.example/steal'),
      '/feed?walkthrough=1',
    );
    expect(onboardingFinishLocation('settings/family'), '/feed?walkthrough=1');
  });

  test('a plain in-app destination passes through', () {
    expect(onboardingFinishLocation('/feed?walkthrough=1'), '/feed?walkthrough=1');
  });
}
