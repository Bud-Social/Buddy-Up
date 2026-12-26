import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/session_provider.dart';
import '../../messaging/providers/messaging_provider.dart';
import '../../../data/models/messaging.dart';
import '../../../data/models/session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/button.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/shimmer_loader.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../shared/navigation/main_header.dart';

class TrainerProfileScreen extends ConsumerWidget {
  final String username;
  const TrainerProfileScreen({super.key, required this.username});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainerAsync = ref.watch(trainerProvider(username));
    final reviewsAsync = ref.watch(trainerReviewsProvider(username));
    return Scaffold(
      appBar: const MainAppBar(title: 'Trainer Profile'),
      body: trainerAsync.when(
        data: (trainer) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    Avatar(
                      src: trainer.avatarUrl,
                      alt: trainer.displayName,
                      size: AvatarSize.xl,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      trainer.displayName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (trainer.location.isNotEmpty)
                      Text(
                        trainer.location,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.star,
                          color: Colors.amber,
                          size: 20,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${trainer.averageRating.toStringAsFixed(1)} (${trainer.reviewCount} reviews)',
                        ),
                        const SizedBox(width: 16),
                        Icon(
                          LucideIcons.dumbbell,
                          size: 18,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text('${trainer.sessionCount} sessions'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (trainer.isCertified ||
                  trainer.endorsedByGyms.isNotEmpty ||
                  trainer.servingLabel != null ||
                  trainer.distanceLabel != null) ...[
                if (trainer.isCertified)
                  Row(
                    children: [
                      Icon(
                        LucideIcons.badgeCheck,
                        size: 18,
                        color: buddyGreenText(context),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Certified',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: buddyGreenText(context),
                        ),
                      ),
                    ],
                  ),
                if (trainer.servingLabel != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        LucideIcons.mapPin,
                        size: 18,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Serving at ${trainer.servingLabel}'),
                      ),
                    ],
                  ),
                ],
                if (trainer.distanceLabel != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        LucideIcons.navigation,
                        size: 16,
                        color: buddyGreenText(context),
                      ),
                      const SizedBox(width: 8),
                      Text(trainer.distanceLabel!),
                    ],
                  ),
                ],
                if (trainer.endorsedByGyms.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Endorsed by',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  for (final gym in trainer.endorsedByGyms)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Avatar(
                            src: gym.logoUrl,
                            alt: gym.name,
                            size: AvatarSize.sm,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  gym.name.isNotEmpty ? gym.name : gym.handle,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (gym.handle.isNotEmpty)
                                  Text(
                                    '@${gym.handle}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 16),
              ],
              if (trainer.bio.isNotEmpty) ...[
                const Text(
                  'About',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(trainer.bio, style: const TextStyle(height: 1.5)),
                const SizedBox(height: 16),
              ],
              if (trainer.specialties.isNotEmpty) ...[
                const Text(
                  'Specialties',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: trainer.specialties
                      .map(
                        (s) => Chip(
                          label: Text(s),
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
              ],
              if (trainer.certifications.isNotEmpty) ...[
                const Text(
                  'Certifications',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...trainer.certifications.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.badgeCheck,
                          size: 16,
                          color: buddyGreenText(context),
                        ),
                        const SizedBox(width: 8),
                        Text(c),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Text(
                    'Experience: ',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text('${trainer.experienceYears} years'),
                  const Spacer(),
                  if (trainer.hourlyRate > 0)
                    Text(
                      '\$${trainer.hourlyRate.toStringAsFixed(0)}/hr',
                      style: TextStyle(
                        color: buddyGreenText(context),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _AvailabilityPreview(username: trainer.username),
              _PortfolioSection(username: trainer.username),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: BuddyButton(
                      label: 'Book Session',
                      icon: LucideIcons.calendarDays,
                      onPressed: () =>
                          context.push('/book/${trainer.username}'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: BuddyButton(
                      label: 'Message',
                      variant: BuddyButtonVariant.outline,
                      icon: LucideIcons.messageCircle,
                      onPressed: () async {
                        try {
                          final repo = ref.read(messagingRepositoryProvider);
                          final result = await repo.startConversation({
                            'participants': [trainer.username],
                          });
                          final data = result['data'] as Map<String, dynamic>;
                          final convo = Conversation.fromJson(data);
                          ref
                              .read(conversationsProvider.notifier)
                              .updateConversation(convo);
                          if (context.mounted) {
                            context.push('/messages/${convo.id}');
                          }
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Failed to start conversation'),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              const Text(
                'Reviews',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              reviewsAsync.when(
                data: (reviews) {
                  if (reviews.isEmpty) {
                    return Text(
                      'No reviews yet',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    );
                  }
                  return Column(
                    children: reviews
                        .map(
                          (r) => Card(
                            color: Theme.of(context).colorScheme.surface,
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Text(
                                  r.reviewerUsername[0].toUpperCase(),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Text(r.reviewerUsername),
                                  const SizedBox(width: 8),
                                  ...List.generate(
                                    5,
                                    (i) => Icon(
                                      i < r.rating
                                          ? LucideIcons.star
                                          : LucideIcons.star,
                                      size: 14,
                                      color: Colors.amber,
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: r.comment != null
                                  ? Text(r.comment!)
                                  : null,
                              trailing: Text(
                                _formatDate(r.createdAt),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
                loading: () => const SizedBox(
                  height: 40,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Text('$e'),
              ),
            ],
          ),
        ),
        loading: () => const ShimmerDetail(),
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(trainerProvider(username)),
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.month}/${dt.day}/${dt.year}';
  }
}

/// The trainer's weekly availability phases, with the activity each slot
/// offers and any listed member/guest rates.
class _AvailabilityPreview extends ConsumerWidget {
  final String username;
  const _AvailabilityPreview({required this.username});

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final async = ref.watch(trainerAvailabilityProvider(username));
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (slots) {
        if (slots.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Weekly slots',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final slot in slots)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: buddyGreenText(context).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: buddyGreenText(context).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_days[slot.dayOfWeek.clamp(0, 6)]} '
                          '${slot.startTime}–${slot.endTime}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          [
                            slot.activityLabel.isNotEmpty
                                ? slot.activityLabel
                                : slot.activity,
                            slot.modeLabel.isNotEmpty
                                ? slot.modeLabel
                                : slot.mode,
                            if (slot.memberRate != null)
                              'member ${slot.memberRate}',
                            if (slot.guestRate != null)
                              'guest ${slot.guestRate}',
                          ].join(' · '),
                          style: TextStyle(
                            fontSize: 9,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Experience and outcome numbers: gyms served (with tenure), sessions,
/// lives, activity categories and, for the professional themselves, client
/// retention and completion. Hides until the endpoint answers.
class _PortfolioSection extends ConsumerWidget {
  final String username;
  const _PortfolioSection({required this.username});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final async = ref.watch(trainerAnalyticsProvider(username));
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (data) {
        final gyms = (data['gyms'] as List?) ?? const [];
        final categories = (data['categories'] as List?) ?? const [];
        final sessions = (data['sessions_completed'] as num?)?.toInt() ?? 0;
        if (gyms.isEmpty && categories.isEmpty && sessions == 0) {
          return const SizedBox.shrink();
        }
        final retention = (data['retention_rate'] as num?)?.toDouble();
        final completion = (data['completion_rate'] as num?)?.toDouble();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Text(
              'Experience & performance',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _tile(
                  context,
                  'Gyms served',
                  '${data['gyms_served'] ?? gyms.length}',
                ),
                _tile(
                  context,
                  'Days on gyms',
                  '${data['member_for_days'] ?? 0}',
                ),
                _tile(context, 'Sessions', '$sessions'),
                _tile(
                  context,
                  'Lives hosted',
                  '${data['lives_hosted'] ?? 0}',
                ),
                if (retention != null)
                  _tile(
                    context,
                    'Client retention',
                    '${(retention * 100).round()}%',
                  ),
                if (completion != null)
                  _tile(
                    context,
                    'Completion',
                    '${(completion * 100).round()}%',
                  ),
              ],
            ),
            if (gyms.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final gym in gyms.whereType<Map>())
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    children: [
                      Icon(
                        Icons.fitness_center,
                        size: 12,
                        color: buddyGreenText(context),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${gym['name']} · ${gym['role']}',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        '${gym['days']} days',
                        style: TextStyle(
                          fontSize: 10,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (categories.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final category in categories.whereType<Map>())
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: buddyGreenText(context).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${category['activity']} · ${category['sessions']}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: buddyGreenText(context),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _tile(BuildContext context, String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 108,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: BuddyColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: buddyGreenText(context),
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
