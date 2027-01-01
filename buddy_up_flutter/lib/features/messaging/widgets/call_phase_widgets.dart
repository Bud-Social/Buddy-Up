import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/avatar.dart';

/// Legible status text over the (variable) call background: theme
/// `onSurface` on a translucent black scrim, with a shadow as a second
/// guarantee when the surface itself is a video frame.
TextStyle callStatusTextStyle(BuildContext context, {double fontSize = 15}) {
  return TextStyle(
    color: Theme.of(context).colorScheme.onSurface,
    fontSize: fontSize,
    fontWeight: FontWeight.w600,
    shadows: const [
      Shadow(color: Colors.black54, blurRadius: 10),
      Shadow(color: Colors.black38, blurRadius: 20),
    ],
  );
}

Widget _scrim(Widget child) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(999),
    ),
    child: child,
  );
}

/// Outgoing (or incoming) ringing screen: pulsing avatar, status label, and a
/// cancel affordance. Shown while `LkCallPhase.calling`.
class CallCallingScreen extends StatefulWidget {
  final String name;
  final String avatarUrl;
  final VoidCallback? onCancel;
  final String statusLabel;

  const CallCallingScreen({
    super.key,
    required this.name,
    this.avatarUrl = '',
    this.onCancel,
    this.statusLabel = 'Calling…',
  });

  @override
  State<CallCallingScreen> createState() => _CallCallingScreenState();
}

class _CallCallingScreenState extends State<CallCallingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('call-calling-screen'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, child) {
              final scale = 1 + _pulse.value * 0.08;
              return Transform.scale(scale: scale, child: child);
            },
            child: Avatar(
              src: widget.avatarUrl,
              alt: widget.name,
              size: AvatarSize.xl,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            widget.name,
            style: callStatusTextStyle(
              context,
              fontSize: 22,
            ).copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          _scrim(Text(widget.statusLabel, style: callStatusTextStyle(context))),
          if (widget.onCancel != null) ...[
            const SizedBox(height: 28),
            FilledButton.icon(
              key: const ValueKey('call-cancel-button'),
              onPressed: widget.onCancel,
              icon: const Icon(Icons.call_end),
              label: const Text('Cancel'),
              style: FilledButton.styleFrom(
                backgroundColor: BuddyColors.red,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Brief "accepted, joining the room" screen: spinner, "Connecting…", and a
/// cancel affordance. Shown while `LkCallPhase.connecting`.
class CallConnectingScreen extends StatelessWidget {
  final String name;
  final String avatarUrl;
  final VoidCallback? onCancel;

  const CallConnectingScreen({
    super.key,
    required this.name,
    this.avatarUrl = '',
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('call-connecting-screen'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Avatar(src: avatarUrl, alt: name, size: AvatarSize.xl),
          const SizedBox(height: 20),
          Text(
            name,
            style: callStatusTextStyle(
              context,
              fontSize: 22,
            ).copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          _scrim(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: BuddyColors.green,
                  ),
                ),
                const SizedBox(width: 10),
                Text('Connecting…', style: callStatusTextStyle(context)),
              ],
            ),
          ),
          if (onCancel != null) ...[
            const SizedBox(height: 28),
            FilledButton.icon(
              key: const ValueKey('call-cancel-button'),
              onPressed: onCancel,
              icon: const Icon(Icons.call_end),
              label: const Text('Cancel'),
              style: FilledButton.styleFrom(
                backgroundColor: BuddyColors.red,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
