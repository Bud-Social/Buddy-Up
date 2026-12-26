import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../providers/session_provider.dart';
import '../../../data/models/session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/navigation/main_header.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/shimmer_loader.dart';
import '../../../shared/widgets/empty_state.dart';

/// A trainer row with its certification / endorsement / serving / distance
/// badges. Extracted so the badge rendering is widget-testable with a
/// fixture without driving the whole paginated list.
class TrainerCard extends StatelessWidget {
  final TrainerProfile trainer;
  final VoidCallback? onTap;

  const TrainerCard({super.key, required this.trainer, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = trainer;
    final cs = Theme.of(context).colorScheme;
    final endorsedNames = t.endorsedGymNames;
    return Card(
      color: cs.surface,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Avatar(src: t.avatarUrl, alt: t.displayName, size: AvatarSize.lg),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            t.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (t.isCertified) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.verified,
                            size: 16,
                            color: buddyGreenText(context),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'Certified',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: buddyGreenText(context),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (t.specialties.isNotEmpty)
                      Text(
                        t.specialties.join(', '),
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    if (endorsedNames.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.badgeCheck,
                            size: 13,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Endorsed by ${endorsedNames.join(', ')}',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (t.servingLabel != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.mapPin,
                            size: 13,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Serving at ${t.servingLabel}',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.star, size: 14, color: Colors.amber),
                        const SizedBox(width: 4),
                        Text(
                          '${t.averageRating.toStringAsFixed(1)} (${t.reviewCount})',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          LucideIcons.dumbbell,
                          size: 14,
                          color: cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${t.sessionCount} sessions',
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (t.distanceLabel != null) ...[
                          const SizedBox(width: 12),
                          Icon(
                            LucideIcons.navigation,
                            size: 13,
                            color: buddyGreenText(context),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            t.distanceLabel!,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (t.hourlyRate > 0)
                Text(
                  '\$${t.hourlyRate.toStringAsFixed(0)}/hr',
                  style: TextStyle(
                    color: buddyGreenText(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class TrainerListScreen extends ConsumerStatefulWidget {
  const TrainerListScreen({super.key});

  @override
  ConsumerState<TrainerListScreen> createState() => _TrainerListScreenState();
}

class _TrainerListScreenState extends ConsumerState<TrainerListScreen> {
  final _scrollCtrl = ScrollController();
  bool _locatingNearby = false;
  String? _nearbyError;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    Future.microtask(
      () => ref.read(paginatedTrainersProvider.notifier).loadMore(),
    );
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      ref.read(paginatedTrainersProvider.notifier).loadMore();
    }
  }

  Future<void> _toggleNearby(bool enable) async {
    final notifier = ref.read(paginatedTrainersProvider.notifier);
    if (!enable) {
      setState(() => _nearbyError = null);
      await notifier.clearNearby();
      return;
    }
    setState(() {
      _locatingNearby = true;
      _nearbyError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Location services are turned off.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location is blocked — allow it in system settings to see nearby '
          'trainers.',
        );
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw Exception(
          'Location permission denied — nearby trainers need your location.',
        );
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      await notifier.setNearbyCoords(pos.latitude, pos.longitude, radiusKm: 25);
    } catch (e) {
      if (!mounted) return;
      // Graceful denial: chip stays off, the reason is shown inline below
      // the filter row instead of an error screen / snackbar-only failure.
      setState(
        () => _nearbyError = e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _locatingNearby = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(paginatedTrainersProvider);
    final notifier = ref.read(paginatedTrainersProvider.notifier);
    final trainers = state.trainers;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: MainAppBar(
        title: 'Trainers',
        showSearch: false,
        actions: [
          TextButton(
            onPressed: () => context.push(
              '/verification/apply?category=${state.tab.applicationCategory}',
            ),
            style: TextButton.styleFrom(
              foregroundColor: buddyGreenText(context),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              state.tab.becomeLabel,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<TrainerTab>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                  segments: [
                    for (final tab in TrainerTab.values)
                      ButtonSegment<TrainerTab>(
                        value: tab,
                        label: Text(tab.pluralLabel),
                      ),
                  ],
                  selected: {state.tab},
                  onSelectionChanged: (selection) {
                    if (selection.isEmpty) return;
                    setState(() => _nearbyError = null);
                    notifier.setTab(selection.first);
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Certified'),
                  selected: state.certified,
                  onSelected: notifier.setCertified,
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Gym-endorsed'),
                  selected: state.endorsed,
                  onSelected: notifier.setEndorsed,
                ),
                const SizedBox(width: 8),
                FilterChip(
                  avatar: _locatingNearby
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.mapPin, size: 14),
                  label: const Text('Nearby'),
                  selected: state.nearby,
                  onSelected: _locatingNearby ? null : _toggleNearby,
                ),
              ],
            ),
          ),
          if (_nearbyError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: BuddyColors.gold.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: BuddyColors.gold.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_off_outlined,
                      size: 16,
                      color: BuddyColors.gold,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _nearbyError!,
                        style: TextStyle(fontSize: 12, color: cs.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: trainers.isEmpty && state.isLoadingMore
                ? const ShimmerList()
                : trainers.isEmpty
                ? const EmptyState(
                    icon: Icons.person_search,
                    title: 'No trainers found',
                  )
                : RefreshIndicator(
                    onRefresh: notifier.refresh,
                    child: ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: trainers.length + (state.hasMore ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i == trainers.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          );
                        }
                        final t = trainers[i];
                        return TrainerCard(
                          trainer: t,
                          onTap: () => context.push('/trainers/${t.username}'),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
