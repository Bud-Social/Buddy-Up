import 'package:buddy_up_flutter/features/analytics/widgets/analytics_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets('line card renders title, extremes and last value', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const AnalyticsLineCard(
          title: 'Weight trend',
          values: [72, 71.5, 71],
          labels: ['Mon', 'Wed'],
          unit: 'kg',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Weight trend'), findsOneWidget);
    expect(find.textContaining('71'), findsWidgets);
    expect(find.text('Mon'), findsOneWidget);
    expect(find.text('Wed'), findsOneWidget);
  });

  testWidgets('line card shows empty state for no values', (tester) async {
    await tester.pumpWidget(
      wrap(const AnalyticsLineCard(title: 'Empty', values: [])),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No data'), findsOneWidget);
  });

  testWidgets('bar card tap selects a bucket and shows its value', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const AnalyticsBarCard(
          title: 'Activity minutes',
          values: [10, 40, 20],
          labels: ['Mon', 'Tue', 'Wed'],
          unit: 'min',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Activity minutes'), findsOneWidget);
    expect(find.text('Tap a bar for details'), findsOneWidget);

    // Tap the middle (tallest) bar area.
    final boxes = find.byType(GestureDetector);
    expect(boxes, findsWidgets);
    await tester.tap(boxes.at(1));
    await tester.pump();

    expect(find.text('Tue · 40 min'), findsOneWidget);
  });

  testWidgets('donut card renders legend shares and empty state', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const AnalyticsDonutCard(
          title: 'By type',
          slices: [
            ChartSlice(label: 'Run', value: 3),
            ChartSlice(label: 'Walk', value: 1),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Run'), findsOneWidget);
    expect(find.textContaining('75%'), findsOneWidget);
    expect(find.textContaining('25%'), findsOneWidget);

    await tester.pumpWidget(
      wrap(const AnalyticsDonutCard(title: 'By type', slices: [])),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No data'), findsOneWidget);
  });

  testWidgets('section card shows share button only with a boundary', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      wrap(
        RepaintBoundary(
          key: key,
          child: ChartSectionCard(
            title: 'Shareable',
            boundaryKey: key,
            child: const Text('body'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.share_outlined), findsNothing);
    expect(find.byTooltip('Share chart'), findsOneWidget);

    await tester.pumpWidget(
      wrap(const ChartSectionCard(title: 'Plain', child: Text('body'))),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Share chart'), findsNothing);
  });
}
