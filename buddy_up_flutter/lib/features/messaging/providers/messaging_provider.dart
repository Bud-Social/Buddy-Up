import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_error.dart';
import '../../../data/repositories/messaging_repository.dart';
import '../../../data/models/messaging.dart';
import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/chat/chat_socket.dart';
import '../services/user_channel_socket.dart';
import '../utils/message_identity.dart' show normalizeUserId, isMineSenderId;
import 'livekit_call_provider.dart';
import '../e2e_service.dart';

final messagingRepositoryProvider = Provider<MessagingRepository>((ref) {
  final dio = ref.watch(apiClientProvider4).dio;
  return MessagingRepository(dio);
});

final e2eServiceProvider = Provider<E2EService>((ref) {
  return E2EService(dio: ref.watch(apiClientProvider4).dio);
});

final apiClientProvider4 = Provider<ApiClient>((_) => ApiClient());

List<Conversation> _parseConvList(dynamic data) => (data as List)
    .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
    .toList();
List<Message> _parseMsgList(dynamic data) => (data as List)
    .map((e) => Message.fromJson(e as Map<String, dynamic>))
    .toList();

class ConversationsState {
  final List<Conversation> conversations;
  final bool isLoading;
  final String? error;

  /// When set, [conversations] is narrowed to buddy-discovery threads only.
  /// The full list screen leaves it null and shows everything.
  final ConversationFilter? filter;

  /// Inbox kind sent to the server: `main` (default), `buddy`, or
  /// `communities`. Kept so promotion/refresh re-read the same inbox.
  final String kind;

  const ConversationsState({
    this.conversations = const [],
    this.isLoading = false,
    this.error,
    this.filter,
    this.kind = 'main',
  });

  ConversationsState copyWith({
    List<Conversation>? conversations,
    bool? isLoading,
    String? error,
    ConversationFilter? filter,
    bool clearFilter = false,
    String? kind,
  }) {
    return ConversationsState(
      conversations: conversations ?? this.conversations,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      filter: clearFilter ? null : (filter ?? this.filter),
      kind: kind ?? this.kind,
    );
  }
}

/// Narrows a conversation list without asking the server for a second copy —
/// the filter runs over the same `/messaging/conversations/` payload the main
/// Messages tab already owns, so the two screens can never disagree.
enum ConversationFilter {
  /// Threads that came out of Find a Buddy: `origin == 'discovery'`, or any
  /// DM already promoted into a buddy relationship. Once accepted the backend
  /// rewrites origin to 'buddy', so a promoted thread stays in the list rather
  /// than vanishing the moment it succeeds.
  discovery;

  bool matches(Conversation convo) {
    if (convo.isGroup || convo.isCommunity) return false;
    return convo.origin == 'discovery' || convo.origin == 'buddy';
  }
}

class ConversationsNotifier extends Notifier<ConversationsState> {
  @override
  ConversationsState build() => const ConversationsState();

  MessagingRepository get _repository => ref.read(messagingRepositoryProvider);

  /// [filter] narrows the list; omitting it keeps whatever filter is already
  /// active (a promotion re-reads through the same filter). Pass
  /// [clearFilter] from the unfiltered Messages tab.
  ///
  /// [kind] selects the server-side inbox (`main` | `buddy`). When a
  /// `discovery` filter is requested we also ask the server for the buddy
  /// inbox so the list is never built from the wrong (main) payload.
  Future<void> load({
    ConversationFilter? filter,
    bool clearFilter = false,
    bool archived = false,
    String? kind,
  }) async {
    final hasData = state.conversations.isNotEmpty;
    final effectiveKind = kind ??
        ((filter ?? (clearFilter ? null : state.filter)) ==
                ConversationFilter.discovery
            ? 'buddy'
            : (clearFilter ? 'main' : state.kind));
    state = state.copyWith(
      isLoading: !hasData,
      error: null,
      filter: filter,
      clearFilter: clearFilter,
      kind: effectiveKind,
    );
    try {
      final raw = await _repository.getConversations(
        kind: effectiveKind,
        archived: archived ? 'true' : null,
      );
      final all = _parseConvList(raw['data']);
      state = state.copyWith(
        conversations: _apply(state.filter, all),
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: hasData
            ? state.error
            : apiErrorMessage(e, fallback: 'Could not load conversations.'),
      );
    }
  }

