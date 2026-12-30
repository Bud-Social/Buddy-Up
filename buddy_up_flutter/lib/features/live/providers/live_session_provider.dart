import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../../core/api/envelope.dart';
import '../../../data/models/live.dart';
import '../services/live_socket.dart';
import 'live_provider.dart';

/// One participant's renderable snapshot inside a live session — the tile
/// the PiP card and the full room both draw from.
class LiveTileSnapshot {
  final String identity;
  final String name;
  final bool isLocal;
  final bool isAudioEnabled;
  final bool isVideoEnabled;

  /// True when the video on this tile is a screen share rather than a
  /// camera; the stage gives a sharing tile the first (main) slot.
  final bool isScreenSharing;

  /// Live microphone level (0..1) from LiveKit's active-speaker analysis;
  /// the stage draws the speaking ring above 0.05.
  final double audioLevel;

  final lk.VideoTrack? videoTrack;

  const LiveTileSnapshot({
    required this.identity,
    required this.name,
    required this.isLocal,
    required this.isAudioEnabled,
    required this.isVideoEnabled,
    this.isScreenSharing = false,
    this.audioLevel = 0,
    this.videoTrack,
  });
}

/// The participants that belong on the live stage: anyone sending media
/// (camera or microphone), plus the ids the room already treats as on
/// stage (host and co-hosts) so a muted speaker still keeps their tile.
///
/// Every audience member joins the LiveKit room receive-only
/// (`canPublish: false`), so without this filter the raw tile list would
/// grid up the whole audience instead of the people actually on stage.
List<LiveTileSnapshot> stageTiles(
  List<LiveTileSnapshot> tiles, {
  Set<String> stageIds = const {},
}) => tiles.where((t) {
  // Media either present or switched on (a track can lag a beat behind
  // the toggle; don't drop someone off stage over it).
  if (t.videoTrack != null || t.isVideoEnabled || t.isAudioEnabled) {
    return true;
  }
  return stageIds.contains(t.identity);
}).toList();

/// Builds tile snapshots from a LiveKit room's participants (screen share
/// wins over camera, muted tracks render as avatar fallback downstream).
List<LiveTileSnapshot> buildLiveTiles(lk.Room? room) {
  if (room == null) return const [];
  final local = room.localParticipant;
  return [
    if (local != null) _tileFor(local, isLocal: true),
    ...room.remoteParticipants.values.map((p) => _tileFor(p, isLocal: false)),
  ];
}

LiveTileSnapshot _tileFor(lk.Participant p, {required bool isLocal}) {
  lk.VideoTrack? video;
  var isScreenSharing = false;
  final screenPub = p.getTrackPublicationBySource(
    lk.TrackSource.screenShareVideo,
  );
  if (screenPub?.track is lk.VideoTrack && screenPub?.muted != true) {
    video = screenPub!.track as lk.VideoTrack;
    isScreenSharing = true;
  } else {
    final camPub = p.getTrackPublicationBySource(lk.TrackSource.camera);
    if (camPub?.track is lk.VideoTrack && camPub?.muted != true) {
      video = camPub!.track as lk.VideoTrack;
    }
  }
  return LiveTileSnapshot(
    identity: p.identity,
    name: p.name.isNotEmpty ? p.name : p.identity,
    isLocal: isLocal,
    isAudioEnabled: p.isMicrophoneEnabled(),
    isVideoEnabled: p.isCameraEnabled(),
    isScreenSharing: isScreenSharing,
    audioLevel: p.audioLevel,
    videoTrack: video,
  );
}

/// Everything the live room and the PiP overlay need about the in-flight
/// session, living above any single route so minimizing the room never
/// tears the call down.
class LiveSessionState {
  final lk.Room? room;
  final String? liveId;
  final bool isHost;
  final String title;
  final String hostName;
  final String hostUserId;
  final String hostAvatarUrl;
  final String recordingStatus;
  final int viewerCount;
  final String? lastChatMessage;
  final int chatUnreadCount;
  final bool isMuted;
  final bool roomScreenAttached;
  final List<LiveTileSnapshot> tiles;

  const LiveSessionState({
    this.room,
    this.liveId,
    this.isHost = false,
    this.title = '',
    this.hostName = '',
    this.hostUserId = '',
    this.hostAvatarUrl = '',
    this.recordingStatus = '',
    this.viewerCount = 0,
    this.lastChatMessage,
    this.chatUnreadCount = 0,
    this.isMuted = false,
    this.roomScreenAttached = false,
    this.tiles = const [],
  });

  bool get hasSession => room != null && liveId != null && liveId!.isNotEmpty;

  /// The track PiP should render: a remote (host/co-host) video first,
  /// then our own camera — null means avatar fallback.
  lk.VideoTrack? get primaryVideoTrack {
    for (final tile in tiles) {
      if (!tile.isLocal && tile.videoTrack != null) return tile.videoTrack;
    }
    for (final tile in tiles) {
      if (tile.videoTrack != null) return tile.videoTrack;
    }
    return null;
  }

