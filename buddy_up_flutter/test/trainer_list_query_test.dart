import 'package:buddy_up_flutter/features/sessions/providers/session_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildTrainerListQuery', () {
    test('defaults to the coach tab with paging only', () {
      expect(buildTrainerListQuery(), {
        'tab': 'coach',
        'offset': 0,
        'limit': 20,
      });
    });

    test('maps tab and certified/endorsed filters to query params', () {
      expect(
        buildTrainerListQuery(
          tab: TrainerTab.trainer,
          certified: true,
          endorsed: true,
          offset: 20,
          limit: 20,
        ),
        {
          'tab': 'trainer',
          'certified': 'true',
          'endorsed': 'true',
          'offset': 20,
          'limit': 20,
        },
      );
    });

    test('nearby adds coords and a 25km radius', () {
      expect(
        buildTrainerListQuery(
          tab: TrainerTab.therapist,
          nearby: true,
          lat: 6.5244,
          lng: 3.3792,
          radiusKm: 25,
        ),
        {
          'tab': 'therapist',
          'nearby': 'true',
          'lat': 6.5244,
          'lng': 3.3792,
          'radius_km': 25.0,
          'offset': 0,
          'limit': 20,
        },
      );
    });

    test('coords are omitted when nearby is off; gym filter is trimmed', () {
      final query = buildTrainerListQuery(
        tab: TrainerTab.practitioner,
        lat: 1,
        lng: 2,
        gym: '  iron-paradise  ',
      );
      expect(query, {
        'tab': 'practitioner',
        'gym': 'iron-paradise',
        'offset': 0,
        'limit': 20,
      });
    });
  });

  group('TrainerTab', () {
    test('api values match the backend tab vocabulary', () {
      expect(TrainerTab.values.map((t) => t.apiValue), [
        'coach',
        'trainer',
        'practitioner',
        'therapist',
      ]);
      expect(TrainerTab.practitioner.pluralLabel, 'Medical practitioners');
    });

    test('become button maps each tab to an application category', () {
      expect(TrainerTab.coach.becomeLabel, 'Become a coach');
      expect(TrainerTab.coach.applicationCategory, 'coach');
      expect(TrainerTab.trainer.applicationCategory, 'trainer');
      expect(TrainerTab.practitioner.applicationCategory, 'practitioner');
      expect(TrainerTab.therapist.becomeLabel, 'Become a therapist');
      expect(TrainerTab.therapist.applicationCategory, 'therapist');
    });
  });
}