  static List<Conversation> _apply(
    ConversationFilter? filter,
    List<Conversation> all,
  ) {
    final filtered = filter == null ? all : all.where(filter.matches).toList();
    final seen = <String>{};
    return [
      for (final c in filtered)
        if (seen.add(c.id)) c,
    ];
  }

  /// Insert or replace [updated] by id.
  ///
  /// Upsert, not replace: callers use this for a conversation they have just
  /// created or fetched on its own, which is not in the list yet. A promotion
  /// also rewrites `origin`, so the row can enter or leave a filtered list —
  /// [filter] decides, not the update.
  void updateConversation(Conversation updated) {
    final existing = state.conversations
        .where((c) => c.id == updated.id)
        .toList();
    final next = [
      for (final c in state.conversations)
        if (c.id != updated.id) c,
      updated,
    ];
    if (existing.isEmpty && (state.filter?.matches(updated) == false)) {
      // Never let a filtered list grow a row the filter rejects.
      return;
    }
    state = state.copyWith(conversations: _apply(state.filter, next));
  }

  /// Ask the other side to make this thread a buddy relationship. Returns a
  /// message to show on failure, or null on success — the server's own
  /// wording wins ("You are already buddies.") over ours.
  Future<String?> promoteConversation(String conversationId) async {
    try {
      await _repository.promoteConversation(conversationId);
      await load();
      return null;
    } catch (e) {
      return _promotionError(e, 'Could not send the buddy request.');
    }
  }

  /// Accept or decline a pending promotion. Only the invited participant may
  /// respond; on accept both become confirmed buddies.
  Future<String?> respondToPromotion(
    String promotionId, {
    required bool accept,
  }) async {
    try {
      await _repository.respondToPromotion(promotionId, {'accept': accept});
      await load();
      return null;
    } catch (e) {
      return _promotionError(
        e,
        accept ? 'Could not accept.' : 'Could not decline.',
      );
    }
  }

  static String _promotionError(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        final direct = data['message'] ?? data['detail'];
        if (direct is String && direct.isNotEmpty) return direct;
      }
      if (e.response?.statusCode == 409) return 'You are already buddies.';
    }
    return fallback;
  }

  void decrementUnread(String convId) {
    state = state.copyWith(
      conversations: state.conversations.map((c) {
        if (c.id == convId && c.unreadCount > 0) {
          return c.copyWith(unreadCount: 0);
        }
        return c;
      }).toList(),
    );
  }
}

final conversationsProvider =
    NotifierProvider<ConversationsNotifier, ConversationsState>(
      ConversationsNotifier.new,
    );

/// Metadata keys marking a locally-inserted (optimistic) message that is
/// still uploading / failed to upload. Kept in `Message.metadata` so no
/// wire-model change is needed; the server never sends these keys.
const String kPendingUploadKey = 'pending_upload';

/// True while a bubble's send is queued in the offline outbox (REST replay
/// pending). Rendered as a clock: the message exists only on this device
/// until the connection returns.
const String kQueuedOfflineKey = 'queued_offline';

/// The temp id of our own optimistic bubble, echoed in message metadata so
/// a refetch can match the server copy to the bubble it replaces.
const String kClientTempIdKey = 'client_temp_id';
const String kUploadFailedKey = 'upload_failed';
const String kLocalPathKey = 'local_path';

/// Optimistic-upload progress (0..1) for a pending voice/media bubble,
/// fed by dio `onSendProgress` and throttled to whole percents by
/// [MessagesNotifier.setUploadProgress]. Absent = no progress reported yet.
const String kUploadProgressKey = 'upload_progress';

