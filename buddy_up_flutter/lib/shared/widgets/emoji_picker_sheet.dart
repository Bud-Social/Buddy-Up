import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';

/// Curated quick row kept for callers that reference it directly.
const List<String> composerEmojis = [
  '😀', '😂', '🥲', '😍', '🥳', '😎', '🤔', '😤',
  '💪', '🔥', '🏋️', '🤝', '👏', '❤️', '💯', '✨',
  '🎉', '✅', '🙌', '👍', '👀', '🚀', '⚡', '🎯',
  '🏃', '🚴', '🧘', '🥗', '💧', '😴', '💀', '😂',
];

/// Full emoji picker (emoji_picker_flutter) styled to the app theme:
/// category tabs incl. Recents, search and skin-tone support, returning the
/// selected glyph through the same `Future<String?>` contract the composer,
/// comment box and chat already consume.
Future<String?> showEmojiPickerSheet(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cs.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              'Add an emoji',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          EmojiPicker(
            onEmojiSelected: (category, emoji) {
              Navigator.of(sheetContext).pop(emoji.emoji);
            },
            config: Config(
              height: 320,
              checkPlatformCompatibility: true,
              emojiViewConfig: EmojiViewConfig(
                columns: 8,
                emojiSizeMax: 32,
                backgroundColor: cs.surface,
                buttonMode: ButtonMode.MATERIAL,
              ),
              categoryViewConfig: CategoryViewConfig(
                initCategory: Category.RECENT,
                recentTabBehavior: RecentTabBehavior.RECENT,
                backgroundColor: cs.surface,
                indicatorColor: cs.primary,
                iconColor: cs.onSurfaceVariant,
                iconColorSelected: cs.primary,
                backspaceColor: cs.onSurfaceVariant,
                dividerColor: cs.outlineVariant,
              ),
              bottomActionBarConfig: BottomActionBarConfig(
                backgroundColor: cs.surface,
                buttonColor: cs.surface,
                buttonIconColor: cs.onSurfaceVariant,
                showBackspaceButton: true,
                showSearchViewButton: true,
              ),
              searchViewConfig: SearchViewConfig(
                backgroundColor: cs.surface,
                buttonIconColor: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
