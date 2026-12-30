import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/profile.dart';
import '../../../shared/widgets/verification_badge.dart';

/// How far the 96dp avatar overlaps the cover photo above this block.
const kProfileCoverOverlap = 48.0;

/// The 96dp profile avatar: optional gradient story ring, verification
/// badge (bottom-left) and an optional camera badge button (bottom-right,
/// own profile only — opens story create).
class ProfileAvatar96 extends StatelessWidget {
  final String src;
  final String name;
  final String? verificationStatus;
  final bool hasStory;
  final bool isLive;
  final VoidCallback? onTap;
  final VoidCallback? onCameraTap;
  final String? semanticLabel;

  const ProfileAvatar96({
    super.key,
    required this.src,
    required this.name,
    this.verificationStatus,
    this.hasStory = false,
    this.isLive = false,
    this.onTap,
    this.onCameraTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const size = 96.0;
    const imageSize = size - 12; // 3dp ring + 3dp surface gap on each side.
    final showVerification =
        verificationStatus != null &&
        verificationStatus != 'none' &&
        verificationStatus!.isNotEmpty;
    final avatar = SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: (hasStory && !isLive)
                  ? LinearGradient(
                      colors: [
                        cs.primary,
                        BuddyColors.gold,
                        BuddyColors.electric,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: isLive
                  ? BuddyColors.red
                  : (hasStory ? null : cs.outlineVariant),
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cs.surface,
              ),
              child: ClipOval(
                child: SizedBox(
                  width: imageSize,
                  height: imageSize,
                  child: src.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: src,
                          fit: BoxFit.cover,
                          width: imageSize,
                          height: imageSize,
                          placeholder: (_, _) => _placeholder(cs),
                          errorWidget: (_, _, _) => _placeholder(cs),
                        )
                      : _placeholder(cs),
                ),
              ),
            ),
          ),
          if (showVerification)
            Positioned(
              left: 2,
              bottom: 2,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: verificationBadgeColor(verificationStatus),
                  border: Border.all(color: cs.surface, width: 2),
                ),
                child: const Icon(
                  Icons.verified,
                  size: 13,
                  color: BuddyColors.black,
                ),
              ),
            ),
          if (onCameraTap != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Semantics(
                button: true,
                label: 'Add story',
                child: GestureDetector(
                  key: const ValueKey('profile-camera-badge'),
                  onTap: onCameraTap,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cs.primary,
                      border: Border.all(color: cs.surface, width: 2),
                    ),
                    child: Icon(
                      LucideIcons.camera,
                      size: 15,
                      color: cs.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return avatar;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: avatar,
      ),
    );
  }

  Widget _placeholder(ColorScheme cs) => Container(
    color: cs.surfaceContainerHighest,
    child: Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 34,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

/// Name/handle/actions block that sits directly below the cover app bar.
///
/// The 96dp avatar itself straddles the cover's bottom edge *inside* the
/// expanded [SliverAppBar] (see the profile screens): an avatar positioned
/// in a sliver below the app bar paints outside that sliver's extent and
/// is clipped at the cover edge (verified by golden test), and a negative
/// offset transform was the old clipped/fragile visual hack. Inside the
/// expanded bar the avatar overlaps the cover bottom by layout, with no
/// clipping at rest or when the pinned bar collapses (it fades/scrolls
/// away with the flexible space).
class ProfileHeaderBlock extends StatelessWidget {
  final Profile profile;
  final bool centerAlign;
  final Widget? actions;

  const ProfileHeaderBlock({
    super.key,
    required this.profile,
    this.centerAlign = false,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cross = centerAlign
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Column(
        crossAxisAlignment: cross,
        children: [
          Row(
            mainAxisAlignment: centerAlign
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  profile.displayName,
                  style: TextStyle(
                    fontSize: centerAlign ? 22 : 20,
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (profile.role != 'user') ...[
                const SizedBox(width: 6),
                _RoleBadge(role: profile.role),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '@${profile.username}',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: centerAlign ? 14 : 13,
            ),
          ),
          if (profile.pronouns.isNotEmpty)
            Text(
              profile.pronouns,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
          if (actions != null) ...[const SizedBox(height: 14), actions!],
        ],
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String role;
  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    final label = switch (role) {
      'trainer' => 'Trainer',
      'coach' => 'Coach',
      'gym_owner' => 'Gym Owner',
      'creator' => 'Creator',
      _ => role,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: buddyGreenText(context).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: buddyGreenText(context).withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: buddyGreenText(context),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Own-profile action row: Add story (primary), Edit profile (outline),
/// New post (filled tonal). Wide widths lay out as a three-across row;
/// narrow widths (e.g. 320dp) reflow into a [Wrap] with minimum tap-target
/// widths so nothing overflows.
class OwnProfileActions extends StatelessWidget {
  final VoidCallback? onAddStory;
  final VoidCallback? onEditProfile;
  final VoidCallback? onNewPost;

  const OwnProfileActions({
    super.key,
    this.onAddStory,
    this.onEditProfile,
    this.onNewPost,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final addStory = SizedBox(
      height: 40,
      child: FilledButton.icon(
        key: const ValueKey('own-add-story'),
        onPressed: onAddStory,
        icon: const Icon(LucideIcons.camera, size: 16),
        label: const Text('Add story'),
        style: FilledButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
    final editProfile = SizedBox(
      height: 40,
      child: OutlinedButton.icon(
        key: const ValueKey('own-edit-profile'),
        onPressed: onEditProfile,
        icon: const Icon(LucideIcons.pencil, size: 16),
        label: const Text('Edit Profile'),
        style: OutlinedButton.styleFrom(
          foregroundColor: cs.onSurface,
          side: BorderSide(color: cs.outlineVariant),
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
    final newPost = SizedBox(
      height: 40,
      child: FilledButton.tonalIcon(
        key: const ValueKey('own-new-post'),
        onPressed: onNewPost,
        icon: const Icon(LucideIcons.plus, size: 16),
        label: const Text('New Post'),
        style: FilledButton.styleFrom(
          backgroundColor: cs.secondaryContainer,
          foregroundColor: cs.onSecondaryContainer,
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 430) {
          return Row(
            children: [
              Expanded(child: addStory),
              const SizedBox(width: 8),
              Expanded(child: editProfile),
              const SizedBox(width: 8),
              Expanded(child: newPost),
            ],
          );
        }
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 124),
              child: addStory,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 124),
              child: editProfile,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 124),
              child: newPost,
            ),
          ],
        );
      },
    );
  }
}
