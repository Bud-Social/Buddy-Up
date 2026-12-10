import 'package:buddy_up_flutter/features/countdowns/models/countdown_colors.dart';
import 'package:buddy_up_flutter/features/countdowns/models/countdown_models.dart';
import 'package:buddy_up_flutter/features/countdowns/providers/countdown_provider.dart';
import 'package:buddy_up_flutter/features/countdowns/screens/countdowns_screen.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCountdownsNotifier extends CountdownsNotifier {
  @override
  CountdownsState build() => const CountdownsState(
    templates: [
      CountdownTemplate(
        id: 't1',
        code: 'sobriety',
        title: 'Sobriety',
        icon: '💧',
        color: '#EF4444',
        category: 'health',
        defaultTarget: 90,
        unit: 'days',
      ),
      CountdownTemplate(id: 't2', code: 'custom', title: 'Custom', icon: 'C'),
    ],
  );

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
  }) async => const UserCountdown(id: 'new-1', displayReason: 'Created');
}

void main() {
  group('targetDatePreview', () {
    final now = DateTime(2027, 3, 1, 10, 30);

    test('days: counts calendar days to the target date', () {
      expect(
        targetDatePreview(DateTime(2027, 3, 2), 'days', now),
        '1 day from now · counts down to 2 Mar 2027',
      );
      expect(
        targetDatePreview(DateTime(2027, 5, 16), 'days', now),
        '76 days from now · counts down to 16 May 2027',
      );
    });

    test('days: today or past returns null', () {
      expect(
        targetDatePreview(DateTime(2027, 3, 1, 23, 59), 'days', now),
        isNull,
      );
      expect(targetDatePreview(DateTime(2027, 2, 28), 'days', now), isNull);
    });

    test('hours: counts whole hours and includes the time', () {
      expect(
        targetDatePreview(DateTime(2027, 3, 1, 11, 30), 'hours', now),
        '1 hour from now · counts down to 1 Mar 2027, 11:30',
      );
      expect(
        targetDatePreview(DateTime(2027, 3, 2, 12, 30), 'hours', now),
        '26 hours from now · counts down to 2 Mar 2027, 12:30',
      );
    });

    test('hours: now or past returns null', () {
      expect(targetDatePreview(now, 'hours', now), isNull);
      expect(
        targetDatePreview(DateTime(2027, 3, 1, 9, 30), 'hours', now),
        isNull,
      );
      // Under an hour away floors to 0 hours: not a valid future target.
      expect(
        targetDatePreview(DateTime(2027, 3, 1, 11, 0), 'hours', now),
        isNull,
      );
    });
  });

  group('compatibleSignals / resolveCompatibleSignal', () {
    test('days accept calendar_day, activities, gym and workout signals', () {
      final keys = compatibleSignals(
        fallbackCountdownSignals,
        'days',
      ).map((s) => s.key).toList();
      expect(
        keys,
        containsAll([
          'calendar_day',
          'activity_walk',
          'activity_run',
          'activity_cycle',
          'activity_hike',
          'gym_checkin',
          'workout_logged',
        ]),
      );
      expect(keys, isNot(contains('calendar_hour')));
    });

    test('hours accept only calendar_hour', () {
      final keys = compatibleSignals(
        fallbackCountdownSignals,
        'hours',
      ).map((s) => s.key).toList();
      expect(keys, ['calendar_hour']);
    });

    test('switching unit revalidates to the time-passing signal', () {
      expect(
        resolveCompatibleSignal(
          fallbackCountdownSignals,
          'hours',
          'activity_walk',
        ),
        'calendar_hour',
      );
      expect(
        resolveCompatibleSignal(
          fallbackCountdownSignals,
          'days',
          'calendar_hour',
        ),
        'calendar_day',
      );
      expect(
        resolveCompatibleSignal(
          fallbackCountdownSignals,
          'days',
          'gym_checkin',
        ),
        'gym_checkin',
      );
      // Nothing picked yet stays unpicked.
      expect(
        resolveCompatibleSignal(fallbackCountdownSignals, 'hours', null),
        isNull,
      );
    });
  });

  group('target date payloads and models', () {
    test('create in date mode sends target_date, mode, direction, count 0', () {
      final request = const CreateUserCountdown(
        templateId: 't1',
        countdownType: 'manual',
        unit: 'days',
        direction: 'backward',
        targetDate: '2027-06-12T00:00:00.000',
        targetMode: 'date',
      ).toRequestJson();

      expect(request['direction'], 'backward');
      expect(request['target_date'], '2027-06-12T00:00:00.000');
      expect(request['target_mode'], 'date');
      expect(request['target_count'], 0);
    });

    test('update sends direction and target fields when set', () {
      final request = const UpdateUserCountdown(
        direction: 'backward',
        targetDate: '2027-06-12T00:00:00.000',
        targetMode: 'date',
        targetCount: 0,
      ).toRequestJson();

      expect(request['direction'], 'backward');
      expect(request['target_mode'], 'date');
      expect(request['target_count'], 0);
    });

    test('UserCountdown parses target_date/target_mode with sane defaults', () {
      final dated = UserCountdown.fromJson({
        'id': 'c1',
        'target_date': '2027-06-12T00:00:00Z',
        'target_mode': 'date',
      });
      expect(dated.targetDate, '2027-06-12T00:00:00Z');
      expect(dated.targetMode, 'date');

      final plain = UserCountdown.fromJson({'id': 'c2'});
      expect(plain.targetDate, isNull);
      expect(plain.targetMode, 'none');
    });

    test('CountdownTemplate parses category, defaulting to habits', () {
      final health = CountdownTemplate.fromJson({
        'id': 't1',
        'code': 'gym_attendance',
        'category': 'health',
      });
      expect(health.category, 'health');
      expect(CountdownTemplate.fromJson({'id': 't2'}).category, 'habits');
    });

    test(
      'groupTemplatesByCategory orders groups and folds unknowns to Other',
      () {
        final groups = groupTemplatesByCategory(const [
          CountdownTemplate(id: '1', category: 'events'),
          CountdownTemplate(id: '2', category: 'health'),
          CountdownTemplate(id: '3', category: 'mystery'),
          CountdownTemplate(id: '4'),
        ]);

        expect(groups.map((g) => g.label), [
          'Health',
          'Habits',
          'Events',
          'Other',
        ]);
        expect(groups.last.templates.single.id, '3');
        expect(groups[1].templates.single.id, '4');
      },
    );
  });

  group('create sheet target controls', () {
    testWidgets('shows Direction and Target type segmented controls', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            countdownsProvider.overrideWith(() => _FakeCountdownsNotifier()),
            unreadCountProvider.overrideWith((ref) async => 0),
          ],
          child: const MaterialApp(home: CountdownsScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.widgetWithIcon(FloatingActionButton, Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('Direction'), findsOneWidget);
      expect(find.text('Count up'), findsOneWidget);
      expect(find.text('Count down'), findsOneWidget);
      expect(find.text('Target type'), findsOneWidget);
      expect(find.text('Number'), findsOneWidget);
      expect(find.text('Future date'), findsOneWidget);
      // Grouped template header + default-target chip.
      expect(find.text('Health'), findsOneWidget);
      expect(find.text('Target 90 days'), findsOneWidget);

      await tester.ensureVisible(find.text('Future date'));
      await tester.tap(find.text('Future date'));
      await tester.pump();

      expect(find.text('Pick a future date'), findsOneWidget);
    });
  });
}
