import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/gym.dart';
import '../../../data/models/marketplace.dart';
import '../../../data/models/session.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../marketplace/providers/marketplace_provider.dart';
import '../../sessions/providers/session_provider.dart';
import '../../sessions/widgets/availability_editor.dart';
import '../providers/gym_provider.dart';

/// ── Sessions tab ──────────────────────────────────────────────────────────
///
/// The viewer's own bookings at this gym, plus the gym's open sessions
/// (roster trainers' bookable availability). Booking through a slot opens
/// the existing BookingScreen prefilled with that trainer.
class GymSessionsTab extends ConsumerWidget {
  final String slug;
  final Gym gym;
  const GymSessionsTab({super.key, required this.slug, required this.gym});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mineAsync = ref.watch(mySessionsProvider);
    final trainersAsync = ref.watch(gymTrainersProvider(slug));
    final cs = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(mySessionsProvider);
        ref.invalidate(gymTrainersProvider(slug));
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            'Your bookings at ${gym.name}',
            style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          mineAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: PageLoader(fullScreen: false),
            ),
            error: (e, _) => Text(
              apiErrorMessage(e, fallback: 'Could not load your bookings.'),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
            ),
            data: (sessions) {
              // Bookings with this gym's roster trainers (serving/roster is
              // resolved server-side for the directory; here we match on
              // the trainer usernames the gym tab loaded).
              final trainerNames = trainersAsync.value
                      ?.map((t) => t.username.toLowerCase())
                      .toSet() ??
                  const <String>{};
              final mine = sessions
                  .where((s) => trainerNames.contains(s.trainerUsername.toLowerCase()))
                  .toList();
              if (mine.isEmpty) {
                return Text(
                  'No bookings here yet — pick a trainer below to book your first session.',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                );
              }
              return Column(
                children: [
                  for (final s in mine)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_today_outlined, size: 18),
                      title: Text(
                        '${s.sessionType} with ${s.trainerUsername}',
                        style: TextStyle(color: cs.onSurface, fontSize: 14),
                      ),
                      subtitle: Text(
                        '${s.scheduledDate} ${s.scheduledTime}'.trim(),
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                      ),
                      trailing: Text(
                        s.status,
                        style: TextStyle(color: buddyGreenText(context), fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Text(
            'Open sessions at ${gym.name}',
            style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          trainersAsync.when(
            loading: () => const PageLoader(fullScreen: false),
            error: (e, _) => ErrorView(
              message: apiErrorMessage(e, fallback: 'Could not load trainers.'),
              onRetry: () => ref.invalidate(gymTrainersProvider(slug)),
            ),
            data: (trainers) {
              if (trainers.isEmpty) {
                return Text(
                  'No trainers are offering sessions here yet.',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                );
              }
              return Column(
                children: [
                  for (final t in trainers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Avatar(src: t.avatarUrl, alt: t.displayName, size: AvatarSize.md),
                      title: Text(t.displayName, style: TextStyle(color: cs.onSurface, fontSize: 14)),
                      subtitle: Text(
                        t.specialties.isEmpty ? t.username : t.specialties.take(2).join(' · '),
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => context.push('/trainers/${t.username}'),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Trainers tied to a gym: roster (trainer membership) ∪ serving gym,
/// resolved by the backend `?gym=` directory filter.
final gymTrainersProvider =
    FutureProvider.family<List<TrainerProfile>, String>((ref, slug) async {
  final repo = ref.watch(sessionRepositoryProvider);
  final raw = await repo.getTrainers(0, 50, gym: slug);
  final data = raw['data'];
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => TrainerProfile.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
  return const [];
});

/// ── Coaches & Practitioners tab ───────────────────────────────────────────
///
/// Role filter chips (All/Coaches/Trainers/Practitioners/Therapists),
/// endorsed + available-this-week toggles, and — per person — an expandable
/// monthly calendar. Tapping a day with availability opens the slot sheet
/// with member vs non-member charges and a Book action.
class GymCoachesTab extends ConsumerStatefulWidget {
  final String slug;
  final Gym gym;
  const GymCoachesTab({super.key, required this.slug, required this.gym});

  @override
  ConsumerState<GymCoachesTab> createState() => _GymCoachesTabState();
}

class _GymCoachesTabState extends ConsumerState<GymCoachesTab> {
  String? _role; // null = all
  bool _endorsedOnly = false;
  bool _availableOnly = false;
  String? _expandedUsername;

  static const _roleChips = <(String?, String)>[
    (null, 'All'),
    ('coach', 'Coaches'),
    ('trainer', 'Trainers'),
    ('practitioner', 'Practitioners'),
    ('therapist', 'Therapists'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final trainersAsync = ref.watch(_gymCoachesProvider(_GymCoachesQuery(
      slug: widget.slug,
      role: _role,
      endorsed: _endorsedOnly,
    )));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final (value, label) in _roleChips)
                    ChoiceChip(
                      label: Text(label),
                      selected: _role == value,
                      onSelected: (_) => setState(() => _role = value),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Endorsed by this gym'),
                    selected: _endorsedOnly,
                    onSelected: (v) => setState(() => _endorsedOnly = v),
                  ),
                  FilterChip(
                    label: const Text('Available this week'),
                    selected: _availableOnly,
                    onSelected: (v) => setState(() => _availableOnly = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: trainersAsync.when(
            loading: () => const PageLoader(),
            error: (e, _) => ErrorView(
              message: apiErrorMessage(e, fallback: 'Could not load coaches.'),
              onRetry: () => ref.invalidate(_gymCoachesProvider(_GymCoachesQuery(
                slug: widget.slug,
                role: _role,
                endorsed: _endorsedOnly,
              ))),
            ),
            data: (trainers) {
              final visible = _availableOnly
                  ? trainers.where((t) => t.isAvailable).toList()
                  : trainers;
              if (visible.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No ${(_role ?? '').isEmpty ? '' : '$_role '}professionals listed here yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: visible.length,
                itemBuilder: (_, i) {
                  final t = visible[i];
                  final expanded = _expandedUsername == t.username;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    color: cs.surface,
                    child: Column(
                      children: [
                        ListTile(
                          leading: Avatar(src: t.avatarUrl, alt: t.displayName, size: AvatarSize.md),
                          title: Text(
                            t.displayName,
                            style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: Text(
                            [
                              if (t.professionalRole.isNotEmpty) t.professionalRole,
                              if (t.specialties.isNotEmpty) t.specialties.take(2).join(' · '),
                              if (t.isAvailable) 'Available this week',
                            ].join(' · '),
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (t.endorsedGymNames.contains(widget.gym.name))
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Icon(Icons.verified, size: 16, color: buddyGreenText(context)),
                                ),
                              if (const {'owner', 'co_owner'}
                                  .contains(widget.gym.membershipRole))
                                IconButton(
                                  key: ValueKey('edit-slots-${t.username}'),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Edit availability',
                                  icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                                  onPressed: () => showModalBottomSheet<void>(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Theme.of(context).colorScheme.surface,
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                                    ),
                                    builder: (_) => Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        16, 16, 16,
                                        MediaQuery.of(context).viewInsets.bottom + 16,
                                      ),
                                      child: SingleChildScrollView(
                                        child: AvailabilityEditor(username: t.username),
                                      ),
                                    ),
                                  ),
                                ),
                              Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 20),
                            ],
                          ),
                          onTap: () => setState(
                            () => _expandedUsername = expanded ? null : t.username,
                          ),
                        ),
                        if (expanded)
                          _TrainerMonthCalendar(
                            username: t.username,
                            displayName: t.displayName,
                            isGymMember: widget.gym.isMember,
                            hourlyRate: t.hourlyRate,
                            currency: t.currency,
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _GymCoachesQuery {
  final String slug;
  final String? role;
  final bool endorsed;
  const _GymCoachesQuery({required this.slug, this.role, this.endorsed = false});

  @override
  bool operator ==(Object other) =>
      other is _GymCoachesQuery &&
      other.slug == slug &&
      other.role == role &&
      other.endorsed == endorsed;

  @override
  int get hashCode => Object.hash(slug, role, endorsed);

  @override
  String toString() => 'GymCoachesQuery($slug,$role,$endorsed)';
}

final _gymCoachesProvider =
    FutureProvider.family<List<TrainerProfile>, _GymCoachesQuery>((ref, q) async {
  final repo = ref.watch(sessionRepositoryProvider);
  final raw = await repo.getTrainers(
    0,
    50,
    tab: q.role,
    endorsed: q.endorsed ? true : null,
    gym: q.slug,
  );
  final data = raw['data'];
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => TrainerProfile.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
  return const [];
});

/// Monthly availability calendar for one trainer: days with weekly
/// availability get a dot; tapping one opens the slot sheet.
class _TrainerMonthCalendar extends ConsumerStatefulWidget {
  final String username;
  final String displayName;
  final bool isGymMember;
  final double hourlyRate;
  final String currency;

  const _TrainerMonthCalendar({
    required this.username,
    required this.displayName,
    required this.isGymMember,
    required this.hourlyRate,
    required this.currency,
  });

  @override
  ConsumerState<_TrainerMonthCalendar> createState() => _State();
}

class _State extends ConsumerState<_TrainerMonthCalendar> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  Set<int> _availableWeekdays(List<AvailabilitySlot> slots) =>
      slots.where((s) => !s.isBooked).map((s) => s.dayOfWeek).toSet();

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final availAsync = ref.watch(trainerAvailabilityProvider(widget.username));
    return availAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: PageLoader(fullScreen: false),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          apiErrorMessage(e, fallback: 'Could not load availability.'),
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        ),
      ),
      data: (slots) {
        final weekdays = _availableWeekdays(slots);
        final first = DateTime(_month.year, _month.month, 1);
        final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
        // Monday-first offset (Dart weekday: Mon=1 … Sun=7).
        final offset = first.weekday - 1;
        final today = DateTime.now();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, size: 18),
                    onPressed: () => _shiftMonth(-1),
                    tooltip: 'Previous month',
                  ),
                  Expanded(
                    child: Text(
                      DateFormat.MMMM().format(_month),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, size: 18),
                    onPressed: () => _shiftMonth(1),
                    tooltip: 'Next month',
                  ),
                ],
              ),
              Row(
                children: [
                  for (final d in const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'])
                    Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 7,
                childAspectRatio: 1,
                children: [
                  for (var i = 0; i < offset; i++) const SizedBox(),
                  for (var day = 1; day <= daysInMonth; day++)
                    _dayCell(day, weekdays, today, first),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tap a highlighted day to see slots & charges.',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _dayCell(int day, Set<int> weekdays, DateTime today, DateTime first) {
    final date = DateTime(first.year, first.month, day);
    // Backend availability: 0=Mon … 6=Sun.
    final weekday0 = date.weekday - 1;
    final hasSlots = weekdays.contains(weekday0);
    final isPast = date.isBefore(DateTime(today.year, today.month, today.day));
    final tappable = hasSlots && !isPast;
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      key: ValueKey('cal-day-$day'),
      onTap: tappable ? () => _openSlots(date) : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: tappable ? BuddyColors.green.withValues(alpha: 0.15) : null,
          borderRadius: BorderRadius.circular(8),
          border: date.day == today.day &&
                  date.month == today.month &&
                  date.year == today.year
              ? Border.all(color: buddyGreenText(context))
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$day',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isPast
                    ? cs.onSurfaceVariant.withValues(alpha: 0.4)
                    : cs.onSurface,
              ),
            ),
            if (hasSlots && !isPast)
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: buddyGreenText(context),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSlots(DateTime date) async {
    final slotsAsync =
        ref.read(trainerAvailabilityProvider(widget.username));
    final slots = slotsAsync.value ?? const <AvailabilitySlot>[];
    final weekday0 = date.weekday - 1;
    final daySlots = slots
        .where((s) => s.dayOfWeek == weekday0 && !s.isBooked)
        .toList();
    if (!mounted) return;
    final cs = Theme.of(context).colorScheme;
    final memberRate = widget.hourlyRate;
    final nonMemberRate = widget.hourlyRate > 0 ? widget.hourlyRate * 1.5 : 0.0;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.displayName} — ${DateFormat.MMMd().format(date)}',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.isGymMember
                    ? 'Member rate: ${widget.currency} ${memberRate.toStringAsFixed(memberRate == memberRate.roundToDouble() ? 0 : 2)}/hr · Non-member: ${widget.currency} ${nonMemberRate.toStringAsFixed(nonMemberRate == nonMemberRate.roundToDouble() ? 0 : 2)}/hr'
                    : 'Non-member rate: ${widget.currency} ${nonMemberRate.toStringAsFixed(nonMemberRate == nonMemberRate.roundToDouble() ? 0 : 2)}/hr · Members pay ${widget.currency} ${memberRate.toStringAsFixed(memberRate == memberRate.roundToDouble() ? 0 : 2)}/hr',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 12),
              if (daySlots.isEmpty)
                Text(
                  'No open slots this day.',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in daySlots)
                      ActionChip(
                        key: ValueKey('slot-${s.id}'),
                        label: Text(
                          '${s.startTime} – ${s.endTime}'
                          '${s.activity != 'general' ? ' · ${s.activityLabel.isNotEmpty ? s.activityLabel : s.activity}' : ''}',
                        ),
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          context.push('/trainers/${widget.username}/book');
                        },
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ── Programmes & Meal Plans tab ───────────────────────────────────────────
class GymOfferingsTab extends ConsumerWidget {
  final String slug;
  final Gym gym;
  const GymOfferingsTab({super.key, required this.slug, required this.gym});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final plansAsync = ref.watch(_gymMealPlansProvider(slug));
    final programmesAsync = ref.watch(_gymProgrammesProvider(slug));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          'Meal plans',
          style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 8),
        plansAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (e, _) => Text(
            apiErrorMessage(e, fallback: 'Could not load meal plans.'),
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
          data: (plans) {
            if (plans.isEmpty) {
              return Text(
                'No meal plans from this gym yet.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              );
            }
            return Column(
              children: [
                for (final p in plans)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.restaurant_outlined, size: 20),
                    title: Text(p.title, style: TextStyle(color: cs.onSurface, fontSize: 14)),
                    subtitle: Text(
                      [p.dietType, if (p.durationWeeks > 0) '${p.durationWeeks} weeks'].join(' · '),
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => context.push('/marketplace/meal-plans/${p.id}'),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Programmes',
          style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 8),
        programmesAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (e, _) => Text(
            apiErrorMessage(e, fallback: 'Could not load programmes.'),
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
          data: (programmes) {
            if (programmes.isEmpty) {
              return Text(
                'No training programmes from this gym yet.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              );
            }
            return Column(
              children: [
                for (final p in programmes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.fitness_center_outlined, size: 20),
                    title: Text(p.title, style: TextStyle(color: cs.onSurface, fontSize: 14)),
                    subtitle: Text(
                      [p.category, if (p.durationWeeks > 0) '${p.durationWeeks} weeks'].join(' · '),
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => context.push('/marketplace/programmes/${p.id}'),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

final _gymMealPlansProvider =
    FutureProvider.family<List<MealPlan>, String>((ref, slug) async {
  final repo = ref.watch(marketplaceRepositoryProvider);
  final raw = await repo.getMealPlans(gym: slug);
  final data = raw['data'];
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => MealPlan.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
  return const [];
});

final _gymProgrammesProvider =
    FutureProvider.family<List<TrainingProgramme>, String>((ref, slug) async {
  final repo = ref.watch(marketplaceRepositoryProvider);
  final raw = await repo.getProgrammes(gym: slug);
  final data = raw['data'];
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => TrainingProgramme.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
  return const [];
});

/// ── Shop tab ──────────────────────────────────────────────────────────────
class GymShopTab extends ConsumerWidget {
  final String slug;
  final Gym gym;
  const GymShopTab({super.key, required this.slug, required this.gym});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final shopsAsync = ref.watch(gymShopsProvider(slug));
    return shopsAsync.when(
      loading: () => const PageLoader(),
      error: (e, _) => ErrorView(
        message: apiErrorMessage(e, fallback: 'Could not load the gym shop.'),
        onRetry: () => ref.invalidate(gymShopsProvider(slug)),
      ),
      data: (shops) {
        if (shops.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No shop is linked to ${gym.name} yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            for (final entry in shops) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.storefront_outlined, size: 20),
                title: Text(
                  entry.shopName,
                  style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
                ),
                trailing: TextButton(
                  onPressed: () => context.push('/marketplace/shops/${entry.shopHandle}'),
                  child: const Text('Open shop'),
                ),
              ),
              if (entry.products.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'No products listed yet.',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                )
              else
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.85,
                  children: [
                    for (final p in entry.products)
                      InkWell(
                        onTap: () => context.push('/marketplace/products/${p.id}'),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: p.imageUrl.isNotEmpty
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          p.imageUrl,
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
                                        ),
                                      )
                                    : const Icon(Icons.inventory_2_outlined, size: 28),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                p.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: cs.onSurface, fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                p.priceLabel,
                                style: TextStyle(color: buddyGreenText(context), fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 16),
            ],
          ],
        );
      },
    );
  }
}

class GymShopEntry {
  final String shopName;
  final String shopHandle;
  final List<({String id, String name, String imageUrl, String priceLabel})> products;
  const GymShopEntry({required this.shopName, required this.shopHandle, required this.products});
}

final gymShopsProvider =
    FutureProvider.family<List<GymShopEntry>, String>((ref, slug) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getGymShops(slug);
  final data = raw['data'];
  if (data is! List) return const [];
  return [
    for (final e in data.whereType<Map>())
      GymShopEntry(
        shopName: (e['shop'] as Map?)?['name']?.toString() ?? 'Shop',
        shopHandle: (e['shop'] as Map?)?['handle']?.toString() ?? '',
        products: [
          for (final p in ((e['products'] as List?) ?? const []).whereType<Map>())
            (
              id: p['id']?.toString() ?? '',
              name: p['name']?.toString() ?? '',
              imageUrl: (p['image_url'] ?? p['image'] ?? '').toString(),
              priceLabel: _priceLabel(p),
            ),
        ],
      ),
  ];
});

String _priceLabel(Map p) {
  final artifacts = p['price_artifacts'];
  if (artifacts is Map && artifacts.isNotEmpty) {
    return artifacts.entries.map((e) => '${e.value} ${e.key}').join(' · ');
  }
  final price = p['price'] ?? p['price_amount'];
  if (price != null) return '$price KSh';
  return '';
}
