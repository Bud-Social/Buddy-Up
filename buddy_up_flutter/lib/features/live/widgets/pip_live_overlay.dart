import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:go_router/go_router.dart';

import '../../../router.dart';
import '../providers/live_session_provider.dart';

/// Display data for the picture-in-picture live card. The room screen fills
/// this from its session; [videoTrack] is the live's primary track when one
/// is publishing (null renders the avatar fallback).
class PipSessionData {
  final String liveId;
  final String title;
  final String hostName;
  final String hostAvatarUrl;
  final int viewerCount;
  final String? lastChatMessage;
  final bool isAudioOnly;
  final bool isMuted;
  final int unreadCount;
  final lk.VideoTrack? videoTrack;
  final VoidCallback? onClose;
  final VoidCallback? onToggleMute;
  final VoidCallback? onExpand;

  const PipSessionData({
    required this.liveId,
    required this.title,
    required this.hostName,
    required this.hostAvatarUrl,
    this.viewerCount = 1,
    this.lastChatMessage,
    this.isAudioOnly = false,
    this.isMuted = false,
    this.unreadCount = 0,
    this.videoTrack,
    this.onClose,
    this.onToggleMute,
    this.onExpand,
  });
}

/// Root-navigator PiP for an ongoing live session.
///
/// The ✕ button only *hides* the card — the session keeps running in
/// `liveSessionProvider` and a mini bar (bottom-left, red dot + unread
/// badge) takes its place. Tapping the mini bar restores the PiP card;
/// the expand button pops the card and pushes the live room, which
/// reattaches to the same LiveKit room.
class PipLiveOverlayManager {
  static OverlayEntry? _overlayEntry;
  static OverlayEntry? _miniEntry;
  static PipSessionData? _currentSession;

  static bool get isShowing => _overlayEntry != null;
  static bool get isMiniShowing => _miniEntry != null;

  static void show(BuildContext context, PipSessionData session) {
    _currentSession = session;
    _miniEntry?.remove();
    _miniEntry = null;
    if (_overlayEntry != null) {
      _overlayEntry!.markNeedsBuild();
      return;
    }

    final overlayState =
        Overlay.maybeOf(context) ?? rootNavigatorKey.currentState?.overlay;
    if (overlayState == null) return;

    _overlayEntry = OverlayEntry(
      builder: (ctx) => _PipOverlayView(
        session: _currentSession!,
        onClose: () {
          // Hide only: session keeps running behind the mini bar.
          session.onClose?.call();
          showMiniBar(ctx);
        },
        onExpand: () {
          final liveId = _currentSession?.liveId;
          final expand = _currentSession?.onExpand;
          hide();
          if (expand != null) {
            expand();
          } else if (liveId != null) {
            rootNavigatorKey.currentContext?.push('/lives/$liveId');
          }
        },
      ),
    );

    overlayState.insert(_overlayEntry!);
  }

  /// Replaces the PiP card with the compact "live running" mini bar.
  static void showMiniBar(BuildContext context) {
    final session = _currentSession;
    if (session == null) return;
    hidePipOnly();
    if (_miniEntry != null) {
      _miniEntry!.markNeedsBuild();
      return;
    }
    final overlayState =
        Overlay.maybeOf(context) ?? rootNavigatorKey.currentState?.overlay;
    if (overlayState == null) return;
    _miniEntry = OverlayEntry(
      builder: (_) => PipMiniBar(
        label: session.hostName.isNotEmpty ? session.hostName : 'Live',
        onTap: () {
          final ctx = rootNavigatorKey.currentContext ?? context;
          if (session.liveId.isNotEmpty) {
            show(ctx, _currentSession ?? session);
          }
        },
      ),
    );
    overlayState.insert(_miniEntry!);
  }

  static void updateSession(PipSessionData session) {
    _currentSession = session;
    _overlayEntry?.markNeedsBuild();
    _miniEntry?.markNeedsBuild();
  }

  /// Removes just the PiP card (mini bar/session data survive).
  static void hidePipOnly() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  /// Removes card + mini bar and forgets the session display data.
  /// The underlying LiveKit session is NOT touched by this — callers end
  /// it explicitly through `liveSessionProvider` when they mean to leave.
  static void hide() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _miniEntry?.remove();
    _miniEntry = null;
    _currentSession = null;
  }
}

/// The small persistent "live running" chip shown after the PiP card is
/// hidden. Tap restores the card.
class PipMiniBar extends ConsumerWidget {
  final String label;
  final VoidCallback onTap;

