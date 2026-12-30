import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart' show Options, ResponseType;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart'
    show AudioManager, MediaDevice;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_error.dart';
import '../../../core/audio/ringtone.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/media/gallery_saver.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/repositories/messaging_repository.dart';
import '../../../data/models/messaging.dart';
import '../providers/livekit_call_provider.dart';
import '../widgets/call_chat_panel.dart';
import '../widgets/call_stage.dart';
import '../providers/messaging_provider.dart';
import '../utils/conversation_identity.dart';
import '../utils/message_identity.dart';
import '../widgets/call_phase_widgets.dart';

/// Full-screen multi-party LiveKit call room. Participant grid for N people,
/// camera-off placeholders with avatars, mute/camera/screen-share controls,
/// buddy invites, and the voice→video switch handshake.
class CallRoomScreen extends ConsumerStatefulWidget {
  const CallRoomScreen({super.key});

  @override
  ConsumerState<CallRoomScreen> createState() => _CallRoomScreenState();
}

class _CallRoomScreenState extends ConsumerState<CallRoomScreen> {
  bool _chatOpen = false;
  final TextEditingController _chatDraft = TextEditingController();
  int _lastSeenCallMessageId = 0;
  CallChatEvent? _textOverlay;
  Timer? _textOverlayTimer;

  /// The call stage, captured for an in-call snapshot.
  final GlobalKey _stageKey = GlobalKey();

  StreamSubscription<dynamic>? _socketSub;

  /// Backend egress-recording phase: idle → recording → saving → ready
  /// (ready carries a shareable url; tapping Record again shares it).
  String _recPhase = 'idle';
  int _recElapsedSeconds = 0;
  String? _recordingUrl;
  Timer? _recTicker;

  String get _recordLabel {
    switch (_recPhase) {
      case 'recording':
        final m = _recElapsedSeconds ~/ 60;
        final s = (_recElapsedSeconds % 60).toString().padLeft(2, '0');
        return 'REC $m:$s';
      case 'saving':
        return 'Saving…';
      case 'ready':
        return 'Ready · Share';
      default:
        return 'Record';
    }
  }

