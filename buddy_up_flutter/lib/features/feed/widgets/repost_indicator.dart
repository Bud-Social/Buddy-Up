import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/post.dart';
import '../../../shared/widgets/avatar.dart';
import 'gym_actor_identity.dart';
import '../../gym/widgets/verified_gym_badge.dart';

class RepostIndicator extends StatefulWidget {
  final List<ReposterData> reposters;
  final String username;

  /// Set when the viewer reposted: their avatar pulses in the stack.
  final bool viewerReposted;
  final String? viewerAvatarUrl;
  final String? viewerDisplayName;

  /// The id the server sends in the reposters list — the profile's user id.
  /// The account id is a fallback; comparing against this is what keeps a
  /// viewer who reposted from drawing themselves twice.
  final String? viewerUserId;

  /// When the console acts as a gym, the viewer slot shows the gym's
  /// identity and the label names the gym rather than the member.
  final GymActorIdentity? gymActor;

  const RepostIndicator({
    super.key,
    this.reposters = const [],
    required this.username,
    this.viewerReposted = false,
    this.viewerAvatarUrl,
    this.viewerDisplayName,
    this.viewerUserId,
    this.gymActor,
  });

  @override
  State<RepostIndicator> createState() => _RepostIndicatorState();
}

class _RepostIndicatorState extends State<RepostIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    if (widget.viewerReposted) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(RepostIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-trigger pulse whenever the viewer repost state changes.
    if (widget.viewerReposted != oldWidget.viewerReposted) {
      if (widget.viewerReposted) {
        _pulseController
          ..duration = const Duration(milliseconds: 1500)
          ..repeat(reverse: true);
      } else {
        _pulseController.stop();
        _pulseController.reset();
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final people = widget.reposters;
    // When the viewer reposted but the backend hasn't echoed them back yet,
    // still show the stack so the pop-in has a home.
    final showStack = people.isNotEmpty || widget.viewerReposted;
    // Label names the first (followed-first) reposter. A gym-acted repost
    // keeps its member as the name and only appends "via <gym>" — the
    // console's gymActor names the viewer's *own* slot, never other
    // members' reposts.
    final lead = people.isNotEmpty ? people.first : null;
    final leadLabel = lead != null
        ? (lead.displayName.isNotEmpty
              ? lead.displayName
              : (lead.username ?? ''))
        : (widget.gymActor?.name ?? widget.username);
    final viaGym =
        lead?.gymContext?.name ??
        (widget.viewerReposted ? widget.gymActor?.name : null);
    final leadVerifiedGym = lead?.gymContext;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AnimatedSwitcher(
        // Use a stable key based ONLY on viewerReposted — the reposter count
        // changing is a normal data update, not a structural swap that should
        // reset the viewer's pulse animation.
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
            ),
            child: child,
          ),
        ),
        // Stable key: only re-animates when viewerReposted toggles,
        // not when the reposters list updates.
        child: Row(
          key: ValueKey('repost-${widget.viewerReposted}'),
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ScaleTransition(
                scale: _pulseAnimation,
                child: Icon(
                  LucideIcons.repeat2,
                  size: 14,
                  color: buddyGreenText(context),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (showStack) ...[
                        _buildStackedAvatars(context, people),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                viaGym != null
                                    ? '$leadLabel via $viaGym reposted'
                                    : '$leadLabel reposted',
                                key: const ValueKey('repost-label'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: buddyGreenText(context),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (leadVerifiedGym?.isVerified ?? false) ...[
                              const SizedBox(width: 4),
                              VerifiedGymBadge(
                                verified: true,
                                tier: leadVerifiedGym!.tier,
                                size: 13,
                              ),
                            ] else if (lead == null &&
                                (widget.gymActor?.isVerified ?? false)) ...[
                              const SizedBox(width: 4),
                              VerifiedGymBadge(
                                verified: widget.gymActor!.isVerified,
                                tier: widget.gymActor!.tier,
                                size: 13,
                              ),
                            ],
                          ],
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

  Widget _buildStackedAvatars(BuildContext context, List<ReposterData> people) {
    final gymActor = widget.gymActor;
    // Keep a slot for the viewer whenever the repost state is active, even if
    // an older feed payload has not included an avatar URL yet. Avatar then
    // falls back to the viewer's initial instead of disappearing on a light
    // surface or during the optimistic update.
    final viewerSlot =
        gymActor != null ||
        widget.viewerReposted ||
        (widget.viewerAvatarUrl ?? '').isNotEmpty;
    // Skip a backend echo of the viewer — the animated slot below owns it.
    // Compare ids first (what the server sends); fall back to the avatar
    // for payloads that predate the id comparison on the web.
    final viewerId = widget.viewerUserId ?? '';
    final filtered = people.where((r) {
      final id = r.userId ?? '';
      if (viewerId.isNotEmpty && id.isNotEmpty) return id != viewerId;
      return !viewerSlot || r.avatarUrl != widget.viewerAvatarUrl;
    }).toList();
    final visible = filtered.take(3).toList();
    final overflow = filtered.length - visible.length;
    // Width grows with the slot count; the viewer slot reserves space while
    // scaled to 0 so the exit animation doesn't reflow the row.
    final extra = (overflow > 0 ? 1 : 0) + (viewerSlot ? 1 : 0);
    final slotCount = visible.length + extra;
    return SizedBox(
      height: 24,
      width: (slotCount - 1) * 14.0 + 24,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: i * 14.0,
              child: Avatar(
                src: visible[i].avatarUrl,
                alt: visible[i].displayName,
                size: AvatarSize.xs,
                verificationStatus: visible[i].verificationStatus,
              ),
            ),
          if (overflow > 0)
            Positioned(
              left: visible.length * 14.0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: BuddyColors.surfaceRaised,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: buddyGreenText(context).withValues(alpha: 0.3),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$overflow',
                  style: const TextStyle(
                    color: BuddyColors.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          if (viewerSlot)
            Positioned(
              left: (visible.length + (overflow > 0 ? 1 : 0)) * 14.0,
              child: AnimatedScale(
                scale: widget.viewerReposted ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                child: AnimatedOpacity(
                  opacity: widget.viewerReposted ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    key: const ValueKey('viewer-repost-avatar'),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      shape: BoxShape.circle,
                      border: Border.all(color: buddyGreenText(context), width: 1.5),
                    ),
                    child: gymActor != null
                        ? Container(
                            key: const ValueKey('viewer-repost-avatar'),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: buddyGreenText(context),
                                width: 1.5,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: gymActor.logoUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: gymActor.logoUrl,
                                    width: 24,
                                    height: 24,
                                    fit: BoxFit.cover,
                                    placeholder: (_, _) =>
                                        const SizedBox.shrink(),
                                    errorWidget: (_, _, _) =>
                                        const SizedBox.shrink(),
                                  )
                                : Container(
                                    width: 24,
                                    height: 24,
                                    alignment: Alignment.center,
                                    child: Icon(
                                      LucideIcons.dumbbell,
                                      size: 13,
                                      color: buddyGreenText(context),
                                    ),
                                  ),
                          )
                        : Avatar(
                            src: widget.viewerAvatarUrl,
                            alt: widget.viewerDisplayName ?? '?',
                            size: AvatarSize.xs,
                          ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
