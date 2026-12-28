import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/models/live.dart';
import 'package:buddy_up_flutter/data/models/post.dart';
import 'package:buddy_up_flutter/data/repositories/feed_repository.dart';
import 'package:buddy_up_flutter/data/repositories/messaging_repository.dart';
import 'package:buddy_up_flutter/features/feed/screens/post_detail_screen.dart';
import 'package:buddy_up_flutter/features/feed/widgets/comment_tile.dart';
import 'package:buddy_up_flutter/features/live/providers/live_parse.dart';
import 'package:buddy_up_flutter/features/live/widgets/live_card.dart';
import 'package:buddy_up_flutter/features/messaging/providers/livekit_call_provider.dart';
import 'package:buddy_up_flutter/features/messaging/screens/call_room_screen.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/call_stage.dart';

class _FakeFeedRepo implements FeedRepository {
  String? postId;
  CommentCreateInput? captured;
  String? reportedPostId;
  String? reportedCommentId;
  Map<String, dynamic>? reportBody;

  @override
  Future<dynamic> addComment(String id, CommentCreateInput input) async {
    postId = id;
    captured = input;
    return <String, dynamic>{};
  }

  @override
  Future<dynamic> reportComment(
    String postId,
    String commentId,
    Map<String, dynamic> body,
  ) async {
    reportedPostId = postId;
    reportedCommentId = commentId;
    reportBody = body;
    return <String, dynamic>{
      'data': {'status': 'received'},
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _FakeMessagingRepo implements MessagingRepository {
  String? conversationId;
  Map<String, dynamic>? body;

  @override
  Future<dynamic> addCallBuddy(
    String conversationId,
    Map<String, dynamic> body,
  ) async {
    this.conversationId = conversationId;
    this.body = body;
    return <String, dynamic>{};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

Comment _comment({
  String id = 'c1',
  String? parentId,
  String body = 'hello',
  String? userReaction,
  Map<String, int> reactionCounts = const {},
}) => Comment(
  id: id,
  postId: 'p1',
  authorData: const AuthorData(displayName: 'Sam', username: 'sam'),
  body: body,
  parentId: parentId,
  userReaction: userReaction,
  reactionCounts: reactionCounts,
  createdAt: DateTime(2026, 1, 1, 12).toIso8601String(),
);

BuddyLive _hostLive() => const BuddyLive(
  id: 'l1',
  host: BuddyLiveHost(userId: 'me', username: 'me', displayName: 'Me'),
  title: 'Morning Yoga',
  status: 'live',
  viewerCount: 3,
);

Widget _tileHarness(Widget child) =>
    MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('reply parent flatten (root resolution)', () {
    test('top-level comment is its own root', () {
      expect(_comment(id: 'root1').rootId, 'root1');
    });

    test('reply to a reply resolves to the thread root, not the reply', () {
      final reply = _comment(id: 'r1', parentId: 'root1');
      expect(reply.rootId, 'root1');
      final nested = _comment(id: 'r2', parentId: reply.rootId);
      expect(nested.rootId, 'root1');
    });
  });

  group('unified submit payloads', () {
    test('media reply payload includes parent_id ROOT', () async {
      final repo = _FakeFeedRepo();
      final reply = _comment(id: 'r1', parentId: 'root1');
      await createComment(
        repo,
        'p1',
        mediaType: 'image',
        mediaUrl: 'https://x/y.jpg',
        parentRootId: reply.rootId,
      );
      expect(repo.captured?.toJson()['parent_id'], 'root1');
      expect(repo.captured?.toJson()['media_type'], 'image');
      expect(repo.captured?.toJson()['media_url'], 'https://x/y.jpg');
    });

    test('text reply payload includes parent_id ROOT', () async {
      final repo = _FakeFeedRepo();
      await createComment(repo, 'p1', body: 'hi', parentRootId: 'root1');
      expect(repo.captured?.toJson()['parent_id'], 'root1');
    });

    test('top-level payload carries no parent_id', () async {
      final repo = _FakeFeedRepo();
      await createComment(repo, 'p1', body: 'hi');
      expect(repo.captured?.toJson()['parent_id'], isNull);
    });

    test('canSendComment: text OR staged media', () {
      expect(canSendComment(text: 'hi'), isTrue);
      expect(canSendComment(text: '  '), isFalse);
      expect(canSendComment(text: '', hasStagedMedia: true), isTrue);
      expect(canSendComment(text: '', hasStagedMedia: false), isFalse);
    });

    test('reportComment posts {reason} for post+comment', () async {
      final repo = _FakeFeedRepo();
      await repo.reportComment('p1', 'c9', {'reason': 'spam'});
      expect(repo.reportedPostId, 'p1');
      expect(repo.reportedCommentId, 'c9');
      expect(repo.reportBody, {'reason': 'spam'});
    });
  });

  group('CommentTile like / double-tap / report', () {
    testWidgets('like button always visible; tap reacts ❤️', (tester) async {
      String? captured;
      await tester.pumpWidget(
        _tileHarness(
          CommentTile(
            comment: _comment(),
            onReact: (_, reaction) => captured = reaction,
          ),
        ),
      );
      expect(find.byKey(const ValueKey('comment-like-button')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('comment-like-button')));
      expect(captured, '❤️');
    });

    testWidgets('reacted tile shows count; tap un-reacts', (tester) async {
      String? captured;
      await tester.pumpWidget(
        _tileHarness(
          CommentTile(
            comment: _comment(
              userReaction: '💪',
              reactionCounts: const {'💪': 3},
            ),
            onReact: (_, reaction) => captured = reaction,
          ),
        ),
      );
      expect(find.text('3'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('comment-like-button')));
      expect(captured, '');
    });

    testWidgets('double-tap bubble toggles ❤️ with burst', (tester) async {
      String? captured;
      await tester.pumpWidget(
        _tileHarness(
          CommentTile(
            comment: _comment(),
            onReact: (_, reaction) => captured = reaction,
          ),
        ),
      );
      await tester.tap(find.text('hello', findRichText: false));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('hello', findRichText: false));
      // First frame after forward(from: 0) still reads t=0; tick again so
      // the burst is mid-animation when we look for it.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(captured, '❤️');
      expect(find.byKey(const ValueKey('comment-like-burst')), findsOneWidget);
    });

    testWidgets('flag opens reason picker → onReport(reason)', (tester) async {
      String? reason;
      String? reactedId;
      await tester.pumpWidget(
        _tileHarness(
          CommentTile(
            comment: _comment(),
            onReport: (c, r) {
              reactedId = c.id;
              reason = r;
            },
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('comment-report-button')));
      await tester.pumpAndSettle();
      expect(find.text('Spam'), findsOneWidget);
      expect(find.text('Harassment'), findsOneWidget);
      expect(find.text('Sexual'), findsOneWidget);
      expect(find.text('Violence'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Spam'));
      await tester.pumpAndSettle();
      expect(reactedId, 'c1');
      expect(reason, 'spam');
    });

    testWidgets('nested replies propagate onReport', (tester) async {
      String? reportedId;
      await tester.pumpWidget(
        _tileHarness(
          CommentTile(
            comment: _comment(),
            isRepliesExpanded: true,
            replies: [_comment(id: 'r1', parentId: 'c1', body: 'nested')],
            onReport: (c, _) => reportedId = c.id,
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('comment-report-button')),
        findsNWidgets(2),
      );
      await tester.tap(
        find.byKey(const ValueKey('comment-report-button')).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Other'));
      await tester.pumpAndSettle();
      expect(reportedId, 'r1');
    });
  });

  group('LiveCard host long-press menu', () {
    testWidgets('host long-press opens end/share/copy menu', (tester) async {
      var endWithReplay = false;
      var copied = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LiveCard(
                live: _hostLive(),
                isHost: true,
                onEndWithReplay: () => endWithReplay = true,
                onEndWithoutReplay: () {},
                onShareLive: () {},
                onCopyLiveLink: () => copied = true,
              ),
            ),
          ),
        ),
      );
      await tester.longPress(find.text('Morning Yoga'));
      // No pumpAndSettle: the LIVE badge pulses forever by design.
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('End live with replay'), findsOneWidget);
      expect(find.text('End live without replay'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Copy link'), findsOneWidget);
      await tester.tap(find.text('End live with replay'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(endWithReplay, isTrue);
      expect(copied, isFalse);
    });

    testWidgets('viewer long-press does not open host menu', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LiveCard(live: _hostLive(), onEndWithReplay: () {}),
            ),
          ),
        ),
      );
      await tester.longPress(find.text('Morning Yoga'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('End live with replay'), findsNothing);
    });
  });

  group('already-live 409 parsing + friendly join errors', () {
    test('data.live.{id,title} parsed', () {
      final opts = RequestOptions(path: '/lives/start/');
      final error = DioException(
        requestOptions: opts,
        response: Response(
          requestOptions: opts,
          statusCode: 409,
          data: {
            'data': {
              'live': {'id': 'l9', 'title': 'Yoga'},
            },
          },
        ),
        type: DioExceptionType.badResponse,
      );
      final existing = existingLiveFromStartError(error);
      expect(existing.id, 'l9');
      expect(existing.title, 'Yoga');
      expect(liveIdFromStartError(error), 'l9');
    });

    test('friendly join messages map status codes', () {
      DioException err(int code) {
        final opts = RequestOptions(path: '/lives/l1/join/');
        return DioException(
          requestOptions: opts,
          response: Response(
            requestOptions: opts,
            statusCode: code,
          ),
          type: DioExceptionType.badResponse,
        );
      }

      expect(friendlyLiveJoinMessage(err(403)), contains('access'));
      expect(friendlyLiveJoinMessage(err(404)), contains('no longer'));
      expect(friendlyLiveJoinMessage(err(500)), contains('Could not join'));
    });
  });

  group('call stage / controls polish', () {
    testWidgets('speaking ring is green; name chip inside tile', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 600,
              child: CallStage(
                tiles: [
                  CallTile(
                    identity: 'sam',
                    name: 'Sam',
                    isLocal: false,
                    isAudioEnabled: true,
                    isVideoEnabled: false,
                    isScreenSharing: false,
                    audioLevel: 0.5,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final tile = tester.widget<Container>(
        find.byKey(const ValueKey('call-stage-tile-sam')),
      );
      final decoration = tile.decoration! as BoxDecoration;
      expect(decoration.border!.top.color, BuddyColors.green);
      final chipRect = tester.getRect(
        find.byKey(const ValueKey('call-stage-name-chip-sam')),
      );
      final tileRect = tester.getRect(
        find.byKey(const ValueKey('call-stage-tile-sam')),
      );
      expect(tileRect.contains(chipRect.topLeft), isTrue);
      expect(tileRect.contains(chipRect.bottomRight), isTrue);
    });

    testWidgets('muted (active) control is green fill / black icon', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CallControlButton(
              icon: Icons.mic_off,
              label: 'Unmute',
              active: true,
              onTap: () {},
            ),
          ),
        ),
      );
      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.backgroundColor, BuddyColors.green);
      expect(fab.foregroundColor, BuddyColors.black);
    });

    testWidgets('overflow ⋯ tap opens sheet with all actions', (
      tester,
    ) async {
      var flipped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CallMoreButton(
              chatOpen: false,
              showFlip: true,
              showShare: true,
              onChat: () {},
              onFlip: () => flipped = true,
              onShare: () {},
              onAudio: () {},
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('call-overflow-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Flip camera'), findsOneWidget);
      expect(find.text('Share screen'), findsOneWidget);
      expect(find.text('Audio output'), findsOneWidget);
      await tester.tap(find.text('Flip camera'));
      await tester.pumpAndSettle();
      expect(flipped, isTrue);
    });
  });

