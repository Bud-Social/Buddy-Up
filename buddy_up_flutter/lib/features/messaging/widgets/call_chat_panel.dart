import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../providers/livekit_call_provider.dart';

/// In-call text panel: a bottom sheet above the call controls with a
/// fixed height (40% of the screen by default — the caller may size it
/// to the stage area), the message list, and the input row always
/// visible. Keyboard-safe: the bottom padding tracks the view inset so
/// the input rides above the keyboard instead of hiding behind it.
class CallChatPanel extends StatelessWidget {
  final List<CallChatEvent> messages;
  final TextEditingController controller;
  final VoidCallback onClose;
  final Future<void> Function(String text) onSend;

  /// Explicit panel height; defaults to 40% of the screen height.
  final double? height;

  const CallChatPanel({
    super.key,
    required this.messages,
    required this.controller,
    required this.onClose,
    required this.onSend,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final panelHeight =
        height ?? MediaQuery.of(context).size.height * 0.4;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      key: const ValueKey('call-chat-panel'),
      height: panelHeight,
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'In-call text',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                InkWell(
                  onTap: onClose,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.close, color: cs.onSurfaceVariant, size: 16),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      'Nothing yet — say hi 👋',
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                    itemCount: messages.length,
                    itemBuilder: (_, i) {
                      // Reverse list: newest message sits at the bottom.
                      final m = messages[messages.length - 1 - i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 13,
                              height: 1.35,
                            ),
                            children: [
                              TextSpan(
                                text: m.isLocal ? 'You' : m.from,
                                style: const TextStyle(
                                  color: BuddyColors.green,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextSpan(text: '  ${m.text}'),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(10, 0, 10, 8 + bottomInset),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('call-chat-input'),
                    controller: controller,
                    style: TextStyle(color: cs.onSurface, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Type a message…',
                      hintStyle: TextStyle(color: cs.onSurfaceVariant),
                      isDense: true,
                      filled: true,
                      fillColor: cs.surface,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(
                          color: cs.primary.withValues(alpha: 0.5),
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                    ),
                    onSubmitted: onSend,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  key: const ValueKey('call-chat-send'),
                  onPressed: () => onSend(controller.text),
                  icon: const Icon(
                    Icons.send_rounded,
                    color: BuddyColors.green,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
