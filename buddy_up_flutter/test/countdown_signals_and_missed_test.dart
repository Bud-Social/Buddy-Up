import 'dart:typed_data';

import 'package:buddy_up_flutter/features/countdowns/models/countdown_models.dart';
import 'package:buddy_up_flutter/features/countdowns/providers/countdown_provider.dart';
import 'package:buddy_up_flutter/features/countdowns/repositories/countdown_repository.dart';
import 'package:buddy_up_flutter/features/countdowns/screens/countdowns_screen.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Dio adapter that always fails, simulating an offline/test environment
/// with no backend behind the signals endpoint.
class _ThrowingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
      error: 'offline',
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeCountdownsNotifier extends CountdownsNotifier {
  final List<UserCountdown> initialCountdowns;

  _FakeCountdownsNotifier({this.initialCountdowns = const []});

  String? capturedCountdownType;
  String? capturedUnit;
  String? capturedStartDate;
  String? capturedAutoAdvanceSignal;
  String? capturedVisibility;
  Map<String, dynamic>? capturedUpdateRequest;

  @override
  CountdownsState build() => CountdownsState(
    templates: const [
      CountdownTemplate(
        id: 't1',
        code: 'sobriety',
        title: 'Sobriety',
        icon: 'S',
      ),
      CountdownTemplate(
        id: 't-custom',
        code: 'custom',
        title: 'Custom',
        icon: 'C',
      ),
    ],
    countdowns: initialCountdowns,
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
  }) async {
    capturedCountdownType = countdownType;
    capturedUnit = unit;
    capturedStartDate = startDate;
    capturedAutoAdvanceSignal = autoAdvanceSignal;
    capturedVisibility = visibility;
    return const UserCountdown(id: 'new-1', displayReason: 'Created');
  }

  @override
  Future<bool> update(String id, UpdateUserCountdown data) async {
    capturedUpdateRequest = data.toRequestJson();
    return true;
  }
}