  group('in-call text payload schema', () {
    test('recorded web payload parses', () {
      // Fixture shaped like the web client's published data-channel text.
      final parsed = parseCallTextPayload({
        'kind': 'text',
        'text': 'hello from web',
        'from': 'Sam Rivera',
        'final': true,
        'at': 1720000000000,
      });
      expect(parsed?.text, 'hello from web');
      expect(parsed?.from, 'Sam Rivera');
    });

    test('outgoing payload matches the same schema', () {
      final payload = buildCallTextPayload('hey', fromName: 'Me', atMs: 42);
      expect(payload['kind'], 'text');
      expect(payload['text'], 'hey');
      expect(payload['from'], 'Me');
      expect(payload['final'], isTrue);
      expect(payload['at'], 42);
      // Round-trips through the parser (both directions one schema).
      expect(parseCallTextPayload(payload)?.text, 'hey');
    });

    test('interim captions and junk are ignored', () {
      expect(
        parseCallTextPayload({
          'kind': 'text',
          'text': 'partial',
          'from': 'Sam',
          'final': false,
          'at': 1,
        }),
        isNull,
      );
      expect(parseCallTextPayload({'kind': 'ping'}), isNull);
      expect(parseCallTextPayload('nope'), isNull);
    });
  });

  group('add buddy to call', () {
    test('tolerant id parsing: int user_id / buddy_id / id', () {
      expect(buddyUserIdFrom({'user_id': 42}), '42');
      expect(buddyUserIdFrom({'buddy_id': 'b7'}), 'b7');
      expect(buddyUserIdFrom({'id': 9}), '9');
      expect(buddyUserIdFrom(<String, dynamic>{}), isNull);
    });

    test('tap path calls endpoint with session conversation id', () async {
      final repo = _FakeMessagingRepo();
      await addBuddyToCall(repo, 'convo-9', '42');
      expect(repo.conversationId, 'convo-9');
      expect(repo.body, {
        'buddy_user_id': '42',
        'user_id': '42',
        'buddy_id': '42',
      });
    });
  });
}
