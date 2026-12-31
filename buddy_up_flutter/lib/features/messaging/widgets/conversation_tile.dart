import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/models/messaging.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/theme/app_theme.dart';
import '../utils/conversation_identity.dart';
import '../utils/message_identity.dart';

class ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final String? myUserId;
  final String? myUsername;
  final String? myProfileUserId;
  final VoidCallback? onTap;

  /// Selection mode (long-press). When true, tap/long-press toggle selection
  /// and a leading checkbox is shown instead of the avatar.
  final bool isSelecting;
  final bool selected;
  final VoidCallback? onToggleSelect;
  final VoidCallback? onLongPress;

  const ConversationTile({
    super.key,
    required this.conversation,
    this.myUserId,
    this.myUsername,
    this.myProfileUserId,
    this.onTap,
    this.isSelecting = false,
    this.selected = false,
    this.onToggleSelect,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final identity = ConversationIdentity.resolve(
      conversation,
      myIds: myUserIds(
        authUserId: myUserId,
        profileUserId: myProfileUserId,
      ),
      myUsername: myUsername ?? '',
    );
    final isGroup = identity.isGroup;
    final displayName = identity.name;
    final avatarUrl = identity.avatarUrl;
    final lastMsg = conversation.lastMessage;

    // In selection mode: tap/long-press toggles the check, no navigation.
    final onTapTile = isSelecting ? onToggleSelect : onTap;
    final onLongPressTile = isSelecting ? onToggleSelect : onLongPress;

    return GestureDetector(
      onTap: onTapTile,
      onLongPress: onLongPressTile,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? cs.primary.withValues(alpha: 0.10) : null,
          border: Border(bottom: BorderSide(color: cs.outlineVariant, width: 0.5)),
        ),
        child: Row(
          children: [
            if (isSelecting)
              Checkbox(
                value: selected,
                onChanged: (_) => onToggleSelect?.call(),
              )
            else ...[
              Stack(
                children: [
                  Avatar(src: avatarUrl, alt: displayName, size: AvatarSize.lg),
                  if (!isGroup && conversation.participantsData.isNotEmpty)
                    Positioned(
                      bottom: 0, right: 0,
                      child: Container(
                        width: 12, height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: BuddyColors.green,
                          border: Border.all(color: cs.surface, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (conversation.isPinned)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.push_pin, size: 12, color: BuddyColors.green),
                        ),
                      if (conversation.isMuted)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(Icons.notifications_off_outlined, size: 12, color: cs.onSurfaceVariant),
                        ),
                      Expanded(
                        child: Text(
                          displayName,
                          style: TextStyle(
                            color: cs.onSurface,
                            fontWeight: conversation.unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (conversation.lastMessageAt != null)
                        Text(
                          _formatTime(conversation.lastMessageAt!),
                          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          lastMsg != null
                              ? '${lastMsg.senderName.isNotEmpty ? '${lastMsg.senderName}: ' : ''}${_messagePreview(lastMsg)}'
                              : 'No messages yet',
                          style: TextStyle(
                            color: conversation.unreadCount > 0
                                ? cs.onSurface
                                : cs.onSurfaceVariant,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (conversation.unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: const BoxDecoration(
                            color: BuddyColors.green,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            conversation.unreadCount > 99 ? '99+' : '${conversation.unreadCount}',
                            style: const TextStyle(color: BuddyColors.black, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _messagePreview(LastMessageData msg) {
    switch (msg.messageType) {
      case 'image': return '📷 Photo';
      case 'video': return '🎥 Video';
      case 'voice': return '🎤 Voice note';
      case 'file': return '📄 ${msg.mediaUrl.split('/').last}';
      case 'location': return '📍 Location';
      case 'poll': return '📊 Poll';
      case 'event': return '📅 Event';
      default: return msg.body;
    }
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return DateFormat.E().format(dt);
    return DateFormat.Md().format(dt);
  }
}
