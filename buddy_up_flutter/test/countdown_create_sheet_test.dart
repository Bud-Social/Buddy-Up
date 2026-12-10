import 'package:buddy_up_flutter/features/countdowns/models/countdown_models.dart';
import 'package:buddy_up_flutter/features/countdowns/providers/countdown_provider.dart';
import 'package:buddy_up_flutter/features/countdowns/screens/countdowns_screen.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCountdownsNotifier extends CountdownsNotifier {
  _FakeCountdownsNotifier({
    this.initialTemplates = _defaultTemplates,
    this.initialError,
  });

  static const _defaultTemplates = [
    CountdownTemplate(
      id: 't-sobriety',
      code: 'sobriety',
      title: 'Sobriety',
      icon: '💧',
      color: '#EF4444',
    ),
    CountdownTemplate(
      id: 't-gym',
      code: 'gym_attendance',
      title: 'Gym attendance',
      icon: '🏋️',
      color: '#3B82F6',
    ),
  ];

  static const _defaultCountdowns = [
    // Already active on the Sobriety template: that card must be disabled.
    UserCountdown(
      id: 'c-active-template',
      templateId: 't-sobriety',
      displayReason: 'Existing sobriety',
      countdownType: 'manual',
      unit: 'days',
      currentCount: 2,
      targetCount: 10,
    ),
    UserCountdown(
      id: 'c-active-custom',
      customReason: 'No coffee',
      displayReason: 'No coffee',
      countdownType: 'manual',
      unit: 'days',
      currentCount: 1,
    ),
  ];

  final List<CountdownTemplate> initialTemplates;
  final String? initialError;

  String? capturedTemplateId;
  String? capturedCustomReason;

  @override
  CountdownsState build() => CountdownsState(
    templates: initialTemplates,
    countdowns: _defaultCountdowns,
    error: initialError,
  );

  void setLoading(bool value) => state = state.copyWith(isLoading: value);

  @override
  Future<void> load({bool? isActive}) async {}

  @override
  Future<List<({String key, String label})>> fetchSignals() async =>
      fallbackCountdownSignals;

  @override
  Future<UserCountdown?> create({
    required String templateId,
    String? customReason,
    String countdownType = 'manual',
    String unit = 'days',
    int targetCount = 0,
    String? startDate,
    String? autoAdvanceSignal,
    String? visibility,
    String direction = 'forward',
    String? targetDate,
    String? targetMode,
  }) async {
    capturedTemplateId = templateId;
    capturedCustomReason = customReason;
    return const UserCountdown(id: 'new-1', displayReason: 'Created');
  }
}

Future<_FakeCountdownsNotifier> _pumpScreen(
  WidgetTester tester,
  _FakeCountdownsNotifier fake,
) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        countdownsProvider.overrideWith(() => fake),
        unreadCountProvider.overrideWith((ref) async => 0),
      ],
      child: const MaterialApp(home: CountdownsScreen()),
    ),
  );
  await tester.pump();
  return fake;
}

Future<void> _openCreateSheet(WidgetTester tester) async {
  await tester.tap(find.widgetWithIcon(FloatingActionButton, Icons.add));
  await tester.pumpAndSettle();
  expect(find.text('New Countdown'), findsOneWidget);
}

FilledButton _createButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Create'));

void main() {
  group('create sheet template row', () {
    testWidgets('shows template cards, Other card, and disables an '
        'already-active template with an Active ribbon', (tester) async {
      final fake = await _pumpScreen(tester, _FakeCountdownsNotifier());
      await _openCreateSheet(tester);

      expect(find.text('Sobriety'), findsOneWidget);
      expect(find.text('Gym attendance'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      // Scoped to the sheet: the screen behind it has an 'Active' filter chip.
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Active'),
        ),
        findsOneWidget,
      );

      // Tapping the owned Sobriety card must not select it: Create stays
      // disabled.
      await tester.tap(find.text('Sobriety'));
      await tester.pump();
      expect(_createButton(tester).onPressed, isNull);

      // An unowned template selects normally and enables Create.
      await tester.tap(find.text('Gym attendance'));
      await tester.pump();
      expect(_createButton(tester).onPressed, isNotNull);
      expect(fake.capturedTemplateId, isNull);
    });

    testWidgets('Other reveals the custom typer; a normalized duplicate '
        'of an active custom reason warns and disables Create', (tester) async {
      final fake = await _pumpScreen(tester, _FakeCountdownsNotifier());
      await _openCreateSheet(tester);

      await tester.tap(find.text('Other'));
      await tester.pump();

      expect(find.text('e.g. Days without coffee'), findsOneWidget);

      // 'No coffee' is an active custom countdown; case/whitespace
      // differences must still count as a duplicate.
      await tester.enterText(find.byType(TextField).first, '  no   COFFEE ');
      await tester.pump();

      expect(
        find.text('You already have an active countdown with this reason.'),
        findsOneWidget,
      );
      expect(_createButton(tester).onPressed, isNull);

      await tester.enterText(find.byType(TextField).first, 'Morning pages');
      await tester.pump();

      expect(
        find.text('You already have an active countdown with this reason.'),
        findsNothing,
      );
      expect(_createButton(tester).onPressed, isNotNull);

      await tester.ensureVisible(find.text('Create'));
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      // No custom platform template in the fake list: Other sends an
      // empty template id with the typed reason.
      expect(fake.capturedTemplateId, '');
      expect(fake.capturedCustomReason, 'Morning pages');
    });

    testWidgets('automatic section labels the cadence per unit', (
      tester,
    ) async {
      await _pumpScreen(tester, _FakeCountdownsNotifier());
      await _openCreateSheet(tester);

      await tester.ensureVisible(find.text('Automatic'));
      await tester.tap(find.text('Automatic'));
      await tester.pumpAndSettle();
      expect(find.text('Advances once per day'), findsOneWidget);
      expect(find.text('Advances once per hour'), findsNothing);

      // Switch the manual unit to hours, then back to automatic.
      await tester.ensureVisible(find.text('Manual check-ins'));
      await tester.tap(find.text('Manual check-ins'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hours'));
      await tester.tap(find.text('Hours'));
      await tester.pump();
      await tester.ensureVisible(find.text('Automatic'));
      await tester.tap(find.text('Automatic'));
      await tester.pumpAndSettle();

      expect(find.text('Advances once per hour'), findsOneWidget);
      expect(find.text('Advances once per day'), findsNothing);
    });

    testWidgets('empty templates show the empty state but keep Other', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeCountdownsNotifier(initialTemplates: const []),
      );
      await _openCreateSheet(tester);

      expect(find.text('No templates available'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
    });

    testWidgets('failed template load shows error + retry in the sheet', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        _FakeCountdownsNotifier(
          initialTemplates: const [],
          initialError: 'Could not load countdowns.',
        ),
      );
      await _openCreateSheet(tester);

      expect(find.text('Could not load templates.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Retry'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('loading templates show the skeleton row', (tester) async {
      final fake = await _pumpScreen(
        tester,
        _FakeCountdownsNotifier(initialTemplates: const []),
      );
      await _openCreateSheet(tester);
      expect(find.text('No templates available'), findsOneWidget);

      fake.setLoading(true);
      // Bounded pumps: the Create button shows a spinner while loading,
      // so pumpAndSettle would never settle here.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.byKey(const ValueKey('template-loading-skeleton')),
        findsOneWidget,
      );
    });
  });
}
