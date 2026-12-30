import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// The auth flow pushes screens with `Navigator.push` (register -> OTP) and
/// then must land on a go_router route (`/onboarding`, `/settings/family`).
/// go_router's Navigator is page-based and has no `onGenerateRoute`, so
/// `Navigator.pushNamedAndRemoveUntil('/onboarding')` cannot work there.
///
/// This pins the replacement that does: `context.go(...)` from inside the
/// imperatively pushed screen must leave the pushed route behind, so back
/// cannot return to a dead OTP screen.
void main() {
  testWidgets('context.go replaces an imperatively pushed route', (tester) async {
    final router = GoRouter(
      initialLocation: '/start',
      routes: [
        GoRoute(path: '/start', builder: (_, _) => const _StartScreen()),
        GoRoute(path: '/onboarding', builder: (_, _) => const _OnboardingScreen()),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('push otp'), findsOneWidget);

    await tester.tap(find.text('push otp'));
    await tester.pumpAndSettle();
    expect(find.text('go onboarding'), findsOneWidget);

    await tester.tap(find.text('go onboarding'));
    await tester.pumpAndSettle();

    expect(find.text('onboarding'), findsOneWidget);
    expect(find.text('go onboarding'), findsNothing);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(
      navigator.canPop(),
      isFalse,
      reason: 'the OTP route must not survive as a back destination',
    );
  });
}

class _StartScreen extends StatelessWidget {
  const _StartScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const _OtpScreen()),
          ),
          child: const Text('push otp'),
        ),
      ),
    );
  }
}

class _OtpScreen extends StatelessWidget {
  const _OtpScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => context.go('/onboarding'),
          child: const Text('go onboarding'),
        ),
      ),
    );
  }
}

class _OnboardingScreen extends StatelessWidget {
  const _OnboardingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('onboarding')));
  }
}