class MessagesState {
  final List<Message> messages;
  final bool isLoading;
  final bool isLoadingMore;
  final String? beforeCursor;
  final bool hasMore;
  final String? error;
  final bool isTyping;
  final String? typingUserName;
  final String? typingAvatarUrl;
  final String? replyToId;
  final Message? replyToMessage;

  const MessagesState({
    this.messages = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.beforeCursor,
    this.hasMore = true,
    this.error,
    this.isTyping = false,
    this.typingUserName,
    this.typingAvatarUrl,
    this.replyToId,
    this.replyToMessage,
  });

  MessagesState copyWith({
    List<Message>? messages,
    bool? isLoading,
    bool? isLoadingMore,
    String? beforeCursor,
    bool? hasMore,
    String? error,
    bool? isTyping,
    String? typingUserName,
    String? typingAvatarUrl,
    bool clearTypingAvatar = false,
    String? replyToId,
    Message? replyToMessage,
  }) {
    return MessagesState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      beforeCursor: beforeCursor ?? this.beforeCursor,
      hasMore: hasMore ?? this.hasMore,
      error: error ?? this.error,
      isTyping: isTyping ?? this.isTyping,
      typingUserName: typingUserName ?? this.typingUserName,
      typingAvatarUrl: clearTypingAvatar
          ? null
          : (typingAvatarUrl ?? this.typingAvatarUrl),
      replyToId: replyToId ?? this.replyToId,
      replyToMessage: replyToMessage ?? this.replyToMessage,
    );
  }
}

/// Find the server copy of an optimistic (temp) bubble among freshly
/// fetched REST messages: same type + sender, preferably the same
/// `duration_ms` metadata, never an id the UI already shows and never
/// another still-pending temp. Returns the newest acceptable candidate.
Message? findServerAckForTemp(
  Message temp,
  List<Message> candidates,
  Set<String> knownIds,
) {
  final tempSender = normalizeUserId(temp.senderId);
  if (tempSender.isEmpty) return null;
  final tempDuration = temp.metadata['duration_ms'];
  final tempCreated = DateTime.tryParse(temp.createdAt);
  Message? best;
  DateTime? bestCreated;
  for (final c in candidates) {
    if (c.id == temp.id || knownIds.contains(c.id)) continue;
    if (c.metadata[kPendingUploadKey] == true) continue;
    if (c.messageType != temp.messageType) continue;
    if (normalizeUserId(c.senderId) != tempSender) continue;
    final created = DateTime.tryParse(c.createdAt);
    final durationMatch =
        tempDuration is num &&
        c.metadata['duration_ms'] is num &&
        (c.metadata['duration_ms'] as num) == tempDuration;
    if (!durationMatch) {
      // Without a metadata match, only accept messages at/after the temp
      // (with a small clock-skew allowance) so older history can't ack it.
      if (tempCreated != null &&
          created != null &&
          created.isBefore(tempCreated.subtract(const Duration(seconds: 10)))) {
        continue;
      }
      if (tempCreated != null && created == null) continue;
    }
    if (best == null ||
        (created != null &&
            (bestCreated == null || created.isAfter(bestCreated)))) {
      best = c;
      bestCreated = created;
    }
  }
  return best;
}

class MessagesNotifier extends Notifier<MessagesState> {
  final String conversationId;

  MessagesNotifier(this.conversationId);

  /// Pending optimistic-send ack watchdogs (temp id → timer). If the
  /// socket echo never arrives, the watchdog reconciles via REST instead
  /// of leaving the bubble spinning forever.
  final Map<String, Timer> _ackWatchdogs = {};

  @override
  MessagesState build() {
    ref.onDispose(() {
      for (final timer in _ackWatchdogs.values) {
        timer.cancel();
      }
      _ackWatchdogs.clear();
    });
    return const MessagesState();
  }

