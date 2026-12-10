import 'package:flutter/material.dart';
import '../../../data/models/gym.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/theme/app_theme.dart';

class MemberTile extends StatelessWidget {
  final GymMembership membership;
  /// Whether to offer the member-management menu. Renamed from `isOwner`
  /// because the server also lets co-owners and moderators manage members;
  /// the old name made the caller look wrong rather than the flag.
  final bool canManage;
  final void Function(String userId, String action)? onManage;

  const MemberTile({
    super.key,
    required this.membership,
    this.canManage = false,
    this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Avatar(
            src: membership.memberData.avatarUrl,
            alt: membership.memberData.displayName,
            size: AvatarSize.md,
            verificationStatus: membership.memberData.verificationStatus,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  membership.memberData.displayName,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500, fontSize: 14),
                ),
                Text(
                  '@${membership.memberData.username}',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _roleColor(context).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              membership.role.replaceAll('_', ' '),
              style: TextStyle(color: _roleColor(context), fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ),
          if (canManage)
            PopupMenuButton<String>(
              color: Theme.of(context).colorScheme.surface,
              icon: Icon(Icons.more_horiz, color: Theme.of(context).colorScheme.onSurfaceVariant, size: 18),
              onSelected: (action) => onManage?.call(membership.memberId, action),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'change_role', child: Text('Change role', style: TextStyle(color: Theme.of(context).colorScheme.onSurface))),
                const PopupMenuItem(value: 'remove', child: Text('Remove', style: TextStyle(color: BuddyColors.red))),
              ],
            ),
        ],
      ),
    );
  }

  Color _roleColor(BuildContext context) {
    switch (membership.role) {
      case 'owner':
        return BuddyColors.green;
      case 'co_owner':
        return Colors.amber;
      case 'trainer':
        return Colors.blue;
      case 'moderator':
        return Colors.purple;
      default:
        return Theme.of(context).colorScheme.onSurfaceVariant;
    }
  }
}
