import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/routine.dart';
import '../../marketplace/providers/marketplace_provider.dart';
import '../../routines/providers/routines_provider.dart';
import '../models/workout_session.dart';
import 'workout_session_screen.dart';

/// "Start workout" setup: pick a source (Free / Routine / Programme), then
/// launch the guided timer with a normalised lineup.
class WorkoutSetupScreen extends ConsumerStatefulWidget {
  const WorkoutSetupScreen({super.key});

  @override
  ConsumerState<WorkoutSetupScreen> createState() => _WorkoutSetupScreenState();
}

class _WorkoutSetupScreenState extends ConsumerState<WorkoutSetupScreen> {
  String _source = 'free';

  // Free-form fields.
  final _exerciseController = TextEditingController();
  final _setsController = TextEditingController(text: '3');
  final _repsController = TextEditingController();
  final _durationController = TextEditingController();
  final _restController = TextEditingController(text: '60');

  // Programme drill-down state.
  String? _programmeId;
  String? _programmeTitle;
  List<ProgrammeActivityRef> _programmeActivities = const [];
  bool _loadingProgramme = false;
  String? _programmeError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(routinesProvider).routines.isEmpty) {
        ref.read(routinesProvider.notifier).load();
      }
    });
  }

  @override
  void dispose() {
    _exerciseController.dispose();
    _setsController.dispose();
    _repsController.dispose();
    _durationController.dispose();
    _restController.dispose();
    super.dispose();
  }

  void _start(WorkoutSessionScreen screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  void _startFree() {
    final name = _exerciseController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name your exercise first.')),
      );
      return;
    }
    final durationMinutes = int.tryParse(_durationController.text.trim());
    _start(
      WorkoutSessionScreen(
        title: name,
        lineup: [
          lineupBlockFromFreeExercise(
            name: name,
            sets: int.tryParse(_setsController.text.trim()) ?? 1,
            reps: int.tryParse(_repsController.text.trim()),
            durationSec: durationMinutes != null
                ? durationMinutes * 60
                : null,
            restSec: int.tryParse(_restController.text.trim()),
          ),
        ],
      ),
    );
  }

  void _startRoutine(Routine routine) {
    final title =
        routine.displayName.isNotEmpty
            ? routine.displayName
            : (routine.customName.isNotEmpty
                  ? routine.customName
                  : routine.name);
    _start(
      WorkoutSessionScreen(
        title: title,
        lineup: [
          lineupBlockFromRoutineFields(
            title: title,
            target: routine.target,
            unit: routine.unit,
          ),
        ],
        routineId: routine.id,
      ),
    );
  }

  Future<void> _openProgramme(String programmeId, String title) async {
    setState(() {
      _programmeId = programmeId;
      _programmeTitle = title;
      _loadingProgramme = true;
      _programmeError = null;
      _programmeActivities = const [];
    });
    try {
      // The typed programme model carries no schedule; read the raw
      // payload defensively via the shared dio.
      final dio = ref.read(apiClientProvider5).dio;
      final res = await dio.get<dynamic>('/marketplace/programmes/$programmeId/');
      final body = res.data;
      final data = body is Map ? body['data'] : body;
      final schedule = data is Map ? data['schedule'] : null;
      final refs = flattenProgrammeSchedule(schedule);
      if (!mounted) return;
      setState(() {
        _programmeActivities = refs;
        _loadingProgramme = false;
        _programmeError = refs.isEmpty
            ? 'This programme has no schedule here yet. Open it from '
                  'My programmes and use Start workout on an activity.'
            : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingProgramme = false;
        _programmeError = 'Could not load this programme schedule.';
      });
    }
  }

  void _startProgrammeActivity(ProgrammeActivityRef refActivity) {
    final lineup = lineupFromProgrammeActivity(
      refActivity.activity,
      fallbackTitle: refActivity.title,
    );
    _start(
      WorkoutSessionScreen(
        title: refActivity.title,
        lineup: lineup,
        programmeId: _programmeId,
        trainingProgrammePurchaseId:
            (refActivity.activity['purchase_id'] ??
                    refActivity.activity['training_programme_purchase_id'])
                ?.toString(),
        programmeActivityKey: refActivity.canonicalKey,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Start workout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'free', label: Text('Free'), icon: Icon(Icons.edit_outlined)),
              ButtonSegment(value: 'routine', label: Text('Routine'), icon: Icon(Icons.repeat)),
              ButtonSegment(value: 'programme', label: Text('Programme'), icon: Icon(Icons.view_week_outlined)),
            ],
            selected: {_source},
            onSelectionChanged: (value) {
              setState(() {
                _source = value.first;
                if (_source != 'programme') {
                  _programmeId = null;
                }
              });
            },
          ),
          const SizedBox(height: 20),
          if (_source == 'free') ...[
            TextField(
              controller: _exerciseController,
              decoration: const InputDecoration(
                labelText: 'Exercise',
                hintText: 'e.g. Squats',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _setsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sets'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _repsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Reps per set (optional)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _durationController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Minutes per set (optional)',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _restController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Rest (sec)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _startFree,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start workout'),
            ),
          ] else if (_source == 'routine') ...[
            _routineList(cs),
          ] else ...[
            _programmeList(cs),
          ],
        ],
      ),
    );
  }

  Widget _routineList(ColorScheme cs) {
    final state = ref.watch(routinesProvider);
    if (state.isLoading && state.routines.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.routines.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'No routines yet. Create one from the Routines tab, or start a '
            'free workout instead.',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => ref.read(routinesProvider.notifier).load(),
            child: const Text('Retry'),
          ),
        ],
      );
    }
    return Column(
      children: [
        for (final routine in state.routines)
          Card(
            color: cs.surface,
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.repeat, color: BuddyColors.green),
              title: Text(
                routine.displayName.isNotEmpty
                    ? routine.displayName
                    : (routine.customName.isNotEmpty
                          ? routine.customName
                          : routine.name),
              ),
              subtitle: Text(
                '${routine.target} ${routine.unit} · ${routine.checkinCount} check-ins',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              trailing: const Icon(Icons.play_arrow),
              onTap: () => _startRoutine(routine),
            ),
          ),
      ],
    );
  }

  Widget _programmeList(ColorScheme cs) {
    if (_programmeId != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() {
                  _programmeId = null;
                  _programmeActivities = const [];
                  _programmeError = null;
                }),
              ),
              Expanded(
                child: Text(
                  _programmeTitle ?? 'Programme',
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loadingProgramme)
            const Center(child: CircularProgressIndicator())
          else if (_programmeError != null)
            Text(_programmeError!, style: TextStyle(color: cs.onSurfaceVariant))
          else
            for (final refActivity in _programmeActivities)
              Card(
                color: cs.surface,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(LucideIcons.dumbbell, color: BuddyColors.green),
                  title: Text(refActivity.title),
                  subtitle: Text(
                    'Week ${refActivity.weekNumber} · Day ${refActivity.dayNumber}',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  trailing: const Icon(Icons.play_arrow),
                  onTap: () => _startProgrammeActivity(refActivity),
                ),
              ),
        ],
      );
    }

    final programmes = ref.watch(myProgrammesProvider);
    return programmes.when(
      data: (list) {
        if (list.isEmpty) {
          return Text(
            'No purchased programmes yet. Programmes you buy appear here — '
            'or open one from the marketplace and use Start workout on an '
            'activity.',
            style: TextStyle(color: cs.onSurfaceVariant),
          );
        }
        return Column(
          children: [
            for (final programme in list)
              Card(
                color: cs.surface,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.view_week_outlined, color: BuddyColors.green),
                  title: Text(programme.title),
                  subtitle: Text(
                    '${programme.durationWeeks} weeks',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openProgramme(programme.id, programme.title),
                ),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Could not load your programmes.',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => ref.invalidate(myProgrammesProvider),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
