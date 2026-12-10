import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buddy_up_flutter/core/auth/auth_provider.dart';
import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/models/live.dart';
import 'package:buddy_up_flutter/data/repositories/live_repository.dart';
import 'package:buddy_up_flutter/features/live/providers/live_provider.dart';
import 'package:buddy_up_flutter/features/live/providers/live_session_provider.dart';
import 'package:buddy_up_flutter/features/live/screens/live_browser_screen.dart';
import 'package:buddy_up_flutter/features/live/widgets/instant_live_sheet.dart';
import 'package:buddy_up_flutter/features/live/widgets/pip_live_overlay.dart';

class _FakeLiveRepository extends Fake implements LiveRepository {
  Map<String, dynamic>? startedWith;
  Object? startError;

  @override
  Future<dynamic> getCategories() async {
    return {
      'success': true,
      'data': [
        {
          'value': 'strength',
          'label': 'Strength',
          'icon': 'dumbbell',
          'color': '#ef4444',
        },
        {
          'value': 'yoga',
          'label': 'Yoga',
          'icon': 'flower-2',
          'color': '#8b5cf6',
        },
      ],
    };
  }

  @override
  Future<dynamic> startLive(Map<String, dynamic> data) async {
    startedWith = data;
    if (startError != null) throw startError!;
    return {
      'data': {
        'live': {'id': 'live-123', 'title': 'Instant Live'},
        'credentials': {
          'agora': {'appId': 'a', 'channel': 'c'},
          'livekit': {'url': '', 'room': '', 'token': ''},
        },
      },
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseLiveCategories', () {
    test('parses the server {value,label,icon,color} rows', () {
      final parsed = parseLiveCategoriesForTest({
        'success': true,
        'data': [
          {
            'value': 'nutrition_talk',
            'label': 'Nutrition Talk',
            'icon': 'salad',
            'color': '#22c55e',
          },
          {'value': 'q&a', 'label': 'Q&A', 'icon': 'x', 'color': '#000000'},
          {'label': 'no value'}, // skipped
        ],
      });
      expect(parsed.map((c) => c.value), ['nutrition_talk', 'q&a']);
      expect(parsed.first.label, 'Nutrition Talk');
      expect(parsed.first.icon, 'salad');
      expect(parsed.first.color, '#22c55e');
    });

    test('accepts bare string rows and empty payloads', () {
      expect(parseLiveCategoriesForTest(['strength']).single.label, 'Strength');
      expect(parseLiveCategoriesForTest(null), isEmpty);
      expect(fallbackLiveCategories(), isNotEmpty);
      expect(fallbackLiveCategories().first.value, 'strength');
    });
  });

