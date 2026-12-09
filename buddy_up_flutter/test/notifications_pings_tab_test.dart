import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';
import 'package:buddy_up_flutter/features/notifications/screens/notifications_screen.dart';
import 'package:buddy_up_flutter/features/together/together_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// No-network notifier: pings load as empty lists.
class _FakeTogetherNotifier extends TogetherNotifier {
  @override
  TogetherState build() => const TogetherState();

  @override
  Future<void> load() async {
    state = const TogetherState();
  }

  @override
  Future<void> loadBuddies() async {}
}

Widget wrap() {
  return ProviderScope(
    overrides: [
      notificationsProvider.overrideWith((ref) async => []),
      unreadCountProvider.overrideWith((ref) async => 0),
      togetherProvider.overrideWith(() => _FakeTogetherNotifier()),
    ],
    child: const MaterialApp(home: NotificationsScreen()),
  );
}

void main() {
  testWidgets('five tabs render including Pings', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    for (final label in ['All', 'Social', 'Live', 'Commerce', 'Pings']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    final tabBar = tester.widget<TabBar>(find.byType(TabBar));
    expect(tabBar.tabs, hasLength(5));
  });

  testWidgets('Pings tab shows the shared Together body', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pings'));
    await tester.pumpAndSettle();

    expect(find.byType(TogetherPingsBody), findsOneWidget);
    // The body's own Received/Sent/Send tabs are present.
    expect(find.text('Received'), findsOneWidget);
    expect(find.text('Sent'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
  });

  testWidgets('other tabs still show the empty notifications state', (
    tester,
  ) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('No notifications'), findsOneWidget);
    expect(find.byType(TogetherPingsBody), findsNothing);
  });
}
