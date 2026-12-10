import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/data/models/live.dart';
import 'package:buddy_up_flutter/features/live/providers/live_parse.dart';
import 'package:buddy_up_flutter/features/live/widgets/live_card.dart';

/// A row shaped exactly like the server's `BuddyLiveSerializer` output:
/// snake_case keys, null timestamps for a not-yet-started live, int counts,
/// explicit nulls for unset optionals.
Map<String, dynamic> liveJson(
  String id, {
  Map<String, dynamic> overrides = const {},
}) {
  return {
    'id': id,
    'host': {
      'user_id': 'u1',
      'username': 'host',
      'display_name': 'Host',
      'avatar_url': '',
      'verification_status': 'none',
    },
    'title': 'Live $id',
    'audience_note': '',
    'live_type': 'open_sweat',
    'category': 'yoga',
    'content_rating': 'general',
    'access': 'public',
    'artifact_fee': null,
    'member_fee_artifacts': null,
    'non_member_fee_artifacts': null,
    'linked_event_id': null,
    'gym_id': null,
    'community_id': null,
    'community_name': '',
    'status': 'live',
    'started_at': null,
    'ended_at': null,
    'scheduled_for': null,
    'viewer_peak': 12,
    'unique_viewers': 3,
    'replay_views': 1,
    'replay_url': '',
    'replay_saved': false,
    'mux_status': 'not_created',
    'mux_playback_id': '',
    'co_hosts': <String>[],
    'is_recurring': false,
    'recurrence_rule': '',
    'equipment_list': <String>[],
    'recording_consent': 'auto_record',
    'recording_status': 'not_recorded',
    'watermark_status': '',
    'watermarked_replay_url': '',
    'viewer_count': 7,
    'is_joined': false,
    'has_rsvped': false,
    'rsvp_reminder_minutes': null,
    'rsvp_count': 2,
    'created_at': '2026-01-01T00:00:00Z',
    'updated_at': '2026-01-01T00:00:00Z',
    ...overrides,
  };
}

BuddyLive live({
  String status = 'live',
  bool replaySaved = false,
  String replayUrl = '',
  String? scheduledFor,
  String? startedAt,
  String? endedAt,
  bool hasRsvped = false,
  int viewerCount = 42,
}) {
  return BuddyLive(
    id: 'l1',
    host: const BuddyLiveHost(username: 'host', displayName: 'Hosty'),
    title: 'Morning Yoga',
    category: 'yoga',
    liveType: 'open_sweat',
    status: status,
    viewerCount: viewerCount,
    replaySaved: replaySaved,
    replayUrl: replayUrl,
    scheduledFor: scheduledFor,
    startedAt: startedAt,
    endedAt: endedAt,
    hasRsvped: hasRsvped,
    createdAt: '2026-01-01T00:00:00Z',
  );
}

Widget wrapCard(
  BuddyLive value, {
  VoidCallback? onTap,
  Future<void> Function(String)? onRsvp,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: LiveCard(live: value, onTap: onTap, onRsvp: onRsvp),
      ),
    ),
  );
}