  /// Arm the ack watchdog for an optimistic bubble whose upload + socket
  /// send succeeded. On timeout: fetch the thread head over REST and swap
  /// in the server copy if it landed; otherwise mark the bubble failed so
  /// the user can retry (no silent forever-spinner).
  void watchOptimisticAck(
    String tempId, {
    Duration timeout = const Duration(seconds: 25),
  }) {
    _ackWatchdogs[tempId]?.cancel();
    _ackWatchdogs[tempId] = Timer(timeout, () => _reconcileOptimistic(tempId));
  }

  Future<void> _reconcileOptimistic(String tempId) async {
    _ackWatchdogs.remove(tempId);
    final idx = state.messages.indexWhere((m) => m.id == tempId);
    if (idx < 0) return;
    final temp = state.messages[idx];
    try {
      final raw = await _repository.getMessages(conversationId);
      final serverMsgs = _parseMsgList(raw['data']);
      final known = state.messages.map((m) => m.id).toSet();
      final ack = findServerAckForTemp(temp, serverMsgs, known);
      if (ack != null) {
        replaceOptimisticMessage(tempId, await _decryptMessage(ack));
        return;
      }
    } catch (_) {
      // Offline/fetch failure: fall through to the failed (retry) state.
    }
    setMessageUploadState(tempId, uploading: true, failed: true);
  }

  MessagingRepository get _repository => ref.read(messagingRepositoryProvider);

  E2EService get _e2e => ref.read(e2eServiceProvider);

  /// Plaintext mirror for my own outgoing E2E messages is persisted in the
  /// E2EService (shared_preferences) keyed by client temp id, so it survives
  /// restarts; the wire envelope is encrypted to the peer and can't be
  /// re-decrypted by the sender.

  List<String> _myIds() {
    final auth = ref.read(authProvider);
    return [auth.user?.id, auth.profile?.userId]
        .where((e) => e != null && e.isNotEmpty)
        .cast<String>()
        .toList();
  }

  Future<void> rememberOwnE2E(String clientTempId, String plaintext) =>
      _e2e.rememberOwnE2E(clientTempId, plaintext);

  Future<Message> _decryptMessage(Message m) async {
    if (m.messageType != 'text' || !_e2e.isE2E(m.body)) return m;
    final clientTempId = m.metadata[kClientTempIdKey];
    if (isMineSenderId(m.senderId, _myIds())) {
      final plain = clientTempId == null
          ? null
          : await _e2e.ownE2EPlain(clientTempId);
      return plain == null ? m : m.copyWith(body: plain);
    }
    try {
      final plain = await _e2e.decryptFromSender(m.body, m.senderData.username);
      return plain == null ? m : m.copyWith(body: plain);
    } catch (_) {
      return m;
    }
  }

  Future<List<Message>> _decryptList(List<Message> msgs) async =>
      [for (final m in msgs) await _decryptMessage(m)];

  /// Decrypt an incoming message before it lands in the thread (live socket).
  Future<void> addMessageDecrypted(Message m) async {
    addMessage(await _decryptMessage(m));
  }

  Future<void> loadMessages() async {
    final hasMessages = state.messages.isNotEmpty;
    state = state.copyWith(isLoading: !hasMessages, error: null);
    try {
      final raw = await _repository.getMessages(conversationId);
      final data = raw['data'];
      final pagination = raw['pagination'] as Map<String, dynamic>?;
      final msgs = await _decryptList(_parseMsgList(data));
      // Keep still-pending optimistic bubbles (queued offline or uploading)
      // that the server list has not acked yet, ahead of server rows.
      final ackedTempIds = {
        for (final m in msgs)
          if (m.metadata[kClientTempIdKey] is String)
            m.metadata[kClientTempIdKey] as String,
      };
      final pendingTemps = [
        for (final m in state.messages)
          if (m.metadata[kPendingUploadKey] == true &&
              !ackedTempIds.contains(m.metadata[kClientTempIdKey] ?? m.id))
            m,
      ];
      // Device-only chat logs (offline sync mode) ride along as queued
      // bubbles so reopening the thread still shows them, with preview.
      final localOnly = await _localChatMessages(ackedTempIds, pendingTemps);
      state = state.copyWith(
        messages: [...localOnly, ...pendingTemps, ...msgs],
        isLoading: false,
        beforeCursor: msgs.isNotEmpty ? msgs.last.id : null,
        hasMore: pagination?['next'] != null,
      );
    } catch (e) {
      final locals = await _localChatMessages(const {}, const []);
      state = state.copyWith(
        messages: [...locals, ...state.messages],
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not load messages.'),
      );
    }
  }

