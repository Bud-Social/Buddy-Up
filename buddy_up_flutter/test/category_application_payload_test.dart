import 'package:buddy_up_flutter/features/verification/screens/category_application_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildApplicationPayload', () {
    test('includes location and serving fields when set', () {
      final payload = buildApplicationPayload(
        category: 'trainer',
        credentialTitle: '  NASM CPT  ',
        credentialIssuer: 'NASM',
        credentialId: 'C-123',
        issuedDate: '2024-01-15',
        scopeOfPractice: 'strength_and_conditioning',
        documentIds: const ['doc-1'],
        locationLabel: '  Lekki Phase 1, Lagos ',
        latitude: 6.444,
        longitude: 3.474,
        servingGymId: '7',
        servingVenueId: '3',
      );

      expect(payload['category'], 'trainer');
      expect(payload['credential_title'], 'NASM CPT');
      expect(payload['location_label'], 'Lekki Phase 1, Lagos');
      expect(payload['latitude'], 6.444);
      expect(payload['longitude'], 3.474);
      expect(payload['serving_gym_id'], '7');
      expect(payload['serving_venue_id'], '3');
      expect(payload['document_ids'], ['doc-1']);
    });

    test('omits serving/location fields when unset or blank', () {
      final payload = buildApplicationPayload(
        category: 'practitioner',
        documentIds: const ['doc-1'],
        locationLabel: '   ',
        servingGymId: '',
        servingVenueId: null,
      );

      expect(payload.containsKey('location_label'), isFalse);
      expect(payload.containsKey('latitude'), isFalse);
      expect(payload.containsKey('longitude'), isFalse);
      expect(payload.containsKey('serving_gym_id'), isFalse);
      expect(payload.containsKey('serving_venue_id'), isFalse);
    });

    test('keeps the legacy gym_handle contract', () {
      final payload = buildApplicationPayload(
        category: 'gym_owner',
        gymHandle: 'iron-paradise',
        documentIds: const [],
      );
      expect(payload['gym_handle'], 'iron-paradise');
      expect(payload.containsKey('serving_gym_id'), isFalse);
    });
  });

  group('normalizeApplicationCategory', () {
    test('maps trainer-list tabs onto application categories', () {
      expect(normalizeApplicationCategory('coach'), 'coach');
      expect(normalizeApplicationCategory('trainer'), 'trainer');
      expect(normalizeApplicationCategory('practitioner'), 'practitioner');
      expect(normalizeApplicationCategory('therapist'), 'therapist');
      expect(categoryRequiredFields('coach'), contains('credential_id'));
      expect(
        categoryRequiredFields('therapist'),
        contains('scope_of_practice'),
      );
      expect(normalizeApplicationCategory('gym_owner'), 'gym_owner');
      expect(normalizeApplicationCategory(null), isNull);
      expect(normalizeApplicationCategory('nonsense'), isNull);
    });
  });

  group('parseServingVenueRows', () {
    test('reads venues nested in a gym detail body', () {
      final venues = parseServingVenueRows({
        'data': {
          'id': 7,
          'venues': [
            {'id': 3, 'name': 'Main Hall', 'city': 'Lagos'},
            {'id': '4', 'name': 'Annexe'},
          ],
        },
      });
      expect(venues.map((v) => v.id), ['3', '4']);
      expect(venues.first.name, 'Main Hall');
      expect(venues.first.city, 'Lagos');
    });

    test('reads a bare venues list and ignores junk', () {
      final venues = parseServingVenueRows([
        {'id': 9, 'name': 'Studio'},
        'junk',
      ]);
      expect(venues, hasLength(1));
      expect(venues.single.id, '9');
      expect(parseServingVenueRows(null), isEmpty);
    });
  });
}
