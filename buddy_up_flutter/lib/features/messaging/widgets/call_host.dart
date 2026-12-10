import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/auth_provider.dart';
import '../../notifications/services/push_notification_service.dart'
    show kPendingCallInvitePrefsKey, kPendingCallInviteTtlMs;
import '../providers/livekit_call_provider.dart';
import '../providers/messaging_provider.dart';
import '../screens/call_room_screen.dart';
import '../services/user_channel_socket.dart' show IncomingCallDetails;
import 'incoming_call_overlay.dart';

/// Root-level overlay host. Keeps the global user-channel socket alive for
/// incoming calls and stacks the ringing prompt / active call room above the
/// entire app. Also restores an invite delivered by FCM push while the app
/// was backgrounded/killed (persisted by the background handler) so the
/// call rings in-app as soon as the user returns.
class CallHost extends ConsumerStatefulWidget {
  final Widget child;
  const CallHost({super.key, required this.child});

  @override
  ConsumerState<CallHost> createState() => _CallHostState();
}

class _CallHostState extends ConsumerState<CallHost>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _restorePushInvite());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restorePushInvite();
    }
  }

  Future<void> _restorePushInvite() async {
    if (!mounted) return;
    if (ref.read(pendingInviteProvider) != null) return;
    if (ref.read(liveKitCallProvider).isActive) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kPendingCallInvitePrefsKey);
      if (raw == null || raw.isEmpty) return;
      await prefs.remove(kPendingCallInvitePrefsKey);
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = (data['_saved_at'] as num?)?.toInt() ?? 0;
      if (savedAt > 0 &&
          DateTime.now().millisecondsSinceEpoch - savedAt >
              kPendingCallInviteTtlMs) {
        return;
      }
      final conversationId = (data['conversation_id'] ?? '').toString();
      if (conversationId.isEmpty || !mounted) return;
      ref
          .read(pendingInviteProvider.notifier)
          .set(
            IncomingCallDetails(
              conversationId: conversationId,
              sessionId: (data['session_id'] ?? '').toString(),
              callType: (data['call_type'] ?? 'audio').toString(),
              fromUserId: (data['from_user_id'] ?? '').toString(),
              fromName:
                  (data['from_display_name'] ??
                          data['from_username'] ??
                          'Someone')
                      .toString(),
              fromAvatar: (data['from_avatar_url'] ?? '').toString(),
            ),
          );
    } catch (_) {
      // Stale/corrupt invite payload — drop it quietly.
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    if (authState.user != null) {
      ref.watch(userChannelSocketProvider(authState.user!.id));
    }

    final callState = ref.watch(liveKitCallProvider);
    final invite = ref.watch(pendingInviteProvider);

    Widget? overlay;
    if (callState.isActive) {
      overlay = const Positioned.fill(child: CallRoomScreen());
    } else if (invite != null && callState.phase == LkCallPhase.idle) {
      overlay = const Positioned.fill(child: IncomingCallOverlay());
    }

    if (overlay == null) return widget.child;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [widget.child, overlay]),
    );
  }
}