  /// Device-only chat messages for this conversation, as queued bubbles.
  Future<List<Message>> _localChatMessages(
    Set<String> ackedTempIds,
    List<Message> pendingTemps,
  ) async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return const [];
    final records = await ref
        .read(localMediaLogStoreProvider)
        .recordsFor(ownerId, 'chat_message', conversationId);
    final pendingIds = {for (final m in pendingTemps) m.id};
    final auth = ref.read(authProvider);
    return [
      for (final record in records)
        if (!ackedTempIds.contains(record.extra['temp_id']) &&
            !pendingIds.contains(record.extra['temp_id']))
          Message(
            id: '${record.extra['temp_id'] ?? 'client:${record.clientId}'}',
            conversationId: conversationId,
            senderId: ownerId,
            messageType: record.kind,
            body: '${record.extra['body'] ?? ''}',
            mediaUrl: record.filePath,
            mediaMime: '${record.extra['mime'] ?? ''}',
            fileName: record.filename,
            metadata: {
              kPendingUploadKey: true,
              kQueuedOfflineKey: true,
              kClientTempIdKey: record.extra['temp_id'] ?? record.id,
              if (record.filePath.isNotEmpty) kLocalPathKey: record.filePath,
              if (record.extra['duration_ms'] != null)
                'duration_ms': record.extra['duration_ms'],
            },
            senderData: ParticipantData(
              userId: ownerId,
              username: auth.profile?.username ?? '',
              displayName: auth.profile?.displayName ?? 'You',
              avatarUrl: auth.profile?.avatarUrl ?? '',
            ),
            createdAt: record.createdAtMs > 0
                ? DateTime.fromMillisecondsSinceEpoch(
                    record.createdAtMs,
                  ).toIso8601String()
                : '',
          ),
    ];
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final raw = await _repository.getMessages(
        conversationId,
        before: state.beforeCursor,
      );
      final msgs = await _decryptList(_parseMsgList(raw['data']));
      state = state.copyWith(
        messages: [...state.messages, ...msgs],
        isLoadingMore: false,
        beforeCursor: msgs.isNotEmpty ? msgs.last.id : state.beforeCursor,
        hasMore: msgs.length >= 20,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void addMessage(Message msg) {
    // Exact re-delivery: replace in place instead of duplicating.
    final existing = state.messages.indexWhere((m) => m.id == msg.id);
    if (existing >= 0) {
      final next = [...state.messages];
      next[existing] = msg;
      state = state.copyWith(messages: next);
      return;
    }
    // Socket echo of an optimistic send: the server copy replaces the
    // oldest still-pending local bubble of the same type from the same
    // sender (FIFO), rather than appearing next to it.
    for (var i = state.messages.length - 1; i >= 0; i--) {
      final m = state.messages[i];
      if (m.metadata[kPendingUploadKey] == true &&
          m.metadata[kUploadFailedKey] != true &&
          m.messageType == msg.messageType &&
          normalizeUserId(m.senderId) == normalizeUserId(msg.senderId) &&
          normalizeUserId(msg.senderId).isNotEmpty) {
        _ackWatchdogs.remove(m.id)?.cancel();
        final next = [...state.messages];
        next[i] = msg;
        state = state.copyWith(messages: next);
        return;
      }
    }
    state = state.copyWith(messages: [msg, ...state.messages]);
  }

  /// Insert a locally-built message (temp id) ahead of server messages so
  /// the bubble shows immediately while the upload runs in the background.
  void addOptimisticMessage(Message msg) {
    if (state.messages.any((m) => m.id == msg.id)) return;
    state = state.copyWith(messages: [msg, ...state.messages]);
  }

  /// Swap the optimistic bubble at [tempId] for its server copy, keeping
  /// its position if [addMessage]'s echo matching has not already run.
  void replaceOptimisticMessage(String tempId, Message serverMessage) {
    _ackWatchdogs.remove(tempId)?.cancel();
    _lastProgressPercent.remove(tempId);
    final idx = state.messages.indexWhere((m) => m.id == tempId);
    if (idx < 0) {
      addMessage(serverMessage);
      return;
    }
    final next = [...state.messages];
    next[idx] = serverMessage;
    state = state.copyWith(messages: next);
  }

  /// Last whole-percent reported per temp id, so dio's per-chunk progress
  /// callbacks rebuild the thread at most ~100 times per upload.
  final Map<String, int> _lastProgressPercent = {};

  /// Record upload progress (0..1) on an optimistic bubble, throttled to
  /// whole-percent changes. No-op for unknown ids or unchanged percents.
  void setUploadProgress(String tempId, double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    final percent = (clamped * 100).round();
    if (_lastProgressPercent[tempId] == percent) return;
    _lastProgressPercent[tempId] = percent;
    state = state.copyWith(
      messages: state.messages.map((m) {
        if (m.id != tempId) return m;
        return m.copyWith(
          metadata: {...m.metadata, kUploadProgressKey: clamped},
        );
      }).toList(),
    );
  }

  /// Mark an optimistic bubble as queued offline (clock state): its send
  /// sits in the outbox and replays via REST when connectivity returns.
  void markQueuedOffline(String tempId) {
    state = state.copyWith(
      messages: state.messages.map((m) {
        if (m.id != tempId) return m;
        return m.copyWith(
          metadata: {
            ...m.metadata,
            kPendingUploadKey: true,
            kUploadFailedKey: false,
            kQueuedOfflineKey: true,
          },
        );
      }).toList(),
    );
  }

  /// Flip an optimistic bubble between uploading and failed (retry).
  /// Restarting an upload also forgets its last reported percent so the
  /// retry's first progress callback always lands.
  void setMessageUploadState(
    String tempId, {
    required bool uploading,
    required bool failed,
  }) {
    if (uploading && !failed) _lastProgressPercent.remove(tempId);
    state = state.copyWith(
      messages: state.messages.map((m) {
        if (m.id != tempId) return m;
        return m.copyWith(
          metadata: {
            ...m.metadata,
            kPendingUploadKey: uploading,
            kUploadFailedKey: failed,
          },
        );
      }).toList(),
    );
  }

  void updateMessage(String msgId, Map<String, int> reactions) {
    state = state.copyWith(
      messages: state.messages.map((m) {
        if (m.id == msgId) return m.copyWith(reactions: reactions);
        return m;
      }).toList(),
    );
  }

  void removeMessage(String msgId) {
    _ackWatchdogs.remove(msgId)?.cancel();
    _lastProgressPercent.remove(msgId);
    state = state.copyWith(
      messages: state.messages.where((m) => m.id != msgId).toList(),
    );
  }

  /// Local half of "clear chat" (server already hid the thread for this
  /// user via deleted_for): drop everything shown, cancel ack watchdogs.
  void clearMessagesLocally() {
    for (final timer in _ackWatchdogs.values) {
      timer.cancel();
    }
    _ackWatchdogs.clear();
    state = state.copyWith(messages: const []);
  }

  void setReplyTo(Message? msg) {
    state = state.copyWith(replyToId: msg?.id, replyToMessage: msg);
  }

  /// Flip the local copy of a view-once message to opened. Used both when
  /// the recipient taps "open" (they call with no timestamp, we stamp now)
  /// and when the socket broadcast lands ([openedAt] carries the server's
  /// own timestamp, so sender and recipient agree exactly).
  void markViewOnceOpened(String messageId, {String? openedAt}) {
    final stamp = (openedAt != null && openedAt.isNotEmpty)
        ? openedAt
        : DateTime.now().toUtc().toIso8601String();
    state = state.copyWith(
      messages: state.messages.map((m) {
        if (m.id == messageId && m.viewOnceOpenedAt == null) {
          return m.copyWith(viewOnceOpenedAt: stamp);
        }
        return m;
      }).toList(),
    );
  }

  void clearReply() {
    state = state.copyWith(replyToId: null, replyToMessage: null);
  }

  void setTyping(bool typing, String? userName, {String? avatarUrl}) {
    state = state.copyWith(
      isTyping: typing,
      typingUserName: userName,
      typingAvatarUrl: typing ? avatarUrl : null,
      clearTypingAvatar: !typing || avatarUrl == null,
    );
  }

  void setRead(String readerId) {
    state = state.copyWith(
      messages: state.messages.map((m) {
        if (m.senderId != readerId) return m;
        return m.copyWith(isRead: true);
      }).toList(),
    );
  }
}

final messagesProvider =
    NotifierProvider.family<MessagesNotifier, MessagesState, String>(
      MessagesNotifier.new,
    );

/// Monotonic per-conversation counter bumped when a `view_once_opened`
/// broadcast arrives for a message that is NOT in the loaded family state
/// (chat closed, or paginated out). ChatScreen listens and re-fetches; the
/// conversations list reloads alongside (see [handleViewOnceOpenedEvent]).
class ViewOnceOpenedSignalNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void bump(String conversationId) {
    state = {...state, conversationId: (state[conversationId] ?? 0) + 1};
  }
}

