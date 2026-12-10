import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/env/env.dart';

class IncomingCallDetails {
  final String conversationId;
  final String sessionId;
  final String callType;
  final String fromUserId;
  final String fromName;
  final String fromAvatar;

  const IncomingCallDetails({
    required this.conversationId,
    required this.sessionId,
    required this.callType,
    required this.fromUserId,
    required this.fromName,
    required this.fromAvatar,
  });
}

/// Global user-channel socket (`ws/user/<user_id>/`) that surfaces events
/// pushed to the signed-in user while they are anywhere in the app, most
/// importantly `incoming_call` offers.
class UserChannelSocket {
  final String userId;
  String _token;
  final void Function(IncomingCallDetails details) onIncomingCall;
  final void Function(String conversationId, String? sessionId)? onCallEnded;

  /// A view-once message was opened by its recipient. The backend broadcasts
  /// this to every conversation participant (sender included) on both the
  /// conversation socket and this user channel; the conversation-socket copy
  /// is dropped by the core ChatEvent parser, so this channel is the one
  /// Flutter acts on.
  final void Function(String conversationId, String messageId, String? openedAt)?
  onViewOnceOpened;
  WebSocketChannel? _channel;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  bool _intentionalClose = false;
  bool _disposed = false;

  UserChannelSocket({
    required this.userId,
    required String token,
    required this.onIncomingCall,
    this.onCallEnded,
    this.onViewOnceOpened,
  }) : _token = token;

  /// Parse a `view_once_opened` frame: flat fields win, a nested `data`
  /// map is accepted too. Null for any other frame shape.
  static ({String conversationId, String messageId, String? openedAt})?
  viewOnceOpenedFromPayload(Map<String, dynamic> decoded) {
    if (decoded['type'] != 'view_once_opened') return null;
    final data = decoded['data'];
    final src = data is Map ? data : decoded;
    final conversationId =
        (src['conversation_id'] ?? decoded['conversation_id'])?.toString() ??
        '';
    final messageId =
        (src['message_id'] ?? decoded['message_id'])?.toString() ?? '';
    if (conversationId.isEmpty || messageId.isEmpty) return null;
    return (
      conversationId: conversationId,
      messageId: messageId,
      openedAt:
          (src['view_once_opened_at'] ?? decoded['view_once_opened_at'])
              ?.toString(),
    );
  }

  void updateToken(String newToken) {
    if (_token == newToken) return;
    _token = newToken;
    if (!_intentionalClose && !_disposed) {
      _disconnectChannel();
      _reconnectAttempts = 0;
      _doConnect();
    }
  }

  void connect() {
    if (_disposed) return;
    _intentionalClose = false;
    _reconnectAttempts = 0;
    _doConnect();
  }

  void _doConnect() {
    if (_disposed) return;
    final url = '${Env.wsBaseUrl}/ws/user/$userId/?token=$_token';
    try {
      _channel = WebSocketChannel.connect(Uri.parse(url));
      _channel!.stream.listen(
        (data) {
          try {
            final decoded = jsonDecode(data as String) as Map<String, dynamic>;
            final viewOnce = viewOnceOpenedFromPayload(decoded);
            if (viewOnce != null && !_disposed) {
              onViewOnceOpened?.call(
                viewOnce.conversationId,
                viewOnce.messageId,
                viewOnce.openedAt,
              );
            } else if ((decoded['type'] == 'incoming_call' ||
                    decoded['type'] == 'call_participant_joined') &&
                !_disposed) {
              onIncomingCall(IncomingCallDetails(
                conversationId: decoded['conversation_id'] as String? ?? '',
                sessionId: decoded['session_id'] as String? ?? '',
                callType: decoded['call_type'] as String? ?? 'audio',
                fromUserId: decoded['from_user_id'] as String? ?? '',
                fromName: decoded['from_display_name'] as String? ?? '',
                fromAvatar: decoded['from_avatar_url'] as String? ?? '',
              ));
            } else if (decoded['type'] == 'call_ended' && !_disposed) {
              // The far side left a two-person call — the server closed the
              // session, so this client must tear down too.
              onCallEnded?.call(
                decoded['conversation_id'] as String? ?? '',
                decoded['session_id'] as String?,
              );
            }
          } catch (_) {}
        },
        onDone: () => _scheduleReconnect(),
        onError: (_) => _scheduleReconnect(),
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    final delay = Duration(
      seconds: (1000 * (1 << _reconnectAttempts.clamp(0, 5)) ~/ 1000).clamp(1, 30),
    );
    _reconnectAttempts++;
    _reconnectTimer = Timer(delay, _doConnect);
  }

  void _disconnectChannel() {
    _reconnectTimer?.cancel();
    _intentionalClose = true;
    _channel?.sink.close();
    _channel = null;
  }

  void dispose() {
    _disposed = true;
    _disconnectChannel();
  }
}