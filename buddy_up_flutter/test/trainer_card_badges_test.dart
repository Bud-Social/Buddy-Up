import 'package:buddy_up_flutter/data/models/session.dart';
import 'package:buddy_up_flutter/features/sessions/screens/trainer_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TrainerProfile fixture() => TrainerProfile.fromJson({
  'username': 'amina',
  'display_name': 'Amina Coach',
  'avatar_url': '',
  'specialties': ['Strength'],
  'role': 'trainer',
  'verification_status': 'verified',
  'is_certified': true,
  'endorsed_by_gyms': [
    {
      'id': 7,
      'name': 'Iron Paradise',
      'handle': 'iron-paradise',
      'logo_url': '',
    },
    {'name': 'Flex Lab', 'handle': 'flex-lab', 'logo_url': ''},
  ],
  'serving_gym': {'id': 7, 'name': 'Iron Paradise', 'handle': 'iron-paradise'},
  'serving_venue': {'id': 3, 'name': 'Main Hall', 'city': 'Lagos'},
  // String distance + int ids: the tolerant parser must cope.
  'distance_km': '3.26',
  'average_rating': 4.9,
  'review_count': 12,
  'session_count': 40,
  'hourly_rate': 25.0,
});

void main() {
  test('new serializer fields parse tolerantly', () {
    final trainer = fixture();
    expect(trainer.role, 'trainer');
    expect(trainer.verificationStatus, 'verified');
    expect(trainer.isCertified, isTrue);
    expect(trainer.endorsedByGyms, hasLength(2));
    expect(trainer.endorsedByGyms.first.id, '7');
    expect(trainer.servingGym?.id, '7');
    expect(trainer.servingVenue?.city, 'Lagos');
    expect(trainer.distanceKm, closeTo(3.26, 0.001));
    expect(trainer.servingLabel, 'Iron Paradise · Main Hall');
    expect(trainer.distanceLabel, '3.3 km away');
  });

  testWidgets(
    'trainer card shows certified, endorsed, serving and distance badges',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TrainerCard(trainer: fixture())),
        ),
      );
      await tester.pump();

      expect(find.text('Certified'), findsOneWidget);
      expect(
        find.textContaining('Endorsed by Iron Paradise, Flex Lab'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Serving at Iron Paradise · Main Hall'),
        findsOneWidget,
      );
      expect(find.text('3.3 km away'), findsOneWidget);
    },
  );

  testWidgets('trainer card hides badges that are absent', (tester) async {
    final plain = TrainerProfile.fromJson({
      'username': 'plain',
      'display_name': 'Plain Person',
      'avatar_url': '',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TrainerCard(trainer: plain)),
      ),
    );
    await tester.pump();

    expect(find.text('Certified'), findsNothing);
    expect(find.textContaining('Endorsed by'), findsNothing);
    expect(find.textContaining('Serving at'), findsNothing);
    expect(find.textContaining('km away'), findsNothing);
  });
}