  @override
  void initState() {
    super.initState();
    // Ringback while we wait for the other side to pick up.
    Ringtone.playLoop('ringback', 'assets/ringtones/ringback.wav');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final msgs = ref.read(liveKitCallProvider).callMessages;
      if (msgs.isNotEmpty) _lastSeenCallMessageId = msgs.last.id;
      _wireSocket();
    });
  }

  @override
  void dispose() {
    Ringtone.stop('ringback');
    _recTicker?.cancel();
    _textOverlayTimer?.cancel();
    _chatDraft.dispose();
    _socketSub?.cancel();
    super.dispose();
  }

  void _wireSocket() {
    final convoId = ref.read(liveKitCallProvider).conversationId;
    if (convoId.isEmpty) return;
    final socket = ref.read(chatSocketProvider(convoId));
    if (socket == null) return;
    _socketSub?.cancel();
    _socketSub = socket.events.listen((event) {
      event.when(
        message: (_) {},
        typingStart: (_, _, _, _) {},
        typingStop: (_, _) {},
        read: (_, _, _, _) {},
        react: (_, _, _) {},
        callSignal: (signalType, data, _) {
          // Switch state lives in the provider now (pending flags, banner
          // name, callType) — the screen only forwards signals + rings.
          switch (signalType) {
            case 'call_switch_request':
              if (!mounted) return;
              ref
                  .read(liveKitCallProvider.notifier)
                  .offerVideoSwitch(
                    '${data['from_display_name'] ?? data['from_username'] ?? 'Someone'}',
                  );
              Ringtone.playLoop(
                'switch-request',
                'assets/ringtones/ringback.wav',
              );
              Future<void>.delayed(
                const Duration(seconds: 2),
                () => Ringtone.stop('switch-request'),
              );
            case 'call_switch_response':
              ref
                  .read(liveKitCallProvider.notifier)
                  .resolveVideoSwitchResponse(data['accepted'] == true);
              Ringtone.stop('switch-request');
            case 'call_switched_to_video':
              ref.read(liveKitCallProvider.notifier).acceptVideoSwitch();
          }
        },
      );
    });
  }

  void _requestVideoSwitch() {
    final callNotifier = ref.read(liveKitCallProvider.notifier);
    if (ref.read(liveKitCallProvider).videoSwitchPending) return;
    final profile = ref.read(authProvider).profile;
    final callState = ref.read(liveKitCallProvider);
    final socket = ref.read(chatSocketProvider(callState.conversationId));
    callNotifier.requestVideoSwitch();
    socket?.sendCallSignal('call_switch_request', {
      'from_user_id': ref.read(authProvider).user?.id,
      'from_username': profile?.username,
      'from_display_name': profile?.displayName,
      'from_avatar_url': profile?.avatarUrl,
    }, callType: callState.callType);
  }

  /// REST is the primary switch signal: the backend flips the session and
  /// broadcasts `call_switched_to_video` to every member. The socket
  /// `call_switch_response` is only a fallback when REST fails. The
  /// provider's accept/decline stays single-owner either way (idempotent
  /// if both signals land).
  Future<void> _acceptSwitch() async {
    final convoId = ref.read(liveKitCallProvider).conversationId;
    ref.read(liveKitCallProvider.notifier).acceptVideoSwitch();
    Ringtone.stop('switch-request');
    try {
      await ref.read(messagingRepositoryProvider).switchCallType(convoId, {
        'accept': true,
      });
    } catch (_) {
      if (!mounted) return;
      final socket = ref.read(chatSocketProvider(convoId));
      socket?.sendCallSignal('call_switch_response', {
        'accepted': true,
      }, callType: 'audio');
    }
  }

  Future<void> _declineSwitch() async {
    final convoId = ref.read(liveKitCallProvider).conversationId;
    ref.read(liveKitCallProvider.notifier).declineVideoSwitchOffer();
    Ringtone.stop('switch-request');
    try {
      await ref.read(messagingRepositoryProvider).switchCallType(convoId, {
        'accept': false,
      });
    } catch (_) {
      if (!mounted) return;
      final socket = ref.read(chatSocketProvider(convoId));
      socket?.sendCallSignal('call_switch_response', {
        'accepted': false,
      }, callType: 'audio');
    }
  }

  Future<void> _sendChat(String text) async {
    if (text.trim().isEmpty) return;
    final profile = ref.read(authProvider).profile;
    final displayName = profile?.displayName;
    final fromName = (displayName != null && displayName.trim().isNotEmpty)
        ? displayName
        : (profile?.username ?? 'You');
    final ok = await ref
        .read(liveKitCallProvider.notifier)
        .sendCallText(text, fromName: fromName);
    if (ok) _chatDraft.clear();
  }

  /// Capture the composed call stage (watermark included) as a PNG, save
  /// it to the system gallery album "BuddyUp Fit" (with a file copy under
  /// Pictures/BuddyUp Fit/Calls as fallback/sharing source), and offer
  /// Share from the confirmation snackbar. Voice calls get the same
  /// control as video calls.
  Future<void> _snapshot() async {
    try {
      final boundary =
          _stageKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final base =
          await getExternalStorageDirectory() ?? await getTemporaryDirectory();
      final dir = Directory('${base.path}/Pictures/BuddyUp Fit/Calls');
      await dir.create(recursive: true);
      final file = File(
        '${dir.path}/buddyup_call_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(data.buffer.asUint8List());
      // Surface it in every OEM gallery app (best effort; file copy stays).
      final outcome = await saveImageFileToGallery(file);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            outcome.savedToGallery
                ? 'Snapshot saved to your gallery'
                : 'Snapshot saved',
          ),
          action: SnackBarAction(
            label: 'Share',
            onPressed: () {
              SharePlus.instance.share(
                ShareParams(files: [XFile(file.path)], text: 'BuddyUp call'),
              );
            },
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not capture this call')),
      );
    }
  }

  // ── Backend egress recording ─────────────────────────────────────────────
  //
  // POST /messaging/calls/session/{sessionId}/recording/ {action:start|stop}
  // → {status, recording_url}; GET the same path polls status after stop.

  Map<String, dynamic> _unwrapRecording(dynamic res) {
    dynamic payload = res;
    if (payload is Map && payload['data'] is Map) payload = payload['data'];
    if (payload is Map && payload['data'] is Map) payload = payload['data'];
    return payload is Map ? Map<String, dynamic>.from(payload) : {};
  }

  String _recordingPath(String sessionId) =>
      '/messaging/calls/session/$sessionId/recording/';

  Future<Map<String, dynamic>> _recordingCall(
    String sessionId,
    String action,
  ) async {
    final dio = ref.read(apiClientProvider4).dio;
    final res = await dio.post(
      _recordingPath(sessionId),
      data: {'action': action},
    );
    return _unwrapRecording(res.data);
  }

  void _recSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleRecording() async {
    if (_recPhase == 'saving') return;
    final sessionId = ref.read(liveKitCallProvider).sessionId;
    if (sessionId == null || sessionId.isEmpty) {
      _recSnack('No active call session to record');
      return;
    }
    if (_recPhase == 'ready' && _recordingUrl != null) {
      await _shareRecording(_recordingUrl!);
      return;
    }
    if (_recPhase == 'recording') {
      _recTicker?.cancel();
      setState(() => _recPhase = 'saving');
      try {
        var payload = await _recordingCall(sessionId, 'stop');
        var url = (payload['recording_url'] as String?)?.trim();
        // Egress may still be finalising: poll the status endpoint.
        var attempts = 0;
        while ((url == null || url.isEmpty) && attempts < 12) {
          await Future<void>.delayed(const Duration(seconds: 2));
          if (!mounted) return;
          final dio = ref.read(apiClientProvider4).dio;
          final res = await dio.get(_recordingPath(sessionId));
          payload = _unwrapRecording(res.data);
          url = (payload['recording_url'] as String?)?.trim();
          attempts++;
        }
        if (!mounted) return;
        if (url != null && url.isNotEmpty) {
          setState(() {
            _recPhase = 'ready';
            _recordingUrl = url;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Recording saved · Share'),
              action: SnackBarAction(
                label: 'Share',
                onPressed: () => _shareRecording(url!),
              ),
            ),
          );
        } else {
          setState(() => _recPhase = 'idle');
          _recSnack('Recording is still processing — try again shortly');
        }
      } catch (e) {
        if (!mounted) return;
        setState(() => _recPhase = 'idle');
        _recSnack(
          apiErrorMessage(e, fallback: 'Could not stop the recording.'),
        );
      }
      return;
    }
    try {
      await _recordingCall(sessionId, 'start');
    } catch (e) {
      _recSnack(apiErrorMessage(e, fallback: 'Could not start recording.'));
      return;
    }
    if (!mounted) return;
    setState(() {
      _recPhase = 'recording';
      _recElapsedSeconds = 0;
      _recordingUrl = null;
    });
    _recTicker?.cancel();
    _recTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recElapsedSeconds++);
    });
  }

  Future<void> _shareRecording(String url) async {
    try {
      final dio = ref.read(apiClientProvider4).dio;
      final res = await dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = res.data ?? const <int>[];
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/buddyup_recording_${DateTime.now().millisecondsSinceEpoch}.mp4',
      );
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: 'BuddyUp call recording'),
      );
    } catch (e) {
      _recSnack(apiErrorMessage(e, fallback: 'Could not share the recording.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveKitCallProvider.select((s) => s.callMessages.length), (prev, next) {
      final msgs = ref.read(liveKitCallProvider).callMessages;
      if (msgs.isEmpty) return;
      final last = msgs.last;
      if (last.id <= _lastSeenCallMessageId) return;
      _lastSeenCallMessageId = last.id;
      if (last.isLocal) return;
      SystemSound.play(SystemSoundType.click);
      if (!mounted) return;
      setState(() => _textOverlay = last);
      _textOverlayTimer?.cancel();
      _textOverlayTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _textOverlay = null);
      });
    });
    final state = ref.watch(liveKitCallProvider);
    if (state.phase == LkCallPhase.connecting ||
        state.phase == LkCallPhase.inCall ||
        state.phase == LkCallPhase.ended) {
      Ringtone.stop('ringback');
    }
    final conversations = ref.watch(conversationsProvider).conversations;
    final convo = conversations
        .where((c) => c.id == state.conversationId)
        .firstOrNull;
    final auth = ref.watch(authProvider);
    final myUserId = primaryMyUserId(
      authUserId: auth.user?.id,
      profileUserId: auth.profile?.userId,
    );
    final identity = ConversationIdentity.of(
      convo,
      myUserId,
      myUsername: auth.profile?.username,
      myProfileUserId: auth.profile?.userId,
    );

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        // Keyboard rides the whole room up so the in-call chat input (and
        // the controls under it) stay visible while typing.
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              if (state.phase == LkCallPhase.calling)
                Expanded(
                  child: CallCallingScreen(
                    name: identity.name,
                    avatarUrl: identity.avatarUrl,
                    onCancel: () =>
                        ref.read(liveKitCallProvider.notifier).leave(),
                  ),
                )
              else if (state.phase == LkCallPhase.connecting)
                Expanded(
                  child: CallConnectingScreen(
                    name: identity.name,
                    avatarUrl: identity.avatarUrl,
                    onCancel: () =>
                        ref.read(liveKitCallProvider.notifier).leave(),
                  ),
                )
              else if (state.phase != LkCallPhase.inCall)
                Expanded(
                  child: _PreCall(state: state, identity: identity),
                )
              else ...[
                _StatusBar(state: state),
                const SizedBox(height: 8),
                if (state.videoSwitchRequestFrom != null)
                  _SwitchRequestBanner(
                    fromName: state.videoSwitchRequestFrom!,
                    onAccept: _acceptSwitch,
                    onDecline: _declineSwitch,
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: RepaintBoundary(
                      key: _stageKey,
                      child: CallStage(tiles: state.tiles),
                    ),
                  ),
                ),
                if (!_chatOpen && _textOverlay != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: AnimatedOpacity(
                      opacity: 1,
                      duration: const Duration(milliseconds: 150),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '${_textOverlay!.from}: ${_textOverlay!.text}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                if (_chatOpen)
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.4,
                    child: CallChatPanel(
                      messages: state.callMessages,
                      controller: _chatDraft,
                      onClose: () => setState(() => _chatOpen = false),
                      onSend: _sendChat,
                    ),
                  ),
                if (state.cameraError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 16, right: 16),
                    child: Text(
                      '${state.cameraError} — audio only',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
              _Controls(
                state: state,
                onRequestVideoSwitch: _requestVideoSwitch,
                chatOpen: _chatOpen,
                onToggleChat: () => setState(() => _chatOpen = !_chatOpen),
                onSnapshot: _snapshot,
                recordLabel: _recordLabel,
                recording: _recPhase != 'idle',
                onToggleRecord: _toggleRecording,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRequestBanner extends StatelessWidget {
  final String fromName;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const _SwitchRequestBanner({
    required this.fromName,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BuddyColors.green.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$fromName wants to switch to video',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(
            onPressed: onDecline,
            child: Text(
              'Decline',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: onAccept,
            icon: const Icon(Icons.videocam, size: 16),
            label: const Text('Accept'),
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: BuddyColors.black,
              minimumSize: const Size(0, 36),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreCall extends StatelessWidget {
  final LiveKitCallState state;
  final ConversationIdentity identity;
  const _PreCall({required this.state, required this.identity});

  @override
  Widget build(BuildContext context) {
    final String label;
    switch (state.phase) {
      case LkCallPhase.calling:
        label = 'Calling…';
        break;
      case LkCallPhase.connecting:
        label = 'Connecting…';
        break;
      case LkCallPhase.ended:
        label = 'Call ended';
        break;
      default:
        label = '';
    }
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Avatar(
            src: identity.avatarUrl,
            alt: identity.name,
            size: AvatarSize.xl,
          ),
          const SizedBox(height: 20),
          Text(
            identity.name,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              shadows: const [Shadow(color: Colors.black54, blurRadius: 10)],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 14,
              shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBar extends StatefulWidget {
  final LiveKitCallState state;
  const _StatusBar({required this.state});

  @override
  State<_StatusBar> createState() => _StatusBarState();
}

class _StatusBarState extends State<_StatusBar> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String get _elapsed {
    return '${widget.state.tiles.length} in call';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            // Scrim + onSurface text stays legible over video and in the
            // light theme (the old white-on-white10 vanished there).
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            _elapsed,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 12,
              shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
            ),
          ),
        ),
      ],
    );
  }
}

/// Tolerant buddy-id extraction: the buddies payload has carried `user_id`,
/// `id`, and `buddy_id` (int or string) across deploys. Null when absent.
String? buddyUserIdFrom(Map<String, dynamic> buddy) {
  for (final key in const ['user_id', 'buddy_id', 'id']) {
    final v = buddy[key];
    if (v != null && v.toString().trim().isNotEmpty) return v.toString().trim();
  }
  return null;
}

/// Request body for add-buddy. The backend accepts `buddy_user_id`,
/// `user_id`, or `buddy_id`; send all three so any deploy rings them.
Map<String, dynamic> addBuddyRequestBody(String buddyUserId) => {
  'buddy_user_id': buddyUserId,
  'user_id': buddyUserId,
  'buddy_id': buddyUserId,
};

/// Rings [buddyUserId] into the live session for [conversationId] via REST.
/// Throws whatever the repository throws (callers map via apiErrorMessage).
Future<void> addBuddyToCall(
  MessagingRepository repo,
  String conversationId,
  String buddyUserId,
) async {
  await repo.addCallBuddy(conversationId, addBuddyRequestBody(buddyUserId));
}

/// Buddy picker — tap a buddy to ring them into the live call. Buddies
/// already in the room ([excludeUserIds], the live tile identities) are
/// filtered out; a tapped buddy flips to a per-row "Ringing…" state.
class _BuddyPicker extends ConsumerStatefulWidget {
  final String conversationId;
  final Set<String> excludeUserIds;

  const _BuddyPicker({
    required this.conversationId,
    this.excludeUserIds = const {},
  });

  @override
  ConsumerState<_BuddyPicker> createState() => _BuddyPickerState();
}

class _BuddyPickerState extends ConsumerState<_BuddyPicker> {
  List<Map<String, dynamic>>? _buddies;
  bool _loading = true;
  final Set<String> _ringingIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final username = ref.read(authProvider).profile?.username ?? '';
      final raw = await ProfileRepository(ApiClient().dio).getBuddies(username);
      dynamic data = raw['data'];
      if (data is Map && data['data'] != null) data = data['data'];
      if (data is Map) data = data['results'] ?? data['items'] ?? const [];
      if (data is! List) data = const [];
      if (!mounted) return;
      setState(() {
        _buddies = data
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .where((b) {
              final id = buddyUserIdFrom(b)?.trim().toLowerCase() ?? '';
              if (id.isEmpty) return false;
              return !widget.excludeUserIds.contains(id);
            })
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add(String buddyUserId) async {
    if (_ringingIds.contains(buddyUserId)) return;
    setState(() => _ringingIds.add(buddyUserId));
    try {
      await addBuddyToCall(
        ref.read(messagingRepositoryProvider),
        widget.conversationId,
        buddyUserId,
      );
      // Keep the row in its Ringing… state so the user sees the invite
      // landed without the sheet vanishing under them.
    } catch (e) {
      if (mounted) {
        setState(() => _ringingIds.remove(buddyUserId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              apiErrorMessage(
                e,
                fallback: 'Could not add them — are you still in the call?',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add a buddy to the call',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(color: BuddyColors.green),
                ),
              )
            else if (_buddies == null || _buddies!.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No buddies yet — add some from Find a Buddy.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _buddies!.length,
                  itemBuilder: (_, i) {
                    final b = _buddies![i];
                    final name = (b['display_name'] ?? b['username'] ?? '')
                        .toString();
                    final avatar = (b['avatar_url'] ?? '').toString();
                    final userId = buddyUserIdFrom(b) ?? '';
                    final ringing = _ringingIds.contains(userId);
                    return ListTile(
                      leading: Avatar(
                        src: avatar,
                        alt: name,
                        size: AvatarSize.md,
                      ),
                      title: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      subtitle: ringing ? const Text('Ringing…') : null,
                      trailing: ringing
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: BuddyColors.green,
                                  ),
                                ),
                                SizedBox(width: 6),
                                Text('Ringing…'),
                              ],
                            )
                          : const Icon(
                              Icons.call_outlined,
                              color: BuddyColors.green,
                              size: 20,
                            ),
                      onTap: ringing ? null : () => _add(userId),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Call controls, consolidated: one primary row (Mute, contextual Video,
/// Add buddy, Snap, Record, End) plus a ⋯ overflow holding Chat, Flip
/// camera, Share screen and Audio output. Colours are theme tokens:
/// active = green fill / black glyph, inactive = raised surface /
/// on-surface glyph, End = error fill.
class _Controls extends ConsumerWidget {
  final LiveKitCallState state;
  final VoidCallback onRequestVideoSwitch;
  final bool chatOpen;
  final VoidCallback onToggleChat;
  final VoidCallback onSnapshot;
  final String recordLabel;
  final bool recording;
  final VoidCallback onToggleRecord;

  const _Controls({
    required this.state,
    required this.onRequestVideoSwitch,
    this.chatOpen = false,
    required this.onToggleChat,
    required this.onSnapshot,
    required this.recordLabel,
    required this.recording,
    required this.onToggleRecord,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final controller = ref.read(liveKitCallProvider.notifier);
    final localTile = state.tiles.where((t) => t.isLocal).firstOrNull;
    final isMuted = localTile != null && !localTile.isAudioEnabled;
    final isCameraOff = localTile == null || !localTile.isVideoEnabled;
    final isVideo = state.callType == 'video';
    final inCall = state.phase == LkCallPhase.inCall;
    final switchPending = state.videoSwitchPending;

    void openBuddyPicker() {
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: cs.surface,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _BuddyPicker(
          conversationId: state.conversationId,
          excludeUserIds: state.tiles
              .map((t) => t.identity.trim().toLowerCase())
              .toSet(),
        ),
      );
    }

    void openAudioPicker() {
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: cs.surface,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => const _AudioOutputSheet(),
      );
    }

    final showFlip = isVideo && inCall;
    final showShare = isVideo && inCall && !PlatformIsDesktop.current;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          if (inCall)
            CallControlButton(
              icon: isMuted ? Icons.mic_off : Icons.mic,
              label: isMuted ? 'Unmute' : 'Mute',
              active: isMuted,
              onTap: controller.toggleMute,
            ),
          if (inCall && !isVideo)
            CallControlButton(
              key: const ValueKey('call-control-go-video'),
              icon: Icons.videocam,
              label: switchPending ? 'Requested…' : 'Go video',
              active: switchPending,
              onTap: switchPending ? null : onRequestVideoSwitch,
            ),
          if (inCall && isVideo)
            CallControlButton(
              key: const ValueKey('call-control-camera'),
              icon: isCameraOff ? Icons.videocam_off : Icons.videocam,
              label: isCameraOff ? 'Camera on' : 'Camera off',
              active: isCameraOff,
              onTap: controller.toggleCamera,
            ),
          if (inCall)
            CallControlButton(
              icon: Icons.person_add_outlined,
              label: 'Add buddy',
              onTap: openBuddyPicker,
            ),
          if (inCall)
            CallControlButton(
              icon: Icons.camera_alt_outlined,
              label: 'Snap',
              onTap: onSnapshot,
            ),
          if (inCall)
            CallControlButton(
              key: const ValueKey('call-control-record'),
              icon: recording ? Icons.stop_circle : Icons.fiber_manual_record,
              label: recordLabel,
              active: recording,
              onTap: onToggleRecord,
            ),
          CallControlButton(
            icon: Icons.call_end,
            label: 'End',
            danger: true,
            onTap: controller.leave,
          ),
          if (inCall)
            CallMoreButton(
              chatOpen: chatOpen,
              showFlip: showFlip,
              showShare: showShare,
              onChat: onToggleChat,
              onFlip: controller.switchCamera,
              onShare: controller.toggleScreenShare,
              onAudio: openAudioPicker,
            ),
        ],
      ),
    );
  }
}

/// Screen share requires platform support; gate on mobile for now.
class PlatformIsDesktop {
  static bool get current =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
}

/// The ⋯ overflow control. Opens a bottom sheet (Chat / Flip / Share /
/// Audio output) instead of a PopupMenuButton: the popup anchored inside
/// the controls Wrap was unreliable, the sheet always opens on tap.
class CallMoreButton extends StatelessWidget {
  final bool chatOpen;
  final bool showFlip;
  final bool showShare;
  final VoidCallback onChat;
  final VoidCallback onFlip;
  final VoidCallback onShare;
  final VoidCallback onAudio;

  const CallMoreButton({
    super.key,
    required this.chatOpen,
    required this.showFlip,
    required this.showShare,
    required this.onChat,
    required this.onFlip,
    required this.onShare,
    required this.onAudio,
  });

  void _openSheet(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _moreTile(
                cs,
                icon: chatOpen ? Icons.chat_bubble : Icons.chat_bubble_outline,
                label: chatOpen ? 'Close chat' : 'Chat',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  onChat();
                },
              ),
              if (showFlip)
                _moreTile(
                  cs,
                  icon: Icons.cameraswitch_outlined,
                  label: 'Flip camera',
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    onFlip();
                  },
                ),
              if (showShare)
                _moreTile(
                  cs,
                  icon: Icons.screen_share,
                  label: 'Share screen',
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    onShare();
                  },
                ),
              _moreTile(
                cs,
                icon: Icons.graphic_eq,
                label: 'Audio output',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  onAudio();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _moreTile(
    ColorScheme cs, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: cs.onSurfaceVariant),
      title: Text(label, style: TextStyle(color: cs.onSurface)),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton(
          key: const ValueKey('call-overflow-menu'),
          heroTag: null,
          tooltip: 'More actions',
          backgroundColor: cs.surfaceContainerHighest,
          foregroundColor: cs.onSurface,
          onPressed: () => _openSheet(context),
          child: const Icon(Icons.more_horiz),
        ),
        const SizedBox(height: 6),
        Text(
          'More',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        ),
      ],
    );
  }
}

/// One call control. ALL active states are green fill / black glyph (never
/// the theme primary/purple), danger is error fill, inactive is raised.
class CallControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool danger;
  final VoidCallback? onTap;

  const CallControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton(
          heroTag: null,
          backgroundColor: danger
              ? cs.error
              : active
              ? BuddyColors.green
              : cs.surfaceContainerHighest,
          foregroundColor: danger
              ? cs.onError
              : active
              ? BuddyColors.black
              : cs.onSurface,
          onPressed: onTap,
          child: Icon(icon),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            color: danger ? cs.error : cs.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

/// Picks where call audio comes out.
///
/// Desktop/web expose real output devices (speaker, headset, Bluetooth).
/// Mobile routes through the OS, so the sheet offers the two routes the app
/// can force: speaker or earpiece.
class _AudioOutputSheet extends ConsumerStatefulWidget {
  const _AudioOutputSheet();

  @override
  ConsumerState<_AudioOutputSheet> createState() => _AudioOutputSheetState();
}

class _AudioOutputSheetState extends ConsumerState<_AudioOutputSheet> {
  List<MediaDevice> _outputs = const [];
  bool _loading = true;
  String? _selectedId;
  bool _speaker = AudioManager.instance.isSpeakerOutputPreferred;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final outputs = await ref
        .read(liveKitCallProvider.notifier)
        .audioOutputOptions();
    if (!mounted) return;
    setState(() {
      _outputs = outputs;
      _loading = false;
    });
  }

  Future<void> _chooseDevice(MediaDevice device) async {
    final ok = await ref
        .read(liveKitCallProvider.notifier)
        .setAudioOutput(device);
    if (!mounted) return;
    if (ok) setState(() => _selectedId = device.deviceId);
    Navigator.of(context).pop();
  }

  Future<void> _chooseRoute(bool speaker) async {
    await ref.read(liveKitCallProvider.notifier).setSpeakerOutput(speaker);
    if (!mounted) return;
    setState(() => _speaker = speaker);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.graphic_eq,
                  color: BuddyColors.green,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Audio output',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _routeTile('Speaker', Icons.volume_up, true),
            _routeTile('Earpiece', Icons.phone_in_talk_outlined, false),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (_outputs.isNotEmpty) ...[
              Divider(
                height: 24,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              Text(
                'Devices',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              ..._outputs.map((device) {
                final selected = device.deviceId == _selectedId;
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.headphones,
                    size: 18,
                    color: selected
                        ? BuddyColors.green
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    device.label.isEmpty ? 'Output' : device.label,
                    style: TextStyle(
                      color: selected
                          ? BuddyColors.green
                          : Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                    ),
                  ),
                  trailing: selected
                      ? const Icon(
                          Icons.check,
                          size: 16,
                          color: BuddyColors.green,
                        )
                      : null,
                  onTap: () => _chooseDevice(device),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _routeTile(String label, IconData icon, bool speaker) {
    final selected = _speaker == speaker;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        size: 18,
        color: selected
            ? BuddyColors.green
            : Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: selected
              ? BuddyColors.green
              : Theme.of(context).colorScheme.onSurface,
          fontSize: 13,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check, size: 16, color: BuddyColors.green)
          : null,
      onTap: () => _chooseRoute(speaker),
    );
  }
}