void main() {
  group('UserCountdown missed/current-run parsing', () {
    test('parses missed_checkins and current_run_checkins', () {
      final countdown = UserCountdown.fromJson({
        'id': 'c1',
        'missed_checkins': 3,
        'current_run_checkins': 5,
      });

      expect(countdown.missedCheckins, 3);
      expect(countdown.currentRunCheckins, 5);
    });

    test('missed fields default to 0 when absent (older payloads)', () {
      final countdown = UserCountdown.fromJson({'id': 'c1'});

      expect(countdown.missedCheckins, 0);
      expect(countdown.currentRunCheckins, 0);
    });
  });

  group('auto_advance_signal request payloads', () {
    test('create includes auto_advance_signal when set (automatic)', () {
      final request = const CreateUserCountdown(
        templateId: 't1',
        countdownType: 'automatic',
        unit: 'days',
        autoAdvanceSignal: 'gym_checkin',
        visibility: 'public',
        startDate: '2026-01-01',
      ).toRequestJson();

      expect(request['auto_advance_signal'], 'gym_checkin');
      expect(request['countdown_type'], 'automatic');
      expect(request['visibility'], 'public');
      expect(request['start_date'], '2026-01-01');
    });

    test('create omits auto_advance_signal when null (manual)', () {
      final request = const CreateUserCountdown(
        templateId: 't1',
        countdownType: 'manual',
      ).toRequestJson();

      expect(request.containsKey('auto_advance_signal'), isFalse);
    });

    test(
      'update sends empty string to clear signal when switching to manual',
      () {
        final request = const UpdateUserCountdown(
          countdownType: 'manual',
          autoAdvanceSignal: '',
        ).toRequestJson();

        expect(request['countdown_type'], 'manual');
        expect(request['auto_advance_signal'], '');
      },
    );

    test('update includes signal for automatic and omits it when null', () {
      expect(
        const UpdateUserCountdown(
          countdownType: 'automatic',
          autoAdvanceSignal: 'activity_walk',
        ).toRequestJson()['auto_advance_signal'],
        'activity_walk',
      );
      expect(
        const UpdateUserCountdown(
          customReason: 'New reason',
        ).toRequestJson().containsKey('auto_advance_signal'),
        isFalse,
      );
    });
  });

  group('fetchSignals', () {
    test('unwraps the signals envelope into (key, label) pairs', () {
      final signals = CountdownsNotifier.parseCountdownSignals({
        'success': true,
        'data': [
          {'key': 'activity_walk', 'label': 'A logged walk', 'unit': 'days'},
          {'key': 'gym_checkin', 'label': 'A gym check-in', 'unit': 'days'},
          {'label': 'no key', 'unit': 'days'},
        ],
        'message': 'Signals.',
      });

      expect(signals, [
        (key: 'activity_walk', label: 'A logged walk'),
        (key: 'gym_checkin', label: 'A gym check-in'),
      ]);
    });

    test('empty/junk payload falls back to the known signals', () {
      expect(
        CountdownsNotifier.parseCountdownSignals({'success': true, 'data': []}),
        fallbackCountdownSignals,
      );
      expect(fallbackCountdownSignals.length, 8);
      expect(
        fallbackCountdownSignals.map((s) => s.key),
        containsAll([
          'calendar_day',
          'calendar_hour',
          'activity_walk',
          'activity_run',
          'activity_cycle',
          'activity_hike',
          'gym_checkin',
          'workout_logged',
        ]),
      );
    });

    test(
      'repository failure (dio throws) falls back to the known signals',
      () async {
        final dio = Dio(BaseOptions(baseUrl: 'http://test.invalid'))
          ..httpClientAdapter = _ThrowingAdapter();
        final container = ProviderContainer(
          overrides: [
            countdownRepositoryProvider.overrideWith(
              (_) => CountdownRepository(dio),
            ),
          ],
        );
        addTearDown(container.dispose);

        final signals = await container
            .read(countdownsProvider.notifier)
            .fetchSignals();

        expect(signals, fallbackCountdownSignals);
      },
    );
  });

  group('countdown card missed display', () {
    testWidgets('collapsed sub-line shows started date and missed count; '
        'expanded shows Missed chip for manual', (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            countdownsProvider.overrideWith(
              () => _FakeCountdownsNotifier(
                initialCountdowns: const [
                  UserCountdown(
                    id: 'c1',
                    displayReason: 'Sobriety',
                    countdownType: 'manual',
                    unit: 'days',
                    currentCount: 3,
                    startDate: '2026-01-01',
                    missedCheckins: 2,
                    currentRunCheckins: 3,
                  ),
                ],
              ),
            ),
            unreadCountProvider.overrideWith((ref) async => 0),
          ],
          child: const MaterialApp(home: CountdownsScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Started Jan 1, 2026'), findsOneWidget);
      expect(find.text('· 2 missed'), findsOneWidget);

      await tester.tap(find.text('Sobriety'));
      await tester.pump();

      expect(find.text('Missed: 2'), findsOneWidget);
    });
  });

  group('create sheet', () {
    testWidgets('shows Automatic + signal dropdown after tapping Automatic, '
        'and submits signal/type/unit/start/visibility', (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final fake = _FakeCountdownsNotifier();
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

      await tester.tap(find.widgetWithIcon(FloatingActionButton, Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('New Countdown'), findsOneWidget);
      expect(find.text('How it advances'), findsOneWidget);
      expect(find.text('Manual check-ins'), findsOneWidget);
      expect(find.text('Automatic'), findsOneWidget);
      // Manual default: no signal dropdown yet.
      expect(find.text('Choose a signal'), findsNothing);

      await tester.ensureVisible(find.text('Automatic'));
      await tester.tap(find.text('Automatic'));
      await tester.pumpAndSettle();

      // Signal dropdown appears (fake fetchSignals returns the fallback six
      // with no network), prompting for a choice.
      expect(find.text('Advance signal'), findsOneWidget);
      expect(find.text('Choose a signal'), findsOneWidget);
      expect(
        find.text('Pick what should advance this countdown.'),
        findsOneWidget,
      );

      final signalDropdown = find.byWidgetPredicate(
        (w) => w is DropdownButtonFormField<String>,
      );
      await tester.ensureVisible(signalDropdown);
      await tester.pumpAndSettle();
      await tester.tap(signalDropdown);
      await tester.pumpAndSettle();
      expect(find.text('A logged walk'), findsWidgets);
      expect(find.text('A gym check-in'), findsWidgets);

      await tester.tap(find.text('A gym check-in').last);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Advances automatically on A gym check-in'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Sobriety'));
      await tester.tap(find.text('Sobriety'));
      await tester.pump();

      await tester.ensureVisible(find.text('Create'));
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(fake.capturedCountdownType, 'automatic');
      expect(fake.capturedAutoAdvanceSignal, 'gym_checkin');
      expect(fake.capturedUnit, 'days');
      expect(fake.capturedVisibility, 'private');
      expect(fake.capturedStartDate, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });
  });

  group('edit sheet', () {
    testWidgets('switching automatic to manual clears the signal on save', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final fake = _FakeCountdownsNotifier(
        initialCountdowns: const [
          UserCountdown(
            id: 'c-auto',
            displayReason: 'Gym streak',
            countdownType: 'automatic',
            unit: 'days',
            currentCount: 4,
            autoAdvanceSignal: 'activity_walk',
            startDate: '2026-01-01',
          ),
        ],
      );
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

      await tester.tap(find.text('Gym streak'));
      await tester.pump();
      await tester.ensureVisible(find.text('Edit'));
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Countdown'), findsOneWidget);
      // Prefilled from the countdown: automatic + its signal selected.
      expect(find.text('A logged walk'), findsOneWidget);

      await tester.ensureVisible(find.text('Manual check-ins'));
      await tester.tap(find.text('Manual check-ins'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(fake.capturedUpdateRequest?['countdown_type'], 'manual');
      expect(fake.capturedUpdateRequest?['auto_advance_signal'], '');
    });
  });
}
