import 'package:buddy_up_flutter/data/models/verification.dart';
import 'package:buddy_up_flutter/features/verification/document_groups.dart';
import 'package:buddy_up_flutter/features/verification/screens/verification_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MyApplication timeline parsing', () {
    test('parses the server timeline field', () {
      final app = MyApplication.fromJson({
        'id': 'a1',
        'verification_type': 'trainer',
        'status': 'under_review',
        'submitted_at': '2026-01-01T10:00:00Z',
        'timeline': [
          {
            'status': 'submitted',
            'label': 'Application filed',
            'at': '2026-01-01T10:00:00Z',
          },
          {
            'status': 'under_review',
            'label': 'With a reviewer',
            'at': '2026-01-03T09:00:00Z',
          },
          {'status': 'approved', 'label': 'Approved', 'at': null},
        ],
      });

      expect(app.timeline.length, 3);
      expect(app.timeline.first.status, 'submitted');
      expect(app.timeline[1].label, 'With a reviewer');
      expect(app.timeline.last.at, isNull);
      // Server timeline wins over derivation.
      expect(app.effectiveTimeline, app.timeline);
    });

    test('derives a timeline from status/dates when the field is absent', () {
      final submitted = MyApplication.fromJson({
        'id': 'a2',
        'verification_type': 'trainer',
        'status': 'submitted',
        'submitted_at': '2026-01-01T10:00:00Z',
      });
      expect(submitted.effectiveTimeline.length, 1);
      expect(submitted.effectiveTimeline.single.label, 'Application filed');
      expect(submitted.effectiveTimeline.single.at, '2026-01-01T10:00:00Z');

      final underReview = MyApplication.fromJson({
        'id': 'a3',
        'verification_type': 'trainer',
        'status': 'under_review',
        'submitted_at': '2026-01-01T10:00:00Z',
        'approval_state': {
          'status': 'pending',
          'requested_at': '2026-01-02T10:00:00Z',
        },
      });
      expect(underReview.effectiveTimeline.map((s) => s.label), [
        'Application filed',
        'With a reviewer',
      ]);

      final approved = MyApplication.fromJson({
        'id': 'a4',
        'verification_type': 'trainer',
        'status': 'approved',
        'submitted_at': '2026-01-01T10:00:00Z',
        'decided_at': '2026-01-05T10:00:00Z',
      });
      expect(approved.effectiveTimeline.map((s) => s.label), [
        'Application filed',
        'Approved',
      ]);
      expect(approved.effectiveTimeline.last.at, '2026-01-05T10:00:00Z');
    });

    testWidgets('stepper widget renders fake application timeline labels', (
      tester,
    ) async {
      final app = MyApplication.fromJson({
        'id': 'a5',
        'verification_type': 'practitioner',
        'status': 'under_review',
        'submitted_at': '2026-01-01T10:00:00Z',
        'timeline': [
          {
            'status': 'submitted',
            'label': 'Application filed',
            'at': '2026-01-01T10:00:00Z',
          },
          {
            'status': 'under_review',
            'label': 'With a reviewer',
            'at': '2026-01-03T09:00:00Z',
          },
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VerificationTimelineStepper(application: app)),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('verification-timeline-stepper')),
        findsOneWidget,
      );
      expect(find.textContaining('Application filed'), findsOneWidget);
      expect(find.textContaining('With a reviewer'), findsOneWidget);
    });
  });

  group('groupDocuments', () {
    VerificationDocument doc(String id, String type, String? createdAt) =>
        VerificationDocument(id: id, documentType: type, createdAt: createdAt);

    test('groups by type and collapses identical same-minute uploads', () {
      final docs = [
        for (var i = 0; i < 8; i++)
          doc('dup-$i', 'id_document', '2026-01-01T10:00:0${i}Z'),
        // Same minute as the run above but a later second: still identical.
        doc('dup-latest', 'id_document', '2026-01-01T10:00:59Z'),
        doc('later', 'id_document', '2026-01-02T11:00:00Z'),
        doc('cert-1', 'certificate', '2026-01-01T09:00:00Z'),
      ];

      final groups = groupDocuments(docs);

      expect(groups.map((g) => g.documentType), ['id_document', 'certificate']);
      final idGroup = groups.first;
      expect(idGroup.count, 10);
      expect(idGroup.typeLabel, 'ID document');
      // Two clusters: the collapsed ×9 run (newest first) and the later day.
      expect(idGroup.clusters.length, 2);
      final collapsed = idGroup.clusters.firstWhere((c) => c.isDuplicate);
      expect(collapsed.total, 9);
      expect(collapsed.latest.id, 'dup-latest');
      expect(collapsed.duplicates.length, 8);
      final singleton = idGroup.clusters.firstWhere((c) => !c.isDuplicate);
      expect(singleton.latest.id, 'later');
      expect(groups.last.count, 1);
    });

    test('documents without a parseable created_at never collapse', () {
      final groups = groupDocuments([
        doc('n1', 'certificate', null),
        doc('n2', 'certificate', null),
        doc('n3', 'certificate', 'not-a-date'),
      ]);

      expect(groups.single.clusters.length, 3);
      expect(groups.single.count, 3);
    });

    test('daysUntilExpiry counts whole calendar days', () {
      const docWithExpiry = VerificationDocument(
        id: 'e1',
        documentType: 'certificate',
        expiresAt: '2026-02-01T00:00:00Z',
      );
      expect(daysUntilExpiry(docWithExpiry, DateTime(2026, 1, 1, 23)), 31);
      expect(
        daysUntilExpiry(
          const VerificationDocument(id: 'e2', documentType: 'certificate'),
          DateTime(2026, 1, 1),
        ),
        isNull,
      );
    });
  });
}
