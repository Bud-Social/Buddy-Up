import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/analytics/analytics_service.dart';
import 'package:buddy_up_flutter/core/auth/auth_provider.dart';
import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/data/repositories/feed_repository.dart';
import 'package:buddy_up_flutter/features/community/widgets/community_post_card.dart';
import 'package:buddy_up_flutter/features/feed/providers/feed_provider.dart';

// The analytics singleton's periodic flush timer would trip the
// pending-timer check if first created inside a test body.
void _warmAnalytics() =>
    AnalyticsService.instance.track('test.warmup', surface: 'test');

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

AuthState _signedIn() => const AuthState(
      isAuthenticated: true,
      isLoading: false,
      profile: const Profile(
        userId: 'uid-me',
        username: 'me',
        displayName: 'Me',
        avatarUrl: '',
      ),
    );

CommunityPost _limitedPost() => CommunityPost.fromJson({
      'id': 'cp1',
      'conversation_id': 'conv1',
      'author_id': 'u1',
      'body': 'Take this to cure X',
      'author_data': {
        'user_id': 'u1',
        'username': 'sam',
        'display_name': 'Sam',
        'avatar_url': '',
        'role': 'member',
        'verification_status': 'practitioner',
      },
      'moderation_status': 'limited',
      'moderation_reason': 'medical_claim',
      'moderation_notice': {
        'status': 'limited',
        'reason': 'medical_claim',
        'message':
            'This post is visible only to you and moderators while we review a possible policy issue.',
        'appeal_path': '/settings/moderation',
        'can_appeal': true,
      },
      'moderation_badges': [
        {'reason': 'medical_claim', 'bias_assessed': true},
        {'reason': 'toxic', 'bias_assessed': false},
      ],
      'is_personal_experience': true,
      'evidence_links': ['https://example.org/study'],
      'created_at': '2026-12-01T00:00:00Z',
    });

Widget _app(CommunityPost post) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {'data': <String, dynamic>{}},
        ),
      ),
    ),
  );
  return ProviderScope(
    overrides: [
      authProvider.overrideWith(() => _TestAuthNotifier(_signedIn())),
      feedRepositoryProvider.overrideWithValue(FeedRepository(dio)),
    ],
    child: MaterialApp(
      theme: buildBuddyTheme(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: CommunityPostCardWithTag(
            post: post.toPost(),
            communityPost: post,
            communityName: 'Lift Club',
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(_warmAnalytics);

  testWidgets('limited post explains itself to the author and offers appeal',
      (tester) async {
    await tester.pumpWidget(_app(_limitedPost()));
    await tester.pump();

    expect(find.byKey(const ValueKey('community-review-notice')),
        findsOneWidget);
    expect(find.text('Under review · health claims'), findsOneWidget);
    expect(find.text('Appeal'), findsOneWidget);
  });

  testWidgets('trust chips distinguish disclosure, credential and checks',
      (tester) async {
    await tester.pumpWidget(_app(_limitedPost()));
    await tester.pump();

    expect(find.text('Verified practitioner'), findsOneWidget);
    expect(find.text('Personal experience'), findsOneWidget);
    expect(find.text('Checked · health claims'), findsOneWidget);
    expect(find.text('Bias assessed'), findsOneWidget);
    expect(find.text('Checked · abusive language'), findsOneWidget);
    expect(find.text('Bias check unavailable'), findsOneWidget);
    expect(find.text('Evidence · example.org'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('community-report-button')),
      findsOneWidget,
    );
  });

  testWidgets('clean post shows no review banner and no fabricated checks',
      (tester) async {
    final clean = CommunityPost.fromJson({
      'id': 'cp2',
      'conversation_id': 'conv1',
      'author_id': 'u1',
      'body': 'Great session today',
      'author_data': {
        'user_id': 'u1',
        'username': 'sam',
        'display_name': 'Sam',
        'avatar_url': '',
      },
      'created_at': '2026-12-01T00:00:00Z',
    });
    await tester.pumpWidget(_app(clean));
    await tester.pump();

    expect(find.byKey(const ValueKey('community-review-notice')), findsNothing);
    expect(find.textContaining('Checked ·'), findsNothing);
    expect(find.text('Personal experience'), findsNothing);
  });
}