final viewOnceOpenedSignalProvider =
    NotifierProvider<ViewOnceOpenedSignalNotifier, Map<String, int>>(
      ViewOnceOpenedSignalNotifier.new,
    );

/// Apply a backend `view_once_opened` broadcast
/// (`{conversation_id, message_id, view_once_opened_at}`) to local state.
///
/// The conversation-socket copy of this event is dropped by the core
/// ChatEvent parser (unknown type), so the user-channel socket — which
/// receives the same broadcast for every participant — routes here instead.
/// When the message is in the loaded thread the sender sees "Opened"
/// immediately; when it is not loaded (chat closed) the signal + a
/// conversations reload make the tombstone appear on next open.
void handleViewOnceOpenedEvent(
  Ref ref,
  String conversationId,
  String messageId, {
  String? openedAt,
}) {
  if (conversationId.isEmpty || messageId.isEmpty) return;
  final notifier = ref.read(messagesProvider(conversationId).notifier);
  final wasLoaded = ref
      .read(messagesProvider(conversationId))
      .messages
      .any((m) => m.id == messageId);
  notifier.markViewOnceOpened(messageId, openedAt: openedAt);
  if (!wasLoaded) {
    ref.read(viewOnceOpenedSignalProvider.notifier).bump(conversationId);
    ref.read(conversationsProvider.notifier).load();
  }
}

