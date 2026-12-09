import 'package:buddy_up_flutter/features/routines/providers/routines_provider.dart';
import 'package:flutter_test/flutter_test.dart';

/// A row shaped like the backend RoutineSerializer output, including the
/// `"07:00:00"` time_of_day format and a null highlights field.
Map<String, dynamic> serializerRow(Map<String, dynamic> overrides) => {
  'id': 'r1',
  'type': 'walk',
  'type_label': 'Walking',
  'custom_name': '',
  'display_name': 'Morning walk',
  'name': 'Morning walk',
  'target': 5000,
  'unit': 'steps',
  'days': [0, 1, 2],
  'target_day': null,
  'time_of_day': '07:00:00',
  'reminder_minutes': [15],
  'reminder_mode': 'ping',
  'activation': 'week',
  'tracking': 'app',
  'visibility': 'private',
  'sort_order': 1,
  'streak': 3,
  'completed_today': false,
  'last_checkin_at': null,
  'is_active': true,
  'seeking_partner': true,
  'is_owner': true,
  'auto_generated': false,
  'checkin_count': 2,
  'highlights': null,
  'created_at': '2026-01-01T07:00:00Z',
  'updated_at': '2026-01-02T07:00:00Z',
  ...overrides,
};

void main() {
  group('RoutinesNotifier.parseRoutinesForTest', () {
    test('parses the envelope with serializer-shaped rows', () {
      final routines = RoutinesNotifier.parseRoutinesForTest({
        'success': true,
        'data': [serializerRow(const {})],
        'message': 'OK',
      });

      expect(routines, hasLength(1));
      final routine = routines.single;
      expect(routine.id, 'r1');
      expect(routine.displayName, 'Morning walk');
      expect(routine.timeOfDay, '07:00:00');
      expect(routine.isActive, isTrue);
      expect(routine.isOwner, isTrue);
      expect(routine.seekingPartner, isTrue);
      expect(routine.target, 5000);
      expect(routine.days, [0, 1, 2]);
    });

    test('string "false" is_active parses as inactive, "yes" seeking on', () {
      final routines = RoutinesNotifier.parseRoutinesForTest({
        'success': true,
        'data': [
          serializerRow({
            'id': 'r2',
            'is_active': 'false',
            'is_owner': 'false',
            'seeking_partner': 'yes',
          }),
        ],
      });

      expect(routines.single.isActive, isFalse);
      expect(routines.single.isOwner, isFalse);
      expect(routines.single.seekingPartner, isTrue);
    });

    test('missing is_active defaults to active', () {
      final row = serializerRow({'id': 'r3'})..remove('is_active');
      final routines = RoutinesNotifier.parseRoutinesForTest([row]);

      expect(routines.single.isActive, isTrue);
    });

    test('double-wrapped envelope unwraps twice', () {
      final routines = RoutinesNotifier.parseRoutinesForTest({
        'success': true,
        'data': {
          'success': true,
          'data': [serializerRow(const {})],
        },
      });

      expect(routines, hasLength(1));
      expect(routines.single.id, 'r1');
    });

    test('legacy {results} page and bare list both parse', () {
      expect(
        RoutinesNotifier.parseRoutinesForTest({
          'results': [serializerRow(const {})],
        }),
        hasLength(1),
      );
      expect(
        RoutinesNotifier.parseRoutinesForTest([serializerRow(const {})]),
        hasLength(1),
      );
    });

    test('rows without an id and non-map rows are skipped, not fatal', () {
      final routines = RoutinesNotifier.parseRoutinesForTest({
        'success': true,
        'data': [
          serializerRow({'id': ''}),
          'not a map',
          serializerRow({'id': 'r9'}),
        ],
      });

      expect(routines.map((r) => r.id), ['r9']);
    });

    test('null optional text fields fall back instead of throwing', () {
      final routines = RoutinesNotifier.parseRoutinesForTest({
        'success': true,
        'data': [
          serializerRow({
            'type_label': null,
            'custom_name': null,
            'display_name': null,
            'name': null,
            'unit': null,
            'days': null,
            'reminder_minutes': null,
            'time_of_day': null,
            'is_active': null,
          }),
        ],
      });

      expect(routines, hasLength(1));
      expect(routines.single.isActive, isTrue);
      expect(routines.single.days, isEmpty);
    });
  });
}
