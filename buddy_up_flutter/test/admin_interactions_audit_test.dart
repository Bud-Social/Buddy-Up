import 'package:dio/dio.dart' hide Headers;
import 'package:dio/dio.dart' as dio show Headers;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrofit/retrofit.dart';

import 'package:buddy_up_flutter/data/models/verification.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_approvals_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_audit_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_email_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_moderation_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_orders_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_shops_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_staff_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_users_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_verification_screen.dart';
import 'package:buddy_up_flutter/features/admin/screens/admin_wallet_screen.dart';
import 'package:buddy_up_flutter/features/verification/providers/verification_provider.dart';

import 'support/admin_harness.dart';

/// Every test here acts on a real screen, through the real provider graph, and
/// asserts on the wire: the repository call's arguments and the number of
/// times it happened. The point is the guard rails around writes, not the
/// pixels.
void main() {
  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('users: suspension is a prompted, reasoned write', () {
    testWidgets('nothing is sent until the prompt is submitted', (
      tester,
    ) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getUsers': (_) async => {
            'success': true,
            'data': [
              {'id': 'u-1', 'username': 'sam'},
            ],
            'pagination': {'count': 1},
          },
          'suspendUser': (_) async => {
            'success': true,
            'message': 'Account suspended.',
          },
        },
      );
      await pumpAdmin(tester, const AdminUsersScreen(), repository: repo);

      await tester.tap(find.text('Suspend'));
      await tester.pump();

      // The prompt is open, but no request has gone out.
      expect(find.text('approved'), findsOneWidget);
      expect(repo.callsTo('suspendUser'), isEmpty);

      // A rejection needs its reason before the button exists; an approval
      // does not, but the reason is still what the user will read.
      final rejected = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'rejected'),
      );
      expect(
        rejected.onPressed,
        isNull,
        reason: 'a rejection without a reason is not submittable',
      );

      await tester.enterText(find.byType(TextField).last, 'Harassment');
      await tester.pump();
      await tester.tap(find.text('approved'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final call = repo.callsTo('suspendUser').single;
      expect(call.positionalArguments[0], 'u-1');
      expect((call.positionalArguments[1] as Map)['reason'], 'Harassment');
      expect(find.text('Account suspended.'), findsOneWidget);
    });

    testWidgets('a refused suspension is shown, not swallowed', (tester) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getUsers': (_) async => {
            'success': true,
            'data': [
              {'id': 'u-1', 'username': 'sam'},
            ],
            'pagination': {'count': 1},
          },
          'suspendUser': (_) async => throw Exception('nope'),
        },
      );
      await pumpAdmin(tester, const AdminUsersScreen(), repository: repo);

      await tester.tap(find.text('Suspend'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, 'Harassment');
      await tester.pump();
      await tester.tap(find.text('approved'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Action failed.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('orders: status moves are explicit', () {
    testWidgets('only the server-offered transitions are shown and sent', (
      tester,
    ) async {
      useTallSurface(tester);
      Map<String, dynamic>? sent;
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getOrders': (_) async => {
            'success': true,
            'data': [
              {
                'id': 'o-1',
                'order_number': 'BU-0001',
                'status': 'paid',
                'status_label': 'Paid',
                'allowed_next_statuses': ['processing', 'cancelled'],
                'fulfillment_type': 'delivery',
                'payment_status': 'paid',
              },
            ],
            'pagination': {'count': 1},
          },
          'updateOrderStatus': (invocation) async {
            sent = invocation.positionalArguments[1] as Map<String, dynamic>;
            return {'success': true, 'message': 'Order moved.'};
          },
        },
      );
      await pumpAdmin(tester, const AdminOrdersScreen(), repository: repo);

      await tester.tap(find.text('Status'));
      await tester.pump();

      expect(find.widgetWithText(ActionChip, 'Processing'), findsOneWidget);
      // `paid -> shipped` is not in the server's own list above, but it is
      // legal for a delivery order in the fulfillment-aware machine, and the
      // row deliberately shows the union of both rather than hiding one.
      expect(find.widgetWithText(ActionChip, 'Shipped'), findsOneWidget);
      // Neither machine allows this from `paid`.
      expect(find.widgetWithText(ActionChip, 'Pending'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'Operator note (optional)'),
        'Packed',
      );
      await tester.tap(find.widgetWithText(ActionChip, 'Processing'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(sent?['status'], 'processing');
      expect(sent?['note'], 'Packed');
      expect(find.text('Order moved.'), findsOneWidget);
    });
  });

  group('approvals: the second pair of eyes', () {
    Map<String, dynamic> pendingRequest() => {
      'id': 'a-1',
      'action': 'ban',
      'action_display': 'Ban Account',
      'status': 'pending',
      'is_open': true,
      'target_user': {'id': 'u-1', 'display_name': 'Sam Target'},
    };

    testWidgets('approve sends the row id and reports the applied effect', (
      tester,
    ) async {
      useTallSurface(tester);
      List<dynamic>? args;
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getApprovals': (_) async => {
            'success': true,
            'data': [pendingRequest()],
            'pagination': {'count': 1},
          },
          'approveApproval': (invocation) async {
            args = invocation.positionalArguments;
            return {
              'success': true,
              'message': 'Request approved.',
              'data': {'effect': 'The account was banned.'},
            };
          },
        },
      );
      await pumpAdmin(tester, const AdminApprovalsScreen(), repository: repo);

      await tester.tap(find.text('Approve'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(args?[0], 'a-1');
      expect((args?[1] as Map)['note'], '');
      expect(
        find.text('Request approved. The account was banned.'),
        findsOneWidget,
      );
    });

    testWidgets('reject cannot be sent without a note', (tester) async {
      useTallSurface(tester);
      Map<String, dynamic>? body;
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getApprovals': (_) async => {
            'success': true,
            'data': [pendingRequest()],
            'pagination': {'count': 1},
          },
          'rejectApproval': (invocation) async {
            body = invocation.positionalArguments[1] as Map<String, dynamic>;
            return {'success': true, 'message': 'Request rejected.'};
          },
        },
      );
      await pumpAdmin(tester, const AdminApprovalsScreen(), repository: repo);

      await tester.tap(find.text('Reject'));
      await tester.pump();

      // The dialog's confirm is the last 'Reject' on screen.
      TextButton confirm() => tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Reject').last,
      );
      expect(confirm().onPressed, isNull);

      await tester.enterText(find.byType(TextField).last, 'Duplicate request');
      await tester.pump();
      expect(confirm().onPressed, isNotNull);

      await tester.tap(find.widgetWithText(TextButton, 'Reject').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(body?['note'], 'Duplicate request');
      expect(find.text('Request rejected.'), findsOneWidget);
    });
  });

  group('staff roles: a queued grant is not a grant', () {
    testWidgets('default grant requests a second approver', (tester) async {
      useTallSurface(tester);
      Map<String, dynamic>? body;
      final repo = FakeAdminPortalRepository(
        handlers: {
          'grantStaffRole': (invocation) async {
            body = invocation.positionalArguments[0] as Map<String, dynamic>;
            return {
              'success': true,
              'message': 'Grant requested.',
              'data': {'status': 'pending'},
            };
          },
        },
      );
      await pumpAdmin(tester, const AdminStaffScreen(), repository: repo);

      await tester.tap(find.text('Grant a staff role'));
      await tester.pump();

      final button = find.widgetWithText(FilledButton, 'Raise grant request');
      expect(
        tester.widget<FilledButton>(button).onPressed,
        isNull,
        reason: 'a grant with no user id is not submittable',
      );

      await tester.enterText(find.byType(TextField).at(0), 'u-9');
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(body?['user'], 'u-9');
      expect(body?['requires_second'], isTrue);
      // The notice must not say the colleague has access.
      expect(find.textContaining('Nothing is active yet'), findsOneWidget);
    });

    testWidgets('turning the second approver off says what that means', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpAdmin(tester, const AdminStaffScreen());

      await tester.tap(find.text('Grant a staff role'));
      await tester.pump();
      expect(find.text('Raise grant request'), findsOneWidget);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();

      expect(find.text('Grant immediately'), findsOneWidget);
      expect(find.textContaining('no second pair of eyes'), findsOneWidget);
    });

    testWidgets('revoke asks first, and only then sends', (tester) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getStaffRoles': (_) async => {
            'success': true,
            'data': [
              {
                'id': 'r-1',
                'role': 'moderator',
                'role_display': 'Moderator',
                'user': {'id': 'u-1', 'display_name': 'Sam Staff'},
                'is_active': true,
              },
            ],
            'pagination': {'count': 1},
          },
          'revokeStaffRole': (_) async => {
            'success': true,
            'message': 'Role revoked.',
          },
        },
      );
      await pumpAdmin(tester, const AdminStaffScreen(), repository: repo);

      await tester.tap(find.text('Revoke'));
      await tester.pump();
      expect(repo.callsTo('revokeStaffRole'), isEmpty);
      expect(find.text('Keep the role'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Revoke').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(repo.callsTo('revokeStaffRole'), hasLength(1));
      expect(find.text('Role revoked.'), findsOneWidget);
    });
  });

  group('moderation: takedown is registry-gated', () {
    Map<String, dynamic> flag() => {
      'id': 'f-1',
      'flag_reason': 'spam',
      'severity': 'high',
      'content_type': 'feed.post',
      'content_id': 'p-1',
    };

    testWidgets(
      'remove is offered for a supported type and records the action',
      (tester) async {
        useTallSurface(tester);
        Map<String, dynamic>? body;
        final repo = FakeAdminPortalRepository(
          handlers: {
            'getContentFlagQueue': (_) async => {
              'success': true,
              'data': [flag()],
              'supported_content_types': {
                'feed.post': {'label': 'Posts'},
              },
            },
            'actOnContentFlag': (invocation) async {
              body = invocation.positionalArguments[1] as Map<String, dynamic>;
              return {'success': true, 'message': 'Flag removed.'};
            },
          },
        );
        await pumpAdmin(
          tester,
          const AdminModerationScreen(),
          repository: repo,
        );

        await tester.tap(find.text('Remove'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(body?['action'], 'remove');
        expect(find.text('Flag removed.'), findsOneWidget);
      },
    );

    testWidgets('remove is disabled when the server has no takedown handler', (
      tester,
    ) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getContentFlagQueue': (_) async => {
            'success': true,
            'data': [
              {
                'id': 'f-2',
                'flag_reason': 'spam',
                'severity': 'high',
                'content_type': 'unknown.thing',
                'content_id': 'x-1',
              },
            ],
          },
        },
      );
      await pumpAdmin(tester, const AdminModerationScreen(), repository: repo);

      // The hint says why, and the button does nothing.
      expect(find.textContaining('no takedown handler'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pump();

      expect(repo.callsTo('actOnContentFlag'), isEmpty);
    });
  });

  group('email console: one recipient, validated before the wire', () {
    testWidgets('a message to a user id carries user_id and the text', (
      tester,
    ) async {
      useTallSurface(tester);
      Map<String, dynamic>? body;
      final repo = FakeAdminPortalRepository(
        handlers: {
          'sendStaffEmail': (invocation) async {
            body = invocation.positionalArguments[0] as Map<String, dynamic>;
            return {'success': true, 'message': 'Message queued.'};
          },
        },
      );
      await pumpAdmin(tester, const AdminEmailScreen(), repository: repo);

      await tester.tap(find.text('Write a message'));
      await tester.pump();

      final send = find.widgetWithText(FilledButton, 'Send message');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);

      await tester.enterText(
        find.byType(TextField).at(0),
        '123e4567-e89b-12d3-a456-426614174000',
      );
      await tester.enterText(find.byType(TextField).at(1), 'Hello');
      await tester.enterText(find.byType(TextField).at(2), 'A short note.');
      await tester.pump();

      expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
      await tester.tap(send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(body?['user_id'], '123e4567-e89b-12d3-a456-426614174000');
      expect(body?.containsKey('email'), isFalse);
      expect(body?['subject'], 'Hello');
      expect(find.text('Message queued.'), findsOneWidget);
    });

    testWidgets('a typed address is sendable too — the server accepts one', (
      tester,
    ) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository();
      await pumpAdmin(tester, const AdminEmailScreen(), repository: repo);

      await tester.tap(find.text('Write a message'));
      await tester.pump();

      await tester.enterText(
        find.byType(TextField).at(0),
        'person@example.com',
      );
      await tester.enterText(find.byType(TextField).at(1), 'Hello');
      await tester.enterText(find.byType(TextField).at(2), 'A short note.');
      await tester.pump();

      // The helper text promises an address is looked up; the send button has
      // to agree with it.
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Send message'),
            )
            .onPressed,
        isNotNull,
      );
    });
  });

  group('audit export: an empty file is a failure, not a download', () {
    testWidgets('the empty-export guard explains itself', (tester) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'exportAuditLog': (_) async => HttpResponse<dynamic>(
            <int>[],
            Response<dynamic>(
              requestOptions: RequestOptions(path: '/governance/audit/export/'),
              headers: dio.Headers.fromMap({
                'content-disposition': [
                  'attachment; filename="admin-audit-20261218.csv"',
                ],
              }),
            ),
          ),
        },
      );
      await pumpAdmin(tester, const AdminAuditScreen(), repository: repo);

      await tester.tap(find.text('Export CSV'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('The server returned an empty export'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('filters and paging are real requests', () {
    testWidgets('a filter chip and a page both change the query', (
      tester,
    ) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getUsers': (_) async => {
            'success': true,
            'data': <dynamic>[],
            'pagination': {'count': 60},
          },
        },
      );
      await pumpAdmin(tester, const AdminUsersScreen(), repository: repo);

      expect(find.text('Page 1 of 3 · 60 total'), findsOneWidget);

      await tester.tap(find.text('User'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(repo.callsTo('getUsers').last.namedArguments[#role], 'user');

      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final page2 = repo.callsTo('getUsers').last;
      expect(page2.namedArguments[#page], 2);
      // The filter survives the page change: paging never resets a filter.
      expect(page2.namedArguments[#role], 'user');
    });

    testWidgets('a one-page list does not offer Next', (tester) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getUsers': (_) async => {
            'success': true,
            'data': [
              {'id': 'u-1', 'username': 'sam'},
            ],
            'pagination': {'count': 1},
          },
        },
      );
      await pumpAdmin(tester, const AdminUsersScreen(), repository: repo);

      final next = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Next'),
      );
      expect(next.onPressed, isNull);
    });

    testWidgets('an empty list renders no pager at all', (tester) async {
      useTallSurface(tester);
      await pumpAdmin(tester, const AdminUsersScreen());

      expect(find.textContaining('total'), findsNothing);
      expect(find.text('Next'), findsNothing);
    });
  });

  group('shop certification review', () {
    Future<void> openQueue(WidgetTester tester) async {
      await tester.tap(find.text('Certification queue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Review'));
      await tester.pump();
    }

    testWidgets('an approval sends the status and no rejection reason', (
      tester,
    ) async {
      useTallSurface(tester);
      List<dynamic>? args;
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getShopCertifications': (_) async => {
            'success': true,
            'data': [
              {
                'id': 'cert-1',
                'shop_name': 'Iron Foundry',
                'status': 'submitted',
              },
            ],
            'pagination': {'count': 1},
          },
          'reviewShopCertification': (invocation) async {
            args = invocation.positionalArguments;
            return {'success': true, 'message': 'Application reviewed.'};
          },
        },
      );
      await pumpAdmin(tester, const AdminShopsScreen(), repository: repo);

      await openQueue(tester);
      await tester.tap(find.text('approved'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(args?[0], 'cert-1');
      final body = args?[1] as Map;
      expect(body['status'], 'approved');
      expect(body.containsKey('rejection_reason'), isFalse);
      expect(find.text('Application reviewed.'), findsOneWidget);
    });

    testWidgets('a rejection carries the reason, and cannot go without one', (
      tester,
    ) async {
      useTallSurface(tester);
      Map<String, dynamic>? body;
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getShopCertifications': (_) async => {
            'success': true,
            'data': [
              {
                'id': 'cert-1',
                'shop_name': 'Iron Foundry',
                'status': 'submitted',
              },
            ],
            'pagination': {'count': 1},
          },
          'reviewShopCertification': (invocation) async {
            body = invocation.positionalArguments[1] as Map<String, dynamic>;
            return {'success': true, 'message': 'Application reviewed.'};
          },
        },
      );
      await pumpAdmin(tester, const AdminShopsScreen(), repository: repo);

      await openQueue(tester);

      final rejected = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'rejected'),
      );
      expect(rejected.onPressed, isNull);

      await tester.enterText(
        find.byType(TextField).last,
        'Certificate expired',
      );
      await tester.pump();
      await tester.tap(find.text('rejected'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(body?['status'], 'rejected');
      expect(body?['rejection_reason'], 'Certificate expired');
    });
  });

  group('wallet: read-only by construction', () {
    testWidgets('no interaction ever sends a write', (tester) async {
      useTallSurface(tester);
      final repo = FakeAdminPortalRepository(
        handlers: {
          'getTransactions': (_) async => {
            'success': true,
            'data': [
              {'id': 't-1', 'description': 'Token top-up'},
            ],
            'pagination': {'count': 1},
          },
        },
      );
      await pumpAdmin(tester, const AdminWalletScreen(), repository: repo);

      await tester.tap(find.text('Details'));
      await tester.pump();
      await tester.tap(find.text('Hide'));
      await tester.pump();

      expect(repo.calls, isNotEmpty);
      for (final call in repo.calls) {
        final name = call.memberName.toString();
        expect(
          name,
          contains('get'),
          reason: 'the wallet tab called a non-read method: $name',
        );
      }
    });
  });

  group('verification: two people, two different outcomes', () {
    testWidgets('send for decision reports waiting, never approval', (
      tester,
    ) async {
      useTallSurface(tester);
      Map<String, dynamic>? body;
      final fake = FakeVerificationRepository(
        handlers: {
          'reviewSubmission': (invocation) async {
            body = invocation.positionalArguments[1] as Map<String, dynamic>;
            return {
              'id': 'v-1',
              'verification_type': 'trainer',
              'status': 'under_review',
              'approval_request': {
                'status': 'pending',
                'required_scope': 'verification.decide',
                'requested_by_profile': 'Staffer',
              },
            };
          },
        },
      );
      await pumpAdmin(
        tester,
        const AdminVerificationScreen(),
        stubVerification: false,
        overrides: [
          verificationRepositoryProvider.overrideWithValue(fake),
          verificationSubmissionsProvider.overrideWith(
            (ref) async => const [
              VerificationSubmission(
                id: 'v-1',
                verificationType: 'trainer',
                status: 'submitted',
              ),
            ],
          ),
        ],
      );

      await tester.tap(find.text('Send for decision'));
      await tester.pump();

      expect(find.textContaining('does not approve anything'), findsOneWidget);

      await tester.tap(find.text('Request decision'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(body?['action'], 'approve');
      expect(find.textContaining('awaiting a second approver'), findsOneWidget);
      expect(find.textContaining('Nothing has been applied'), findsOneWidget);
      // The forbidden sentence: the 202 is not an approval.
      expect(find.text('The trainer application was approved.'), findsNothing);
    });

    testWidgets('a pending request offers the second approver a decision', (
      tester,
    ) async {
      useTallSurface(tester);
      Map<String, dynamic>? body;
      final fake = FakeVerificationRepository(
        handlers: {
          'decideSubmission': (invocation) async {
            body = invocation.positionalArguments[1] as Map<String, dynamic>;
            return {
              'id': 'v-2',
              'verification_type': 'trainer',
              'status': 'approved',
              'approval': {
                'status': 'approved',
                'decision': 'approve',
                'applied_at': '2026-12-18T10:00:00Z',
                'effect': 'The trainer application was approved.',
              },
            };
          },
        },
      );
      await pumpAdmin(
        tester,
        const AdminVerificationScreen(),
        stubVerification: false,
        overrides: [
          verificationRepositoryProvider.overrideWithValue(fake),
          verificationSubmissionsProvider.overrideWith(
            (ref) async => const [
              VerificationSubmission(
                id: 'v-2',
                verificationType: 'trainer',
                status: 'under_review',
                pendingApproval: VerificationApprovalState(
                  id: 'ap-1',
                  status: 'pending',
                  decision: 'approve',
                ),
              ),
            ],
          ),
        ],
      );

      await tester.tap(find.text('Approve'));
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Approve and apply'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(body?['action'], 'approve');
      expect(
        find.text('The trainer application was approved.'),
        findsOneWidget,
      );
    });

    testWidgets('a 403 names the separation of duties, not a generic refusal', (
      tester,
    ) async {
      useTallSurface(tester);
      final fake = FakeVerificationRepository(
        handlers: {
          'decideSubmission': (_) async => throw DioException(
            requestOptions: RequestOptions(path: '/verification/decide/'),
            response: Response(
              requestOptions: RequestOptions(path: '/verification/decide/'),
              statusCode: 403,
              data: {
                'detail':
                    'The person who raised this request cannot be the one who decides it',
              },
            ),
          ),
        },
      );
      await pumpAdmin(
        tester,
        const AdminVerificationScreen(),
        stubVerification: false,
        overrides: [
          verificationRepositoryProvider.overrideWithValue(fake),
          verificationSubmissionsProvider.overrideWith(
            (ref) async => const [
              VerificationSubmission(
                id: 'v-3',
                verificationType: 'trainer',
                status: 'under_review',
                pendingApproval: VerificationApprovalState(
                  id: 'ap-2',
                  status: 'pending',
                  decision: 'approve',
                ),
              ),
            ],
          ),
        ],
      );

      await tester.tap(find.text('Approve'));
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Approve and apply'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('cannot be the one who decides'),
        findsWidgets,
      );
      expect(
        find.textContaining('two-person approval is enforced server-side'),
        findsWidgets,
      );
    });
  });
}
