import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';

/// Pure selection helpers for the multi-select picker (unit-testable
/// without pumping the platform EmojiPicker).
String joinEmojiSelection(List<String> selected) => selected.join();

List<String> removeEmojiAt(List<String> selected, int index) {
  if (index < 0 || index >= selected.length) return List.of(selected);
  return List.of(selected)..removeAt(index);
}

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

/// Multi-select emoji picker: tapped emojis accumulate in a removable
/// selection tray; Insert returns the concatenated string (or null when
/// nothing was chosen). Keeps [showEmojiPickerSheet] single-pick API intact.
Future<String?> showEmojiMultiPickerSheet(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cs.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _EmojiMultiPickerSheet(),
  );
}

class _EmojiMultiPickerSheet extends StatefulWidget {
  const _EmojiMultiPickerSheet();

  @override
  State<_EmojiMultiPickerSheet> createState() => _EmojiMultiPickerSheetState();
}

class _EmojiMultiPickerSheetState extends State<_EmojiMultiPickerSheet> {
  final List<String> _selected = <String>[];

  void _toggle(String emoji) {
    setState(() => _selected.add(emoji));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              'Add emojis',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          // Removable selection tray.
          Container(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: _selected.isEmpty
                ? Text(
                    'Tap emojis below to add them here',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  )
                : Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < _selected.length; i++)
                        Chip(
                          key: ValueKey('emoji-tray-$i'),
                          label: Text(
                            _selected[i],
                            style: const TextStyle(fontSize: 18),
                          ),
                          deleteIcon: Icon(
                            Icons.close,
                            size: 14,
                            color: cs.onSurfaceVariant,
                          ),
                          onDeleted: () => setState(
                            () => _selected.removeAt(i),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
          ),
          // Quick row (curated) for fast multi-picks without opening categories.
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: composerEmojis.length,
              separatorBuilder: (_, _) => const SizedBox(width: 2),
              itemBuilder: (_, i) => TextButton(
                onPressed: () => _toggle(composerEmojis[i]),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(36, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  composerEmojis[i],
                  style: const TextStyle(fontSize: 20),
                ),
              ),
            ),
          ),
          EmojiPicker(
            onEmojiSelected: (category, emoji) => _toggle(emoji.emoji),
            config: Config(
              height: 300,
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.of(
                          context,
                        ).pop(joinEmojiSelection(_selected)),
                  child: const Text('Insert'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