  LiveSessionState copyWith({
    lk.Room? room,
    String? liveId,
    bool? isHost,
    String? title,
    String? hostName,
    String? hostUserId,
    String? hostAvatarUrl,
    String? recordingStatus,
    int? viewerCount,
    String? lastChatMessage,
    int? chatUnreadCount,
    bool? isMuted,
    bool? roomScreenAttached,
    List<LiveTileSnapshot>? tiles,
    bool clearRoom = false,
  }) {
    return LiveSessionState(
      room: clearRoom ? null : (room ?? this.room),
      liveId: clearRoom ? null : (liveId ?? this.liveId),
      isHost: clearRoom ? false : (isHost ?? this.isHost),
      title: clearRoom ? '' : (title ?? this.title),
      hostName: clearRoom ? '' : (hostName ?? this.hostName),
      hostUserId: clearRoom ? '' : (hostUserId ?? this.hostUserId),
      hostAvatarUrl: clearRoom ? '' : (hostAvatarUrl ?? this.hostAvatarUrl),
      recordingStatus: clearRoom
          ? ''
          : (recordingStatus ?? this.recordingStatus),
      viewerCount: clearRoom ? 0 : (viewerCount ?? this.viewerCount),
      lastChatMessage: clearRoom
          ? null
          : (lastChatMessage ?? this.lastChatMessage),
      chatUnreadCount: clearRoom
          ? 0
          : (chatUnreadCount ?? this.chatUnreadCount),
      isMuted: clearRoom ? false : (isMuted ?? this.isMuted),
      roomScreenAttached: clearRoom
          ? false
          : (roomScreenAttached ?? this.roomScreenAttached),
      tiles: clearRoom ? const [] : (tiles ?? this.tiles),
    );
  }
}

/// Owns the LiveKit [lk.Room] for the current live.
///
/// The room screen registers its room here on join and *detaches* (never
/// disconnects) on dispose, so popping back to PiP or expanding again
/// reattaches to the same room without re-joining. Only an explicit
/// end/leave — or this provider being disposed — disconnects.
class LiveSessionController extends Notifier<LiveSessionState> {
  // Own mirror of the room: `state` must not be read inside onDispose.
  lk.Room? _room;
  lk.CancelListenFunc? _roomSub;
  ProviderSubscription<LiveSocketState>? _socketSub;
  int _seenChatCount = 0;

  @override
  LiveSessionState build() {
    ref.onDispose(() {
      _teardownListeners();
      final room = _room;
      _room = null;
      if (room != null) {
        room.disconnect().ignore();
        room.dispose();
      }
    });
    return const LiveSessionState();
  }

  /// Registers (or re-registers) the room for [liveId]. Idempotent for the
  /// same room: expanding from PiP calls this again and simply refreshes
  /// the metadata + screen-attached flag instead of reconnecting.
  void registerRoom({
    required lk.Room room,
    required String liveId,
    bool? isHost,
    String? title,
    String? hostName,
    String? hostUserId,
    String? hostAvatarUrl,
    String? recordingStatus,
    int? viewerCount,
  }) {
    _room = room;
    final sameSession = state.liveId == liveId && identical(state.room, room);
    if (!sameSession && state.room != null && !identical(state.room, room)) {
      // A different live took over: drop the stale room listener (the old
      // room belongs to a finished screen) but leave disconnects to the
      // explicit end path of that session.
      _teardownListeners();
    }
    state = state.copyWith(
      room: room,
      liveId: liveId,
      isHost: isHost ?? state.isHost,
      title: title ?? state.title,
      hostName: hostName ?? state.hostName,
      hostUserId: hostUserId ?? state.hostUserId,
      hostAvatarUrl: hostAvatarUrl ?? state.hostAvatarUrl,
      recordingStatus: recordingStatus ?? state.recordingStatus,
      viewerCount: viewerCount ?? state.viewerCount,
      roomScreenAttached: true,
      chatUnreadCount: 0,
      tiles: buildLiveTiles(room),
      isMuted: room.localParticipant?.isMicrophoneEnabled() == false,
    );
    if (!sameSession) {
      _attachRoomEvents(room);
      _attachSocket(liveId);
    }
    _seenChatCount = ref.read(liveSocketProvider(liveId)).chatMessages.length;
    _rebuildTiles();
  }

  /// The room screen went away (minimized to PiP, or popped). The session
  /// keeps running: only the "screen attached" flag flips so chat starts
  /// counting as unread again.
  void detachScreen() {
    if (!state.hasSession) return;
    state = state.copyWith(roomScreenAttached: false);
  }

  /// Refreshes display metadata (called by the room screen as detail /
  /// socket data moves). Nulls and empty strings keep the previous value
  /// except for [viewerCount] / [recordingStatus] when provided.
  void updateMeta({
    String? title,
    String? hostName,
    String? hostAvatarUrl,
    String? recordingStatus,
    int? viewerCount,
  }) {
    if (!state.hasSession) return;
    state = state.copyWith(
      title: (title != null && title.isNotEmpty) ? title : null,
      hostName: (hostName != null && hostName.isNotEmpty) ? hostName : null,
      hostAvatarUrl: hostAvatarUrl,
      recordingStatus: recordingStatus,
      viewerCount: viewerCount,
    );
  }

