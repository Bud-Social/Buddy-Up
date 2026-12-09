import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/envelope.dart';
import '../../core/auth/auth_provider.dart';

final togetherApiClientProvider = Provider<ApiClient>((_) => ApiClient());

/// Replies allowed after the initial ping message (initial + 6 replies).
const int kMaxPingReplies = 6;

/// Pure thread-turn rule: a reply is allowed while replies remain and
/// the last message was not sent by me. Kept free of widget/provider
/// state so it can be unit-tested directly.
bool canReply(int repliesCount, bool lastSenderIsMe) =>
    repliesCount < kMaxPingReplies && !lastSenderIsMe;

/// One message inside a ping thread. The initial ping message is the
/// first entry; every later entry is a reply.
class TogetherPingMessage {
  final String id;
  final String senderUsername;
  final String body;
  final String replyStatus;
  final DateTime? createdAt;

  const TogetherPingMessage({
    required this.id,
    required this.senderUsername,
    required this.body,
    this.replyStatus = '',
    this.createdAt,
  });

  factory TogetherPingMessage.fromJson(Map<String, dynamic> json) {
    String sender = '${json['sender_username'] ?? ''}';
    if (sender.isEmpty && json['sender'] is Map) {
      sender = '${(json['sender'] as Map)['username'] ?? ''}';
    }
    return TogetherPingMessage(
      id: '${json['id'] ?? ''}',
      senderUsername: sender,
      body: '${json['body'] ?? json['message'] ?? json['text'] ?? ''}',
      replyStatus: '${json['reply_status'] ?? json['status'] ?? ''}',
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
    );
  }
}

class TogetherPing {
  final String id;
  final String fromUsername;
  final String fromDisplayName;
  final String fromAvatarUrl;
  final String toUsername;
  final String toDisplayName;
  final String toAvatarUrl;
  final String message;
  final String targetType;
  final String targetId;
  final DateTime? scheduledAt;
  final String replyStatus;
  final String replyMessage;
  final DateTime? createdAt;

  /// Thread messages (initial ping first). Synthesised from the legacy
  /// `message`/`reply_message` fields when the server sends no
  /// `messages` list, so older payloads still render a thread.
  final List<TogetherPingMessage> messages;

  /// Number of replies after the initial message. Prefer the server's
  /// `replies_count`; otherwise derived from [messages].
  final int repliesCount;

  /// Server-reported thread-full flag; derived from [repliesCount]
  /// when absent.
  final bool threadFull;

  /// Server-reported turn flag (`can_reply`), when present.
  final bool? serverCanReply;

  const TogetherPing({
    required this.id,
    required this.fromUsername,
    required this.fromDisplayName,
    required this.toUsername,
    required this.toDisplayName,
    required this.message,
    required this.targetType,
    required this.targetId,
    this.scheduledAt,
    required this.replyStatus,
    required this.replyMessage,
    this.createdAt,
    this.fromAvatarUrl = '',
    this.toAvatarUrl = '',
    this.messages = const [],
    this.repliesCount = 0,
    this.threadFull = false,
    this.serverCanReply,
  });

  bool get isPending => replyStatus.isEmpty && repliesCount == 0;

  String get targetLabel => switch (targetType) {
    'routine' => 'Routine',
    'countdown' => 'Countdown',
    'activity' => 'Activity',
    'workout' => 'Workout',
    'programme' => 'Programme',
    'session' => 'Session',
    _ => 'Buddy ping',
  };

  TogetherPingMessage? get lastMessage =>
      messages.isEmpty ? null : messages.last;

  /// Whether [myUsername] may send the next thread message now:
  /// replies remain, it is (client-side) their turn, and the server
  /// does not disagree.
  bool canReplyNow(String myUsername) {
    if (serverCanReply == false) return false;
    if (threadFull || repliesCount >= kMaxPingReplies) return false;
    final last = lastMessage;
    if (last == null) return myUsername != fromUsername;
    if (myUsername.isNotEmpty && last.senderUsername == myUsername) {
      return false;
    }
    return canReply(repliesCount, false);
  }

  bool isMyTurn(String myUsername) => canReplyNow(myUsername);

  factory TogetherPing.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> user(String key) {
      final value = json[key];
      return value is Map
          ? Map<String, dynamic>.from(value)
          : const <String, dynamic>{};
    }

    final from = user('from_user');
    final to = user('to_user');
    final fromUsername = '${from['username'] ?? json['from_username'] ?? ''}';
    final toUsername = '${to['username'] ?? json['to_username'] ?? ''}';
    final message = '${json['message'] ?? ''}';
    final replyStatus = '${json['reply_status'] ?? ''}';
    final replyMessage = '${json['reply_message'] ?? ''}';

