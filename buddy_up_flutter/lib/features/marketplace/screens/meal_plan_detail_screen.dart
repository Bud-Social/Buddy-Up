import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/marketplace_provider.dart';
import 'package:uuid/uuid.dart';
import '../../../data/models/marketplace.dart';
import '../../analytics/providers/analytics_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/button.dart';
import '../../../shared/widgets/page_loader.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../shared/navigation/main_header.dart';

class MealPlanDetailScreen extends ConsumerStatefulWidget {
  final String planId;
  const MealPlanDetailScreen({super.key, required this.planId});

  @override
  ConsumerState<MealPlanDetailScreen> createState() =>
      _MealPlanDetailScreenState();
}

class _MealPlanDetailScreenState extends ConsumerState<MealPlanDetailScreen> {
  Map<String, MealCheckInEntry> _checkinsBySlot = const {};
  bool _loadingCheckins = false;
  String? _checkinError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCheckins());
  }

  String get _todayIso {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Future<void> _loadCheckins() async {
    setState(() {
      _loadingCheckins = true;
      _checkinError = null;
    });
    try {
      final raw = await ref
          .read(marketplaceRepositoryProvider)
          .getMealCheckins(widget.planId, date: _todayIso);
      final data = raw is Map ? raw['data'] : raw;
      final rows = data is List ? data : const [];
      final bySlot = <String, MealCheckInEntry>{};
      for (final row in rows) {
        if (row is Map) {
          final entry = MealCheckInEntry.fromJson(
            Map<String, dynamic>.from(row),
          );
          if (entry.slot.isNotEmpty) bySlot[entry.slot] = entry;
        }
      }
      if (!mounted) return;
      setState(() {
        _checkinsBySlot = bySlot;
        _loadingCheckins = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingCheckins = false;
        _checkinError = "Could not load today's check-ins.";
      });
    }
  }

  Future<void> _setSlotStatus(String slot, String status) async {
    try {
      await ref
          .read(marketplaceRepositoryProvider)
          .upsertMealCheckIn(widget.planId, {
            'date': _todayIso,
            'slot': slot,
            'status': status,
            'note': '',
            'client_id': const Uuid().v4(),
          });
      await _loadCheckins();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save that meal check-in.')),
      );
      await _loadCheckins();
    }
  }

  List<({String slot, String label})> _parseSlots(dynamic raw) {
    final out = <({String slot, String label})>[];
    void add(String slot, String label) {
      if (slot.isNotEmpty && !out.any((s) => s.slot == slot)) {
        out.add((slot: slot, label: label.isEmpty ? slot : label));
      }
    }

    if (raw is List) {
      for (var i = 0; i < raw.length; i++) {
        final e = raw[i];
        if (e is Map) {
          final slot =
              '${e['slot'] ?? e['meal'] ?? e['meal_type'] ?? e['title'] ?? 'Meal ${i + 1}'}';
          final label =
              '${e['title'] ?? e['description'] ?? e['name'] ?? slot}';
          add(slot, label);
        } else if (e != null) {
          add('$e', '$e');
        }
      }
    } else if (raw is Map) {
      for (final entry in raw.entries) {
        final slot = '${entry.key}';
        final v = entry.value;
        final label = v is Map
            ? '${v['title'] ?? v['description'] ?? v['name'] ?? slot}'
            : '$v';
        add(slot, label);
      }
    }
    return out;
  }

  List<({String slot, String label})> _todaySlots(
    MealPlan plan,
    Map<String, dynamic>? mealPlanToday,
  ) {
    if (mealPlanToday != null &&
        '${mealPlanToday['meal_plan_id'] ?? ''}' == plan.id) {
      final fromToday = _parseSlots(mealPlanToday['slots']);
      if (fromToday.isNotEmpty) return fromToday;
    }
    return _parseSlots(plan.previewDay);
  }

  Widget _todayMealsSection(MealPlan plan) {
    final cs = Theme.of(context).colorScheme;
    final today = ref.watch(analyticsTodayProvider);
    final slots = _todaySlots(plan, today.value?.mealPlanToday);
    final doneCount = _checkinsBySlot.values
        .where((c) => c.status == 'done')
        .length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.utensils, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  "Today's meals",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              if (slots.isNotEmpty)
                Text(
                  '$doneCount/${slots.length} done',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loadingCheckins)
            const Center(child: CircularProgressIndicator())
          else if (slots.isEmpty)
            Text(
              'Nothing scheduled today in this plan.',
              style: TextStyle(color: cs.onSurfaceVariant),
            )
          else
            for (final s in slots) _slotRow(s, cs),
          if (_checkinError != null) ...[
            const SizedBox(height: 8),
            Text(
              _checkinError!,
              style: TextStyle(color: cs.error, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _slotRow(({String slot, String label}) s, ColorScheme cs) {
    final status = _checkinsBySlot[s.slot]?.status;
    final isDone = status == 'done';
    final isSkipped = status == 'skipped';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    decoration: isSkipped ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  s.slot,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: isDone ? null : () => _setSlotStatus(s.slot, 'done'),
            icon: const Icon(Icons.check, size: 16),
            label: const Text('Done'),
            style: OutlinedButton.styleFrom(
              foregroundColor: isDone ? cs.primary : null,
              side: BorderSide(color: isDone ? cs.primary : cs.outlineVariant),
            ),
          ),
          const SizedBox(width: 6),
          TextButton.icon(
            onPressed: isSkipped
                ? null
                : () => _setSlotStatus(s.slot, 'skipped'),
            icon: const Icon(Icons.skip_next, size: 16),
            label: const Text('Skip'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final planAsync = ref.watch(mealPlanDetailProvider(widget.planId));

    return planAsync.when(
      data: (plan) => Scaffold(
        appBar: MainAppBar(title: plan.title),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  plan.coverImageUrl,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    height: 200,
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: Center(
                      child: Icon(
                        LucideIcons.utensils,
                        size: 48,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      plan.title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (plan.isPurchased)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: buddyGreenText(context).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Purchased',
                        style: TextStyle(
                          color: buddyGreenText(context),
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundImage: NetworkImage(plan.creatorData.avatarUrl),
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              plan.creatorData.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (plan.creatorData.verificationStatus ==
                                'verified') ...[
                              const SizedBox(width: 4),
                              const Icon(
                                LucideIcons.badgeCheck,
                                size: 14,
                                color: Colors.blue,
                              ),
                            ],
                          ],
                        ),
                        if (plan.shopData != null)
                          Text(
                            'by ${plan.shopData!.name}',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(
                    LucideIcons.utensils,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    plan.dietType,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    LucideIcons.calendarDays,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${plan.durationWeeks} weeks',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    LucideIcons.flame,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    plan.calorieRange,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(plan.description, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(LucideIcons.star, color: Colors.amber, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    '${plan.averageRating.toStringAsFixed(1)} (${plan.reviewCount} reviews)',
                  ),
                  const Spacer(),
                  Text(
                    '${plan.purchaseCount} purchased',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (plan.isPurchased) ...[
                _todayMealsSection(plan),
                const SizedBox(height: 24),
              ],
              if (plan.priceArtifacts.isNotEmpty) ...[
                const Text(
                  'Price',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: plan.priceArtifacts.entries
                      .map(
                        (e) => Chip(
                          label: Text('${e.value} ${e.key}'),
                          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 24),
              ],
              BuddyButton(
                label: plan.isPurchased ? 'Personalise with AI' : 'Purchase',
                fullWidth: true,
                onPressed: () async {
                  if (plan.isPurchased) {
                    await ref
                        .read(marketplaceRepositoryProvider)
                        .personaliseMealPlan(widget.planId);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Personalisation started!'),
                        ),
                      );
                    }
                  } else {
                    await ref
                        .read(marketplaceRepositoryProvider)
                        .purchaseMealPlan(widget.planId);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Purchase successful!')),
                      );
                      ref.invalidate(mealPlanDetailProvider(widget.planId));
                    }
                  }
                },
              ),
              if (plan.isPurchased) ...[
                const SizedBox(height: 12),
                BuddyButton(
                  label: 'View Full Plan',
                  variant: BuddyButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: () {
                    if (plan.fullPlan != null) {
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        builder: (_) => _FullPlanSheet(plan: plan.fullPlan!),
                      );
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      loading: () => const Scaffold(body: PageLoader()),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
    );
  }
}

class _FullPlanSheet extends StatelessWidget {
  final Map<String, dynamic> plan;
  const _FullPlanSheet({required this.plan});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollController) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Full Meal Plan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: plan.entries
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${e.key}: ${e.value}',
                          style: const TextStyle(height: 1.4),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
