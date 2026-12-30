import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:share_plus/share_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_error.dart';
import '../providers/live_provider.dart';
import '../providers/live_session_provider.dart';
import '../../messaging/providers/livekit_call_provider.dart' show CallTile;
import '../../messaging/widgets/call_stage.dart';
import '../services/live_capture_service.dart';
import '../services/live_socket.dart';
import '../widgets/live_chat_overlay.dart';
import '../widgets/reaction_overlay.dart';
import '../widgets/pip_live_overlay.dart';
import '../../../core/platform/pip_service.dart';
import '../widgets/gift_picker.dart';
import '../widgets/cohost_panel.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../data/models/live.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/repositories/moderation_repository.dart';
import '../../../core/api/api_client.dart';
import '../../../router.dart';
import '../widgets/gift_burst_overlay.dart';
import '../../../features/analytics/providers/analytics_provider.dart';
import '../../../features/feed/providers/feed_provider.dart';

class LiveRoomScreen extends ConsumerStatefulWidget {
  final String liveId;

  const LiveRoomScreen({super.key, required this.liveId});

  @override
  ConsumerState<LiveRoomScreen> createState() => _LiveRoomScreenState();
}

class _LiveRoomScreenState extends ConsumerState<LiveRoomScreen>
    with WidgetsBindingObserver {
  final GlobalKey<ReactionOverlayState> _reactionKey =
      GlobalKey<ReactionOverlayState>();
  final GlobalKey<GiftBurstOverlayState> _giftBurstKey =
      GlobalKey<GiftBurstOverlayState>();
  final GlobalKey _stageKey = GlobalKey();

  // LiveKit — the room itself is owned by liveSessionProvider; this mirror
  // only tracks whether THIS screen has attached/joined it.
  bool _isUsingLiveKit = false;
  bool _joinStarted = false;
  String? _joinError;
  bool _joinMicEnabled = true;
  bool _joinCameraEnabled = false;
  bool _joinChoiceInitialized = false;
  bool _sessionAttached = false;
  bool _reattachScheduled = false;
  String? _lastMetaSignature;

  // Room data cache for PiP
  LiveRoomData? _roomData;

  // Whether the local user asked to co-host and is waiting on the host.
  bool _hasRequestedToSpeak = false;
  bool _showAudienceNote = true;
  // Pending speaker requests (host only) — refreshed on WS cohost events.
  int _speakerRequestCount = 0;

  // Replay state — a finished live with a saved recording plays inline.
  bool _replayMarked = false;
  bool _replayMuted = true;
  Player? _replayPlayer;
  VideoController? _replayController;

  bool get _isHost {
    final session = ref.read(liveSessionProvider);
    if (session.hasSession && session.liveId == widget.liveId) {
      return session.isHost;
    }
    return _roomData != null &&
        _roomData!.hostUserId.isNotEmpty &&
        ref.read(authProvider).user?.id == _roomData!.hostUserId;
  }

  bool get _isCohostNow {
    final myId = ref.read(authProvider).user?.id;
    return _roomData?.coHosts.any((c) => c.userId == myId) ?? false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Enable OS-level picture-in-picture so leaving the app keeps the live
    // visible over other apps (Android auto-enters PiP on user leave hint).
    PipService.setLiveEnabled(true);
  }

  @override
  void dispose() {
    PipService.setLiveEnabled(false);
    WidgetsBinding.instance.removeObserver(this);
    _replayPlayer?.dispose();
    _detachFromRoom();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _roomData != null) {
      _activatePip();
    }
    // Resumed: deliberately do NOT hide the PiP card or touch the session.
    // The room screen (if still mounted) is under the card; expanding is
    // the user's call.
  }

  void _activatePip() {
    final session = ref.read(liveSessionProvider);
    if (_roomData == null && !session.hasSession) return;
    final overlayContext = rootNavigatorKey.currentContext;
    if (overlayContext == null) return;

    final title = session.title.isNotEmpty
        ? session.title
        : (_roomData?.title ?? '');
    final hostName = session.hostName.isNotEmpty
        ? session.hostName
        : (_roomData?.hostName ?? '');
    final hostAvatar = session.hostAvatarUrl.isNotEmpty
        ? session.hostAvatarUrl
        : (_roomData?.hostAvatar ?? '');

    PipLiveOverlayManager.show(
      overlayContext,
      PipSessionData(
        liveId: widget.liveId,
        title: title,
        hostName: hostName,
        hostAvatarUrl: hostAvatar,
        viewerCount: session.hasSession
            ? session.viewerCount
            : (_roomData?.viewerCount ?? 0),
        lastChatMessage: session.lastChatMessage,
        isAudioOnly:
            _roomData?.mediaMode == 'audio_only' ||
            _roomData?.liveType == 'audio',
        isMuted: session.isMuted,
        videoTrack: session.primaryVideoTrack,
        // Hiding the card (✕) keeps the session running behind the mini
        // bar — the manager handles that; there is nothing to clean up.
        onToggleMute: () => ref.read(liveSessionProvider.notifier).toggleMute(),
        // If this room screen is still in the stack (PiP came from app
        // pause), expanding just hides the card over it. If this screen
        // was popped (minimized), push a fresh room that reattaches to
        // the provider-owned session without reconnecting.
        onExpand: () {
          if (!mounted) {
            rootNavigatorKey.currentContext?.push('/lives/${widget.liveId}');
          }
          // When mounted, the room screen is already underneath; the
          // overlay manager has hidden the PiP card so the live is fullscreen.
        },
      ),
    );
  }

  /// This screen is going away — detach only. The session (and its LiveKit
  /// room) keep running in the provider so PiP/expand can reattach.
  void _detachFromRoom() {
    _sessionAttached = false;
    _joinStarted = false;
    _isUsingLiveKit = false;
    ref.read(liveSessionProvider.notifier).detachScreen();
  }

  /// Explicit end/leave — the only screen-driven path that disconnects.
  Future<void> _disconnectSession() async {
    PipLiveOverlayManager.hide();
    await ref.read(liveSessionProvider.notifier).endSession();
    _sessionAttached = false;
    _joinStarted = false;
    _isUsingLiveKit = false;
  }

  void _minimizeToPip() {
    _activatePip();
    Navigator.of(context).pop();
  }

  Future<void> _joinWithCredentials(LiveRoomData roomData) async {
    if (_joinStarted) return;
    // Re-entering via PiP expand: a session room already exists for this
    // live — reattach to it instead of connecting a second room.
    final session = ref.read(liveSessionProvider);
    if (session.hasSession &&
        session.liveId == widget.liveId &&
        session.room != null) {
      _reattachToSessionRoom(session.room!, roomData);
      return;
    }
    _joinStarted = true;
    if (mounted) setState(() => _joinError = null);
    final creds = roomData.credentials;
    final mediaChoice = liveJoinMediaChoices.remove(widget.liveId);
    if (mediaChoice != null) {
      _joinMicEnabled = mediaChoice.microphone;
      _joinCameraEnabled = mediaChoice.camera;
      _joinChoiceInitialized = true;
    } else if (!_joinChoiceInitialized) {
      final mode = roomData.mediaMode;
      final liveType = roomData.liveType;
      final isAudio = liveType == 'audio' ||
          mode == 'audio_only' ||
          mode == 'host_audio' ||
          mode == 'audio';
      final canPublish = creds.livekit.canPublish;
      _joinMicEnabled = canPublish;
      _joinCameraEnabled = canPublish &&
          (_isHost || mode == 'everyone_av' || mode == 'speaker_stage') &&
          !isAudio;
      _joinChoiceInitialized = true;
    }
    if (creds.livekit.url.isEmpty ||
        creds.livekit.room.isEmpty ||
        creds.livekit.token.isEmpty) {
      _joinStarted = false;
      if (mounted) {
        setState(
          () => _joinError =
              'The live media service did not return valid join credentials.',
        );
      }
      return;
    }
    try {
      if (creds.livekit.canPublish) {
        final perms = <Permission>[];
        if (_joinMicEnabled) perms.add(Permission.microphone);
        if (_joinCameraEnabled) perms.add(Permission.camera);
        if (perms.isNotEmpty) {
          final statuses = await perms.request();
          if (_joinMicEnabled &&
              !(statuses[Permission.microphone]?.isGranted ?? false)) {
            _joinMicEnabled = false;
          }
          if (_joinCameraEnabled &&
              !(statuses[Permission.camera]?.isGranted ?? false)) {
            _joinCameraEnabled = false;
          }
        }
      }
      await _joinLiveKit(creds.livekit, roomData);
    } catch (e) {
      _joinStarted = false;
      _sessionAttached = false;
      final msg = e.toString();
      final isAuthError =
          RegExp(r'401|unauthori[sz]ed|permission|token|invalid', caseSensitive: false)
              .hasMatch(msg);
      if (mounted) {
        setState(
          () => _joinError = isAuthError
              ? 'Live connection could not be authenticated. Please leave and rejoin. If it keeps happening, the live service may need to be reconfigured.'
              : 'Could not connect to the live. Check your connection and try again.',
        );
      }
    }
  }

  void _reattachToSessionRoom(Room room, LiveRoomData roomData) {
    _sessionAttached = true;
    _joinStarted = true;
    ref
        .read(liveSessionProvider.notifier)
        .registerRoom(
          room: room,
          liveId: widget.liveId,
          isHost: _roomData?.hostUserId.isNotEmpty == true
              ? ref.read(authProvider).user?.id == _roomData!.hostUserId
              : null,
          title: roomData.title,
          hostName: roomData.hostName,
          hostUserId: roomData.hostUserId,
          hostAvatarUrl: roomData.hostAvatar,
          recordingStatus: roomData.recordingStatus,
          viewerCount: roomData.viewerCount,
        );
    if (mounted) setState(() => _isUsingLiveKit = true);
  }

  Future<void> _joinLiveKit(
    LiveKitCredentials creds,
    LiveRoomData roomData,
  ) async {
    final room = Room();

    try {
      await room.connect(
        creds.url,
        creds.token,
        connectOptions: const ConnectOptions(autoSubscribe: true),
      );
    } catch (_) {
      await room.disconnect();
      rethrow;
    }

    if (creds.canPublish) {
      // A camera permission/device failure must not tear down a healthy audio
      // connection. Audio-only rooms never request or publish camera media.
      final mode = roomData.mediaMode;
      final allowVideo = roomData.liveType != 'audio' &&
          mode != 'audio_only' &&
          mode != 'host_audio' &&
          mode != 'audio';
      if (allowVideo) {
        try {
          await room.localParticipant?.setCameraEnabled(_joinCameraEnabled);
        } catch (_) {}
      } else {
        // Ensure we don't publish video in audio-only modes.
        try {
          await room.localParticipant?.setCameraEnabled(false);
        } catch (_) {}
      }
      try {
        await room.localParticipant?.setMicrophoneEnabled(_joinMicEnabled);
      } catch (_) {}
    }

    // Hand ownership to the session provider: from here the room outlives
    // this screen (PiP, minimize, app pause) until explicit end/leave.
    _sessionAttached = true;
    ref
        .read(liveSessionProvider.notifier)
        .registerRoom(
          room: room,
          liveId: widget.liveId,
          isHost:
              roomData.hostUserId.isNotEmpty &&
              ref.read(authProvider).user?.id == roomData.hostUserId,
          title: roomData.title,
          hostName: roomData.hostName,
          hostUserId: roomData.hostUserId,
          hostAvatarUrl: roomData.hostAvatar,
          recordingStatus: roomData.recordingStatus,
          viewerCount: roomData.viewerCount,
        );

    if (mounted) setState(() => _isUsingLiveKit = true);
  }

  /// Pushes detail-derived metadata (title/host/recording) into the
  /// session once per distinct snapshot — the join payload alone has no
  /// title, and PiP falls back to these fields.
  void _syncSessionMeta(BuddyLive live) {
    final signature =
        '${live.title}|${live.host.displayName}|${live.host.avatarUrl}|${live.recordingStatus}|${live.viewerCount}|${live.host.userId}';
    if (signature == _lastMetaSignature) return;
    _lastMetaSignature = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(liveSessionProvider.notifier)
          .updateMeta(
            title: live.title,
            hostName: live.host.displayName,
            hostAvatarUrl: live.host.avatarUrl,
            recordingStatus: live.recordingStatus,
            viewerCount: live.viewerCount,
          );
      // Host identity from the detail is authoritative when the join
      // payload carried none.
      if (live.host.userId.isNotEmpty &&
          ref.read(authProvider).user?.id == live.host.userId) {
        final session = ref.read(liveSessionProvider);
        if (session.hasSession && !session.isHost) {
          ref
              .read(liveSessionProvider.notifier)
              .registerRoom(
                room: session.room!,
                liveId: widget.liveId,
                isHost: true,
                hostUserId: live.host.userId,
              );
        }
      }
    });
  }

  void _markReplayViewed() {
    if (_replayMarked) return;
    _replayMarked = true;
    // Best effort — the counter is a unique-viewer stat, not a gate.
    ref.read(liveRepositoryProvider).recordReplayView(widget.liveId).ignore();
  }

  void _prepareReplay(BuddyLive live) {
    if (_replayPlayer != null) return;
    final url = live.replayUrl;
    if (url.isEmpty) return;
    _replayPlayer = Player();
    _replayController = VideoController(_replayPlayer!);
    _replayPlayer!
      ..setVolume(0)
      ..open(Media(url), play: true);
    _markReplayViewed();
  }

  void _react(String emoji) {
    // Send only — the WS broadcast comes back through the listener above
    // and floats for everyone, including us. Same as the web.
    ref.read(liveSocketProvider(widget.liveId).notifier).sendReaction(emoji);
  }

  Future<void> _refreshSpeakerRequestCount() async {
    if (!_isHost && !_isCohostNow) return;
    try {
      final raw = await ref
          .read(liveRepositoryProvider)
          .getCohostRequests(widget.liveId);
      final data = raw['data'] as List? ?? const [];
      if (mounted) setState(() => _speakerRequestCount = data.length);
    } catch (_) {
      /* transient — the next WS ping refreshes */
    }
  }

  void _onCohostEvent(LiveCohostEvent? event) {
    if (event == null) return;
    final name =
        (event.data['display_name'] ?? event.data['username'] ?? 'Someone')
            .toString();
    switch (event.type) {
      case 'live_cohost_request':
        if (_isHost || _isCohostNow) {
          _toast('$name requested to speak');
          _refreshSpeakerRequestCount();
        }
      case 'live_cohost_invite':
        final myUsername = ref.read(authProvider).profile?.username ?? '';
        final target = (event.data['username'] ?? '').toString();
        if (target == myUsername) {
          _showInviteDialog();
        } else if (_isHost || _isCohostNow) {
          _toast('Invited @$target');
        }
      case 'live_cohost_response':
        final action = (event.data['action'] ?? '').toString();
        final targetUserId = (event.data['user_id'] ?? '').toString();
        final myUserId = ref.read(authProvider).user?.id;
        if (action == 'approve' && targetUserId == myUserId) {
          _toast(
            event.data['media_permission_updated'] == true
                ? 'You can speak now. Turn on your mic when ready.'
                : 'You were approved. Rejoin the live to enable media.',
          );
        } else if (action == 'approve' && (_isHost || _isCohostNow)) {
          _toast('$name can now speak');
        } else if (action == 'deny' && targetUserId == myUserId) {
          _toast('Speaker request denied');
        }
        // A new co-host changes the room roster — pull it fresh.
        ref.invalidate(liveRoomProvider(widget.liveId));
      case 'live_cohost_removed':
        _toast('$name removed from co-hosts');
        ref.invalidate(liveRoomProvider(widget.liveId));
    }
  }

  void _showInviteDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Text(
          'Co-host invite',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Text(
          'The host invited you to co-host this live.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await ref.read(liveRepositoryProvider).respondCohostInvite(
                  widget.liveId,
                  {'action': 'decline'},
                );
                if (mounted) _toast('Invite declined');
              } catch (_) {}
            },
            child: const Text('Decline'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await ref.read(liveRepositoryProvider).respondCohostInvite(
                  widget.liveId,
                  {'action': 'accept'},
                );
                ref.invalidate(liveRoomProvider(widget.liveId));
                if (mounted) _toast('You are a co-host now!');
              } catch (_) {
                if (mounted) _toast('Could not accept the invite');
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Theme.of(context).colorScheme.surface,
            ),
            child: const Text('Accept'),
          ),
        ],
      ),
    );
  }

  void _showCoHostPanel() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => CoHostRequestsSheet(liveId: widget.liveId),
    );
  }

  Future<void> _askToCoHost() async {
    if (_hasRequestedToSpeak) return;
    try {
      await ref.read(liveRepositoryProvider).requestToSpeak(widget.liveId);
      // The backend now broadcasts live_cohost_request itself
      // (RequestToSpeakView); no client-side relay is needed.
      if (mounted) {
        setState(() => _hasRequestedToSpeak = true);
        _toast('Request sent to host');
      }
    } catch (_) {
      if (mounted) _toast('Could not send the request');
    }
  }

  @override
  Widget build(BuildContext context) {
    final liveId = widget.liveId;
    // Invisible listener: float a reaction whenever one lands (mine included —
    // sending one re-triggers through the WS broadcast, exactly like the web).
    ref.listen(liveSocketProvider(liveId), (prev, next) {
      if (prev == null || next.reactionSeq != prev.reactionSeq) {
        final emoji = next.lastReaction?.emoji;
        if (emoji != null && emoji.isNotEmpty) {
          _reactionKey.currentState?.showReaction(emoji);
        }
      }
      // Co-host ladder: requests badge refresh + invite accept/decline
      // + approvals/removals.
      if (prev == null || next.cohostSeq != prev.cohostSeq) {
        _onCohostEvent(next.cohostEvent);
      }
      // Gift burst for everyone, including the sender — the server echoes
      // the settled gift to the whole room.
      if (prev == null || next.giftSeq != prev.giftSeq) {
        final gift = next.lastGift;
        if (gift != null) {
          _giftBurstKey.currentState?.burst(
            gift.artifactType,
            gift.quantity,
            gift.senderName,
            gift.total,
          );
        }
      }
      // Host ended the room: viewers leave. (Host already navigated locally.)
      if (prev == null || next.endedSeq != prev.endedSeq) {
        if (!_isHost) {
          _toast('This live has ended.');
          ref.read(liveSessionProvider.notifier).endSession();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) context.go('/lives');
          });
        }
      }
      // Moderation: remove/mute/unmute applied by the host.
      if (prev == null || next.moderatedSeq != prev.moderatedSeq) {
        final mod = next.moderatedEvent;
        if (mod != null) {
          final myId = ref.read(authProvider).user?.id ?? '';
          if (mod.userId == myId) {
            if (mod.action == 'remove') {
              _toast('You were removed from this live.');
              ref.read(liveSessionProvider.notifier).endSession();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) context.go('/lives');
              });
            } else if (mod.action == 'mute') {
              final room = ref.read(liveSessionProvider).room;
              final local = room?.localParticipant;
              if (local != null && local.isMicrophoneEnabled()) {
                ref.read(liveSessionProvider.notifier).toggleMute();
              }
              _toast('You were muted by the host.');
            } else if (mod.action == 'unmute') {
              _toast('The host unmuted you. You can turn your mic back on.');
            }
          } else if (_isHost || _isCohostNow) {
            final who = mod.username.isNotEmpty ? mod.username : 'A participant';
            if (mod.action == 'remove') _toast('$who was removed.');
            if (mod.action == 'mute') _toast('$who was muted.');
            if (mod.action == 'unmute') _toast('$who was unmuted.');
          }
        }
      }
      // Refunded gift: totals already adjusted in the socket state; notify.
      if (prev == null || next.refundSeq != prev.refundSeq) {
        final refund = next.giftRefund;
        if (refund != null) {
          _toast('A ${refund.artifactType} gift was refunded.');
        }
      }
    });

    final roomDataAsync = ref.watch(liveDetailProvider(liveId));

    return Scaffold(
      body: roomDataAsync.when(
        loading: () => const PageLoader(),
        error: (e, _) => ErrorView(
          message: apiErrorMessage(e, fallback: 'Could not load this live.'),
          onRetry: () => ref.invalidate(liveDetailProvider(liveId)),
        ),
        data: (live) {
          ref.listen(liveRoomProvider(liveId), (_, next) {
            next.whenData((roomData) {
              if (_roomData == null) {
                _roomData = roomData;
                _joinWithCredentials(roomData);
                _refreshSpeakerRequestCount();
              } else {
                _roomData = roomData;
                if (mounted) setState(() {});
              }
            });
          });
          // Re-entry (PiP expand): the room provider value is already
          // cached so the listener above may never fire — reattach to the
          // provider-owned room instead of joining a second one.
          final cachedRoomData = ref.watch(liveRoomProvider(liveId)).value;
          if (cachedRoomData != null) {
            _roomData ??= cachedRoomData;
            final session = ref.read(liveSessionProvider);
            if (!_sessionAttached &&
                !_reattachScheduled &&
                session.hasSession &&
                session.liveId == liveId &&
                session.room != null) {
              _reattachScheduled = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _reattachScheduled = false;
                if (mounted) {
                  _reattachToSessionRoom(session.room!, cachedRoomData);
                }
              });
            }
          }

          _syncSessionMeta(live);

          // Ended live with a replay → replay player instead of the room.
          if (live.status != 'live' &&
              live.replaySaved &&
              live.replayUrl.isNotEmpty) {
            _prepareReplay(live);
            return _buildReplayShell(live);
          }

          return PopScope(
            key: const ValueKey('live-room-guard'),
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) {
                if (_roomData != null) {
                  _activatePip();
                }
                Navigator.of(context).pop();
              }
            },
            child: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: GiftBurstOverlay(
                      key: _giftBurstKey,
                      child: ReactionOverlay(
                        key: _reactionKey,
                        child: Stack(
                          children: [
                            RepaintBoundary(
                              key: _stageKey,
                              child: _buildVideoView(live),
                            ),
                            if (live.status == 'scheduled' &&
                                live.host.userId ==
                                    ref.read(authProvider).user?.id)
                              _scheduledBanner(live),
                            if (_showAudienceNote &&
                                live.audienceNote.trim().isNotEmpty)
                              _audienceNoteBanner(live),
                            _buildOverlay(live),
                            _buildGiftTotals(),
                            _buildCoHostStrip(),
                            _buildRoomActions(),
                            if (_joinError != null)
                              Center(
                                child: Card(
                                  margin: const EdgeInsets.all(24),
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _joinError!,
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 12),
                                        FilledButton.icon(
                                          onPressed: _roomData == null
                                              ? null
                                              : () => _joinWithCredentials(
                                                  _roomData!,
                                                ),
                                          icon: const Icon(Icons.refresh),
                                          label: const Text('Retry joining'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            if (ref.watch(
                                  liveSocketProvider(
                                    widget.liveId,
                                  ).select((s) => s.feedbackPinned),
                                ) &&
                                !_isHost)
                              _buildFeedbackPinBanner(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _buildPollCard(live),
                  SizedBox(
                    height: 170,
                    child: LiveChatOverlay(liveId: liveId, onReaction: _react),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Video / replay surfaces ─────────────────────────────────────────────

  Future<void> _startScheduled() async {
    try {
      await ref.read(liveRepositoryProvider).startScheduledLive(widget.liveId);
      if (!mounted) return;
      ref.invalidate(liveDetailProvider(widget.liveId));
      ref.invalidate(liveRoomProvider(widget.liveId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your live is starting now.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            apiErrorMessage(e, fallback: 'Could not start the live.'),
          ),
        ),
      );
    }
  }

  Widget _scheduledBanner(BuddyLive live) {
    return Positioned(
      top: 72,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: BuddyColors.gold.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.clock, size: 18, color: BuddyColors.gold),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Scheduled${live.scheduledFor != null ? ' for ${live.scheduledFor}' : ''} — only you can see this until you go live.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: _startScheduled,
              child: const Text('Go live now'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _audienceNoteBanner(BuddyLive live) {
    return Positioned(
      top: live.status == 'scheduled' ? 142 : 72,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          decoration: BoxDecoration(
            color: BuddyColors.black.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: BuddyColors.green.withValues(alpha: 0.65),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                LucideIcons.messageCircle,
                size: 18,
                color: BuddyColors.green,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  live.audienceNote,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.25,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss prompt',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _showAudienceNote = false),
                icon: const Icon(Icons.close, size: 17, color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Join/rejoin from the fallback surface: always fetches fresh
  /// credentials via the session controller's rejoin() before connecting
  /// (or reattaches when the provider already owns the room).
  Future<void> _joinFromFallback() async {
    try {
      final roomData = await ref
          .read(liveSessionProvider.notifier)
          .rejoin(widget.liveId);
      if (!mounted) return;
      if (roomData == null) {
        final session = ref.read(liveSessionProvider);
        if (session.hasSession && session.room != null) {
          _reattachToSessionRoom(
            session.room!,
            _roomData ??
                const LiveRoomData(
                  credentials: LiveCredentials(
                    agora: AgoraCredentials(appId: '', channel: ''),
                    livekit: LiveKitCredentials(url: '', room: '', token: ''),
                  ),
                ),
          );
        }
        return;
      }
      _roomData ??= roomData;
      _joinStarted = false;
      await _joinWithCredentials(roomData);
    } catch (e) {
      if (mounted) {
        _toast(apiErrorMessage(e, fallback: friendlyLiveJoinMessage(e)));
      }
    }
  }

  /// Ids the room already owns as on-stage: the host and any co-hosts keep
  /// their tile even while muted, exactly like the co-host strip shows them.
  Set<String> _stageIds() {
    final ids = <String>{};
    final hostId = _roomData?.hostUserId ?? '';
    if (hostId.isNotEmpty) ids.add(hostId);
    for (final co in _roomData?.coHosts ?? const []) {
      if (co.userId.isNotEmpty) ids.add(co.userId);
    }
    return ids;
  }

  /// The multi-tile stage when two or more participants are on it, or null
  /// to keep the single-track / avatar view for a lone speaker.
  ///
  /// Audience members join the room receive-only and are filtered out by
  /// [stageTiles], so a packed live still shows the stage, not a grid of
  /// spectators.
  Widget? _buildStageView(LiveSessionState session) {
    final onStage = stageTiles(session.tiles, stageIds: _stageIds());
    if (onStage.length < 2) return null;
    return CallStage(
      tiles: [
        for (final t in onStage)
          CallTile(
            identity: t.identity,
            name: t.name,
            isLocal: t.isLocal,
            isAudioEnabled: t.isAudioEnabled,
            isVideoEnabled: t.isVideoEnabled,
            isScreenSharing: t.isScreenSharing,
            audioLevel: t.audioLevel,
            videoTrack: t.videoTrack,
          ),
      ],
      // A live stream is not a "Bud Calls" snapshot, and this screen's
      // action rail owns the bottom-right corner.
      watermarkLabel: null,
      miniOverlayInset: const EdgeInsets.only(right: 60, bottom: 12),
    );
  }

  Widget _buildVideoView(BuddyLive live) {
    final session = ref.watch(liveSessionProvider);
    // Two or more people on stage → the shared multi-tile stage.
    final stage = _buildStageView(session);
    if (stage != null) return stage;
    final track = session.primaryVideoTrack;
    final isHostFromDetail =
        _isHost ||
        (live.host.userId.isNotEmpty &&
            live.host.userId == ref.read(authProvider).user?.id);
    if (track != null) {
      // Video scrim: black behind video in both themes.
      return Container(
        color: Colors.black,
        child: VideoTrackRenderer(track, fit: VideoViewFit.cover),
      );
    }
    if (_isUsingLiveKit || session.hasSession) {
      // Connected but no video track published (audio-only host or muted
      // camera): avatar fallback over the theme surface.
      return Container(
        color: Theme.of(context).colorScheme.surface,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Avatar(
                src: live.host.avatarUrl,
                alt: live.host.displayName,
                size: AvatarSize.xl,
              ),
              const SizedBox(height: 16),
              Text(
                live.title,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '@${live.host.displayName}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Avatar(
              src: live.host.avatarUrl,
              alt: live.host.displayName,
              size: AvatarSize.xl,
            ),
            const SizedBox(height: 16),
            Text(
              live.title,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '@${live.host.displayName}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (isHostFromDetail) ...[
              // Hosts never see a viewer "Join" — opening your own room
              // auto-attaches to the session; this button only re-fetches
              // fresh credentials when the room is not connected yet.
              const Text(
                'You are hosting',
                style: TextStyle(
                  color: BuddyColors.green,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _joinFromFallback,
                icon: const Icon(Icons.videocam),
                label: const Text('Enter controls'),
              ),
            ] else
              ElevatedButton.icon(
                onPressed: _joinFromFallback,
                icon: const Icon(Icons.videocam),
                label: const Text('Join Live'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplayShell(BuddyLive live) {
    final mux = live.muxPlaybackId;
    return PopScope(
      key: const ValueKey('live-replay-guard'),
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'REPLAY',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (watermarkChipLabel(live) != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        watermarkChipLabel(live)!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      live.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _replayMuted ? Icons.volume_off : Icons.volume_up,
                      color: Colors.white,
                    ),
                    tooltip: _replayMuted ? 'Unmute replay' : 'Mute replay',
                    onPressed: () {
                      final next = !_replayMuted;
                      setState(() => _replayMuted = next);
                      _replayPlayer?.setVolume(next ? 0 : 100);
                    },
                  ),
                  if (_isHost)
                    IconButton(
                      icon: const Icon(Icons.lock_outline, color: Colors.white),
                      tooltip: 'Replay visibility',
                      onPressed: () => _showVisibilitySheet(live),
                    ),
                  IconButton(
                    icon: const Icon(
                      Icons.download_outlined,
                      color: Colors.white,
                    ),
                    tooltip: 'Download replay',
                    onPressed: () => _downloadReplay(live),
                  ),
                  IconButton(
                    icon: const Icon(Icons.share_outlined, color: Colors.white),
                    tooltip: 'Share replay',
                    onPressed: () => _shareReplay(live),
                  ),
                ],
              ),
              Expanded(
                child: _replayController != null
                    ? Video(controller: _replayController!)
                    : const Center(
                        child: CircularProgressIndicator(
                          color: BuddyColors.green,
                        ),
                      ),
              ),
              if (mux != null && mux.isNotEmpty) const SizedBox.shrink(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _downloadReplay(live),
                        icon: const Icon(Icons.download_outlined, size: 18),
                        label: const Text('Download'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _shareReplay(live),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text('Share replay'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Host/co-host share path: render the watermarked replay, wait for it,
  /// download it, then let the user share the file to social apps or post
  /// it to BuddyUp. Viewers get a plain link share.
  Future<void> _shareReplay(BuddyLive live) async {
    if (!_isHost && !_isCohostNow) {
      await SharePlus.instance.share(
        ShareParams(
          text: 'Watch this live replay on Buddy Up: ${live.replayUrl}',
        ),
      );
      return;
    }
    await _watermarkedShareFlow(live);
  }

  Future<BuddyLive> _fetchLiveDetail(String liveId) async {
    final raw = await ref.read(liveRepositoryProvider).getLive(liveId);
    return parseLiveDetail(raw);
  }

  /// Snap: capture the stage [RepaintBoundary] to a PNG in
  /// `BuddyUp Fit/Lives` and offer a Share action on the confirmation.
  Future<void> _snapStage() async {
    try {
      final file = await saveLiveSnapshot(_stageKey);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Snapshot saved to your gallery · BuddyUp Fit'),
          action: SnackBarAction(
            label: 'Share',
            onPressed: () {
              SharePlus.instance
                  .share(
                    ShareParams(
                      files: [XFile(file.path, mimeType: 'image/png')],
                      text: 'My live on Buddy Up',
                    ),
                  )
                  .ignore();
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        _toast(apiErrorMessage(e, fallback: 'Could not save the snapshot.'));
      }
    }
  }

  /// Downloads the best available replay file (watermarked first) into
  /// `BuddyUp Fit/Lives` with a progress snackbar.
  Future<void> _downloadReplay(BuddyLive live) async {
    final url = live.watermarkedReplayUrl.isNotEmpty
        ? live.watermarkedReplayUrl
        : live.replayUrl;
    if (url.isEmpty) {
      _toast('Replay is not ready to download yet.');
      return;
    }
    final progress = ValueNotifier<double?>(null);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(minutes: 5),
        content: ValueListenableBuilder<double?>(
          valueListenable: progress,
          builder: (_, value, _) => Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  value == null
                      ? 'Saving replay…'
                      : 'Saving replay… ${(value * 100).round()}%',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      final dio = ref.read(apiClientProvider3).dio;
      await downloadLiveFile(
        dio,
        url,
        onProgress: (received, total) {
          progress.value = total > 0 ? received / total : null;
        },
      );
      messenger.hideCurrentSnackBar();
      if (mounted) _toast('Replay saved to your gallery · BuddyUp Fit');
    } catch (e) {
      messenger.hideCurrentSnackBar();
      if (mounted) {
        _toast(apiErrorMessage(e, fallback: 'Could not download the replay.'));
      }
    }
    // Note: `progress` is intentionally not disposed — the closing
    // snackbar may still rebuild once after hideCurrentSnackBar.
  }

  /// Host/co-host "Save replay" from inside the room: refresh the detail
  /// first so the freshest replay URL is used.
  Future<void> _saveReplayFromRoom() async {
    try {
      final live = await _fetchLiveDetail(widget.liveId);
      if (mounted) await _downloadReplay(live);
    } catch (e) {
      if (mounted) {
        _toast(apiErrorMessage(e, fallback: 'Could not load the replay.'));
      }
    }
  }

  /// Triggers the watermarked render, polls the detail (5s, ~2min max)
  /// until `watermarked_replay_url` lands, downloads that file, then
  /// offers Share-file / Post-to-BuddyUp choices.
  Future<void> _watermarkedShareFlow(BuddyLive live) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(liveRepositoryProvider).requestWatermarkedReplay(live.id);
    } catch (e) {
      // 202/ready races and "not ready" rejections both fall through: the
      // poll below is the source of truth, with the plain replay as
      // fallback when no watermark ever lands.
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              apiErrorMessage(e, fallback: 'Preparing the watermarked replay…'),
            ),
          ),
        );
      }
    }
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Preparing watermarked replay…')),
    );
    final fresh = await pollWatermarkedReplay(() => _fetchLiveDetail(live.id));
    messenger.hideCurrentSnackBar();
    if (!mounted) return;
    final watermarkedUrl = fresh?.watermarkedReplayUrl ?? '';
    final fallbackUrl = watermarkedUrl.isEmpty
        ? live.replayUrl
        : watermarkedUrl;
    if (watermarkedUrl.isEmpty) {
      _toast('Watermarked replay is still processing — try again shortly.');
      if (fallbackUrl.isNotEmpty) {
        await SharePlus.instance.share(
          ShareParams(text: 'Watch this live replay on Buddy Up: $fallbackUrl'),
        );
      }
      return;
    }
    final file = await downloadLiveFile(
      ref.read(apiClientProvider3).dio,
      watermarkedUrl,
    );
    if (!mounted) return;
    final target = fresh ?? live;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Share file'),
              subtitle: const Text('Send the watermarked replay anywhere'),
              onTap: () {
                Navigator.of(ctx).pop();
                SharePlus.instance
                    .share(
                      ShareParams(
                        files: [XFile(file.path, mimeType: 'video/mp4')],
                        text: 'Watch this live replay on Buddy Up',
                      ),
                    )
                    .ignore();
              },
            ),
            ListTile(
              leading: const Icon(Icons.post_add_outlined),
              title: const Text('Post to BuddyUp'),
              subtitle: const Text('Finish it as a feed post'),
              onTap: () {
                Navigator.of(ctx).pop();
                _postReplayToFeed(target);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Host path mirrors the web: prepare a long_video draft server-side, then
  /// land on /feed with the inline composer open and the replay inside it.
  Future<void> _postReplayToFeed(BuddyLive live) async {
    try {
      await ref.read(analyticsRepositoryProvider).sharePrepare({
        'kind': 'live',
        'obj_id': live.id,
      });
      ref.read(composerExpandRequestProvider.notifier).bump();
      if (mounted) context.go('/feed');
    } catch (e) {
      if (mounted) {
        _toast(
          apiErrorMessage(e, fallback: 'Could not prepare the replay post'),
        );
      }
    }
  }

  void _showVisibilitySheet(BuddyLive live) {
    const options = [
      ('public', 'Public', 'Everyone can watch'),
      ('buddies', 'Buddies', 'Only your buddies'),
      ('gym_members', 'Gym members', 'Only members of an attached gym'),
      ('private', 'Only me', 'Not listed, no playback for others'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Replay visibility',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              for (final (value, label, hint) in options)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    live.access == value
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: live.access == value
                        ? BuddyColors.green
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    label,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    hint,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      await ref.read(liveRepositoryProvider).updateVisibility(
                        live.id,
                        {'access': value},
                      );
                      if (mounted) {
                        ref.invalidate(liveDetailProvider(live.id));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Replay visibility set to $label'),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              apiErrorMessage(
                                e,
                                fallback: 'Could not change visibility.',
                              ),
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Top overlay: host row + viewer count + menu ─────────────────────────

  /// Host-only recording lifecycle chip (session value wins over the
  /// possibly-stale detail snapshot). Over-video scrim: black/white.
  Widget _recordingChip(BuddyLive live) {
    final sessionStatus = ref.read(liveSessionProvider).recordingStatus;
    final status = sessionStatus.isNotEmpty
        ? sessionStatus
        : live.recordingStatus;
    final label = switch (status.trim().toLowerCase()) {
      'recording' => 'Recording',
      'processing' => 'Processing recording',
      'ready' => 'Recording ready',
      'stopped' => 'Recording stopped',
      'failed' => 'Recording failed',
      _ => '',
    };
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.fiber_manual_record, size: 8, color: Colors.red),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlay(BuddyLive live) {
    final viewerCount = ref.watch(
      liveSocketProvider(widget.liveId).select((s) => s.viewerCount),
    );
    final watching = viewerCount > 0 ? viewerCount : live.viewerCount;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                tooltip: 'Minimize — live keeps running',
                onPressed: _minimizeToPip,
              ),
              Avatar(
                src: live.host.avatarUrl,
                alt: live.host.displayName,
                size: AvatarSize.sm,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      live.host.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '$watching watching',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (live.status == 'live')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: const BoxDecoration(
                    color: BuddyColors.red,
                    borderRadius: BorderRadius.all(Radius.circular(6)),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (_isHost) ...[const SizedBox(width: 4), _recordingChip(live)],
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                tooltip: 'More',
                onPressed: () => _showViewerMenu(live),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showViewerMenu(BuddyLive live) {
    final hostUserId = _roomData?.hostUserId.isNotEmpty == true
        ? _roomData!.hostUserId
        : live.host.userId;
    final hostUsername = live.host.username;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_isHost) ...[
                ListTile(
                  leading: Icon(
                    Icons.person_add_outlined,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Follow host',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      await ProfileRepository(
                        ApiClient().dio,
                      ).followUser(hostUsername);
                      _toast('Following @$hostUsername');
                    } catch (_) {
                      _toast('Could not follow — try again');
                    }
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.flag_outlined,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Report host',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showReportSheet(live, hostUserId);
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.visibility_off_outlined,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Not interested',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      await ref
                          .read(liveRepositoryProvider)
                          .toggleNotInterested(live.id);
                      _toast('We will show fewer lives like this');
                    } catch (_) {
                      _toast('Could not update');
                    }
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.block,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Never recommend this host',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      await ref
                          .read(liveRepositoryProvider)
                          .toggleMuteHost(live.id);
                      _toast('You will not see this host again');
                    } catch (_) {
                      _toast('Could not update');
                    }
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.logout,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Leave live',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Disconnects you from this live',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _confirmLeave();
                  },
                ),
              ] else ...[
                ListTile(
                  leading: Icon(
                    Icons.bar_chart,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Feedback summary',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showFeedbackSheet(hostMode: true);
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.campaign_outlined,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Ask audience to rate',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    ref
                        .read(liveSocketProvider(widget.liveId).notifier)
                        .sendFeedbackPin(true);
                    _toast('Feedback request pinned for the audience');
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.add_circle_outline,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    'Create a poll',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showPollComposer();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.stop_circle_outlined,
                    color: BuddyColors.red,
                  ),
                  title: const Text(
                    'End live',
                    style: TextStyle(color: BuddyColors.red),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _confirmEndLive(live);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Viewer explicit leave: disconnects the LiveKit room and exits.
  /// (Minimizing via back keeps the session alive in PiP instead.)
  Future<void> _confirmLeave() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave this live?'),
        content: const Text('You will disconnect from the live room.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _disconnectSession();
    if (mounted) Navigator.of(context).pop();
  }

  /// The host decides at the end what happens to the replay. Publishing is
  /// gated server-side on the recording consent set at go-live; the
  /// staff-only path also forces the visibility private so nothing public
  /// leaks, matching the moderation-first architecture.
  Future<void> _endLive(BuddyLive live, {required bool publish}) async {
    try {
      await ref.read(liveRepositoryProvider).endLive(live.id, {
        'save_replay': true,
      });
      if (!publish) {
        try {
          await ref.read(liveRepositoryProvider).updateVisibility(live.id, {
            'access': 'private',
          });
        } catch (_) {
          // Non-fatal: the replay stays unlisted by default visibility rules
          // when consent is off; log-and-forget is honest here.
        }
      }
      // Explicit end: the LiveKit session disconnects now (PiP/mini gone).
      await _disconnectSession();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              publish
                  ? 'Live ended — replay will be published'
                  : 'Live ended — replay stays private',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _toast(apiErrorMessage(e, fallback: 'Could not end this live.'));
      }
    }
  }

  void _confirmEndLive(BuddyLive live) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Text(
          'End this live?',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Text(
          'The recording is always kept by moderation. Choose what goes public.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Keep streaming'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _endLive(live, publish: false);
            },
            icon: const Icon(Icons.lock_outline, size: 16),
            label: const Text('Staff only'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _endLive(live, publish: true);
            },
            icon: const Icon(Icons.public, size: 16),
            label: const Text('Publish replay'),
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Theme.of(context).colorScheme.surface,
            ),
          ),
        ],
      ),
    );
  }

  void _showReportSheet(BuddyLive live, String hostUserId) {
    const reasons = ['spam', 'harassment', 'nsfw', 'misinformation'];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Report host',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              for (final reason in reasons)
                ListTile(
                  leading: Icon(
                    Icons.flag_outlined,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(reason[0].toUpperCase() + reason.substring(1)),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      await ModerationRepository(ApiClient().dio).createReport({
                        'target_user': hostUserId,
                        'reason': reason,
                        'description':
                            'Reported from the live room: ${live.title}',
                        'content_url': '/live/${live.id}',
                      });
                      _toast('Report sent to moderation');
                    } catch (_) {
                      _toast('Could not send the report');
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ── Feedback sheet ──────────────────────────────────────────────────────

  void _showFeedbackSheet({required bool hostMode}) {
    int rating = 0;
    final comment = TextEditingController();
    Map<String, dynamic>? aggregate;

    if (hostMode) {
      // Load the aggregate for the host header.
      ref.read(liveRepositoryProvider).getFeedback(widget.liveId).then((raw) {
        final data = raw['data'];
        if (data is Map) aggregate = Map<String, dynamic>.from(data);
      }).ignore();
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  hostMode ? 'Audience feedback' : 'Rate this live',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 10),
                if (hostMode && aggregate != null) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: BuddyColors.gold,
                        size: 22,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${(aggregate!['average'] as num? ?? 0).toStringAsFixed(1)} · ${aggregate!['count'] ?? 0} ratings',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ] else if (!hostMode) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var star = 1; star <= 5; star++)
                        IconButton(
                          iconSize: 34,
                          icon: Icon(
                            rating >= star
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: BuddyColors.gold,
                          ),
                          onPressed: () => setSheetState(() => rating = star),
                        ),
                    ],
                  ),
                  TextField(
                    controller: comment,
                    maxLines: 2,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      hintText: 'What did you think? (optional)',
                      hintStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (!hostMode)
                  FilledButton.icon(
                    onPressed: rating == 0
                        ? null
                        : () async {
                            Navigator.of(ctx).pop();
                            try {
                              await ref
                                  .read(liveRepositoryProvider)
                                  .submitFeedback(widget.liveId, {
                                    'rating': rating,
                                    'comment': comment.text.trim(),
                                  });
                              _toast('Thanks for the feedback!');
                            } catch (_) {
                              _toast('Could not send feedback');
                            }
                          },
                    icon: const Icon(Icons.send),
                    label: const Text('Submit'),
                    style: FilledButton.styleFrom(
                      backgroundColor: BuddyColors.green,
                      foregroundColor: Theme.of(context).colorScheme.surface,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Poll card + composer ───────────────────────────────────────────────

  Widget _buildPollCard(BuddyLive live) {
    final poll = ref.watch(
      liveSocketProvider(widget.liveId).select((s) => s.currentPoll),
    );
    if (poll == null) return const SizedBox.shrink();
    final ended =
        poll.endsAt != null &&
        (DateTime.tryParse(poll.endsAt!)?.isBefore(DateTime.now()) ?? false);
    // An expired timed poll clears itself locally; the next dispatch replaces it.
    if (ended) return const SizedBox.shrink();

    final total = poll.tally?.fold<int>(0, (a, b) => a + b) ?? poll.totalVotes;
    final bool reveal = poll.yourVote != null || total > 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BuddyColors.green.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.how_to_vote_outlined,
                size: 16,
                color: BuddyColors.green,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  poll.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              _PollCountdown(
                endsAt: poll.endsAt,
                fallback: poll.durationSeconds,
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < poll.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _PollOption(
                label: poll.options[i],
                selected: poll.yourVote == i,
                fraction: reveal && total > 0
                    ? ((poll.tally?[i] ?? 0) / total)
                    : null,
                onTap: () async {
                  if (poll.yourVote != null) return;
                  ref
                      .read(liveSocketProvider(widget.liveId).notifier)
                      .setPollVote(i);
                  try {
                    await ref.read(liveRepositoryProvider).votePoll(
                      widget.liveId,
                      poll.pollId,
                      {'option': i},
                    );
                  } catch (_) {
                    _toast('Could not record your vote');
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  void _showPollComposer() {
    final question = TextEditingController();
    final optionControllers = [
      TextEditingController(),
      TextEditingController(),
    ];
    int duration = 60;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ask the audience',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: question,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: const InputDecoration(hintText: 'Question'),
              ),
              for (var i = 0; i < optionControllers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: optionControllers[i],
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Option ${i + 1}',
                          ),
                        ),
                      ),
                      if (optionControllers.length > 2)
                        IconButton(
                          icon: Icon(
                            Icons.remove_circle_outline,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () => setSheetState(
                            () => optionControllers.removeAt(i),
                          ),
                        ),
                    ],
                  ),
                ),
              if (optionControllers.length < 4)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setSheetState(
                      () => optionControllers.add(TextEditingController()),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add option'),
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    'Lasts',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<int>(
                    value: duration,
                    dropdownColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    items: const [30, 60, 120, 300]
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(
                              '${d}s',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setSheetState(() => duration = v ?? 60),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () async {
                  final q = question.text.trim();
                  final options = optionControllers
                      .map((c) => c.text.trim())
                      .where((s) => s.isNotEmpty)
                      .toList();
                  if (q.isEmpty || options.length < 2) {
                    _toast('Add a question and at least two options');
                    return;
                  }
                  Navigator.of(ctx).pop();
                  try {
                    await ref
                        .read(liveRepositoryProvider)
                        .createPoll(widget.liveId, {
                          'question': q,
                          'options': options,
                          'show_after_seconds': 0,
                          'duration_seconds': duration,
                        });
                    _toast('Poll sent to the audience');
                  } catch (e) {
                    _toast(
                      apiErrorMessage(
                        e,
                        fallback: 'Could not create the poll.',
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.how_to_vote_outlined),
                label: const Text('Send to audience'),
                style: FilledButton.styleFrom(
                  backgroundColor: BuddyColors.green,
                  foregroundColor: Theme.of(context).colorScheme.surface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Gift totals + actions FAB stack ─────────────────────────────────────

  Widget _buildCoHostStrip() {
    final roomData = ref.watch(liveRoomProvider(widget.liveId)).value;
    final coHosts = roomData?.coHosts ?? const [];
    if (coHosts.isEmpty) return const SizedBox.shrink();
    return Positioned(
      top: 64,
      left: 0,
      right: 0,
      child: Container(
        height: 36,
        color: Colors.black.withValues(alpha: 0.35),
        child: CoHostStrip(coHosts: coHosts),
      ),
    );
  }

  Widget _buildGiftTotals() {
    final totals = ref.watch(
      liveSocketProvider(widget.liveId).select((s) => s.giftTotals),
    );
    if (totals.isEmpty) return const SizedBox.shrink();
    final coHosts =
        ref.watch(liveRoomProvider(widget.liveId)).value?.coHosts.length ?? 0;
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final shown = entries.take(3);

    return Positioned(
      top: coHosts > 0 ? 104 : 64,
      left: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final entry in shown)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '${entry.key} ×${entry.value}',
                style: const TextStyle(
                  color: Color(0xFFFDE68A),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Host pinned "rate this live" — audience sees a gold nudge they can act
  /// on or dismiss; it never blocks the feed of the room.
  bool _feedbackPinDismissed = false;

  Widget _buildFeedbackPinBanner() {
    if (_feedbackPinDismissed) return const SizedBox.shrink();
    return Positioned(
      left: 12,
      right: 76, // clear of the gift/rate FAB rail
      bottom: 12,
      child: Material(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
        elevation: 6,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showFeedbackSheet(hostMode: false),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.star_rounded,
                  color: BuddyColors.gold,
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'The host would love your feedback — rate this live',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: Colors.white70,
                  ),
                  onPressed: () => setState(() => _feedbackPinDismissed = true),
                  tooltip: 'Dismiss',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoomActions() {
    final roomData = ref.watch(liveRoomProvider(widget.liveId)).value;
    final myId = ref.watch(authProvider).user?.id;
    final isCohost = roomData?.coHosts.any((c) => c.userId == myId) ?? false;
    final canAsk =
        !_isHost && !isCohost && _roomData?.mediaMode != 'everyone_av';
    final session = ref.watch(liveSessionProvider);
    final localTiles = session.tiles.where((tile) => tile.isLocal).toList();
    final localTile = localTiles.isEmpty ? null : localTiles.first;
    final canPublish =
        _isHost || isCohost || roomData?.mediaMode == 'everyone_av';
    final canPublishCamera =
        _isHost ||
        roomData?.mediaMode == 'speaker_stage' ||
        roomData?.mediaMode == 'everyone_av';

    return Positioned(
      right: 10,
      bottom: 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canPublish) ...[
            FloatingActionButton.small(
              heroTag: 'live-local-mic',
              backgroundColor: localTile?.isAudioEnabled == true
                  ? BuddyColors.green
                  : BuddyColors.black.withValues(alpha: 0.55),
              foregroundColor: Colors.white,
              onPressed: () =>
                  ref.read(liveSessionProvider.notifier).toggleMute(),
              tooltip: localTile?.isAudioEnabled == true
                  ? 'Mute microphone'
                  : 'Turn microphone on',
              child: Icon(
                localTile?.isAudioEnabled == true
                    ? Icons.mic
                    : Icons.mic_off_outlined,
              ),
            ),
            const SizedBox(height: 10),
            if (canPublishCamera &&
                roomData?.mediaMode != 'audio_only' &&
                roomData?.liveType != 'audio')
              FloatingActionButton.small(
                heroTag: 'live-local-camera',
                backgroundColor: localTile?.isVideoEnabled == true
                    ? BuddyColors.green
                    : BuddyColors.black.withValues(alpha: 0.55),
                foregroundColor: Colors.white,
                onPressed: () =>
                    ref.read(liveSessionProvider.notifier).toggleCamera(),
                tooltip: localTile?.isVideoEnabled == true
                    ? 'Turn camera off'
                    : 'Turn camera on',
                child: Icon(
                  localTile?.isVideoEnabled == true
                      ? Icons.videocam
                      : Icons.videocam_off_outlined,
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (_isHost) ...[
            FloatingActionButton.small(
              heroTag: 'live-participants-moderate',
              backgroundColor: BuddyColors.black.withValues(alpha: 0.55),
              foregroundColor: Colors.white,
              onPressed: _showLiveParticipants,
              tooltip: 'Manage participants',
              child: const Icon(Icons.people_alt_outlined),
            ),
            const SizedBox(height: 10),
          ],
          if (_isHost || isCohost) ...[
            FloatingActionButton.small(
              heroTag: 'snap',
              backgroundColor: BuddyColors.black.withValues(alpha: 0.55),
              foregroundColor: Colors.white,
              onPressed: _snapStage,
              tooltip: 'Snap a photo',
              child: const Icon(Icons.camera_alt_outlined),
            ),
            const SizedBox(height: 10),
            FloatingActionButton.small(
              heroTag: 'save-replay',
              backgroundColor: BuddyColors.black.withValues(alpha: 0.55),
              foregroundColor: Colors.white,
              onPressed: _saveReplayFromRoom,
              tooltip: 'Save replay',
              child: const Icon(Icons.download_outlined),
            ),
            const SizedBox(height: 10),
            FloatingActionButton.small(
              heroTag: 'share-replay',
              backgroundColor: BuddyColors.black.withValues(alpha: 0.55),
              foregroundColor: Colors.white,
              onPressed: () async {
                try {
                  final live = await _fetchLiveDetail(widget.liveId);
                  if (mounted) await _shareReplay(live);
                } catch (e) {
                  if (mounted) {
                    _toast(
                      apiErrorMessage(
                        e,
                        fallback: 'Could not load the replay.',
                      ),
                    );
                  }
                }
              },
              tooltip: 'Share replay',
              child: const Icon(Icons.share_outlined),
            ),
            const SizedBox(height: 10),
          ],
          if (_isHost || _isCohostNow) ...[
            _CrownFab(count: _speakerRequestCount, onTap: _showCoHostPanel),
            const SizedBox(height: 10),
          ] else if (canAsk) ...[
            FloatingActionButton.small(
              heroTag: 'ask-cohost',
              backgroundColor: _hasRequestedToSpeak
                  ? BuddyColors.green
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              foregroundColor: _hasRequestedToSpeak
                  ? Theme.of(context).colorScheme.surface
                  : Colors.white,
              onPressed: _askToCoHost,
              tooltip: _hasRequestedToSpeak
                  ? 'Request sent — waiting for host'
                  : 'Ask to co-host',
              child: Icon(
                _hasRequestedToSpeak ? Icons.check : Icons.mic_outlined,
              ),
            ),
            const SizedBox(height: 10),
          ],
          FloatingActionButton.small(
            heroTag: 'rate',
            backgroundColor: BuddyColors.gold,
            foregroundColor: Theme.of(context).colorScheme.surface,
            onPressed: () => _showFeedbackSheet(hostMode: _isHost),
            tooltip: _isHost ? 'Feedback summary' : 'Rate this live',
            child: const Icon(Icons.star_rounded),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.small(
            heroTag: 'gift',
            backgroundColor: BuddyColors.green,
            foregroundColor: Theme.of(context).colorScheme.surface,
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                backgroundColor: Colors.transparent,
                builder: (_) => GiftPicker(
                  onSendGift: (artifact, quantity, total) {
                    Navigator.of(context).pop();
                    ref
                        .read(liveSocketProvider(widget.liveId).notifier)
                        .sendGift(artifact.toLowerCase(), quantity);
                    _toast('Gift sent! 🎁');
                  },
                  onDeposit: () {
                    Navigator.of(context).pop();
                    context.push('/wallet');
                  },
                ),
              );
            },
            tooltip: 'Send a gift',
            child: const Icon(Icons.card_giftcard),
          ),
        ],
      ),
    );
  }

  void _showLiveParticipants() {
    final hostId = _roomData?.hostUserId ?? '';
    final tiles = ref
        .read(liveSessionProvider)
        .tiles
        .where((tile) => !tile.isLocal && tile.identity != hostId)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Live participants',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (tiles.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('No other connected participants yet.'),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: tiles.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final tile = tiles[index];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            tile.name.isEmpty
                                ? '?'
                                : tile.name[0].toUpperCase(),
                          ),
                        ),
                        title: Text(
                          tile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          tile.isAudioEnabled ? 'Microphone on' : 'Listening',
                        ),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: tile.isAudioEnabled
                                  ? 'Mute participant'
                                  : 'Unmute participant',
                              icon: Icon(
                                tile.isAudioEnabled
                                    ? Icons.mic_off_outlined
                                    : Icons.mic_none_outlined,
                              ),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(liveRepositoryProvider)
                                      .moderateParticipant(widget.liveId, {
                                        'user_id': tile.identity,
                                        'action': tile.isAudioEnabled
                                            ? 'mute'
                                            : 'unmute',
                                      });
                                  if (sheetContext.mounted) {
                                    ScaffoldMessenger.of(
                                      sheetContext,
                                    ).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          tile.isAudioEnabled
                                              ? 'Participant muted.'
                                              : 'Participant unmuted.',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (_) {
                                  if (sheetContext.mounted) {
                                    ScaffoldMessenger.of(
                                      sheetContext,
                                    ).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Could not change this participant’s microphone.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Remove participant',
                              icon: const Icon(
                                Icons.person_remove_outlined,
                                color: Colors.redAccent,
                              ),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(liveRepositoryProvider)
                                      .moderateParticipant(widget.liveId, {
                                        'user_id': tile.identity,
                                        'action': 'remove',
                                      });
                                  if (sheetContext.mounted) {
                                    Navigator.of(sheetContext).pop();
                                  }
                                } catch (_) {
                                  if (sheetContext.mounted) {
                                    ScaffoldMessenger.of(
                                      sheetContext,
                                    ).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Could not remove this participant.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hot countdown for a poll — re-renders every second.
class _PollCountdown extends StatefulWidget {
  final String? endsAt;
  final int fallback;

  const _PollCountdown({required this.endsAt, required this.fallback});

  @override
  State<_PollCountdown> createState() => _PollCountdownState();
}

class _PollCountdownState extends State<_PollCountdown> {
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _left = _computeLeft();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final next = _computeLeft();
      if (next != _left) setState(() => _left = next);
      if (next == Duration.zero) _timer?.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Duration _computeLeft() {
    final ends = widget.endsAt != null
        ? DateTime.tryParse(widget.endsAt!)
        : null;
    if (ends != null) {
      final left = ends.difference(DateTime.now());
      return left.isNegative ? Duration.zero : left;
    }
    return Duration(seconds: widget.fallback);
  }

  @override
  Widget build(BuildContext context) {
    final s = _left.inSeconds;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _PollOption extends StatelessWidget {
  final String label;
  final bool selected;
  final double? fraction;
  final VoidCallback onTap;

  const _PollOption({
    required this.label,
    required this.selected,
    required this.fraction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? BuddyColors.green.withValues(alpha: 0.22)
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? BuddyColors.green : Colors.transparent,
          ),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            if (fraction != null)
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fraction!.clamp(0.0, 1.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: BuddyColors.green.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (fraction != null)
                  Text(
                    '${(fraction! * 100).round()}%',
                    style: const TextStyle(
                      color: BuddyColors.green,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Host's co-host ladder button — crown with a badge for pending speaker
/// requests. Opens the invite/approve sheet.
class _CrownFab extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _CrownFab({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BuddyColors.gold,
      shape: const CircleBorder(),
      elevation: 4,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(
                Icons.workspace_premium,
                color: BuddyColors.black,
                size: 20,
              ),
              if (count > 0)
                Positioned(
                  top: 2,
                  right: 2,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 15,
                      minHeight: 15,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: const BoxDecoration(
                      color: BuddyColors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$count',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