    // Thread messages from the parallel contract; synthesise from the
    // legacy flat fields when the server has not sent them yet.
    final rawMessages = json['messages'];
    var parsed = <TogetherPingMessage>[];
    if (rawMessages is List) {
      parsed = [
        for (final m in rawMessages)
          if (m is Map)
            TogetherPingMessage.fromJson(Map<String, dynamic>.from(m)),
      ];
    }
    if (parsed.isEmpty && message.isNotEmpty) {
      parsed = [
        TogetherPingMessage(
          id: '',
          senderUsername: fromUsername,
          body: message,
          createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
        ),
        if (replyMessage.isNotEmpty || replyStatus.isNotEmpty)
          TogetherPingMessage(
            id: '',
            senderUsername: toUsername,
            body: replyMessage,
            replyStatus: replyStatus,
          ),
      ];
    }

    int? serverReplies;
    final rawReplies = json['replies_count'];
    if (rawReplies is num) serverReplies = rawReplies.toInt();
    final derivedReplies = parsed.isEmpty ? 0 : parsed.length - 1;
    final replies = serverReplies ?? derivedReplies;
    final rawFull = json['thread_full'];
    final full = rawFull is bool ? rawFull : replies >= kMaxPingReplies;
    final rawCan = json['can_reply'];
    final serverCan = rawCan is bool ? rawCan : null;

    return TogetherPing(
      id: '${json['id'] ?? ''}',
      fromUsername: fromUsername,
      fromDisplayName: '${from['display_name'] ?? from['username'] ?? ''}',
      fromAvatarUrl: '${from['avatar_url'] ?? ''}',
      toUsername: toUsername,
      toDisplayName: '${to['display_name'] ?? to['username'] ?? ''}',
      toAvatarUrl: '${to['avatar_url'] ?? ''}',
      message: message,
      targetType: '${json['target_type'] ?? ''}',
      targetId: '${json['target_id'] ?? ''}',
      scheduledAt: DateTime.tryParse('${json['scheduled_at'] ?? ''}'),
      replyStatus: replyStatus,
      replyMessage: replyMessage,
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
      messages: parsed,
      repliesCount: replies,
      threadFull: full,
      serverCanReply: serverCan,
    );
  }
}

/// A confirmed buddy for the Send tab.
class TogetherBuddy {
  final String username;
  final String displayName;
  final String? avatarUrl;

  const TogetherBuddy({
    required this.username,
    required this.displayName,
    this.avatarUrl,
  });

  factory TogetherBuddy.fromJson(Map<String, dynamic> json) {
    // Rows may be the profile itself or nest it under profile/buddy/user.
    var map = json;
    for (final key in const ['profile', 'buddy', 'user']) {
      final nested = json[key];
      if (nested is Map) {
        map = {...Map<String, dynamic>.from(nested), ...map};
        break;
      }
    }
    return TogetherBuddy(
      username: '${map['username'] ?? ''}',
      displayName:
          '${map['display_name'] ?? map['displayName'] ?? map['username'] ?? ''}',
      avatarUrl: map['avatar_url']?.toString(),
    );
  }
}

class TogetherState {
  final List<TogetherPing> received;
  final List<TogetherPing> sent;
  final List<TogetherBuddy> buddies;
  final List<TogetherBuddy> buddySearchResults;
  final bool isLoading;
  final String? error;

  const TogetherState({
    this.received = const [],
    this.sent = const [],
    this.buddies = const [],
    this.buddySearchResults = const [],
    this.isLoading = false,
    this.error,
  });

  TogetherPing? pingById(String id) {
    for (final p in received) {
      if (p.id == id) return p;
    }
    for (final p in sent) {
      if (p.id == id) return p;
    }
    return null;
  }

