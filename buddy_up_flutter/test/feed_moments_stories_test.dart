import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/contrast_helper.dart';
import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/data/models/post.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/message_bubble.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/story_viewer.dart';
import 'package:buddy_up_flutter/shared/widgets/media_gallery.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  test('text comment payload carries body and parent', () {
    // The generated serializer emits explicit nulls for the absent media
    // fields; the backend CommentCreateSerializer tolerates those (covered
    // by backend/apps/feed/test_moment_stories.py), so a text reply can
    // never 400 over missing media. What must always be present: the body
    // and the parent linkage.
    final json = const CommentCreateInput(body: 'hi', parentId: '7').toJson();
    expect(json['body'], 'hi');
    expect(json['parent_id'], '7');
    expect(json['media_type'], 'text');
  });

  test('media comment payload keeps media fields', () {
    final json = const CommentCreateInput(
      body: '',
      mediaType: 'voice',
      mediaUrl: 'https://example.com/voice.m4a',
      parentId: '7',
    ).toJson();
    expect(json['media_url'], 'https://example.com/voice.m4a');
    expect(json['parent_id'], '7');
  });

  test('author_data parses followed_by_viewer from snake_case', () {
    final author = AuthorData.fromJson({
      'user_id': 'u1',
      'username': 'sam',
      'display_name': 'Sam',
      'avatar_url': '',
      'verification_status': 'none',
      'followed_by_viewer': true,
    });
    expect(author.followedByViewer, isTrue);
  });

  testWidgets('fullscreen viewer shows bottom interaction overlay', (
    tester,
  ) async {
    var likes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaFullscreenViewer(
          urls: const ['https://example.com/a.jpg'],
          initialIndex: 0,
          isLiked: true,
          likeLabel: '12',
          commentLabel: '3',
          viewsLabel: '40',
          onLike: () => likes++,
          onComment: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('fullscreen-like')), findsOneWidget);
    expect(find.byKey(const ValueKey('fullscreen-comment')), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fullscreen-like')));
    await tester.pump();
    expect(likes, 1);
  });

  testWidgets('bubble text stays readable on custom chat backgrounds', (
    tester,
  ) async {
    Message msg(String sender) => Message(
      id: 'm-$sender',
      conversationId: 'c1',
      senderId: sender,
      body: 'Hello there',
      senderData: const ParticipantData(username: 'sam', displayName: 'Sam'),
      createdAt: '2026-03-01T10:00:00Z',
    );

    // White own-bubble over a black custom chat background, and a black
    // receiver bubble over a white background: text must contrast ≥4.5
    // against the effective bubble fill in both directions.
    for (final (isMine, bubbleColor, chatBg) in [
      (true, Colors.white, Colors.black),
      (true, Colors.black, Colors.white),
      (false, Colors.black, Colors.white),
      (false, Colors.white, Colors.black),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: chatBg,
            body: MessageBubble(
              message: msg(isMine ? 'me' : 'them'),
              isMine: isMine,
              senderBubbleColor: isMine ? bubbleColor : null,
              receiverBubbleColor: isMine ? null : bubbleColor,
              conversationBackground: chatBg,
            ),
          ),
        ),
      );
      await tester.pump();
      final container = tester.widget<Container>(
        find.byKey(const ValueKey('message-bubble-container')),
      );
      final deco = container.decoration as BoxDecoration;
      final fill = deco.color ?? Colors.white;
      final text = tester.widget<Text>(find.text('Hello there'));
      final ratio = contrastRatio(text.style!.color!, fill);
      expect(
        ratio,
        greaterThanOrEqualTo(4.5),
        reason: 'isMine=$isMine bubble=$bubbleColor bg=$chatBg',
      );
    }
  });

  testWidgets('story viewer like + reply + reshare are wired', (tester) async {
    final likedIds = <String>[];
    final replies = <String>[];
    const reel = StoryReel(
      user: StoryAuthor(
        userId: 'author-1',
        username: 'sam',
        displayName: 'Sam',
        avatarUrl: '',
      ),
      stories: [
        Story(
          id: 'story-1',
          body: 'Morning run done',
          mediaUrls: [],
          likeCount: 2,
        ),
      ],
    );
    final seenIds = <String>{};
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: StoryViewer(
            reels: const [reel],
            initialReelIndex: 0,
            seenIds: seenIds,
            onLikeStory: (id) async => likedIds.add(id),
            onReplyStory: (username, text, storyId) async =>
                replies.add('$username:$text:$storyId'),
          ),
        ),
      ),
    );
    await tester.pump();

    // Like toggles the heart + count optimistically.
    expect(find.byKey(const ValueKey('story-like-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('story-like-button')));
    await tester.pump();
    expect(likedIds, ['story-1']);
    expect(find.text('3'), findsOneWidget);

    // Reply sends through the injected seam.
    await tester.enterText(find.byType(TextField), 'Great run!');
    await tester.tap(find.byKey(const ValueKey('story-reply-send')));
    await tester.pump();
    expect(replies, ['sam:Great run!:story-1']);

    // Reshare opens the share sheet with both options.
    await tester.tap(find.byKey(const ValueKey('story-reshare-button')));
    await tester.pump();
    expect(find.text('Share externally'), findsOneWidget);
    expect(find.text('Reshare to my story'), findsOneWidget);

    // Let the reply toast's auto-dismiss timer (3s) expire, then dispose
    // the viewer so its advance timer doesn't leak.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