  const PipMiniBar({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final unread = ref.watch(
      liveSessionProvider.select((s) => s.chatUnreadCount),
    );
    return Positioned(
      left: 12,
      bottom: 88,
      child: Material(
        color: cs.surfaceContainerHighest,
        elevation: 6,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Live dot: red over the (theme) chip surface.
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Live running',
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (unread > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$unread',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PipOverlayView extends ConsumerStatefulWidget {
  final PipSessionData session;
  final VoidCallback onClose;
  final VoidCallback onExpand;

  const _PipOverlayView({
    required this.session,
    required this.onClose,
    required this.onExpand,
  });

  @override
  ConsumerState<_PipOverlayView> createState() => _PipOverlayViewState();
}

class _PipOverlayViewState extends ConsumerState<_PipOverlayView> {
  Offset _offset = const Offset(16, 100);
  bool _offsetSeeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_offsetSeeded) return;
    _offsetSeeded = true;
    final size = MediaQuery.of(context).size;
    _offset = Offset(size.width - 200 - 16, size.height - 280);
  }

  @override
  Widget build(BuildContext context) {
    // Prefer the live session (real track, viewers, chat) over the
    // snapshot taken when the card was shown.
    final live = ref.watch(liveSessionProvider);
    final fromSession = live.hasSession && live.liveId == widget.session.liveId;
    final session = fromSession
        ? PipSessionData(
            liveId: widget.session.liveId,
            title: live.title.isNotEmpty ? live.title : widget.session.title,
            hostName: live.hostName.isNotEmpty
                ? live.hostName
                : widget.session.hostName,
            hostAvatarUrl: live.hostAvatarUrl.isNotEmpty
                ? live.hostAvatarUrl
                : widget.session.hostAvatarUrl,
            viewerCount: live.viewerCount,
            lastChatMessage:
                live.lastChatMessage ?? widget.session.lastChatMessage,
            isAudioOnly: widget.session.isAudioOnly,
            isMuted: live.isMuted,
            unreadCount: live.chatUnreadCount,
            videoTrack: live.primaryVideoTrack ?? widget.session.videoTrack,
            onClose: widget.session.onClose,
            onToggleMute: widget.session.onToggleMute,
            onExpand: widget.session.onExpand,
          )
        : widget.session;

    final size = MediaQuery.of(context).size;
    return Positioned(
      left: _offset.dx,
      top: _offset.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            final newDx = (_offset.dx + details.delta.dx).clamp(
              8.0,
              size.width - 210.0,
            );
            final newDy = (_offset.dy + details.delta.dy).clamp(
              40.0,
              size.height - 260.0,
            );
            _offset = Offset(newDx, newDy);
          });
        },
        child: PipLiveCard(
          session: session,
          onClose: widget.onClose,
          onExpand: widget.onExpand,
          onToggleMute: () {
            if (session.onToggleMute != null) {
              session.onToggleMute!();
            } else if (fromSession) {
              ref.read(liveSessionProvider.notifier).toggleMute();
            }
          },
        ),
      ),
    );
  }
}

/// The PiP card body — a pure function of [session] so it can be pumped in
/// tests without a LiveKit room.
class PipLiveCard extends StatelessWidget {
  final PipSessionData session;
  final VoidCallback onClose;
  final VoidCallback onExpand;
  final VoidCallback? onToggleMute;

  const PipLiveCard({
    super.key,
    required this.session,
    required this.onClose,
    required this.onExpand,
    this.onToggleMute,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(16),
      color: Colors.transparent,
      child: Container(
        width: 200,
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.4),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Video window — video scrims stay black/white in both themes.
              Stack(
                children: [
                  Container(
                    height: 110,
                    width: double.infinity,
                    color: Colors.black,
                    child: session.videoTrack != null
                        ? lk.VideoTrackRenderer(
                            session.videoTrack!,
                            fit: lk.VideoViewFit.cover,
                          )
                        : Center(
                            child: CircleAvatar(
                              radius: 28,
                              backgroundImage: session.hostAvatarUrl.isNotEmpty
                                  ? NetworkImage(session.hostAvatarUrl)
                                  : null,
                              child: session.hostAvatarUrl.isEmpty
                                  ? const Icon(
                                      Icons.person,
                                      size: 28,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fiber_manual_record,
                            size: 8,
                            color: Colors.white,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _miniBtn(
                          icon: Icons.open_in_full,
                          onTap: onExpand,
                          tooltip: 'Expand to Live Room',
                        ),
                        const SizedBox(width: 4),
                        _miniBtn(
                          icon: Icons.close,
                          onTap: onClose,
                          tooltip: 'Hide picture-in-picture',
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: _miniBtn(
                      icon: session.isMuted
                          ? Icons.volume_off
                          : Icons.volume_up,
                      onTap: onToggleMute ?? () {},
                      tooltip: session.isMuted ? 'Unmute' : 'Mute',
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.title.isNotEmpty ? session.title : 'Live Stream',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        color: cs.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            session.hostName.isNotEmpty
                                ? session.hostName
                                : 'Host',
                            style: TextStyle(
                              fontSize: 10,
                              color: cs.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(
                          Icons.people,
                          size: 12,
                          color: cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${session.viewerCount}',
                          style: TextStyle(
                            fontSize: 10,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    if (session.lastChatMessage != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          session.lastChatMessage!,
                          style: TextStyle(
                            fontSize: 9,
                            color: cs.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniBtn({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    return Material(
      // Over-video scrim: black at 65% reads in both themes.
      color: Colors.black.withValues(alpha: 0.65),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Icon(icon, size: 14, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