  TogetherState copyWith({
    List<TogetherPing>? received,
    List<TogetherPing>? sent,
    List<TogetherBuddy>? buddies,
    List<TogetherBuddy>? buddySearchResults,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return TogetherState(
      received: received ?? this.received,
      sent: sent ?? this.sent,
      buddies: buddies ?? this.buddies,
      buddySearchResults: buddySearchResults ?? this.buddySearchResults,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

String _pingErrorMessage(dynamic e, String fallback) {
  // 409 codes ping_thread_full / ping_turn arrive in the error envelope.
  if (e is DioException) {
    final data = e.response?.data;
    String? code;
    String? message;
    void scan(dynamic v) {
      if (v is Map) {
        code ??= v['code']?.toString();
        message ??= v['message']?.toString();
        final inner = v['data'];
        scan(inner);
        final errors = v['errors'];
        scan(errors);
      } else if (v is List) {
        for (final item in v) {
          scan(item);
        }
      } else if (v != null) {
        code ??= v.toString();
      }
    }

    scan(data);
    if (code == 'ping_thread_full' || message == 'ping_thread_full') {
      return 'Thread full — start a new ping';
    }
    if (code == 'ping_turn' || message == 'ping_turn') {
      return 'Waiting for them — it is not your turn yet.';
    }
  }
  return apiErrorMessage(e, fallback: fallback);
}

class TogetherNotifier extends Notifier<TogetherState> {
  @override
  TogetherState build() => const TogetherState();

  Dio get _dio => ref.read(togetherApiClientProvider).dio;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final receivedRaw = await _dio.get(
        '/profiles/me/pings/',
        queryParameters: {'direction': 'received', 'limit': 50},
      );
      final sentRaw = await _dio.get(
        '/profiles/me/pings/',
        queryParameters: {'direction': 'sent', 'limit': 50},
      );
      state = state.copyWith(
        received: dataList(
          receivedRaw.data,
        ).map(TogetherPing.fromJson).toList(),
        sent: dataList(sentRaw.data).map(TogetherPing.fromJson).toList(),
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not load your pings.'),
      );
    }
  }

  /// Confirmed buddies for the Send tab. Fails soft to an empty list —
  /// the tab falls back to buddy search.
  Future<void> loadBuddies() async {
    final username = ref.read(authProvider).profile?.username ?? '';
    if (username.isEmpty) return;
    try {
      final raw = await _dio.get('/profiles/$username/buddies/');
      final buddies = dataList(raw.data)
          .map(TogetherBuddy.fromJson)
          .where((b) => b.username.isNotEmpty)
          .toList();
      state = state.copyWith(buddies: buddies);
    } catch (_) {
      // Keep whatever we already have; search remains available.
    }
  }

  Future<void> searchBuddies(String query) async {
    final q = query.trim();
    if (q.length < 2) {
      state = state.copyWith(buddySearchResults: const []);
      return;
    }
    try {
      final raw = await _dio.get(
        '/profiles/search/',
        queryParameters: {'q': q, 'limit': 12},
      );
      state = state.copyWith(
        buddySearchResults: dataList(raw.data)
            .map(TogetherBuddy.fromJson)
            .where((b) => b.username.isNotEmpty)
            .toList(),
      );
    } catch (_) {
      state = state.copyWith(buddySearchResults: const []);
    }
  }

  Future<bool> respond(
    String pingId,
    String status, {
    String message = '',
  }) async {
    try {
      await _dio.post(
        '/profiles/pings/$pingId/respond/',
        data: {
          'status': status,
          if (message.trim().isNotEmpty) 'message': message.trim(),
        },
      );
      await load();
      return true;
    } catch (e) {
      state = state.copyWith(
        error: _pingErrorMessage(e, 'Could not reply to that ping.'),
      );
      return false;
    }
  }

  /// Appends a thread message. The first reply may carry a [status]
  /// (In/Done/Later/Can't); when the messages endpoint rejects a first
  /// reply with a status we fall back to the legacy respond endpoint,
  /// which remains the first-reply path on older backends.
  Future<bool> sendThreadMessage(
    String pingId,
    String body, {
    String? status,
  }) async {
    final ping = state.pingById(pingId);
    final isFirstReply = ping != null && ping.repliesCount == 0;
    final includeStatus = isFirstReply && status != null && status.isNotEmpty;
    try {
      await _dio.post(
        '/profiles/pings/$pingId/messages/',
        data: {'body': body.trim(), if (includeStatus) 'status': status},
      );
      await load();
      return true;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (includeStatus && (code == 404 || code == 405)) {
        return respond(pingId, status, message: body);
      }
      state = state.copyWith(
        error: _pingErrorMessage(e, 'Could not send that message.'),
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        error: _pingErrorMessage(e, 'Could not send that message.'),
      );
      return false;
    }
  }

  /// Sends a new ping to a confirmed buddy.
  Future<bool> sendPing({
    required String toUsername,
    required String message,
    String? targetType,
    String? targetId,
  }) async {
    try {
      await _dio.post(
        '/profiles/$toUsername/ping/',
        data: {
          'message': message.trim(),
          if (targetType != null &&
              targetType.isNotEmpty &&
              targetType != 'general')
            'target_type': targetType,
          if (targetId != null && targetId.isNotEmpty) 'target_id': targetId,
        },
      );
      await load();
      return true;
    } catch (e) {
      state = state.copyWith(
        error: _pingErrorMessage(e, 'Could not send that ping.'),
      );
      return false;
    }
  }
}

final togetherProvider = NotifierProvider<TogetherNotifier, TogetherState>(
  TogetherNotifier.new,
);