final chatSocketProvider = Provider.family<ChatSocket?, String>((
  ref,
  conversationId,
) {
  final token = ref.watch(accessTokenProvider);
  final socket = ChatSocket(conversationId: conversationId, token: token);
  ref.onDispose(() => socket.dispose());
  socket.connect();
  // On (re)connect, refetch: server copies of queued-then-sent messages
  // land here (the REST replay excludes the sender from its broadcast).
  final statusSub = socket.status.listen((status) {
    if (status == ChatSocketStatus.connected) {
      ref.read(messagesProvider(conversationId).notifier).loadMessages();
    }
  });
  ref.onDispose(() => statusSub.cancel());
  ref.listen(accessTokenProvider, (prev, next) {
    if (next != prev) {
      socket.updateToken(next);
    }
  });
  return socket;
});

/// Snapshot of an incoming call invite awaiting the user's decision.
/// Auto-dismisses after 30 seconds if unanswered.
final pendingInviteProvider =
    NotifierProvider<PendingInviteNotifier, IncomingCallDetails?>(
      PendingInviteNotifier.new,
    );

class PendingInviteNotifier extends Notifier<IncomingCallDetails?> {
  Timer? _dismissTimer;

  @override
  IncomingCallDetails? build() {
    ref.onDispose(() => _dismissTimer?.cancel());
    return null;
  }