void main() {
  group('parseLiveListForTest envelope shapes', () {
    test('standard envelope', () {
      final raw = {
        'success': true,
        'data': [liveJson('1'), liveJson('2')],
        'pagination': {
          'next': 'https://api/lives/browse/?cursor=abc',
          'has_next': true,
        },
      };
      final parsed = parseLiveListForTest(raw);
      expect(parsed.map((l) => l.id), ['1', '2']);
    });

    test('bare list', () {
      expect(parseLiveListForTest([liveJson('1')]).single.id, '1');
    });

    test('DRF results page', () {
      final raw = {
        'results': [liveJson('9')],
      };
      expect(parseLiveListForTest(raw).single.id, '9');
    });

    test('double-wrapped envelope', () {
      final raw = {
        'data': {
          'data': [liveJson('3')],
        },
      };
      expect(parseLiveListForTest(raw).single.id, '3');
    });

    test('malformed row is skipped, valid rows survive', () {
      final raw = {
        'data': [
          liveJson('ok'),
          {'id': 'broken'}, // no host/title -> fromJson throws
          'not-a-map',
          liveJson('ok2'),
        ],
      };
      expect(parseLiveListForTest(raw).map((l) => l.id), ['ok', 'ok2']);
    });

    test('missing/empty payloads parse to empty, never throw', () {
      expect(parseLiveListForTest(null), isEmpty);
      expect(parseLiveListForTest({}), isEmpty);
      expect(parseLiveListForTest({'data': null}), isEmpty);
      expect(parseLiveListForTest({'data': 'oops'}), isEmpty);
    });

    test('detail parser unwraps envelope', () {
      final parsed = parseLiveDetailForTest({'data': liveJson('d1')});
      expect(parsed.id, 'd1');
    });

    // Regression: the server sends snake_case; the model must map every
    // wire key or parseLiveList silently skips every row.
    test('serializer-shaped snake_case payload parses fully', () {
      final parsed = parseLiveListForTest({
        'data': [
          liveJson(
            'snake1',
            overrides: {
              'status': 'ended',
              'live_type': 'gym_live',
              'started_at': '2026-03-09T10:00:00Z',
              'ended_at': '2026-03-09T10:45:00Z',
              'scheduled_for': '2026-03-09T09:00:00Z',
              'gym_id': 'gym-9',
              'equipment_list': ['mat', 'band'],
              'viewer_peak': 42,
              'viewer_count': 17,
              'replay_url': 'https://example.com/replay.mp4',
              'replay_saved': true,
              'mux_playback_id': 'mux123',
              'has_rsvped': true,
              'rsvp_count': 5,
              'is_recurring': true,
              'recording_status': 'ready',
              'watermark_status': 'ready',
              'watermarked_replay_url': 'https://example.com/wm.mp4',
            },
          ),
          liveJson('snake2'), // null timestamps / counts stay sane
        ],
      });
      expect(parsed.map((l) => l.id), ['snake1', 'snake2']);
      final first = parsed.first;
      expect(first.liveType, 'gym_live');
      expect(first.host.username, 'host');
      expect(first.scheduledFor, '2026-03-09T09:00:00Z');
      expect(first.startedAt, '2026-03-09T10:00:00Z');
      expect(first.endedAt, '2026-03-09T10:45:00Z');
      expect(first.viewerPeak, 42);
      expect(first.viewerCount, 17);
      expect(first.replayUrl, 'https://example.com/replay.mp4');
      expect(first.replaySaved, isTrue);
      expect(first.muxPlaybackId, 'mux123');
      expect(first.gymId, 'gym-9');
      expect(first.equipmentList, ['mat', 'band']);
      expect(first.hasRsvped, isTrue);
      expect(first.rsvpCount, 5);
      expect(first.isRecurring, isTrue);
      expect(first.recordingStatus, 'ready');
      expect(first.watermarkStatus, 'ready');
      expect(first.watermarkedReplayUrl, 'https://example.com/wm.mp4');
      expect(first.createdAt, '2026-01-01T00:00:00Z');

      final second = parsed[1];
      expect(second.startedAt, isNull);
      expect(second.endedAt, isNull);
      expect(second.scheduledFor, isNull);
      expect(second.gymId, isNull);
      expect(second.viewerCount, 7);
      expect(second.watermarkedReplayUrl, '');
    });

    test('watermark chip labels', () {
      BuddyLive withWm(String status, String url) => live(
        status: 'ended',
        replaySaved: true,
        replayUrl: 'https://x/r.mp4',
      ).copyWith(watermarkStatus: status, watermarkedReplayUrl: url);
      expect(
        watermarkChipLabel(withWm('processing', '')),
        'Watermark processing',
      );
      expect(
        watermarkChipLabel(withWm('ready', 'https://x/wm.mp4')),
        'Watermark ready',
      );
      expect(watermarkChipLabel(withWm('', '')), isNull);
    });
  });

  group('isReplayProcessing', () {
    test('ended + saved + no url is processing', () {
      expect(
        isReplayProcessing(live(status: 'ended', replaySaved: true)),
        isTrue,
      );
    });
    test('ended + saved + url is ready', () {
      expect(
        isReplayProcessing(
          live(status: 'ended', replaySaved: true, replayUrl: 'https://x'),
        ),
        isFalse,
      );
    });
    test('live is not processing', () {
      expect(
        isReplayProcessing(live(status: 'live', replaySaved: true)),
        isFalse,
      );
    });
  });

  group('label helpers', () {
    final now = DateTime(2026, 3, 9, 10);

    test('starts-in labels', () {
      expect(
        liveStartsInLabel(now.add(const Duration(hours: 2)), now),
        'Starts in 2h',
      );
      expect(
        liveStartsInLabel(now.add(const Duration(minutes: 30)), now),
        'Starts in 30m',
      );
      expect(
        liveStartsInLabel(now.add(const Duration(days: 3)), now),
        'Starts in 3d',
      );
      expect(
        liveStartsInLabel(now.subtract(const Duration(minutes: 5)), now),
        'Starting now',
      );
    });

    test('replay duration derives from started/ended', () {
      final short = live(
        status: 'ended',
        replaySaved: true,
        startedAt: '2026-03-09T10:00:00Z',
        endedAt: '2026-03-09T10:32:05Z',
      );
      expect(liveReplayDurationLabel(short), '32:05');
      final long = live(
        status: 'ended',
        replaySaved: true,
        startedAt: '2026-03-09T10:00:00Z',
        endedAt: '2026-03-09T11:05:00Z',
      );
      expect(liveReplayDurationLabel(long), '1:05:00');
      expect(liveReplayDurationLabel(live(status: 'ended')), isNull);
    });

    test('category gradient is deterministic', () {
      expect(liveCategoryGradient('yoga'), liveCategoryGradient('yoga'));
      expect(liveCategoryGradient('yoga'), hasLength(2));
      expect(liveCategoryGradient(''), hasLength(2));
    });
  });

  group('LiveCard widgets', () {
    testWidgets('live card shows LIVE, viewers and Join at 320dp', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var taps = 0;
      await tester.pumpWidget(wrapCard(live(), onTap: () => taps++));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.text('42'), findsWidgets);
      expect(find.text('Join'), findsOneWidget);

      await tester.tap(find.text('Join'));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('scheduled card shows countdown and Remind me', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final at = DateTime.now().add(const Duration(hours: 2));
      String? rsvpId;
      await tester.pumpWidget(
        wrapCard(
          live(status: 'scheduled', scheduledFor: at.toIso8601String()),
          onRsvp: (id) async => rsvpId = id,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Starts in 2h'), findsWidgets);
      expect(find.text('Remind me'), findsOneWidget);

      await tester.tap(find.text('Remind me'));
      expect(rsvpId, 'l1');
    });

    testWidgets('rsvped scheduled card shows Reminded state', (tester) async {
      final at = DateTime.now().add(const Duration(hours: 5));
      await tester.pumpWidget(
        wrapCard(
          live(
            status: 'scheduled',
            scheduledFor: at.toIso8601String(),
            hasRsvped: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Reminded'), findsOneWidget);
      expect(find.text('Remind me'), findsNothing);
    });

    testWidgets('processing replay shows chip and never fires tap', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        wrapCard(live(status: 'ended', replaySaved: true), onTap: () => taps++),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Processing replay…'), findsOneWidget);
      await tester.tap(find.text('Morning Yoga'));
      await tester.pump();
      expect(taps, 0);
    });

    testWidgets('ready replay shows duration and Watch', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        wrapCard(
          live(
            status: 'ended',
            replaySaved: true,
            replayUrl: 'https://example.com/r.mp4',
            startedAt: '2026-03-09T10:00:00Z',
            endedAt: '2026-03-09T10:32:05Z',
          ),
          onTap: () => taps++,
        ),
      );
      await tester.pump();

      expect(find.text('Watch'), findsOneWidget);
      expect(find.textContaining('32:05'), findsWidgets);
      await tester.tap(find.text('Watch'));
      expect(taps, 1);
    });
  });
}
