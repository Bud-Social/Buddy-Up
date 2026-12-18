import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/admin/screens/admin_analytics_ai_quality_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_analytics_overview_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_analytics_predictive_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_analytics_trending_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_analytics_trends_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_approvals_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_audit_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_communities_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_delivery_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_email_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_gyms_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_moderation_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_orders_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_shops_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_staff_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_stations_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_users_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_verification_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_wallet_screen.dart';
import 'package:buddy_up_flutter/data/models/verification.dart';
import 'package:buddy_up_flutter/features/verification/providers/verification_provider.dart';

import 'support/admin_harness.dart';

typedef _Tab = ({
  String name,
  Widget Function() build,
  bool gates,
  String? emptyText,
  String errorFallback,
});

/// One entry per admin destination in the router. `gates` is whether the
/// screen itself re-checks isStaff in build (the router gate is a separate
/// layer, tested in admin_router_gate_test.dart).
final List<_Tab> _tabs = [
  (
    name: 'Users',
    build: () => const AdminUsersScreen(),
    gates: false,
    emptyText: 'No users match the current filters.',
    errorFallback: 'Failed to load users.',
  ),
  (
    name: 'Shops',
    build: () => const AdminShopsScreen(),
    gates: false,
    emptyText: 'No shops match the current filters.',
    errorFallback: 'Failed to load shops.',
  ),
  (
    name: 'Orders',
    build: () => const AdminOrdersScreen(),
    gates: false,
    emptyText: 'No orders match the current filters.',
    errorFallback: 'Failed to load orders.',
  ),
  (
    name: 'Gyms',
    build: () => const AdminGymsScreen(),
    gates: false,
    emptyText: 'No gyms match the current filters.',
    errorFallback: 'Failed to load gyms.',
  ),
  (
    name: 'Communities',
    build: () => const AdminCommunitiesScreen(),
    gates: false,
    emptyText: 'No communities match the current filters.',
    errorFallback: 'Failed to load communities.',
  ),
  (
    name: 'Stations',
    build: () => const AdminStationsScreen(),
    gates: false,
    emptyText: 'No stations match the current filters.',
    errorFallback: 'Failed to load stations.',
  ),
  (
    name: 'Delivery',
    build: () => const AdminDeliveryScreen(),
    gates: false,
    emptyText: 'No couriers match the current filters.',
    errorFallback: 'Failed to load couriers.',
  ),
  (
    name: 'Wallet',
    build: () => const AdminWalletScreen(),
    gates: false,
    emptyText: 'No transactions match the current filters.',
    errorFallback: 'Failed to load transactions.',
  ),
  (
    name: 'Moderation',
    build: () => const AdminModerationScreen(),
    gates: true,
    emptyText: 'No un-actioned flags.',
    errorFallback: 'Failed to load the flag queue.',
  ),
  (
    name: 'Approvals',
    build: () => const AdminApprovalsScreen(),
    gates: true,
    emptyText: 'No requests match these filters.',
    errorFallback: 'Failed to load approvals.',
  ),
  (
    name: 'Staff roles',
    build: () => const AdminStaffScreen(),
    gates: true,
    emptyText: 'No role assignments match.',
    errorFallback: 'Failed to load staff roles.',
  ),
  (
    name: 'Audit log',
    build: () => const AdminAuditScreen(),
    gates: true,
    emptyText: 'No audit rows match these filters.',
    errorFallback: 'Failed to load the audit log.',
  ),
  (
    name: 'Email console',
    build: () => const AdminEmailScreen(),
    gates: true,
    emptyText: 'No messages match this filter.',
    errorFallback: 'Failed to load the send log.',
  ),
  (
    name: 'Verification',
    build: () => const AdminVerificationScreen(),
    gates: true,
    emptyText: 'No applications match this filter.',
    errorFallback: 'Could not load verification submissions.',
  ),
  (
    name: 'Analytics overview',
    build: () => const AdminAnalyticsOverviewScreen(),
    gates: true,
    emptyText: 'No KPIs in this response.',
    errorFallback: 'Could not load the platform overview.',
  ),
  (
    name: 'Analytics trends',
    build: () => const AdminAnalyticsTrendsScreen(),
    gates: true,
    // A series with no buckets still renders its metric header and totals;
    // it has no "empty" state of its own.
    emptyText: null,
    errorFallback: 'Could not load this metric series.',
  ),
  (
    name: 'Analytics trending',
    build: () => const AdminAnalyticsTrendingScreen(),
    gates: true,
    // An unavailable kind renders the refusal panel, not the empty state.
    emptyText: null,
    errorFallback: 'Could not load this trending list.',
  ),
  (
    name: 'AI quality',
    build: () => const AdminAnalyticsAiQualityScreen(),
    gates: true,
    emptyText: 'No AI calls in this window.',
    errorFallback: 'Could not load the AI quality report.',
  ),
  (
    name: 'Recommendation signals',
    build: () => const AdminAnalyticsPredictiveScreen(),
    gates: true,
    emptyText: null,
    errorFallback: 'Could not load the recommendation signals.',
  ),
];

