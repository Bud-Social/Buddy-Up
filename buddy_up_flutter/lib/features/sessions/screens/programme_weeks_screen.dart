import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/session_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/shimmer_loader.dart';
import '../../../shared/navigation/main_header.dart';

class ProgrammeWeeksScreen extends ConsumerWidget {
  final String programmeId;
  final String programmeTitle;
  const ProgrammeWeeksScreen({super.key, required this.programmeId, required this.programmeTitle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weeksAsync = ref.watch(programmeWeeksProvider(programmeId));
    return Scaffold(
      appBar: MainAppBar(title: programmeTitle),
      body: weeksAsync.when(
        data: (weeks) {
          final completed = weeks.where((w) => w.isCompleted).length;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  color: Theme.of(context).colorScheme.surface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      SizedBox(
                        width: 56, height: 56,
                        child: Stack(fit: StackFit.expand, children: [
                          CircularProgressIndicator(
                            value: weeks.isEmpty ? 0 : completed / weeks.length,
                            strokeWidth: 6,
                            color: buddyGreenText(context),
                            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                          ),
                          Center(child: Text('$completed/${weeks.length}', style: const TextStyle(fontWeight: FontWeight.bold))),
                        ]),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Progress', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text('$completed/${weeks.length} weeks completed', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      ])),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                ...List.generate(weeks.length, (i) {
                  final w = weeks[i];
                  return Card(
                    color: Theme.of(context).colorScheme.surface,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: w.isCompleted ? BuddyColors.green.withValues(alpha: 0.2) : Theme.of(context).colorScheme.surfaceContainerHighest,
                        child: Icon(w.isCompleted ? Icons.check_circle : Icons.lock_outline, color: w.isCompleted ? BuddyColors.green : Theme.of(context).colorScheme.onSurfaceVariant, size: 20),
                      ),
                      title: Text('Week ${w.weekNumber}: ${w.title}'),
                      subtitle: Text(w.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: w.isCompleted ? null : () => _completeWeek(ref, programmeId, w.weekNumber),
                    ),
                  );
                }),
              ],
            ),
          );
        },
        loading: () => const ShimmerList(),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }

  Future<void> _completeWeek(WidgetRef ref, String pid, int weekNumber) async {
    try {
      final repo = ref.read(sessionRepositoryProvider);
      await repo.completeWeek(pid, weekNumber);
      ref.invalidate(programmeWeeksProvider(pid));
    } catch (e) {
      // error handled by UI state
    }
  }
}

class MyEnrollmentsScreen extends ConsumerWidget {
  const MyEnrollmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enrollmentsAsync = ref.watch(myEnrollmentsProvider);
    return Scaffold(
      appBar: const MainAppBar(title: 'My Programmes'),
      body: enrollmentsAsync.when(
        data: (enrollments) {
          if (enrollments.isEmpty) {
            return Center(child: Text('No enrolled programmes', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: enrollments.length,
            itemBuilder: (_, i) {
              final e = enrollments[i];
              final progress = e.totalWeeks > 0 ? e.completedWeeks / e.totalWeeks : 0.0;
              return Card(
                color: Theme.of(context).colorScheme.surface,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => context.push('/programmes/${e.programmeId}/weeks'),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.programmeTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 8,
                                color: buddyGreenText(context),
                                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text('${e.completedWeeks}/${e.totalWeeks}', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        ]),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const ShimmerList(),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}
