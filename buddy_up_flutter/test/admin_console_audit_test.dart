import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/data/models/verification.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_console_screen.dart';
import 'package:buddy_up_flutter/features/verification/providers/verification_provider.dart';

import 'support/admin_harness.dart';

void main() {
  group('console index', () {
    testWidgets('a non-staff session is refused, not shown a menu', (
      tester,
    ) async {
      await pumpAdmin(tester, const AdminConsoleScreen(), isStaff: false);

      expect(find.textContaining(kStaffGateText), findsOneWidget);
      // Not even a disabled tile: the console is not a thing to browse.
      expect(find.text('Users'), findsNothing);
      expect(find.text('Approvals'), findsNothing);
    });

    testWidgets('every tab on the console is a live destination', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpAdmin(tester, const AdminConsoleScreen());

      for (final section in AdminConsoleScreen.sections) {
        expect(
          find.text(section.label),
          findsOneWidget,
          reason: '${section.label} (${section.route}) is not on the console',
        );
      }
      for (final section in AdminConsoleScreen.governanceSections) {
        expect(
          find.text(section.label),
          findsOneWidget,
          reason: '${section.label} (${section.route}) is not on the console',
        );
      }
      for (final section in AdminConsoleScreen.analyticsSections) {
        expect(
          find.text(section.label),
          findsOneWidget,
          reason: '${section.label} (${section.route}) is not on the console',
        );
      }
      expect(find.text('GOVERNANCE'), findsOneWidget);
      expect(find.text('PLATFORM ANALYTICS'), findsOneWidget);
    });

    testWidgets('queue badges show the real total from each envelope', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repo = FakeAdminPortalRepository(
        handlers: {
          'getShopCertifications': (_) async => {
            'success': true,
            'data': [
              {'id': 'c1'},
            ],
            'pagination': {'count': 31},
          },
          'getStationApplications': (_) async => {
            'success': true,
            'data': <dynamic>[],
            'pagination': {'count': 12},
          },
          'getDeliveryApplications': (_) async => {
            'success': true,
            'data': <dynamic>[],
            'pagination': {'count': 7},
          },
          'getApprovals': (_) async => {
            'success': true,
            'data': <dynamic>[],
            'pagination': {'count': 4},
          },
          'getStaffRoles': (_) async => {
            'success': true,
            'data': <dynamic>[],
            'pagination': {'count': 9},
          },
        },
      );

      await pumpAdmin(
        tester,
        const AdminConsoleScreen(),
        repository: repo,
        stubVerification: false,
        overrides: [
          verificationSubmissionsProvider.overrideWith(
            (ref) async => const [
              VerificationSubmission(status: 'submitted'),
              VerificationSubmission(status: 'under_review'),
              VerificationSubmission(status: 'approved'),
            ],
          ),
        ],
      );

      // Each number is distinct so a badge cannot pass by borrowing another's.
      for (final count in ['31', '12', '7', '4', '9', '2']) {
        expect(
          find.text(count),
          findsOneWidget,
          reason: 'badge for $count is missing or duplicated',
        );
      }
    });

    testWidgets('a failing badge degrades to an error icon, not a crash', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repo = FakeAdminPortalRepository(
        handlers: {
          'getApprovals': (_) async => throw Exception('approvals down'),
        },
      );

      await pumpAdmin(tester, const AdminConsoleScreen(), repository: repo);

      // The console still renders every section; only the badge is replaced.
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(find.text('Approvals'), findsOneWidget);
      expect(find.text('Users'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('refresh re-reads every queue', (tester) async {
      final repo = FakeAdminPortalRepository();
      await pumpAdmin(tester, const AdminConsoleScreen(), repository: repo);

      final before = repo.calls.length;
      expect(before, greaterThan(0));

      await tester.tap(find.byTooltip('Refresh admin data'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(repo.calls.length, greaterThan(before));
    });
  });
}
