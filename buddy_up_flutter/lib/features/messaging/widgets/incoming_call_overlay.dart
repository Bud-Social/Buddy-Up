import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/audio/ringtone.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/avatar.dart';
import '../providers/livekit_call_provider.dart';
import '../providers/messaging_provider.dart';

/// Full-screen incoming call prompt shown while an invite is pending.
/// Accept joins the conversation's LiveKit session; decline dismisses it.
/// Rings (looped) until answered or dismissed.
class IncomingCallOverlay extends ConsumerStatefulWidget {
  const IncomingCallOverlay({super.key});

  @override
  ConsumerState<IncomingCallOverlay> createState() =>
      _IncomingCallOverlayState();
}

class _IncomingCallOverlayState extends ConsumerState<IncomingCallOverlay> {
  @override
  void initState() {
    super.initState();
    Ringtone.playLoop('incoming', 'assets/ringtones/incoming_ring.wav');
  }

  @override
  void dispose() {
    Ringtone.stop('incoming');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final invite = ref.watch(pendingInviteProvider);
    if (invite == null) return const SizedBox.shrink();

    Future<void> accept() async {
      final details = invite;
      await Ringtone.stop('incoming');
      ref.read(pendingInviteProvider.notifier).set(null);
      // Take the user to the conversation (the call room overlays on top),
      // so accepting always lands on the call, not whatever screen was open.
      if (context.mounted) {
        context.go('/messages/${details.conversationId}');
      }
      await ref
          .read(liveKitCallProvider.notifier)
          .join(details.conversationId, details.callType, isIncoming: true);
    }

    Future<void> decline() async {
      await Ringtone.stop('incoming');
      ref.read(pendingInviteProvider.notifier).set(null);
    }

    return Positioned.fill(
      child: Material(
        color: BuddyColors.black.withValues(alpha: 0.96),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Avatar(
                src: invite.fromAvatar,
                alt: invite.fromName,
                size: AvatarSize.xl,
              ),
              const SizedBox(height: 20),
              Text(
                invite.fromName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              // On-photo scrim: this overlay is a fixed near-black wash in
              // both themes, so the subtitle stays white-based (documented
              // exception to the colorScheme-token rule).
              Text(
                'Incoming ${invite.callType == 'video' ? 'video' : 'audio'} call...',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ActionButton(
                    icon: invite.callType == 'video'
                        ? Icons.videocam
                        : Icons.phone,
                    label: 'Accept',
                    color: BuddyColors.green,
                    onTap: () => accept(),
                  ),
                  const SizedBox(width: 48),
                  _ActionButton(
                    icon: Icons.phone_disabled,
                    label: 'Decline',
                    color: BuddyColors.red,
                    onTap: decline,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton(
          heroTag: null,
          backgroundColor: color,
          foregroundColor: Colors.white,
          onPressed: onTap,
          child: Icon(icon),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ],
    );
  }
}
