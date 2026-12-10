import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../../data/repositories/messaging_repository.dart';
import 'messaging_provider.dart';

/// Call lifecycle phases (web parity contract):
/// * [idle] — no call.
/// * [calling] — ringing: outgoing call placed / incoming invite ringing.
/// * [connecting] — accepted, joining the room (remote participant present,
///   transport/media still settling).
/// * [inCall] — connected, media flowing.
/// * [ended] — torn down; resets to [idle] shortly after.
enum LkCallPhase { idle, calling, connecting, inCall, ended }

/// Events that drive [nextLkCallPhase].
enum LkCallEvent {
  /// Local user started (or accepted) joining.
  joinStarted,

  /// A remote participant joined the room (they accepted).
  participantConnected,

  /// LiveKit `RoomConnectedEvent` — our transport is up.
  roomConnected,

  /// First remote track became available (subscribed).
  remoteTrackAvailable,

  /// Room disconnected / call torn down.
  disconnected,

  /// Back to no-call state.
  resetToIdle,
}

/// Deterministic phase reducer for the call lifecycle.
///
/// * `idle --joinStarted--> calling` (outgoing ringing); an *incoming*
///   accept starts at `connecting` instead (handled by the caller).
/// * `calling --participantConnected--> connecting` (they picked up).
/// * `connecting --roomConnected--> inCall` (the deterministic in-call
///   trigger), and `connecting --remoteTrackAvailable--> inCall` for the
///   outgoing flow where `RoomConnected` already fired while nobody was
///   there yet, so it will not fire again when they join.
/// * `roomConnected` while still `calling` with nobody remote present keeps
///   `calling` — joining an empty room is still ringing, not a call.
/// * any active phase `--disconnected--> ended`.
LkCallPhase nextLkCallPhase(
  LkCallPhase current,
  LkCallEvent event, {
  bool hasRemoteParticipant = false,
}) {
  switch (event) {
    case LkCallEvent.joinStarted:
      return (current == LkCallPhase.idle || current == LkCallPhase.ended)
          ? LkCallPhase.calling
          : current;
    case LkCallEvent.participantConnected:
      return current == LkCallPhase.calling ? LkCallPhase.connecting : current;
    case LkCallEvent.roomConnected:
      if (current == LkCallPhase.connecting) return LkCallPhase.inCall;
      if (current == LkCallPhase.calling && hasRemoteParticipant) {
        return LkCallPhase.inCall;
      }
      return current;
    case LkCallEvent.remoteTrackAvailable:
      return current == LkCallPhase.connecting ? LkCallPhase.inCall : current;
    case LkCallEvent.disconnected:
      return (current == LkCallPhase.calling ||
              current == LkCallPhase.connecting ||
              current == LkCallPhase.inCall)
          ? LkCallPhase.ended
          : current;
    case LkCallEvent.resetToIdle:
      return LkCallPhase.idle;
  }
}

/// One participant tile in the call grid.
class CallTile {
  final String identity; // user id
  final String name;
  final bool isLocal;
  final bool isAudioEnabled;
  final bool isVideoEnabled;
  final bool isScreenSharing;

  /// Active video track to render (screen share wins over camera), if any.
  final lk.VideoTrack? videoTrack;

  const CallTile({
    required this.identity,
    required this.name,
    required this.isLocal,
    required this.isAudioEnabled,
    required this.isVideoEnabled,
    required this.isScreenSharing,
    this.videoTrack,
  });
}

/// Text sent or received over the call's data channel (topic `call-events`),
/// mirroring the web client's on-screen-text protocol.
class CallChatEvent {
  final int id;
  final String text;
  final String from;
  final bool isLocal;

  const CallChatEvent({
    required this.id,
    required this.text,
    required this.from,
    required this.isLocal,
  });
}

/// Topic the web client publishes call text/captions under.
const kCallEventsTopic = 'call-events';

class LiveKitCallState {
  final LkCallPhase phase;
  final String callType; // 'audio' | 'video'
  final List<CallTile> tiles;
  final String? cameraError;
  final String? sessionId;
  final String conversationId;
  final List<CallChatEvent> callMessages;

  const LiveKitCallState({
    this.phase = LkCallPhase.idle,
    this.callType = 'audio',
    this.tiles = const [],
    this.cameraError,
    this.sessionId,
    this.conversationId = '',
    this.callMessages = const [],
  });

