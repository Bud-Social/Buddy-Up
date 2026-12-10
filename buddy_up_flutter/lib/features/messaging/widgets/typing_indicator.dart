import 'package:flutter/material.dart';

import '../../../shared/widgets/avatar.dart';

/// Reserved height of the fixed typing slot above the composer. The slot is
/// always laid out at this height (content or not) so the composer never
/// jumps when the other person starts/stops typing.
const double kTypingIndicatorHeight = 36;

/// "{name} is typing" + animated dots, on a solid theme surface so the text
/// stays legible whatever the conversation background colour is. Text uses
/// the theme `onSurface` token (not a low-alpha grey), dots use `primary`.
class TypingIndicator extends StatelessWidget {
  final String? userName;
  final String? avatarUrl;

  const TypingIndicator({super.key, this.userName, this.avatarUrl});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = (userName == null || userName!.trim().isEmpty)
        ? null
        : userName!.trim();
    return Container(
      height: kTypingIndicatorHeight,
      width: double.infinity,
      color: cs.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Avatar(
            src: avatarUrl ?? '',
            alt: name ?? 'Typing',
            size: AvatarSize.xs,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name != null ? '$name is typing' : 'Typing',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurface, fontSize: 12),
            ),
          ),
          _AnimatedDots(color: cs.primary),
        ],
      ),
    );
  }
}

class _AnimatedDots extends StatefulWidget {
  final Color color;

  const _AnimatedDots({required this.color});

  @override
  State<_AnimatedDots> createState() => _AnimatedDotsState();
}

class _AnimatedDotsState extends State<_AnimatedDots>
    with TickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final delay = i * 0.2;
            final value = ((_controller.value - delay) % 1.0);
            final scale = value < 0.5 ? value * 2 : (1 - value) * 2;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Transform.scale(
                scale: 0.3 + scale * 0.7,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
