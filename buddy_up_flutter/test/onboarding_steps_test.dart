import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:buddy_up_flutter/features/auth/onboarding_screen.dart';
import 'package:buddy_up_flutter/shared/widgets/button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    dotenv.loadFromString(
      envString: 'API_BASE_URL=https://api.buddyup.app/api/v1',
    );
    // AuthNotifier reads secure storage on init; stub it as signed-out.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  Future<void> pumpOnboarding(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: '/onboarding',
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (_, _) => const OnboardingScreen(),
        ),
        GoRoute(path: '/feed', builder: (_, _) => const SizedBox()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: ThemeData.dark(useMaterial3: true),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
  }

  bool nextEnabled(WidgetTester tester) =>
      tester.widget<BuddyButton>(find.byType(BuddyButton)).onPressed != null;

  testWidgets(
    'single-select steps highlight the tap and enable Next (step-5 regression)',
    (tester) async {
      await pumpOnboarding(tester);

      // Consent step: three required checkboxes unlock Next.
      final checkboxes = find.byType(Checkbox);
      expect(checkboxes, findsNWidgets(4));
      for (var i = 0; i < 3; i++) {
        await tester.tap(checkboxes.at(i));
        await tester.pump();
      }
      expect(nextEnabled(tester), isTrue, reason: 'consent accepted');
      await tester.tap(find.text('Next'));
      await tester.pump();

      // Profile step: display name + valid username unlock Next.
      expect(find.text('Set up your profile'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(0), 'Jane K');
      await tester.enterText(find.byType(TextFormField).at(1), 'fitness_fan2');
      await tester.pump();
      // Username debounce (500ms) fires; the live check fails soft to
      // 'unknown' in tests, which does not block advancing.
      await tester.pump(const Duration(milliseconds: 700));
      expect(nextEnabled(tester), isTrue, reason: 'profile valid');
      await tester.tap(find.text('Next'));
      await tester.pump();

      // Goals step (multi-select).
      expect(find.text('What are your fitness goals?'), findsOneWidget);
      await tester.tap(find.text('Build Muscle'));
      await tester.pump();
      expect(nextEnabled(tester), isTrue, reason: 'goal selected');
      await tester.tap(find.text('Next'));
      await tester.pump();

      // Activity level (single-select): the reported dead step. The tap
      // must highlight the tile AND enable Next without any other input.
      expect(find.text('What\'s your activity level?'), findsOneWidget);
      await tester.tap(find.text('Moderately Active'));
      await tester.pump();
      expect(
        find.byIcon(Icons.check_circle),
        findsOneWidget,
        reason: 'tapped tile should highlight immediately',
      );
      expect(nextEnabled(tester), isTrue, reason: 'level selected');
      await tester.tap(find.text('Next'));
      await tester.pump();

      // Displayed step 5: preferred workouts must respond the same way.
      expect(find.text('Preferred workouts'), findsOneWidget);
      await tester.tap(find.text('Running'));
      await tester.pump();
      expect(nextEnabled(tester), isTrue, reason: 'workout selected');
    },
  );
}
