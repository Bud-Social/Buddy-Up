import 'package:buddy_up_flutter/data/models/analytics.dart';
import 'package:buddy_up_flutter/data/models/marketplace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('MealCheckInEntry parses backend rows defensively', () {
    final entry = MealCheckInEntry.fromJson({
      'id': 'c1',
      'date': '2026-12-09',
      'slot': 'breakfast',
      'status': 'done',
      'note': 'Oats + eggs',
    });
    expect(entry.id, 'c1');
    expect(entry.slot, 'breakfast');
    expect(entry.status, 'done');
    expect(entry.note, 'Oats + eggs');

    final empty = MealCheckInEntry.fromJson(const {});
    expect(empty.id, '');
    expect(empty.status, 'done');
  });

  test('NutritionSummary parses adherence payload', () {
    final summary = NutritionSummary.fromJson({
      'count': 3,
      'done': 3,
      'skipped': 1,
      'adherence_pct': 75.0,
      'by_type': [
        {'label': 'breakfast', 'count': 2},
        {'label': 'lunch', 'count': 1},
      ],
      'recent': [
        {'id': 'x1', 'slot': 'breakfast', 'status': 'done'},
      ],
    });
    expect(summary.done, 3);
    expect(summary.skipped, 1);
    expect(summary.adherencePct, 75.0);
    expect(summary.byType.first.label, 'breakfast');
    expect(summary.recent.single['slot'], 'breakfast');

    final data = AnalyticsSummaryData.fromJson({
      'period': 'week',
      'nutrition': {'count': 1, 'done': 1, 'adherence_pct': 100.0},
    });
    expect(data.nutrition.done, 1);
    expect(data.nutrition.adherencePct, 100.0);
  });
}