  LiveKitCallState copyWith({
    LkCallPhase? phase,
    String? callType,
    List<CallTile>? tiles,
    String? cameraError,
    bool clearCameraError = false,
    String? sessionId,
    String? conversationId,
    List<CallChatEvent>? callMessages,
  }) {
    return LiveKitCallState(
      phase: phase ?? this.phase,
      callType: callType ?? this.callType,
      tiles: tiles ?? this.tiles,
      cameraError: clearCameraError ? null : (cameraError ?? this.cameraError),
      sessionId: sessionId ?? this.sessionId,
      conversationId: conversationId ?? this.conversationId,
      callMessages: callMessages ?? this.callMessages,
    );
  }

  bool get isActive =>
      phase == LkCallPhase.calling ||
      phase == LkCallPhase.connecting ||
      phase == LkCallPhase.inCall;
}

/// Multi-party audio/video calls over the self-hosted LiveKit SFU.
///
/// Joining hits the membership-checked session API which returns a
/// short-lived token scoped to the conversation's room. The server ends the
/// session when the last participant leaves.
class LiveKitCallController extends Notifier<LiveKitCallState> {
  lk.Room? _room;
  lk.CancelListenFunc? _cancelEvents;
  int _attempt = 0;
  int _chatId = 0;

  @override
  LiveKitCallState build() {
    ref.onDispose(_teardown);
    return const LiveKitCallState();
  }

  MessagingRepository get _repo => ref.read(messagingRepositoryProvider);

  void _rebuildTiles() {
    final room = _room;
    if (room == null) return;
    final local = room.localParticipant;
    final tiles = <CallTile>[
      if (local != null) _tileFor(local, isLocal: true),
      ...room.remoteParticipants.values.map((p) => _tileFor(p, isLocal: false)),
    ];
    state = state.copyWith(tiles: tiles);
  }

  CallTile _tileFor(lk.Participant? p, {required bool isLocal}) {
    if (p == null) {
      return const CallTile(
        identity: 'local',
        name: 'You',
        isLocal: true,
        isAudioEnabled: false,
        isVideoEnabled: false,
        isScreenSharing: false,
      );
    }
    lk.VideoTrack? video;
    final screenPub = p.getTrackPublicationBySource(
      lk.TrackSource.screenShareVideo,
    );
    if (screenPub?.track is lk.VideoTrack && screenPub?.muted != true) {
      video = screenPub!.track as lk.VideoTrack;
    } else {
      final camPub = p.getTrackPublicationBySource(lk.TrackSource.camera);
      if (camPub?.track is lk.VideoTrack && camPub?.muted != true) {
        video = camPub!.track as lk.VideoTrack;
      }
    }
    return CallTile(
      identity: p.identity,
      name: p.name.isNotEmpty ? p.name : p.identity,
      isLocal: isLocal,
      isAudioEnabled: p.isMicrophoneEnabled(),
      isVideoEnabled: p.isCameraEnabled(),
      isScreenSharing: p.isScreenShareEnabled(),
      videoTrack: video,
    );
  }

  void _applyCallEvent(LkCallEvent event, {bool hasRemoteParticipant = false}) {
    final next = nextLkCallPhase(
      state.phase,
      event,
      hasRemoteParticipant: hasRemoteParticipant,
    );
    if (next != state.phase) state = state.copyWith(phase: next);
  }

