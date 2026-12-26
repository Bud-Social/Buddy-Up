import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../providers/marketplace_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/marketplace.dart';
import '../../../features/analytics/models/workout_session.dart';
import '../../../features/analytics/providers/analytics_provider.dart';
import '../../../features/analytics/screens/workout_session_screen.dart';

class ProgrammeActivityFocusScreen extends ConsumerStatefulWidget {
  final String programmeId;
  final int weekIndex;
  final String day;
  final int activityIndex;

  const ProgrammeActivityFocusScreen({
    super.key,
    required this.programmeId,
    required this.weekIndex,
    required this.day,
    required this.activityIndex,
  });

  @override
  ConsumerState<ProgrammeActivityFocusScreen> createState() =>
      _ProgrammeActivityFocusScreenState();
}

class _ProgrammeActivityFocusScreenState
    extends ConsumerState<ProgrammeActivityFocusScreen> {
  bool _isCompleted = false;
  bool _savingProgress = false;
  int _currentSection = 0;
  final List<String> _sections = ['Overview', 'Instructions', 'Tips & Cautions', 'Notes'];

  /// Activity resolved from the raw programme payload (the typed model
  /// carries no schedule), plus the progress key derived from the matched
  /// schedule keys. Null until the raw fetch lands / when it fails.
  Map<String, dynamic>? _rawActivity;
  String? _resolvedKey;
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadActivityAndProgress();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  /// Progress key for this activity: embedded/canonical key when the raw
  /// schedule matched numerically, else the w{week}_d{day}_a{index} shape.
  String _activityKey(Map<String, dynamic>? activity) =>
      _resolvedKey ??
      programmeActivityKeyFor(
        weekIndex: widget.weekIndex,
        day: widget.day,
        activityIndex: widget.activityIndex,
        activity: activity,
      );

  Future<void> _loadActivityAndProgress() async {
    String? key;
    try {
      final dio = ref.read(apiClientProvider12).dio;
      // Raw programme payload: the typed TrainingProgramme model has no
      // schedule field, so read schedule defensively from the envelope.
      try {
        final res = await dio.get<dynamic>(
          '/marketplace/programmes/${widget.programmeId}/',
        );
        final body = res.data;
        final data = body is Map ? body['data'] : body;
        final schedule = data is Map ? data['schedule'] : null;
        final extracted = _extractFromSchedule(schedule);
        if (extracted != null) {
          _rawActivity = extracted.$1;
          _resolvedKey = extracted.$2;
          key = extracted.$2;
        }
      } catch (_) {
        // Fall back to the typed-model extraction in build().
      }
      key ??= _activityKey(_rawActivity);
      final rows = await getProgrammeProgress(dio, widget.programmeId);
      for (final row in rows) {
        if ((row['activity_key'] ?? '').toString() == key &&
            (row['status'] ?? '').toString() == 'completed') {
          if (mounted) setState(() => _isCompleted = true);
          break;
        }
      }
    } catch (_) {
      // Progress is best-effort on open: keep the local default and let the
      // toggle surface failures when the user acts.
    }
    if (mounted && _rawActivity != null) {
      setState(() {});
    }
  }

  /// Tries the schedule key shapes the backend/web actually emit
  /// (`week_1`/`day_1`, plain ints, weekday names). Returns the activity
  /// plus its canonical `w{week}_d{day}_{idx}` key when numeric schedule
  /// keys matched.
  (Map<String, dynamic>, String?)? _extractFromSchedule(dynamic schedule) {
    if (schedule is! Map) return null;
    final wi = widget.weekIndex;
    final dayNum = programmeDayNumber(widget.day);
    final dayShort = widget.day.length >= 3
        ? widget.day.substring(0, 3)
        : widget.day;
    final weekCandidates = <String>{
      'week_${wi + 1}',
      '${wi + 1}',
      'week_$wi',
      '$wi',
    };
    final dayCandidates = <String>{
      if (dayNum != null) 'day_$dayNum',
      if (dayNum != null) '$dayNum',
      widget.day,
      widget.day.toLowerCase(),
      dayShort,
      dayShort.toLowerCase(),
    };
    for (final weekKey in weekCandidates) {
      final days = schedule[weekKey];
      if (days is! Map) continue;
      for (final dayKey in dayCandidates) {
        final activities = days[dayKey];
        if (activities is! List ||
            widget.activityIndex >= activities.length) {
          continue;
        }
        final raw = activities[widget.activityIndex];
        if (raw is! Map) continue;
        final activity = Map<String, dynamic>.from(raw);
        final embedded = (activity['activity_key'] ?? '').toString();
        final weekNum = int.tryParse(
          RegExp(r'\d+').firstMatch(weekKey)?.group(0) ?? '',
        );
        final resolvedDayNum =
            int.tryParse(RegExp(r'\d+').firstMatch(dayKey)?.group(0) ?? '') ??
            dayNum;
        final key = embedded.isNotEmpty
            ? embedded
            : (weekNum != null &&
                      weekNum > 0 &&
                      resolvedDayNum != null &&
                      resolvedDayNum > 0
                  ? canonicalProgrammeActivityKey(
                      weekNumber: weekNum,
                      dayNumber: resolvedDayNum,
                      activityIndex: widget.activityIndex,
                    )
                  : null);
        return (activity, key);
      }
    }
    return null;
  }

  Future<void> _toggleComplete(Map<String, dynamic> activity) async {
    if (_savingProgress) return;
    final next = !_isCompleted;
    final key = _activityKey(activity);
    setState(() {
      _isCompleted = next;
      _savingProgress = true;
    });
    try {
      await patchProgrammeProgress(
        ref.read(apiClientProvider12).dio,
        widget.programmeId,
        key,
        next ? 'completed' : 'in_progress',
        notes: _notesController.text,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCompleted = !next);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update progress — change not saved.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingProgress = false);
    }
  }

  Future<void> _startWorkout(Map<String, dynamic> activity) async {
    final name =
        (activity['name'] ?? activity['title'] ?? 'Workout').toString();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkoutSessionScreen(
          title: name,
          lineup: lineupFromProgrammeActivity(
            activity,
            fallbackTitle: name,
          ),
          programmeId: widget.programmeId,
          programmeActivityKey: _activityKey(activity),
        ),
      ),
    );
    // The timer patches progress on finish; refresh the toggle state.
    if (mounted) _loadActivityAndProgress();
  }

  @override
  Widget build(BuildContext context) {
    final programmeAsync = ref.watch(programmeDetailProvider(widget.programmeId));

    return programmeAsync.when(
      data: (programme) {
        final activity = _rawActivity ?? _extractActivity(programme);
        if (activity == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Activity')),
            body: const Center(child: Text('Activity not found')),
          );
        }

        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          body: CustomScrollView(
            slivers: [
              _buildAppBar(activity),
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    // Completion banner
                    if (_isCompleted)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        color: buddyGreenText(context).withValues(alpha: 0.15),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle, color: buddyGreenText(context), size: 20),
                            const SizedBox(width: 8),
                            Text('Activity completed! Great work! 💪',
                                style: TextStyle(
                                    color: buddyGreenText(context), fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),

                    // Stats row
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          _StatChip(Icons.timer_outlined,
                              '${activity['duration_minutes'] ?? 30} min'),
                          const SizedBox(width: 8),
                          _StatChip(Icons.repeat, '${activity['sets'] ?? 3} sets'),
                          const SizedBox(width: 8),
                          _StatChip(LucideIcons.dumbbell, '${activity['reps'] ?? 10} reps'),
                          if ((activity['session_type'] ?? '').isNotEmpty) ...[
                            const SizedBox(width: 8),
                            _StatChip(Icons.wb_sunny_outlined,
                                activity['session_type'] as String? ?? 'Morning'),
                          ],
                        ],
                      ),
                    ),

                    // Section tabs
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _sections.asMap().entries.map((entry) {
                            final isSelected = _currentSection == entry.key;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _currentSection = entry.key),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? BuddyColors.green
                                        : Theme.of(context).colorScheme.surface,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    entry.value,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? Colors.black : Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),
                    _buildSection(activity),

                    const SizedBox(height: 24),
                    // Mark complete button (persists via programme progress)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _savingProgress
                              ? null
                              : () => _toggleComplete(activity),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                _isCompleted ? Theme.of(context).colorScheme.surfaceContainerHighest : BuddyColors.green,
                            foregroundColor:
                                _isCompleted ? Theme.of(context).colorScheme.onSurfaceVariant : Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(
                            _savingProgress
                                ? 'Saving…'
                                : (_isCompleted ? '✓ Completed' : 'Mark as Complete'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Guided workout timer for this activity
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _startWorkout(activity),
                          icon: const Icon(LucideIcons.dumbbell),
                          label: const Text(
                            'Start workout',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Activity')),
        body: Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildAppBar(Map<String, dynamic> activity) {
    final name = activity['name'] as String? ?? 'Activity';
    final videoUrl = activity['video_url'] as String? ?? '';

    return SliverAppBar(
      expandedHeight: videoUrl.isNotEmpty ? 200 : 120,
      pinned: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      flexibleSpace: FlexibleSpaceBar(
        title: Text(name,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        background: videoUrl.isNotEmpty
            ? Stack(fit: StackFit.expand, children: [
                Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.play_circle_outline, size: 56, color: buddyGreenText(context)),
                      const SizedBox(height: 8),
                      Text('Tap to play video',
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                    ],
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black54],
                    ),
                  ),
                ),
              ])
            : Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF60A5FA).withValues(alpha: 0.4),
                      Theme.of(context).colorScheme.surface,
                    ],
                  ),
                ),
                child: Center(
                  child: Icon(LucideIcons.dumbbell, size: 48, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
      ),
      actions: [
        IconButton(
          icon: Icon(
            _isCompleted ? Icons.check_circle : Icons.check_circle_outline,
            color: _isCompleted ? BuddyColors.green : null,
          ),
          onPressed: _savingProgress ? null : () => _toggleComplete(activity),
        ),
      ],
    );
  }

  Widget _buildSection(Map<String, dynamic> activity) {
    switch (_currentSection) {
      case 0: // Overview
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('About This Activity',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            Text(
              (activity['description'] as String?)?.isNotEmpty == true
                  ? activity['description'] as String
                  : 'No description provided.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6),
            ),
            if ((activity['relevance'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 16),
              _InfoBlock('Why This Activity?', activity['relevance'] as String,
                  Icons.lightbulb_outline, const Color(0xFFFBBF24)),
            ],
            if ((activity['side_effects'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              _InfoBlock('Side Effects', activity['side_effects'] as String,
                  Icons.info_outline, const Color(0xFF60A5FA)),
            ],
          ]),
        );

      case 1: // Instructions
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('How To Do It', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            if ((activity['transcript'] as String?)?.isNotEmpty == true)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(activity['transcript'] as String,
                    style: const TextStyle(height: 1.7, fontSize: 14)),
              )
            else
              Text('Detailed instructions not provided.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            if ((activity['diy'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 16),
              _InfoBlock('DIY Modification', activity['diy'] as String,
                  Icons.build_outlined, BuddyColors.green),
            ],
          ]),
        );

      case 2: // Tips & Cautions
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ((activity['tips'] as String?)?.isNotEmpty == true) ...[
              _InfoBlock('Tips 💡', activity['tips'] as String, Icons.lightbulb_outline, BuddyColors.green),
              const SizedBox(height: 12),
            ],
            if ((activity['cautions'] as String?)?.isNotEmpty == true) ...[
              _InfoBlock('Cautions ⚠️', activity['cautions'] as String,
                  Icons.warning_amber_outlined, const Color(0xFFFBBF24)),
              const SizedBox(height: 12),
            ],
            if ((activity['tips'] == null || (activity['tips'] as String).isEmpty) &&
                (activity['cautions'] == null || (activity['cautions'] as String).isEmpty))
              Text('No tips or cautions provided.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        );

      case 3: // Notes
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your Notes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            TextFormField(
              controller: _notesController,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: 'Write your personal notes here...',
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
          ]),
        );

      default:
        return const SizedBox.shrink();
    }
  }

  Map<String, dynamic>? _extractActivity(TrainingProgramme programme) {
    // programme.schedule is Map<String, dynamic> where keys are week numbers
    // Access: schedule[weekIndex][day][activityIndex]
    try {
      final weekData = (programme as dynamic).schedule;
      if (weekData == null) return null;
      final weekMap = weekData['${widget.weekIndex}'] as Map<String, dynamic>?;
      if (weekMap == null) return null;
      final dayActivities = weekMap[widget.day] as List<dynamic>?;
      if (dayActivities == null || widget.activityIndex >= dayActivities.length) return null;
      return dayActivities[widget.activityIndex] as Map<String, dynamic>?;
    } catch (_) {
      return null;
    }
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _StatChip(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  final String title;
  final String content;
  final IconData icon;
  final Color color;

  const _InfoBlock(this.title, this.content, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
        ]),
        const SizedBox(height: 8),
        Text(content, style: const TextStyle(height: 1.6, fontSize: 13)),
      ]),
    );
  }
}
