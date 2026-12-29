import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/models/live.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/live_parse.dart';
import 'host_live_menu.dart';
import 'live_card_preview.dart';

/// Gradient pairs (from the Buddy palette) hashed by category so each
/// category gets a stable, distinct thumbnail.
const List<List<Color>> liveCategoryGradients = [
  [BuddyColors.green, BuddyColors.electric],
  [BuddyColors.blue, BuddyColors.green],
  [BuddyColors.orange, BuddyColors.red],
  [BuddyColors.gold, BuddyColors.orange],
  [BuddyColors.electric, BuddyColors.blue],
  [BuddyColors.greenDeep, BuddyColors.green],
];

List<Color> liveCategoryGradient(String seed) {
  final key = seed.trim().isEmpty ? 'live' : seed.trim().toLowerCase();
  var hash = 0;
  for (final unit in key.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return liveCategoryGradients[hash % liveCategoryGradients.length];
}

/// 'Starts in 2h' style countdown label for a scheduled live.
String liveStartsInLabel(DateTime scheduled, DateTime now) {
  final diff = scheduled.difference(now);
  if (diff.isNegative || diff == Duration.zero) return 'Starting now';
  if (diff.inMinutes < 1) return 'Starts in <1m';
  if (diff.inMinutes < 60) return 'Starts in ${diff.inMinutes}m';
  final hours = (diff.inMinutes / 60).ceil();
  if (hours < 48) return 'Starts in ${hours}h';
  return 'Starts in ${(diff.inMinutes / 1440).ceil()}d';
}

/// Replay duration derived from started/ended timestamps (the API carries
/// no dedicated duration field), formatted `m:ss` / `h:mm:ss`.
String? liveReplayDurationLabel(BuddyLive live) {
  final start = DateTime.tryParse(live.startedAt ?? '');
  final end = DateTime.tryParse(live.endedAt ?? '');
  if (start == null || end == null) return null;
  final diff = end.difference(start);
  if (diff.isNegative) return null;
  final total = diff.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
  return '$m:$ss';
}

class LiveCard extends StatefulWidget {
  final BuddyLive live;
  final VoidCallback? onTap;
  final Future<void> Function(String liveId)? onRsvp;

  /// True when the signed-in user hosts this live: a long-press opens the
  /// host menu (end/share/copy). Viewers' long-presses do nothing.
  final bool isHost;

  /// Host-menu actions (also shown when [isHost] and a callback is set).
  /// Callbacks usually confirm first, then call `endLive(save_replay)`.
  final VoidCallback? onEndWithReplay;
  final VoidCallback? onEndWithoutReplay;
  final VoidCallback? onShareLive;
  final VoidCallback? onCopyLiveLink;

  /// Fetch preview credentials for an active live (subscribe-only).
  /// When set and the live is running, the card thumbnail shows a live
  /// video preview instead of the static gradient.
  final Future<LiveKitPreviewCredentials?> Function(String liveId)? fetchPreview;

  const LiveCard({
    super.key,
    required this.live,
    this.onTap,
    this.onRsvp,
    this.isHost = false,
    this.onEndWithReplay,
    this.onEndWithoutReplay,
    this.onShareLive,
    this.onCopyLiveLink,
    this.fetchPreview,
  });

  @override
  State<LiveCard> createState() => _LiveCardState();
}

class _LiveCardState extends State<LiveCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  BuddyLive get live => widget.live;

  bool get _hasFee =>
      (live.artifactFee?.isNotEmpty ?? false) && live.artifactFee != null;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (live.status == 'live') _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant LiveCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (live.status == 'live' && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (live.status != 'live' && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLive = live.status == 'live';
    final isScheduled = live.status == 'scheduled';
    final processing = isReplayProcessing(live);
    final watermarkLabel = watermarkChipLabel(live);
    final isReplay = !isLive && !isScheduled;
    final duration = isReplay && !processing
        ? liveReplayDurationLabel(live)
        : null;
    final gradient = liveCategoryGradient(
      live.category.isNotEmpty ? live.category : live.liveType,
    );
    final scheduledAt = live.scheduledFor != null
        ? DateTime.tryParse(live.scheduledFor!)
        : null;
    // Tap is disabled only while a saved replay is still processing,
    // whatever the caller wired up.
    final effectiveOnTap = processing ? null : widget.onTap;

    return GestureDetector(
      onTap: effectiveOnTap,
      onLongPress: widget.isHost &&
              (widget.onEndWithReplay != null ||
                  widget.onEndWithoutReplay != null ||
                  widget.onShareLive != null ||
                  widget.onCopyLiveLink != null)
          ? () => showHostLiveMenu(
              context,
              live: live,
              onEndWithReplay: widget.onEndWithReplay ?? () {},
              onEndWithoutReplay: widget.onEndWithoutReplay ?? () {},
              onShare: widget.onShareLive ?? () {},
              onCopyLink: widget.onCopyLiveLink ?? () {},
            )
          : null,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                if (isLive && widget.fetchPreview != null)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    child: LiveCardPreview(
                      liveId: live.id,
                      isLive: isLive,
                      gradient: gradient,
                      hostAvatar: live.host.avatarUrl,
                      hostName: live.host.displayName,
                      fetchPreview: widget.fetchPreview!,
                    ),
                  )
                else
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    child: Container(
                      height: 180,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: gradient,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          isReplay ? Icons.play_circle_fill : Icons.videocam,
                          size: 52,
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: _statusBadge(
                    cs,
                    isLive: isLive,
                    isScheduled: isScheduled,
                  ),
                ),
                if (isScheduled && scheduledAt != null)
                  Positioned(
                    top: 44,
                    left: 12,
                    child: _chip(
                      icon: Icons.schedule,
                      text: liveStartsInLabel(scheduledAt, DateTime.now()),
                    ),
                  ),
                if (processing)
                  Positioned(
                    top: 44,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: BuddyColors.gold,
                            ),
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Processing replay…',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (isLive)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _chip(
                      icon: Icons.visibility,
                      text: '${live.viewerCount}',
                    ),
                  ),
                if (!isLive && !isScheduled && watermarkLabel != null)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _chip(
                      icon: Icons.water_drop_outlined,
                      text: watermarkLabel,
                    ),
                  ),
                if (isReplay && !processing)
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.45),
                        ),
                        child: const Icon(
                          Icons.play_arrow,
                          size: 28,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                if (duration != null)
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: _chip(icon: Icons.play_arrow, text: duration),
                  ),
                if (live.category.isNotEmpty)
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: _chip(
                      icon: Icons.label,
                      text: live.category.replaceAll('_', ' '),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _hostAvatarRing(cs, gradient),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                live.title,
                                style: TextStyle(
                                  color: cs.onSurface,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_hasFee) ...[
                              const SizedBox(width: 6),
                              const Text(
                                '💰 Paid',
                                style: TextStyle(
                                  color: BuddyColors.gold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          live.host.displayName,
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (isScheduled && scheduledAt != null)
                          Text(
                            '${liveStartsInLabel(scheduledAt, DateTime.now())} · '
                            '${DateFormat.MMMd().add_jm().format(scheduledAt)}',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                        else if (isLive)
                          Text(
                            live.viewerCount > 0
                                ? '${live.viewerCount} watching now'
                                : 'Live now',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          )
                        else if (processing)
                          Text(
                            'Replay is being prepared',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          )
                        else if (watermarkLabel != null)
                          Text(
                            watermarkLabel,
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          )
                        else if (duration != null)
                          Text(
                            'Replay · $duration',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isScheduled)
                    _buildRsvpButton(context)
                  else if (isLive)
                    _buildJoinButton(context, label: 'Join')
                  else if (isReplay && !processing)
                    _buildJoinButton(context, label: 'Watch'),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_horiz, color: cs.onSurfaceVariant, size: 20),
                    padding: EdgeInsets.zero,
                    onSelected: (value) async {
                      switch (value) {
                        case 'copy':
                          if (widget.onCopyLiveLink != null) {
                            widget.onCopyLiveLink!.call();
                          }
                          break;
                        case 'share':
                          if (widget.onShareLive != null) {
                            widget.onShareLive!.call();
                          }
                          break;
                        case 'end_replay':
                          widget.onEndWithReplay?.call();
                          break;
                        case 'end_no_replay':
                          widget.onEndWithoutReplay?.call();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      if (widget.onCopyLiveLink != null)
                        const PopupMenuItem(value: 'copy', child: Text('Copy live link')),
                      if (widget.onShareLive != null)
                        const PopupMenuItem(value: 'share', child: Text('Share')),
                      if (widget.isHost && isLive && widget.onEndWithReplay != null)
                        const PopupMenuItem(value: 'end_replay', child: Text('End live (save replay)')),
                      if (widget.isHost && isLive && widget.onEndWithoutReplay != null)
                        const PopupMenuItem(value: 'end_no_replay', child: Text('End live')),
                      if (widget.onCopyLiveLink == null && widget.onShareLive == null && !(widget.isHost && isLive))
                        const PopupMenuItem(value: 'none', enabled: false, child: Text('No options')),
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

  Widget _statusBadge(
    ColorScheme cs, {
    required bool isLive,
    required bool isScheduled,
  }) {
    if (isLive) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: BuddyColors.red,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _pulse,
              builder: (context, child) {
                return Transform.scale(
                  scale: 0.8 + 0.4 * _pulse.value,
                  child: child,
                );
              },
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 5),
            const Text(
              'LIVE',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }
    if (isScheduled) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: cs.primary,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          'Scheduled',
          style: TextStyle(
            color: cs.onPrimary,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'Replay',
        style: TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _chip({required IconData icon, required String text}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _hostAvatarRing(ColorScheme cs, List<Color> gradient) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(shape: BoxShape.circle, color: cs.surface),
        child: Avatar(
          src: live.host.avatarUrl,
          alt: live.host.displayName,
          size: AvatarSize.md,
        ),
      ),
    );
  }

  Widget _buildJoinButton(BuildContext context, {required String label}) {
    final cs = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: isReplayProcessing(live) ? null : widget.onTap,
      style: FilledButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        minimumSize: const Size(0, 34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }

  Widget _buildRsvpButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (live.hasRsvped) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.primary),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 12, color: cs.primary),
            const SizedBox(width: 4),
            Text(
              'Reminded',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
          ],
        ),
      );
    }
    final label = _hasFee ? 'Commit' : 'Remind me';
    return GestureDetector(
      onTap: () => widget.onRsvp?.call(live.id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: cs.primary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: cs.onPrimary,
          ),
        ),
      ),
    );
  }
}
