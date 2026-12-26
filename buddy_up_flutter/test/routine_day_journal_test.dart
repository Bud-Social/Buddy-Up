import 'package:buddy_up_flutter/core/offline/log_sync.dart';
import 'package:buddy_up_flutter/data/models/routine.dart';
import 'package:buddy_up_flutter/features/routines/models/routine_schedule.dart';
import 'package:buddy_up_flutter/features/routines/providers/routines_provider.dart';
import 'package:buddy_up_flutter/features/routines/widgets/day_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Routine _routine(String id, String name) =>
    Routine(id: id, displayName: name, target: 5, unit: 'km');

class _FakeJournalNotifier extends RoutinesNotifier {
  _FakeJournalNotifier(this._state, this._entries);

  final RoutinesState _state;
  final List<DayLogEntry> _entries;
  String? capturedMood;
  String? capturedText;
  DateTime? capturedDate;

  @override
  RoutinesState build() => _state;

  @override
  Future<List<DayLogEntry>> getDayLogEntries(DateTime date) async => _entries;

  @override
  Future<DayLogEntry?> createDayLogEntry({
    required DateTime date,
    String? mood,
    String? text,
  }) async {
    capturedDate = date;
    capturedMood = mood;
    capturedText = text;
    return DayLogEntry(
      id: 'new1',
      date: routineIsoDate(date),
      mood: mood,
      text: text ?? '',
    );
  }

  @override
  Future<bool> deleteDayLogEntry(String entryId) async => true;

  @override
  Future<bool> uploadDayLogMedia({
    required String logId,
    required String filePath,
    required String kind,
    String caption = '',
    int? durationMs,
    DateTime? capturedAt,
    String? clientId,
    LogSyncMode? syncMode,
  }) async => true;
}

void main() {
  testWidgets('day journal: entries, mood pill, inline player, filtered logs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final todayAt10 = DateTime(now.year, now.month, now.day, 10);
    final yesterdayAt10 = todayAt10.subtract(const Duration(days: 1));
    final rToday = _routine('rt', 'TodayRun');
    final rOld = _routine('ro', 'OldRun');
    final state = RoutinesState(
      routines: [rToday, rOld],
      checkIns: {
        'rt': [
          RoutineCheckIn(
            id: 'ct',
            routine: 'rt',
            occurredAt: todayAt10.toIso8601String(),
          ),
        ],
        'ro': [
          RoutineCheckIn(
            id: 'co',
            routine: 'ro',
            occurredAt: yesterdayAt10.toIso8601String(),
          ),
        ],
      },
    );
    final entries = [
      DayLogEntry(
        id: 'e1',
        date: routineIsoDate(now),
        mood: 'great',
        text: 'Solid day',
        createdAt: todayAt10.toIso8601String(),
      ),
      DayLogEntry(
        id: 'e2',
        date: routineIsoDate(now),
        mood: null,
        text: 'Voice note below',
        media: const [
          DayMedia(
            id: 'm1',
            kind: 'voice',
            fileUrl: 'https://example.com/note.m4a',
            durationMs: 40000,
          ),
        ],
      ),
    ];
    final fake = _FakeJournalNotifier(state, entries);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [routinesProvider.overrideWith(() => fake)],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: DayJournal(state: state)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Strip: index 0 Today, index 1 Tomorrow.
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Tomorrow'), findsOneWidget);

    // Entry card: glowing mood pill (emoji + label) and thoughts.
    expect(find.text('😄 great'), findsOneWidget);
    expect(find.text('Solid day'), findsOneWidget);
    expect(find.text('Add another entry'), findsOneWidget);
    expect(find.byTooltip('Delete entry'), findsWidgets);

    // Inline audio tile: play affordance + seek time labels, no eager player.
    expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);
    expect(find.text('0:00 / 0:40'), findsOneWidget);

    // Logs section is filtered to the selected (today) date.
    expect(find.text('Logs · Today'), findsOneWidget);
    expect(find.textContaining('TodayRun'), findsOneWidget);
    expect(find.textContaining('OldRun'), findsNothing);

    // Save flow: mood + thoughts create ONE entry with the mood label.
    await tester.tap(find.text('🙂'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'Written entry');
    await tester.tap(find.text('Save day'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.capturedMood, 'good');
    expect(fake.capturedText, 'Written entry');
    expect(find.text('Day logged'), findsWidgets);
  });
}