  void markChatRead() {
    if (state.chatUnreadCount != 0) {
      state = state.copyWith(chatUnreadCount: 0);
    }
  }

  /// Toggles the local microphone (host/co-host publish). No-op for pure
  /// viewers with no local media.
  Future<void> toggleMute() async {
    final local = state.room?.localParticipant;
    if (local == null) return;
    final next = !(local.isMicrophoneEnabled());
    try {
      await local.setMicrophoneEnabled(next);
    } catch (_) {
      return;
    }
    state = state.copyWith(isMuted: !next, tiles: buildLiveTiles(state.room));
  }

  Future<void> toggleCamera() async {
    final room = state.room;
    final local = room?.localParticipant;
    if (local == null) return;
    final next = !local.isCameraEnabled();
    try {
      await local.setCameraEnabled(next);
    } catch (_) {
      return;
    }
    state = state.copyWith(tiles: buildLiveTiles(room));
  }

  /// Explicit end/leave: disconnects the room and clears the session.
  /// This is the ONLY path (besides provider disposal) that disconnects.
  Future<void> endSession() async {
    final room = _room ?? state.room;
    _room = null;
    _teardownListeners();
    state = const LiveSessionState();
    if (room != null) {
      try {
        await room.disconnect();
      } catch (_) {
        // Already gone — local cleanup still counts as ended.
      }
      room.dispose();
    }
  }

  /// Fetches FRESH join credentials for [liveId] before any (re)connect —
  /// LiveKit tokens are short-lived, so a rejoin after PiP/minimize must
  /// never reuse the credentials captured when the screen first opened.
  ///
  /// Returns null when a live session for this id already has a room
  /// (callers reattach to it instead of connecting a second time). Throws
  /// the repository error when neither join nor credentials succeeds, so
  /// callers can map it with `apiErrorMessage`.
  Future<LiveRoomData?> rejoin(String liveId) async {
    if (state.hasSession && state.liveId == liveId && state.room != null) {
      return null;
    }
    final repo = ref.read(liveRepositoryProvider);
    try {
      final raw = await repo.joinLive(liveId);
      final map = dataMap(raw);
      if (map == null) throw const FormatException('Join payload missing');
      return LiveRoomData.fromJson(map);
    } catch (joinError) {
      // Join can 403/409 on stale admission while credentials still work
      // for an admitted host/co-host — fall back to the credentials GET.
      final raw = await repo.getCredentials(liveId);
      final map = dataMap(raw);
      if (map == null) rethrow;
      return LiveRoomData.fromJson(map);
    }
  }

  void _attachRoomEvents(lk.Room room) {
    _roomSub?.call();
    _roomSub = room.events.listen((event) {
      if (event is lk.RoomConnectedEvent ||
          event is lk.ParticipantConnectedEvent ||
          event is lk.ParticipantDisconnectedEvent ||
          event is lk.TrackSubscribedEvent ||
          event is lk.TrackUnsubscribedEvent ||
          event is lk.TrackPublishedEvent ||
          event is lk.TrackUnpublishedEvent ||
          event is lk.TrackMutedEvent ||
          event is lk.TrackUnmutedEvent ||
          event is lk.LocalTrackPublishedEvent ||
          event is lk.LocalTrackUnpublishedEvent ||
          // Speech levels move on their own; without this the speaking
          // ring on the stage would never light up.
          event is lk.ActiveSpeakersChangedEvent) {
        _rebuildTiles();
      }
    });
  }

  void _attachSocket(String liveId) {
    _socketSub?.close();
    _socketSub = ref.listen<LiveSocketState>(liveSocketProvider(liveId), (
      _,
      next,
    ) {
      final count = next.chatMessages.length;
      final grew = count > _seenChatCount;
      final newLines = grew ? count - _seenChatCount : 0;
      _seenChatCount = count;
      final last = next.chatMessages.isEmpty ? null : next.chatMessages.last;
      state = state.copyWith(
        viewerCount: next.viewerCount > 0
            ? next.viewerCount
            : state.viewerCount,
        lastChatMessage: last?.message,
        chatUnreadCount: state.roomScreenAttached
            ? 0
            : state.chatUnreadCount + newLines,
      );
    });
  }

  void _rebuildTiles() {
    final room = state.room;
    if (room == null) return;
    state = state.copyWith(tiles: buildLiveTiles(room));
  }

  void _teardownListeners() {
    _roomSub?.call();
    _roomSub = null;
    _socketSub?.close();
    _socketSub = null;
  }
}

final liveSessionProvider =
    NotifierProvider<LiveSessionController, LiveSessionState>(
      LiveSessionController.new,
    );