  void set(IncomingCallDetails? details) {
    _dismissTimer?.cancel();
    state = details;
    if (details != null) {
      _dismissTimer = Timer(const Duration(seconds: 30), () {
        if (state != null && state!.conversationId == details.conversationId) {
          state = null;
        }
      });
    }
  }
}

final userChannelSocketProvider = Provider.family<UserChannelSocket?, String>((
  ref,
  userId,
) {
  final token = ref.watch(accessTokenProvider);
  if (token.isEmpty) return null;
  final socket = UserChannelSocket(
    userId: userId,
    token: token,
    onIncomingCall: (details) {
      // Surface ringing/late-join invites; the overlay decides what to show.
      ref.read(pendingInviteProvider.notifier).set(details);
    },
    onCallEnded: (conversationId, _) {
      // Hang up mirrors the web client: if we're in (or ringing for) this
      // call, end it locally so both screens agree the call is over.
      final cs = ref.read(liveKitCallProvider);
      if (cs.conversationId != conversationId) return;
      if (cs.isActive) {
        ref.read(liveKitCallProvider.notifier).leave();
      }
      final invite = ref.read(pendingInviteProvider);
      if (invite != null && invite.conversationId == conversationId) {
        ref.read(pendingInviteProvider.notifier).set(null);
      }
    },
    onViewOnceOpened: (conversationId, messageId, openedAt) {
      handleViewOnceOpenedEvent(
        ref,
        conversationId,
        messageId,
        openedAt: openedAt,
      );
    },
  );
  ref.onDispose(socket.dispose);
  socket.connect();
  ref.listen(accessTokenProvider, (prev, next) {
    if (next != prev) socket.updateToken(next);
  });
  return socket;
});

class CallState {
  final PendingCall? pendingCall;
  final bool inCall;
  final String? activeCallConversationId;

  const CallState({
    this.pendingCall,
    this.inCall = false,
    this.activeCallConversationId,
  });

  CallState copyWith({
    PendingCall? pendingCall,
    bool? inCall,
    String? activeCallConversationId,
  }) {
    return CallState(
      pendingCall: pendingCall ?? this.pendingCall,
      inCall: inCall ?? this.inCall,
      activeCallConversationId:
          activeCallConversationId ?? this.activeCallConversationId,
    );
  }
}

class CallNotifier extends Notifier<CallState> {
  @override
  CallState build() => const CallState();

  void setPendingCall(PendingCall? call) {
    state = state.copyWith(pendingCall: call);
  }

  void startCall(String conversationId) {
    state = state.copyWith(
      inCall: true,
      activeCallConversationId: conversationId,
      pendingCall: null,
    );
  }

  void endCall() {
    state = state.copyWith(inCall: false, activeCallConversationId: null);
  }
}

final callProvider = NotifierProvider<CallNotifier, CallState>(
  CallNotifier.new,
);

class UnreadCountNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void increment() => state++;
  void decrement() => state = state > 0 ? state - 1 : 0;
  void setCount(int count) => state = count;
}

final unreadCountProvider = NotifierProvider<UnreadCountNotifier, int>(
  UnreadCountNotifier.new,
);