  /// Start or join this conversation's call. Returns true when the room
  /// transport connected and local media published (the phase machine may
  /// still be `calling` — an outgoing call with nobody in the room yet).
  ///
  /// [isIncoming] marks an accepted incoming invite: it enters at
  /// `connecting` (accepted, joining the room) rather than the outgoing
  /// `calling` (ringing) phase. Existing callers keep the default.
  Future<bool> join(
    String conversationId,
    String callType, {
    bool isIncoming = false,
  }) async {
    if (state.isActive) return false;
    final attempt = ++_attempt;
    state = state.copyWith(
      phase: isIncoming ? LkCallPhase.connecting : LkCallPhase.calling,
      callType: callType,
      conversationId: conversationId,
      clearCameraError: true,
    );

    Map<String, dynamic> creds;
    try {
      final res = await _repo.startOrJoinCallSession(conversationId, {
        'call_type': callType,
      });
      dynamic payload = res;
      if (payload is Map && payload['data'] is Map) payload = payload['data'];
      if (payload is Map && payload['data'] is Map) payload = payload['data'];
      if (payload is! Map) {
        throw const FormatException('Invalid call session response');
      }
      creds = Map<String, dynamic>.from(payload);
    } catch (_) {
      _resetToIdle();
      return false;
    }
    if (attempt != _attempt) return false;

    final livekit = creds['livekit'] is Map
        ? Map<String, dynamic>.from(creds['livekit'] as Map)
        : const <String, dynamic>{};
    final url = livekit['url']?.toString() ?? '';
    final token = livekit['token']?.toString() ?? '';
    if (url.isEmpty || token.isEmpty) {
      _resetToIdle();
      return false;
    }
    state = state.copyWith(
      sessionId: creds['session_id'] as String?,
      callMessages: const [],
    );

    final room = lk.Room(
      roomOptions: const lk.RoomOptions(
        adaptiveStream:
            true, // don't blast video when the remote tile is backgrounded
        dynacast:
            true, // pause un-consumed simulcast layers — meaningfully less upstream CPU + data
      ),
    );
    _room = room;
    _cancelEvents = room.events.listen((event) {
      if (attempt != _attempt) return;
      if (event is lk.RoomConnectedEvent) {
        // Deterministic in-call trigger when we were already `connecting`
        // (remote accepted / already in the room). While still `calling`
        // with an empty room this stays ringing.
        _applyCallEvent(
          LkCallEvent.roomConnected,
          hasRemoteParticipant: room.remoteParticipants.isNotEmpty,
        );
        _rebuildTiles();
      } else if (event is lk.ParticipantConnectedEvent) {
        _applyCallEvent(LkCallEvent.participantConnected);
        _rebuildTiles();
      } else if (event is lk.TrackSubscribedEvent) {
        // Remote media flowing after they joined (outgoing flow: the
        // RoomConnected event already passed while the room was empty).
        _applyCallEvent(LkCallEvent.remoteTrackAvailable);
        _rebuildTiles();
      } else if (event is lk.ParticipantDisconnectedEvent ||
          event is lk.TrackUnsubscribedEvent ||
          event is lk.TrackMutedEvent ||
          event is lk.TrackUnmutedEvent ||
          event is lk.LocalTrackPublishedEvent ||
          event is lk.LocalTrackUnpublishedEvent ||
          event is lk.TrackPublishedEvent ||
          event is lk.TrackUnpublishedEvent) {
        _rebuildTiles();
      } else if (event is lk.DataReceivedEvent) {
        if (attempt == _attempt) _onDataEvent(event);
      } else if (event is lk.RoomDisconnectedEvent) {
        if (attempt == _attempt) {
          _markEnded();
        }
      }
    });

    try {
      await room.connect(url, token);
    } catch (_) {
      await _teardown();
      _resetToIdle();
      return false;
    }
    if (attempt != _attempt) {
      try {
        await room.disconnect();
      } catch (_) {}
      return false;
    }

    // Publish local media; video calls degrade to audio-only gracefully.
    final lp = room.localParticipant;
    if (lp != null) {
      try {
        if (callType == 'video') {
          await lp.setCameraEnabled(true);
          await lp.setMicrophoneEnabled(true);
        } else {
          await lp.setMicrophoneEnabled(true);
        }
      } catch (_) {
        try {
          await lp.setMicrophoneEnabled(true);
          state = state.copyWith(cameraError: 'Camera unavailable');
        } catch (_) {
          state = state.copyWith(
            cameraError: 'Microphone unavailable — joined listen-only',
          );
        }
      }
    }

    _rebuildTiles();
    // Phase is owned by the room-event reducer now: `RoomConnectedEvent`
    // (already applied above if it fired during connect) moves
    // `connecting -> inCall`; an outgoing call into an empty room stays
    // `calling` until the remote participant connects. If we joined a room
    // that already had people (rejoin/group), their participant/track
    // events fired during connect and the reducer has already run — but
    // guard the case where connect returned without re-emitting them.
    if (state.phase == LkCallPhase.connecting &&
        room.remoteParticipants.isNotEmpty) {
      _applyCallEvent(LkCallEvent.roomConnected, hasRemoteParticipant: true);
    }
    return true;
  }

  void _onDataEvent(lk.DataReceivedEvent event) {
    try {
      final raw = utf8.decode(event.data);
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return;
      final kind = map['kind'];
      final text = map['text'];
      if (kind != 'text' && kind != 'caption') return;
      if (text is! String || text.trim().isEmpty) return;
      state = state.copyWith(
        callMessages: [
          ...state.callMessages,
          CallChatEvent(
            id: _chatId++,
            text: text.length > 300 ? text.substring(0, 300) : text,
            from: (map['from'] as String?)?.trim().isNotEmpty == true
                ? map['from'] as String
                : 'Someone',
            isLocal: false,
          ),
        ],
      );
    } catch (_) {
      /* not a call-chat payload */
    }
  }

