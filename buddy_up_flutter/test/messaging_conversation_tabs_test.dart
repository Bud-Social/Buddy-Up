import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/features/messaging/screens/conversation_list_screen.dart';

const _tabs = [
  ('messages', 'Messages'),
  ('archived', 'Archived'),
  ('communities', 'Community'),
  ('calls', 'Calls'),
  ('stories', 'Stories'),
];

Future<void> _pump(WidgetTester tester, ThemeData theme) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: const Scaffold(
        body: ConversationTabBar(
          tabs: _tabs,
          selectedKey: 'messages',
          onSelect: _noop,
        ),
      ),
    ),
  );
  await tester.pump();
}

void _noop(String _) {}

Color _pillColor(WidgetTester tester, String key) {
  final container = tester.widget<AnimatedContainer>(
    find.byKey(ValueKey('conversation-tab-$key')),
  );
  return (container.decoration! as BoxDecoration).color!;
}

void main() {
  group('ConversationTabBar', () {
    for (final themeCase in [
      ('dark', buildBuddyTheme()),
      ('light', buildBuddyLightTheme()),
    ]) {
      final (name, theme) = themeCase;
      final cs = theme.colorScheme;
      testWidgets('$name theme: selected pill is primary fill + onPrimary text', (
        tester,
      ) async {
        await _pump(tester, theme);

        expect(_pillColor(tester, 'messages'), cs.primary);
        final selectedText = tester.widget<Text>(find.text('Messages'));
        expect(selectedText.style!.color, cs.onPrimary);
        // Black-on-green in both themes (dark onPrimary is pure black;
        // light onPrimary is its near-black ink).
        expect(
          selectedText.style!.color,
          anyOf(Colors.black, BuddyLightColors.textPrimary),
        );

        // Unselected pills: transparent + variant text.
        expect(_pillColor(tester, 'calls'), Colors.transparent);
        final unselected = tester.widget<Text>(find.text('Calls'));
        expect(unselected.style!.color, cs.onSurfaceVariant);

        // Track: raised surface + hairline outline, same token in both.
        final track = tester.widget<Container>(
          find.byKey(const ValueKey('conversation-tab-bar')),
        );
        final decoration = track.decoration! as BoxDecoration;
        expect(decoration.color, cs.surfaceContainerHighest);
        expect(decoration.border!.top.color, cs.outlineVariant);
      });
    }

    testWidgets('light and dark selected fills match their own primary', (
      tester,
    ) async {
      await _pump(tester, buildBuddyTheme());
      final darkFill = _pillColor(tester, 'messages');
      await _pump(tester, buildBuddyLightTheme());
      final lightFill = _pillColor(tester, 'messages');
      // Same brand green both themes (the theme primary), not a static
      // dark surface.
      expect(darkFill, BuddyColors.green);
      expect(lightFill, BuddyColors.green);
      expect(darkFill, isNot(buildBuddyTheme().colorScheme.surface));
      expect(lightFill, isNot(buildBuddyLightTheme().colorScheme.surface));
    });
  });
}