void main() {
  // The analytics export bar builds its URL from `Env.apiBaseUrl`, which reads
  // flutter_dotenv. The app boots that in main(); a widget test does not.
  dotenv.loadFromString(
    envString: 'API_BASE_URL=https://api.buddyup.app/api/v1',
  );

  group('staff gate on every gated tab', () {
    for (final tab in _tabs.where((tab) => tab.gates)) {
      testWidgets('${tab.name} refuses a personal account', (tester) async {
        final repo = FakeAdminPortalRepository();
        await pumpAdmin(tester, tab.build(), isStaff: false, repository: repo);

        expect(
          find.textContaining(kStaffGateText),
          findsOneWidget,
          reason: '${tab.name} must render the staff gate',
        );
        expect(
          repo.calls,
          isEmpty,
          reason: '${tab.name} must not call the portal before the gate',
        );
      });
    }
  });

  group('every console tab has an empty state', () {
    for (final tab in _tabs.where((tab) => tab.emptyText != null)) {
      testWidgets('${tab.name} says what empty means', (tester) async {
        // Several empty states sit below the fold of a lazy ListView.
        tester.view.physicalSize = const Size(1200, 4200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpAdmin(tester, tab.build());

        expect(
          find.text(tab.emptyText!),
          findsWidgets,
          reason: '${tab.name} lost its empty state',
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('every console tab surfaces a load failure', () {
    for (final tab in _tabs.where((tab) => tab.name != 'Verification')) {
      testWidgets('${tab.name} shows the error and a retry', (tester) async {
        final repo = FakeAdminPortalRepository(
          fallback: (_) async => throw Exception('backend down'),
        );
        await pumpAdmin(tester, tab.build(), repository: repo);

        expect(
          find.textContaining(tab.errorFallback),
          findsWidgets,
          reason: '${tab.name} hid the failure behind a spinner',
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('section tabs are all reachable and all empty-safe', () {
    testWidgets('shops: certification queue', (tester) async {
      await pumpAdmin(tester, const AdminShopsScreen());
      expect(find.text('No shops match the current filters.'), findsOneWidget);

      await _tapTab(tester, 'Certification queue');

      expect(find.text('Nothing waiting for review.'), findsOneWidget);
    });

    testWidgets('stations: applications', (tester) async {
      await pumpAdmin(tester, const AdminStationsScreen());
      expect(
        find.text('No stations match the current filters.'),
        findsOneWidget,
      );

      await _tapTab(tester, 'Applications');

      expect(find.text('Nothing waiting for review.'), findsOneWidget);
    });

    testWidgets('delivery: applications', (tester) async {
      await pumpAdmin(tester, const AdminDeliveryScreen());
      expect(
        find.text('No couriers match the current filters.'),
        findsOneWidget,
      );

      await _tapTab(tester, 'Applications');

      expect(find.text('Nothing waiting for review.'), findsOneWidget);
    });

    testWidgets('wallet: reconciliation is read-only and renders', (
      tester,
    ) async {
      await pumpAdmin(tester, const AdminWalletScreen());
      expect(
        find.text('No transactions match the current filters.'),
        findsOneWidget,
      );

      await _tapTab(tester, 'Reconciliation');

      expect(find.text('Writes ledger'), findsOneWidget);
      expect(find.text('No'), findsOneWidget);
    });

    testWidgets('moderation: every queue has its own empty state', (
      tester,
    ) async {
      await pumpAdmin(tester, const AdminModerationScreen());
      expect(find.text('No un-actioned flags.'), findsOneWidget);

      for (final entry in const [
        ('Reports', 'No reports match this filter.'),
        ('Actions', 'No moderation actions recorded.'),
        ('Appeals', 'No appeals here.'),
        ('Praise', 'No commendations recorded.'),
      ]) {
        await _tapTab(tester, entry.$1);
        expect(
          find.text(entry.$2),
          findsOneWidget,
          reason: '${entry.$1} tab is missing its empty state',
        );
      }
    });
  });

  testWidgets('Verification shows the error and a retry', (tester) async {
    await pumpAdmin(
      tester,
      const AdminVerificationScreen(),
      stubVerification: false,
      overrides: [
        verificationSubmissionsProvider.overrideWith(
          (ref) async => throw Exception('queue down'),
        ),
      ],
    );

    expect(
      find.textContaining('Could not load verification submissions.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  group('every console tab renders a row', () {
    final cases =
        <
          ({
            String name,
            Widget Function() build,
            String method,
            Map<String, dynamic> row,
            String expectText,
          })
        >[
          (
            name: 'Users',
            build: () => const AdminUsersScreen(),
            method: 'getUsers',
            row: {'id': 'u-1', 'username': 'sam', 'email': 'sam@example.com'},
            expectText: 'sam',
          ),
          (
            name: 'Shops',
            build: () => const AdminShopsScreen(),
            method: 'getShops',
            row: {'id': 's1', 'name': 'Iron Foundry'},
            expectText: 'Iron Foundry',
          ),
          (
            name: 'Orders',
            build: () => const AdminOrdersScreen(),
            method: 'getOrders',
            row: {'id': 'o1', 'order_number': 'BU-0001'},
            expectText: '#BU-0001',
          ),
          (
            name: 'Gyms',
            build: () => const AdminGymsScreen(),
            method: 'getGyms',
            row: {'id': 'g1', 'name': 'Iron Foundry'},
            expectText: 'Iron Foundry',
          ),
          (
            name: 'Communities',
            build: () => const AdminCommunitiesScreen(),
            method: 'getCommunities',
            row: {'id': 'c1', 'group_name': 'Westlands Runners'},
            expectText: 'Westlands Runners',
          ),
          (
            name: 'Stations',
            build: () => const AdminStationsScreen(),
            method: 'getStations',
            row: {'id': 'st1', 'name': 'Westlands Pickup'},
            expectText: 'Westlands Pickup',
          ),
          (
            name: 'Delivery',
            build: () => const AdminDeliveryScreen(),
            method: 'getDeliveryPersonnel',
            row: {'id': 'd1', 'username': 'kim', 'display_name': 'Courier Kim'},
            expectText: 'Courier Kim',
          ),
          (
            name: 'Wallet',
            build: () => const AdminWalletScreen(),
            method: 'getTransactions',
            row: {'id': 't1', 'description': 'Token top-up'},
            expectText: 'Token top-up',
          ),
          (
            name: 'Moderation',
            build: () => const AdminModerationScreen(),
            method: 'getContentFlagQueue',
            row: {
              'id': 'f1',
              'flag_reason': 'spam',
              'severity': 'high',
              'content_type': 'feed.post',
              'content_id': 'p1',
            },
            expectText: 'spam',
          ),
          (
            name: 'Approvals',
            build: () => const AdminApprovalsScreen(),
            method: 'getApprovals',
            row: {
              'id': 'a1',
              'action': 'ban',
              'action_display': 'Ban Account',
              'status': 'pending',
              'target_user': {'id': 'u1', 'display_name': 'Sam Target'},
            },
            expectText: 'Ban Account',
          ),
          (
            name: 'Staff roles',
            build: () => const AdminStaffScreen(),
            method: 'getStaffRoles',
            row: {
              'id': 'r1',
              'role': 'moderator',
              'role_display': 'Moderator',
              'user': {'id': 'u1', 'display_name': 'Sam Staff'},
            },
            expectText: 'Sam Staff',
          ),
          (
            name: 'Audit log',
            build: () => const AdminAuditScreen(),
            method: 'getAuditLog',
            row: {'id': 'l1', 'action': 'users.suspend'},
            expectText: 'users.suspend',
          ),
          (
            name: 'Email console',
            build: () => const AdminEmailScreen(),
            method: 'getEmailLog',
            row: {'id': 'e1', 'subject': 'Welcome aboard'},
            expectText: 'Welcome aboard',
          ),
          (
            name: 'Analytics overview',
            build: () => const AdminAnalyticsOverviewScreen(),
            method: 'getAnalyticsOverview',
            row: {
              'kpis': [
                {
                  'key': 'users.total',
                  'label': 'Total users',
                  'value': 1240,
                  'kind': 'gauge',
                },
              ],
            },
            expectText: 'Total users',
          ),
          (
            name: 'Analytics trends',
            build: () => const AdminAnalyticsTrendsScreen(),
            method: 'getAnalyticsTimeseries',
            row: {
              'metric': {'key': 'feed.posts', 'label': 'Posts published'},
              'series': [
                {'date': '2026-01-01', 'value': 3},
              ],
              'totals': {'sum': 3, 'non_zero_buckets': 1},
            },
            expectText: 'Posts published',
          ),
          (
            name: 'Analytics trending',
            build: () => const AdminAnalyticsTrendingScreen(),
            method: 'getAnalyticsTrending',
            row: {
              'kind': 'posts',
              'available': true,
              'items': [
                {'rank': 1, 'post_id': 'p1', 'author_username': 'sam'},
              ],
            },
            expectText: '#1',
          ),
          (
            name: 'AI quality',
            build: () => const AdminAnalyticsAiQualityScreen(),
            method: 'getAnalyticsAiQuality',
            row: {
              'models': [
                {'model': 'gpt-x', 'task': 'chat', 'calls': 5},
              ],
            },
            expectText: 'gpt-x',
          ),
          (
            name: 'Recommendation signals',
            build: () => const AdminAnalyticsPredictiveScreen(),
            method: 'getAnalyticsPredictive',
            row: {
              'signals': [
                {
                  'key': 'recommendation.impressions.ai',
                  'label': 'AI impressions',
                  'value': 3,
                },
              ],
            },
            expectText: 'AI impressions',
          ),
        ];

    for (final c in cases) {
      testWidgets('${c.name} draws its row', (tester) async {
        tester.view.physicalSize = const Size(1200, 4200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final repo = FakeAdminPortalRepository(
          handlers: {
            c.method: (_) async => {
              'success': true,
              // Analytics reports are one object; every other list is rows.
              'data': c.method.startsWith('getAnalytics') ? c.row : [c.row],
              'pagination': {'count': 1},
            },
          },
        );
        await pumpAdmin(tester, c.build(), repository: repo);

        expect(
          find.textContaining(c.expectText),
          findsWidgets,
          reason: '${c.name} swallowed its row',
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Verification draws a submission', (tester) async {
      await pumpAdmin(
        tester,
        const AdminVerificationScreen(),
        stubVerification: false,
        overrides: [
          verificationSubmissionsProvider.overrideWith(
            (ref) async => const [
              VerificationSubmission(
                id: 'v1',
                verificationType: 'trainer',
                status: 'submitted',
              ),
            ],
          ),
        ],
      );

      expect(find.text('Trainer'), findsWidgets);
    });
  });

  group('every console tab has a loading state that is not an error', () {
    for (final tab in _tabs.where((tab) => tab.name != 'Verification')) {
      testWidgets('${tab.name} loads without crashing', (tester) async {
        final repo = FakeAdminPortalRepository(
          fallback: (_) => pending<dynamic>(),
        );
        await pumpAdmin(tester, tab.build(), repository: repo);

        // Loading is defined by what it is not: not the empty state, not the
        // error banner, and not a crash. Some tabs render a bare spacer on
        // purpose (no spinner flash on a fast local read), so an indicator is
        // not required.
        if (tab.emptyText != null) {
          expect(
            find.text(tab.emptyText!),
            findsNothing,
            reason: '${tab.name} shows its empty state while still loading',
          );
        }
        expect(
          find.textContaining(tab.errorFallback),
          findsNothing,
          reason: '${tab.name} shows an error while still loading',
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Verification loads without crashing', (tester) async {
    await pumpAdmin(
      tester,
      const AdminVerificationScreen(),
      stubVerification: false,
      overrides: [
        verificationSubmissionsProvider.overrideWith(
          (ref) => pending<List<VerificationSubmission>>(),
        ),
      ],
    );

    expect(find.text('No applications match this filter.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('moderation queues render their rows per tab', () {
    testWidgets('reports, actions, appeals and praise', (tester) async {
      tester.view.physicalSize = const Size(1200, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repo = FakeAdminPortalRepository(
        handlers: {
          'getModerationReports': (_) async => {
            'results': [
              {
                'id': 'r1',
                'reason': 'harassment',
                'status': 'open',
                'description': 'Mean comment',
              },
            ],
          },
          'getModerationActions': (_) async => {
            'results': [
              {'id': 'a1', 'action': 'warning', 'reason': 'Be nice'},
            ],
          },
          'getModerationAppeals': (_) async => {
            'results': [
              {
                'id': 'ap12345678',
                'reason': 'It was a joke',
                'status': 'submitted',
              },
            ],
          },
          'getModerationCommendations': (_) async => {
            'results': [
              {
                'id': 'cm1',
                'category': 'helpful',
                'category_display': 'Helpful',
              },
            ],
          },
        },
      );
      await pumpAdmin(tester, const AdminModerationScreen(), repository: repo);

      for (final entry in const [
        ('Reports', 'harassment'),
        ('Actions', 'warning'),
        ('Appeals', 'Appeal ap123456'),
        ('Praise', 'Helpful'),
      ]) {
        await _tapTab(tester, entry.$1);
        expect(
          find.textContaining(entry.$2),
          findsWidgets,
          reason: '${entry.$1} did not render its row',
        );
      }
    });
  });

  group('wallet reconciliation failure is its own error', () {
    testWidgets('the reconciliation tab shows its message', (tester) async {
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getReconciliation': (_) async => throw Exception('ledger offline'),
        },
      );
      await pumpAdmin(tester, const AdminWalletScreen(), repository: repo);

      await _tapTab(tester, 'Reconciliation');

      expect(find.text('Reconciliation failed.'), findsOneWidget);
    });
  });

  group('analytics refusals are not empty results', () {
    testWidgets(
      'trending renders the refusal panel when a kind is unavailable',
      (tester) async {
        final repo = FakeAdminPortalRepository(
          handlers: {
            'getAnalyticsTrending': (_) async => {
              'success': true,
              'data': {
                'kind': 'pages',
                'available': false,
                'reason': 'Page-level trending is not measured yet.',
              },
            },
          },
        );
        await pumpAdmin(
          tester,
          const AdminAnalyticsTrendingScreen(),
          repository: repo,
        );

        expect(find.textContaining('not measured yet'), findsWidgets);
        expect(find.text('Nothing trended in this window.'), findsNothing);
      },
    );

    testWidgets('trending distinguishes an empty list from a refusal', (
      tester,
    ) async {
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getAnalyticsTrending': (_) async => {
            'success': true,
            'data': {'kind': 'posts', 'available': true, 'items': []},
          },
        },
      );
      await pumpAdmin(
        tester,
        const AdminAnalyticsTrendingScreen(),
        repository: repo,
      );

      expect(find.text('Nothing trended in this window.'), findsOneWidget);
    });
  });
}

/// Taps a tab and lets its switch animation finish.
Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
