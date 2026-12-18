import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/repositories/feed_repository.dart';
import 'package:buddy_up_flutter/features/feed/providers/feed_provider.dart';
import 'package:buddy_up_flutter/features/feed/screens/creator_insights_screen.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';

const _idA = 'aaaaaaaa-1111-4111-8111-111111111111';
const _idB = 'bbbbbbbb-2222-4222-8222-222222222222';
const _idC = 'cccccccc-3333-4333-8333-333333333333';

Map<String, dynamic> _item({
  required String id,
  required String type,
  required String body,
  required int views,
  String media = '',
}) =>
    {
      'post_id': id,
      'post_type': type,
      'body': body,
      'media_url': media,
      'poster_url': '',
      'views': views,
      'likes': views ~/ 10,
      'comments': views ~/ 25,
      'reposts': views ~/ 50,
      'saves': views ~/ 20,
      'shares': views ~/ 100,
      'interactions': views ~/ 5,
      'focus_sessions': 3,
      'total_focus_ms': 36000,
      'avg_focus_ms': 12000,
      'watch_ms': type == 'short_video' ? 48000 : 0,
      'created_at': '2026-12-10T09:30:00Z',
      'visibility': 'public',
    };

Widget _app() {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'data': {
                'items': [
                  _item(
                    id: _idA,
                    type: 'photo',
                    body: 'Leg day highlights',
                    views: 900,
                    media: 'https://example.invalid/a.png',
                  ),
                  _item(
                    id: _idB,
                    type: 'short_video',
                    body: 'Form check: squat',
                    views: 500,
                    media: 'https://example.invalid/b.png',
                  ),
                  _item(
                    id: _idC,
                    type: 'text',
                    body: 'Quick tip',
                    views: 100,
                  ),
                ],
                'summary': {
                  'views': 1500,
                  'likes': 150,
                  'comments': 60,
                  'reposts': 30,
                  'saves': 75,
                  'shares': 15,
                  'interactions': 330,
                  'watch_ms': 48000,
                  'avg_focus_ms': 12000,
                },
              },
            },
          ),
        );
      },
    ),
  );
  return ProviderScope(
    overrides: [
      feedRepositoryProvider.overrideWithValue(FeedRepository(dio)),
      unreadCountProvider.overrideWith((ref) async => 0),
    ],
    child: MaterialApp(
      theme: buildBuddyTheme(),
      home: const CreatorInsightsScreen(),
    ),
  );
}

void _useTallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  testWidgets('rows are real previews, never raw post ids', (tester) async {
    _useTallView(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.textContaining(RegExp(r'Post [0-9a-f]{8}')), findsNothing);
    expect(find.text('Leg day highlights'), findsWidgets);
    expect(find.text('Form check: squat'), findsWidgets);
    expect(find.text('photo'), findsWidgets);
    expect(find.text('short video'), findsWidgets);
    expect(find.textContaining('900 views'), findsWidgets);

    // The last row is below the lazily-built viewport.
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(find.text('Quick tip'), findsWidgets);
    expect(find.text('text'), findsWidgets);
  });

  testWidgets('swiping the wheel snaps to the next post', (tester) async {
    _useTallView(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    // Highest views first.
    expect(find.byKey(const ValueKey('focused-post-$_idA')), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-260, 0));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('focused-post-$_idB')), findsOneWidget);
  });

  testWidgets('tapping a neighbour turns the wheel to it', (tester) async {
    _useTallView(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('wheel-post-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('focused-post-$_idB')), findsOneWidget);
  });

  testWidgets('tapping a list row focuses the wheel on that post',
      (tester) async {
    _useTallView(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    await tester.tap(find.text('Quick tip').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('focused-post-$_idC')), findsOneWidget);
  });
}
