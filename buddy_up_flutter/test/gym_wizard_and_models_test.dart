import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/models/gym.dart';
import 'package:buddy_up_flutter/data/repositories/gym_repository.dart';
import 'package:buddy_up_flutter/features/gym/providers/gym_provider.dart';
import 'package:buddy_up_flutter/features/gym/screens/create_gym_screen.dart';
import 'package:buddy_up_flutter/features/gym/screens/gym_detail_screen.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';
import 'package:buddy_up_flutter/shared/widgets/input.dart';

Map<String, dynamic> _memberDataJson() => {
  'user_id': 42,
  'username': 'sam',
  'display_name': null,
  'avatar_url': null,
  'verification_status': null,
};

void main() {
  group('tolerant gym parsing (int ids / string counts)', () {
    test('member fixture with int ids does not cast-crash', () {
      final member = GymMembership.fromJson({
        'id': 101,
        'gym_id': 7,
        'member_id': 42,
        'role': 'trainer',
        'subscription_active': 1,
        'member_data': _memberDataJson(),
        'created_at': '2026-01-01T00:00:00Z',
      });

      expect(member.id, '101');
      expect(member.gymId, '7');
      expect(member.memberId, '42');
      expect(member.memberData.userId, '42');
      expect(member.memberData.displayName, '');
      expect(member.memberData.verificationStatus, 'none');
      expect(member.subscriptionActive, isTrue);
    });

    test('review fixture with int ids and string rating parses', () {
      final review = GymReview.fromJson({
        'id': 9,
        'gym_id': 7,
        'reviewer': 42,
        'reviewer_data': _memberDataJson(),
        'rating': '5',
        'comment': 'Great coaching',
        'created_at': '2026-01-02T00:00:00Z',
      });

      expect(review.id, '9');
      expect(review.gymId, '7');
      expect(review.reviewer, '42');
      expect(review.rating, 5);
    });

    test('gym fixture with string counts and new fields parses', () {
      final gym = Gym.fromJson({
        'id': 7,
        'name': 'Karura Fitness',
        'handle': 'karura',
        'gym_type': 'buddy',
        'member_limit': '10',
        'allow_member_posts': 'true',
        'can_post': 1,
        'member_count': '12',
        'review_count': '3',
        'average_rating': '4.5',
        'online_capacity': '20',
        'is_member': true,
        'owner_data': [
          {
            'user_id': 1,
            'username': 'owner',
            'display_name': 'Owner',
            'avatar_url': '',
            'role': 'owner',
          },
        ],
        'recent_reviewers': [_memberDataJson()],
        'services': [
          {
            'id': 3,
            'name': 'Personal training',
            'description': '1:1',
            'price_artifacts': {'dumbbell': '2'},
            'price_currency': 'KES',
            'price_amount_minor': '150000',
            'duration_minutes': '60',
          },
        ],
        'pickup_station_status': 'approved',
        'created_at': '2026-01-01T00:00:00Z',
      });

      expect(gym.id, '7');
      expect(gym.gymType, 'buddy');
      expect(gym.memberLimit, 10);
      expect(gym.allowMemberPosts, isTrue);
      expect(gym.canPost, isTrue);
      expect(gym.memberCount, 12);
      expect(gym.reviewCount, 3);
      expect(gym.averageRating, 4.5);
      expect(gym.onlineCapacity, 20);
      expect(gym.ownerData.single.userId, '1');
      expect(gym.recentReviewers.single.userId, '42');
      expect(gym.services.single.name, 'Personal training');
      expect(gym.services.single.priceArtifacts, {'dumbbell': 2});
      expect(gym.services.single.priceAmountMinor, 150000);
      expect(gym.services.single.durationMinutes, 60);
      expect(gym.pickupStationStatus, 'approved');
    });

    test('create payload serializes the extended contract', () {
      final payload = const CreateGymPayload(
        name: 'Karura',
        handle: 'karura',
        category: 'fitness',
        gymType: 'buddy',
        memberLimit: 10,
        venues: [
          GymVenue(
            name: 'Main',
            city: 'Nairobi',
            latitude: -1.29,
            longitude: 36.82,
          ),
        ],
        services: [
          GymService(
            name: 'PT',
            priceCurrency: 'KES',
            priceAmountMinor: 150000,
          ),
        ],
        pickupStation: GymPickupStationRequest(apply: true, name: 'Front desk'),
        communityIds: ['3'],
        coachUserIds: ['42'],
      ).toJson();
      // Nested freezed objects serialize through their own toJson when the
      // HTTP layer encodes the body — assert the actual wire shape.
      final wire =
          jsonDecode(jsonEncode(payload)) as Map<String, dynamic>;
      payload.clear();
      payload.addAll(wire);

      expect(payload['gym_type'], 'buddy');
      expect(payload['member_limit'], 10);
      expect(payload['allow_member_posts'], isTrue);
      expect(payload['community_ids'], [3]);
      expect(payload['coach_user_ids'], [42]);
      expect(payload['pickup_station'], {'apply': true, 'name': 'Front desk'});
      final venue = (payload['venues'] as List).single as Map;
      expect(venue['city'], 'Nairobi');
      expect(venue['latitude'], -1.29);
      final service = (payload['services'] as List).single as Map;
      expect(service['price_currency'], 'KES');
      expect(service['price_amount_minor'], 150000);
    });
  });

  group('BuddyInput borders', () {
    Future<InputDecoration> pumpInput(
      WidgetTester tester,
      ThemeData theme, {
      String? error,
    }) async {
      late InputDecoration decoration;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: BuddyInput(label: 'Name', hint: 'e.g. Sam', error: error),
          ),
        ),
      );
      await tester.pump();
      final decorator = tester.widget<InputDecorator>(
        find.descendant(
          of: find.byType(BuddyInput),
          matching: find.byType(InputDecorator),
        ),
      );
      decoration = decorator.decoration;
      return decoration;
    }

    testWidgets('light theme: filled surfaceContainerHighest + outline', (
      tester,
    ) async {
      final theme = buildBuddyLightTheme();
      final decoration = await pumpInput(tester, theme);

      expect(decoration.filled, isTrue);
      expect(decoration.fillColor, theme.colorScheme.surfaceContainerHighest);
      final enabled = decoration.enabledBorder as OutlineInputBorder;
      expect(enabled.borderSide.color, theme.colorScheme.outlineVariant);
      final focused = decoration.focusedBorder as OutlineInputBorder;
      expect(focused.borderSide.width, 2);
      expect(focused.borderSide.color, theme.colorScheme.primary);
    });

    testWidgets('dark theme: outlined borders survive the dark theme', (
      tester,
    ) async {
      final theme = buildBuddyTheme();
      final decoration = await pumpInput(tester, theme, error: 'Required');

      expect(decoration.filled, isTrue);
      expect(
        (decoration.enabledBorder as OutlineInputBorder).borderSide.color,
        theme.colorScheme.outlineVariant,
      );
      expect(
        (decoration.focusedBorder as OutlineInputBorder).borderSide.width,
        2,
      );
      final errorBorder = decoration.errorBorder as OutlineInputBorder;
      expect(errorBorder.borderSide, isNotNull);
      expect(errorBorder.borderSide.color, theme.colorScheme.error);
    });
  });

  group('create gym wizard', () {
    Widget harness() => ProviderScope(
      overrides: [
        unreadCountProvider.overrideWith((ref) async => 0),
        gymCategoriesProvider.overrideWith(
          (ref) async => const <GymCategory>[],
        ),
      ],
      child: MaterialApp(
        theme: buildBuddyTheme(),
        home: const CreateGymScreen(),
      ),
    );

    testWidgets('buddy gym hides services and payment steps', (tester) async {
      await tester.pumpWidget(harness());
      await tester.pump();

      expect(find.byKey(const Key('create-gym-step-basics')), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Test Gym');
      await tester.pump();

      await tester.tap(find.byKey(const Key('create-gym-next')));
      await tester.pump();
      expect(find.byKey(const Key('create-gym-step-type')), findsOneWidget);

      await tester.tap(find.byKey(const Key('gym-type-buddy')));
      await tester.pump();
      expect(find.text('Member cap'), findsOneWidget);

      await tester.tap(find.byKey(const Key('create-gym-next')));
      await tester.pump();
      expect(find.byKey(const Key('create-gym-step-location')), findsOneWidget);

      await tester.tap(find.byKey(const Key('create-gym-next')));
      await tester.pump();
      expect(find.byKey(const Key('create-gym-step-links')), findsOneWidget);
      expect(find.byKey(const Key('create-gym-step-services')), findsNothing);
      expect(find.text('Members can post to the gym feed'), findsOneWidget);

      await tester.tap(find.byKey(const Key('create-gym-next')));
      await tester.pump();
      expect(find.byKey(const Key('create-gym-step-review')), findsOneWidget);
      expect(find.text('Public preview'), findsOneWidget);
      expect(find.text('Create gym'), findsOneWidget);
    });

    testWidgets('standard gym shows the services step', (tester) async {
      await tester.pumpWidget(harness());
      await tester.pump();

      await tester.enterText(find.byType(TextFormField).first, 'Test Gym');
      await tester.pump();
      await tester.tap(find.byKey(const Key('create-gym-next')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('create-gym-next')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('create-gym-next')));
      await tester.pump();

      expect(find.byKey(const Key('create-gym-step-services')), findsOneWidget);
      expect(find.text('Add service'), findsOneWidget);
      await tester.tap(find.text('Add service'));
      await tester.pump();
      expect(find.text('Service 1'), findsOneWidget);
    });
  });

  group('gym detail reviews', () {
    testWidgets('send stays disabled until a star rating is chosen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final gym = Gym.fromJson({
        'id': 7,
        'name': 'Karura Fitness',
        'handle': 'karura',
        'is_member': true,
        'can_post': true,
        'is_reviews_enabled': true,
        'created_at': '2026-01-01T00:00:00Z',
      });
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      dio.httpClientAdapter = _FakeAdapter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            unreadCountProvider.overrideWith((ref) async => 0),
            gymRepositoryProvider.overrideWithValue(GymRepository(dio)),
            gymDetailProvider('karura').overrideWith((ref) async => gym),
            reviewsProvider(
              'karura',
            ).overrideWith((ref) async => const <GymReview>[]),
          ],
          child: MaterialApp(
            theme: buildBuddyTheme(),
            home: const GymDetailScreen(slug: 'karura'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('gym-post-button')), findsOneWidget);
      expect(find.text('Message gym'), findsOneWidget);

      // The 11-tab strip scrolls horizontally; Reviews sits off-screen.
      await tester.ensureVisible(find.text('Reviews'));
      await tester.pump();
      await tester.tap(find.text('Reviews'));
      await tester.pump();
      await tester.pump();

      final sendBefore = tester.widget<IconButton>(
        find.byKey(const Key('gym-review-send')),
      );
      expect(sendBefore.onPressed, isNull);

      // Text alone is not enough without a rating.
      await tester.enterText(find.byType(TextFormField).last, 'Great gym');
      await tester.pump();
      final sendAfterText = tester.widget<IconButton>(
        find.byKey(const Key('gym-review-send')),
      );
      expect(sendAfterText.onPressed, isNull);

      await tester.ensureVisible(find.byKey(const Key('gym-review-star-3')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('gym-review-star-3')));
      await tester.pump();
      final sendAfterRating = tester.widget<IconButton>(
        find.byKey(const Key('gym-review-send')),
      );
      expect(sendAfterRating.onPressed, isNotNull);
      expect(
        tester
            .widget<Icon>(
              find.descendant(
                matching: find.byType(Icon),
                of: find.byKey(const Key('gym-review-star-3')),
              ),
            )
            .icon,
        Icons.star,
      );
    });
  });
}

class _FakeAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = jsonEncode({'success': true, 'data': []});
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