  /// Send a short text line to everyone in the call. Returns false when the
  /// payload could not be published.
  Future<bool> sendCallText(String text, {required String fromName}) async {
    final room = _room;
    final trimmed = text.trim();
    if (room == null || trimmed.isEmpty) return false;
    final payload = utf8.encode(
      jsonEncode({
        'kind': 'text',
        'text': trimmed,
        'from': fromName,
        'final': true,
        'at': DateTime.now().millisecondsSinceEpoch,
      }),
    );
    try {
      await room.localParticipant?.publishData(
        payload,
        reliable: true,
        topic: kCallEventsTopic,
      );
    } catch (_) {
      return false;
    }
    state = state.copyWith(
      callMessages: [
        ...state.callMessages,
        CallChatEvent(
          id: _chatId++,
          text: trimmed,
          from: fromName,
          isLocal: true,
        ),
      ],
    );
    return true;
  }

  void clearCallMessages() => state = state.copyWith(callMessages: const []);

  Future<void> leave() async {
    final convoId = state.conversationId;
    await _teardown();
    _markEnded();
    if (convoId.isNotEmpty) {
      try {
        await _repo.leaveCallSession(convoId);
      } catch (_) {}
    }
    ref.read(callProvider.notifier).endCall();
  }

  Future<void> toggleMute() async {
    final lp = _room?.localParticipant;
    if (lp == null) return;
    try {
      await lp.setMicrophoneEnabled(!lp.isMicrophoneEnabled());
    } catch (_) {}
    _rebuildTiles();
  }

  Future<void> toggleCamera() async {
    final lp = _room?.localParticipant;
    if (lp == null) return;
    try {
      await lp.setCameraEnabled(!lp.isCameraEnabled());
    } catch (_) {}
    _rebuildTiles();
  }

  Future<void> toggleScreenShare() async {
    final lp = _room?.localParticipant;
    if (lp == null) return;
    try {
      await lp.setScreenShareEnabled(!lp.isScreenShareEnabled());
    } catch (_) {}
    _rebuildTiles();
  }

  void _resetToIdle() {
    state = LiveKitCallState(
      callType: state.callType,
      conversationId: state.conversationId,
    );
  }

  void _markEnded() {
    state = state.copyWith(
      phase: nextLkCallPhase(state.phase, LkCallEvent.disconnected),
    );
    Timer(const Duration(milliseconds: 1500), () {
      if (state.phase == LkCallPhase.ended && _room == null) _resetToIdle();
    });
  }

  Future<void> _teardown() async {
    _attempt++;
    try {
      _cancelEvents?.call();
    } catch (_) {}
    _cancelEvents = null;
    try {
      await _room?.disconnect();
    } catch (_) {}
    _room = null;
  }

  /// Force the camera on/off — used by the accepted voice→video switch.
  /// [toggleCamera] flips whatever the current state is; this sets it.
  Future<void> setCamera(bool enabled) async {
    final lp = _room?.localParticipant;
    if (lp == null) return;
    try {
      await lp.setCameraEnabled(enabled);
    } catch (_) {}
    _rebuildTiles();
  }

  /// Flip between the front and rear camera, or cycle webcams on a desktop
  /// with more than one video input.
  Future<void> switchCamera() async {
    final room = _room;
    if (room == null) return;
    try {
      final pub = room.localParticipant?.videoTrackPublications.firstOrNull;
      final track = pub?.track;
      if (track is lk.LocalVideoTrack) {
        final options = track.currentOptions;
        final position = options is lk.CameraCaptureOptions
            ? options.cameraPosition
            : lk.CameraPosition.front;
        await track.setCameraPosition(position.switched());
      } else {
        final devices = await lk.Hardware.instance.videoInputs();
        if (devices.length < 2) return;
        final current = room.selectedVideoInputDeviceId;
        final index = devices.indexWhere((d) => d.deviceId == current);
        await room.setVideoInputDevice(devices[(index + 1) % devices.length]);
      }
    } catch (_) {
      // Device refused the flip — keep the current camera.
    }
    _rebuildTiles();
  }

  /// Audio outputs the OS/browser exposes (speaker, earpiece, headset…).
  Future<List<lk.MediaDevice>> audioOutputOptions() async {
    try {
      return await lk.Hardware.instance.audioOutputs();
    } catch (_) {
      return const [];
    }
  }

  /// Route call audio to the chosen output device.
  Future<bool> setAudioOutput(lk.MediaDevice device) async {
    final room = _room;
    if (room == null) return false;
    try {
      await room.setAudioOutputDevice(device);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Speaker on/off for devices where the output list is not enumerable
  /// (iOS/Android route audio through the OS, not a picker list).
  Future<void> setSpeakerOutput(bool speaker) async {
    try {
      await lk.AudioManager.instance.setSpeakerOutputPreferred(
        speaker,
        force: speaker,
      );
    } catch (_) {}
  }
}

final liveKitCallProvider =
    NotifierProvider<LiveKitCallController, LiveKitCallState>(
      LiveKitCallController.new,
    );