  group('LiveCategoryChips theme tokens', () {
    Future<ChoiceChip> pumpChips(
      WidgetTester tester,
      ThemeData theme,
      String finderText,
    ) async {
      String? selected = 'yoga';
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: LiveCategoryChips(
              categories: const [
                LiveCategory(value: 'strength', label: 'Strength'),
                LiveCategory(value: 'yoga', label: 'Yoga'),
              ],
              selected: selected,
              onSelected: (v) => selected = v,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final chipFinder = find.ancestor(
        of: find.text(finderText),
        matching: find.byType(ChoiceChip),
      );
      return tester.widget<ChoiceChip>(chipFinder);
    }

    testWidgets('light theme: primary/onPrimary selected, tokens unselected', (
      tester,
    ) async {
      final theme = buildBuddyLightTheme();
      final cs = theme.colorScheme;
      final selectedChip = await pumpChips(tester, theme, 'Yoga');
      expect(selectedChip.selectedColor, cs.primary);
      expect(selectedChip.backgroundColor, cs.surfaceContainerHighest);
      expect(selectedChip.side?.color, cs.primary);
      final selectedLabel = selectedChip.label as Text;
      expect(selectedLabel.style?.color, cs.onPrimary);

      final unselectedChip = await pumpChips(tester, theme, 'Strength');
      expect(unselectedChip.backgroundColor, cs.surfaceContainerHighest);
      expect(unselectedChip.side?.color, cs.outlineVariant);
      final unselectedLabel = unselectedChip.label as Text;
      expect(unselectedLabel.style?.color, cs.onSurfaceVariant);
    });

    testWidgets('dark theme: same token contract', (tester) async {
      final theme = buildBuddyTheme();
      final cs = theme.colorScheme;
      final selectedChip = await pumpChips(tester, theme, 'Yoga');
      expect(selectedChip.selectedColor, cs.primary);
      expect(selectedChip.backgroundColor, cs.surfaceContainerHighest);
      final selectedLabel = selectedChip.label as Text;
      expect(selectedLabel.style?.color, cs.onPrimary);

      final unselectedChip = await pumpChips(tester, theme, 'Strength');
      expect(unselectedChip.side?.color, cs.outlineVariant);
      final unselectedLabel = unselectedChip.label as Text;
      expect(unselectedLabel.style?.color, cs.onSurfaceVariant);
    });
  });

  group('InstantLiveSheet', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    Future<_FakeLiveRepository> pumpSheet(WidgetTester tester) async {
      final fake = _FakeLiveRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveRepositoryProvider.overrideWithValue(fake),
            liveCategoriesProvider.overrideWith(
              (ref) async => const [
                LiveCategory(value: 'strength', label: 'Strength'),
                LiveCategory(value: 'yoga', label: 'Yoga'),
              ],
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InstantLiveSheet(onLiveStarted: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      return fake;
    }

    testWidgets('shows preflight rows, quality/category/access/consent', (
      tester,
    ) async {
      await pumpSheet(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Go live instantly'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Microphone'), findsOneWidget);
      for (final q in ['Auto', '720p', '1080p']) {
        expect(find.text(q), findsOneWidget);
      }
      expect(find.text('Strength'), findsOneWidget);
      expect(find.text('Yoga'), findsOneWidget);
      expect(find.text('Public'), findsOneWidget);
      expect(find.text('Buddies'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
      expect(find.text('Publish replay'), findsOneWidget);
      expect(find.text('Private master'), findsOneWidget);
      expect(find.text('Leave blank — Instant Live'), findsOneWidget);
    });

    testWidgets('blank title submits an empty-title payload', (tester) async {
      String? startedId;
      final fake = _FakeLiveRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveRepositoryProvider.overrideWithValue(fake),
            liveCategoriesProvider.overrideWith(
              (ref) async => const [
                LiveCategory(value: 'strength', label: 'Strength'),
              ],
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InstantLiveSheet(onLiveStarted: (id) => startedId = id),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.ensureVisible(find.text('Go live'));
      await tester.tap(find.text('Go live'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(startedId, 'live-123');
      expect(fake.startedWith, isNotNull);
      expect(fake.startedWith!['title'], '');
      expect(fake.startedWith!['category'], 'strength');
      expect(fake.startedWith!['access'], 'public');
      expect(fake.startedWith!['recording_consent'], 'auto_record');
    });
  });

  group('PipLiveCard', () {
    testWidgets('track-less session renders avatar fallback; expand fires', (
      tester,
    ) async {
      var expanded = 0;
      var closed = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildBuddyLightTheme(),
          home: Scaffold(
            body: Center(
              child: PipLiveCard(
                session: const PipSessionData(
                  liveId: 'l1',
                  title: 'Morning Yoga',
                  hostName: 'Hosty',
                  hostAvatarUrl: '',
                  viewerCount: 42,
                  lastChatMessage: 'hello chat',
                ),
                onClose: () => closed++,
                onExpand: () => expanded++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Avatar fallback (no VideoTrackRenderer without a track).
      expect(find.byIcon(Icons.person), findsOneWidget);
      expect(find.byType(lk.VideoTrackRenderer), findsNothing);
      expect(find.text('Morning Yoga'), findsOneWidget);
      expect(find.text('42'), findsWidgets);
      expect(find.text('hello chat'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.open_in_full));
      await tester.pump();
      expect(expanded, 1);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(closed, 1);
    });
  });

  group('LiveSessionController', () {
    test('register/detach keeps the room; endSession clears it', () async {
      final container = ProviderContainer(
        overrides: [accessTokenProvider.overrideWithValue('')],
      );
      addTearDown(container.dispose);
      final controller = container.read(liveSessionProvider.notifier);
      final room = lk.Room();

      controller.registerRoom(
        room: room,
        liveId: 'live-1',
        isHost: true,
        title: 'Yoga',
        hostName: 'Hosty',
      );
      var state = container.read(liveSessionProvider);
      expect(state.hasSession, isTrue);
      expect(identical(state.room, room), isTrue);
      expect(state.isHost, isTrue);
      expect(state.tiles, isEmpty); // no participants on a fresh room

      // Screen dispose path: detach, never disconnect.
      controller.detachScreen();
      state = container.read(liveSessionProvider);
      expect(identical(state.room, room), isTrue);
      expect(state.roomScreenAttached, isFalse);

      // Explicit end is the disconnect path.
      await controller.endSession();
      state = container.read(liveSessionProvider);
      expect(state.hasSession, isFalse);
      expect(state.room, isNull);
    });

    test('buildLiveTiles is empty for a null room', () {
      expect(buildLiveTiles(null), isEmpty);
    });
  });
}
