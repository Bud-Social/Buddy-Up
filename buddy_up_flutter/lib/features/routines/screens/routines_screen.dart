import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/offline/log_sync.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/offline_sync.dart' show isRetryableOutboxError;
import '../../../core/theme/app_theme.dart';
import '../../../data/models/routine.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/navigation/main_header.dart';
import '../../../core/api/api_error.dart';
import '../../../core/offline/offline_sync_banner.dart';
import '../../analytics/providers/analytics_provider.dart'
    show analyticsRepositoryProvider;
import '../../analytics/utils/share_draft_sheet.dart';
import '../../feed/providers/feed_provider.dart' show profileRepositoryProvider;
import '../../analytics/screens/gps_tracker_screen.dart';
import '../../analytics/screens/workout_setup_screen.dart';
import '../providers/routines_provider.dart';
import '../services/routines_reminder_service.dart';
import '../utils/routine_share_card.dart';
import '../widgets/day_journal.dart';
import '../widgets/week_checklist.dart';

const List<String> _dayShort = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// 'MMM d, HH:mm' for routine logs/highlights — never raw ISO strings.
String _formatLogTime(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso;
  return DateFormat('MMM d, HH:mm').format(dt.toLocal());
}

/// Routines — the daily streak system from the web app.
///
/// The list is the product: every row shows headline type, days, streak and
/// a check-in button the size of a thumb. The detail/create flow lives in
/// [RoutineEditorScreen] and mirrors the web form field for field.
class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});

  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  bool _reorderMode = false;
  String _view = 'active';

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final notifier = ref.read(routinesProvider.notifier);
      await notifier.load();
      await notifier.loadPublic();
      for (final routine in ref.read(routinesProvider).routines) {
        await notifier.loadCheckIns(routine.id);
      }
      await _maybeWarnExactAlarms();
    });
  }

  /// Alarm-mode routines need Android's exact-alarm permission to fire on
  /// time. We never ambush the user with the system screen on load — we
  /// explain once, in context, with an explicit Allow action.
  Future<void> _maybeWarnExactAlarms() async {
    final routines = ref.read(routinesProvider).routines;
    final hasAlarmRoutine = routines.any(
      (r) => r.isActive && r.reminderMode == 'alarm' && r.timeOfDay != null,
    );
    if (!hasAlarmRoutine) return;
    final canSchedule = await RoutinesReminderService.canScheduleExactAlarms();
    if (!mounted || canSchedule) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Exact alarms are off — alarm reminders may be delayed.',
        ),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Allow',
          onPressed: () async {
            await RoutinesReminderService.openExactAlarmSettings();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(routinesProvider);

    return Scaffold(
      appBar: MainAppBar(
        title: _reorderMode ? 'Reorder routines' : 'Routines',
        actions: [
          if (state.routines.length > 1)
            IconButton(
              tooltip: _reorderMode ? 'Done reordering' : 'Reorder',
              icon: Icon(_reorderMode ? Icons.check : Icons.swap_vert),
              onPressed: () => setState(() => _reorderMode = !_reorderMode),
            ),
          IconButton(
            tooltip: 'Analytics',
            icon: const Icon(Icons.insights_outlined),
            onPressed: () => context.push('/analytics'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Theme.of(context).colorScheme.primary,
        onPressed: _showQuickAddSheet,
        child: Icon(Icons.add, color: Theme.of(context).colorScheme.onPrimary),
      ),
      body: state.isLoading && state.routines.isEmpty
          ? const PageLoader()
          : state.error != null && state.routines.isEmpty
          ? ErrorView(
              message: state.error!,
              onRetry: () => ref.read(routinesProvider.notifier).load(),
            )
          : _reorderMode && state.routines.any((r) => r.isActive)
          ? _buildReorderList(state.routines.where((r) => r.isActive).toList())
          : RefreshIndicator(
              onRefresh: () => ref.read(routinesProvider.notifier).load(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                children: [
                  const OfflineSyncBanner(),
                  if (state.routines.isNotEmpty)
                    _SummaryBar(routines: state.routines)
                  else
                    // No routines at all: the quick-add grid IS the empty
                    // state (previously an empty header stacked on top of
                    // the "No active routines" empty state below).
                    const _QuickAdd(),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'active',
                        label: Text('Active'),
                        icon: Icon(Icons.play_circle_outline),
                      ),
                      ButtonSegment(
                        value: 'past',
                        label: Text('Past'),
                        icon: Icon(Icons.history),
                      ),
                      ButtonSegment(
                        value: 'notes',
                        label: Text('Logs & notes'),
                        icon: Icon(Icons.notes_outlined),
                      ),
                      ButtonSegment(
                        value: 'public',
                        label: Text('Public'),
                        icon: Icon(Icons.public_outlined),
                      ),
                    ],
                    selected: {_view},
                    onSelectionChanged: (value) async {
                      final selected = value.first;
                      setState(() => _view = selected);
                      if (selected == 'public') {
                        await ref.read(routinesProvider.notifier).loadPublic();
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_view == 'notes')
                    DayJournal(state: state)
                  else if (_view == 'public')
                    _PublicRoutineList(routines: state.publicRoutines)
                  else ...[
                    if (_view == 'active') ...[
                      WeekChecklist(
                        routines: state.routines
                            .where((r) => r.isActive)
                            .toList(),
                        checkIns: state.checkIns,
                        onPendingTap: _pendingTap,
                        onStart: _launchByType,
                        onSkip: _skipRoutine,
                        onUncheck: (routine, checkIn) =>
                            _uncheckRoutine(routine, checkIn),
                        // Normalize whatever order the checklist proposes
                        // to the FULL active-id order from provider state
                        // (missing actives appended, non-actives dropped)
                        // before persisting.
                        onReorder: (ids) {
                          final activeIds = state.routines
                              .where((r) => r.isActive)
                              .map((r) => r.id)
                              .toList();
                          final ordered = <String>[
                            for (final id in ids)
                              if (activeIds.contains(id)) id,
                            for (final id in activeIds)
                              if (!ids.contains(id)) id,
                          ];
                          ref.read(routinesProvider.notifier).reorder(ordered);
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                    for (final routine in state.routines.where(
                      (r) => _view == 'active' ? r.isActive : !r.isActive,
                    ))
                      _RoutineCard(
                        routine: routine,
                        onEdit: () =>
                            context.push('/routines/${routine.id}/edit'),
                        onDelete: () => _confirmDelete(routine.id),
                        onHighlights: () => _showHighlights(routine),
                        onShare: () => _showShare(routine),
                        onToggleVisibility: () => _toggleVisibility(routine),
                        onPingParticipants: () =>
                            _showPingParticipants(routine),
                        onStartRoutine: () => _startRoutineFlow(routine),
                      ),
                    if (state.routines.isNotEmpty &&
                        state.routines
                            .where(
                              (r) =>
                                  _view == 'active' ? r.isActive : !r.isActive,
                            )
                            .isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 28),
                        child: Column(
                          children: [
                            EmptyState(
                              icon: _view == 'active'
                                  ? Icons.play_circle_outline
                                  : Icons.history,
                              title: _view == 'active'
                                  ? 'No active routines'
                                  : 'No past routines',
                              subtitle: _view == 'active'
                                  ? 'Use the + button to choose a routine type and start tracking it.'
                                  : 'Completed or archived routines will appear here.',
                            ),
                            if (_view == 'active') ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () =>
                                    context.push('/routines/create'),
                                icon: const Icon(Icons.add),
                                label: const Text('Create routine'),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildReorderList(List<Routine> routines) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            'Long-press a routine and drag to change the order. '
            'The order is saved to your account.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            itemCount: routines.length,
            onReorderItem: (oldIndex, newIndex) {
              final ids = routines.map((r) => r.id).toList();
              final moved = ids.removeAt(oldIndex);
              ids.insert(newIndex, moved);
              ref.read(routinesProvider.notifier).reorder(ids);
            },
            itemBuilder: (context, index) {
              final routine = routines[index];
              return Padding(
                key: ValueKey(routine.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    const Icon(Icons.drag_indicator, size: 20),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _RoutineCard(
                        routine: routine,
                        onEdit: () =>
                            context.push('/routines/${routine.id}/edit'),
                        onDelete: () => _confirmDelete(routine.id),
                        onHighlights: () => _showHighlights(routine),
                        onShare: () => _showShare(routine),
                        onToggleVisibility: () => _toggleVisibility(routine),
                        onPingParticipants: () =>
                            _showPingParticipants(routine),
                        onStartRoutine: () => _startRoutineFlow(routine),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ── Checklist / card actions ─────────────────────────────────────────────

  Future<void> _directCheckIn(Routine routine) async {
    final created = await ref
        .read(routinesProvider.notifier)
        .checkIn(routine.id);
    if (!mounted) return;
    final pending = created != null && created.id.startsWith('client:');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          created == null
              ? 'Check-in failed'
              : pending
              ? 'Saved offline — it will sync when you reconnect'
              : 'Checked in — nice work!',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _manualCheckIn(Routine routine) async {
    final valueController = TextEditingController();
    final noteController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Check in — ${routine.displayName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: valueController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Value (${routine.unit})',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Check in'),
          ),
        ],
      ),
    );
    final value = int.tryParse(valueController.text.trim());
    final note = noteController.text.trim();
    valueController.dispose();
    noteController.dispose();
    if (result == true && mounted) {
      final created = await ref
          .read(routinesProvider.notifier)
          .checkIn(routine.id, value: value, note: note.isEmpty ? null : note);
      if (mounted) {
        final pending = created != null && created.id.startsWith('client:');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pending
                  ? 'Saved offline — it will sync when you reconnect'
                  : 'Checked in — nice work!',
            ),
          ),
        );
      }
    }
  }

  void _pendingTap(Routine routine) {
    if (routine.tracking == 'manual') {
      _manualCheckIn(routine);
    } else {
      _directCheckIn(routine);
    }
  }

  Future<void> _skipRoutine(Routine routine) async {
    final ok = await ref
        .read(routinesProvider.notifier)
        .skipCheckIn(routine.id);
    if (!mounted || !ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Skipped ${routine.displayName} for today')),
    );
  }

  Future<void> _uncheckRoutine(Routine routine, RoutineCheckIn checkIn) async {
    await ref.read(routinesProvider.notifier).uncheckIn(routine.id, checkIn.id);
  }

  /// Launch a routine by type: GPS tracker for outdoor types, workout setup
  /// for gym/workout, the manual sheet for manual tracking, plain check-in
  /// otherwise.
  void _launchByType(Routine routine) {
    if (routine.tracking == 'manual') {
      _manualCheckIn(routine);
      return;
    }
    switch (routine.type) {
      case 'walk':
      case 'run':
      case 'cycle':
      case 'hike':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => GpsTrackerScreen(initialActivityType: routine.type),
          ),
        );
      case 'workout':
      case 'gym':
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const WorkoutSetupScreen()),
        );
      default:
        _directCheckIn(routine);
    }
  }

  Future<void> _toggleVisibility(Routine routine) async {
    final next = routine.visibility == 'public' ? 'private' : 'public';
    final ok = await ref
        .read(routinesProvider.notifier)
        .updateVisibility(routine.id, next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${routine.displayName} is now $next'
              : 'Could not change visibility',
        ),
      ),
    );
  }

  static List<Map<String, dynamic>> _acceptedPartners(
    List<Map<String, dynamic>> rows,
  ) => rows.where((row) {
    final status = '${row['status'] ?? ''}'.toLowerCase();
    return status.isEmpty || status == 'accepted';
  }).toList();

  /// Ping composer: Automatic templates vs Custom text. Returns the chosen
  /// message, or null when dismissed.
  Future<String?> _composePingMessage(Routine routine) async {
    final templates = [
      'Time for ${routine.displayName} today — check in when you can!',
      'Ready when you are: ${routine.displayName} (${routine.target} ${routine.unit}). Let\'s go!',
      'Gentle nudge: ${routine.displayName} is due. You\'ve got this!',
    ];
    var mode = 'automatic';
    var templateIndex = 0;
    final customController = TextEditingController();
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final customText = customController.text.trim();
          final canSend = mode == 'custom' ? customText.isNotEmpty : true;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ping buddies',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'automatic',
                        label: Text('Automatic'),
                      ),
                      ButtonSegment(value: 'custom', label: Text('Custom')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (v) =>
                        setSheetState(() => mode = v.first),
                  ),
                  const SizedBox(height: 12),
                  if (mode == 'automatic')
                    RadioGroup<int>(
                      groupValue: templateIndex,
                      onChanged: (v) =>
                          setSheetState(() => templateIndex = v ?? 0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < templates.length; i++)
                            RadioListTile<int>(
                              value: i,
                              title: Text(templates[i]),
                            ),
                        ],
                      ),
                    )
                  else
                    TextField(
                      controller: customController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Your message',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: canSend
                        ? () => Navigator.pop(
                            ctx,
                            mode == 'custom'
                                ? customController.text.trim()
                                : templates[templateIndex],
                          )
                        : null,
                    child: const Text('Send ping'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    customController.dispose();
    return message;
  }

  Future<void> _pingUsernames(Routine routine, List<String> usernames) async {
    if (usernames.isEmpty) return;
    final message = await _composePingMessage(routine);
    if (message == null || message.isEmpty || !mounted) return;
    var sent = 0;
    for (final username in usernames) {
      final ok = await ref
          .read(routinesProvider.notifier)
          .pingRoutinePartner(
            username: username,
            routineId: routine.id,
            message: message,
          );
      if (ok) sent++;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent == 0
              ? 'Could not send pings'
              : 'Pinged $sent ${sent == 1 ? 'buddy' : 'buddies'}',
        ),
      ),
    );
  }

  Future<void> _showPingParticipants(Routine routine) async {
    final future = ref
        .read(routinesProvider.notifier)
        .getRoutinePartners(routine.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: future,
            builder: (ctx, snapshot) {
              final partners = _acceptedPartners(
                snapshot.data ?? const <Map<String, dynamic>>[],
              );
              final usernames = partners
                  .map((p) => '${p['username'] ?? ''}')
                  .where((u) => u.isNotEmpty)
                  .toList();
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Ping participants',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (usernames.isNotEmpty)
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _pingUsernames(routine, usernames);
                          },
                          icon: const Icon(Icons.notifications_none, size: 16),
                          label: const Text('Ping all'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Center(child: CircularProgressIndicator())
                  else if (partners.isEmpty)
                    const Text(
                      'No accountability partners yet. Invite buddies from Share.',
                    )
                  else
                    for (final partner in partners)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundImage:
                              ('${partner['avatar_url'] ?? ''}').isNotEmpty
                              ? NetworkImage('${partner['avatar_url']}')
                              : null,
                          child: ('${partner['avatar_url'] ?? ''}').isEmpty
                              ? const Icon(Icons.person_outline, size: 18)
                              : null,
                        ),
                        title: Text(
                          '${partner['display_name'] ?? partner['username'] ?? ''}',
                        ),
                        subtitle: Text('@${partner['username'] ?? ''}'),
                        trailing: IconButton(
                          tooltip: 'Ping',
                          icon: const Icon(Icons.notifications_none),
                          onPressed: () {
                            final username = '${partner['username'] ?? ''}';
                            if (username.isEmpty) return;
                            Navigator.pop(ctx);
                            _pingUsernames(routine, [username]);
                          },
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Card "Start routine": offer a ping prompt first when accepted partners
  /// exist, then launch by type.
  Future<void> _startRoutineFlow(Routine routine) async {
    final partners = _acceptedPartners(
      await ref.read(routinesProvider.notifier).getRoutinePartners(routine.id),
    );
    final usernames = partners
        .map((p) => '${p['username'] ?? ''}')
        .where((u) => u.isNotEmpty)
        .toList();
    if (usernames.isEmpty || !mounted) {
      if (mounted) _launchByType(routine);
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Start this routine?'),
              subtitle: Text('Your buddies are waiting on this one.'),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_none),
              title: const Text('Ping all buddies'),
              onTap: () => Navigator.pop(ctx, 'all'),
            ),
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('Choose buddies'),
              onTap: () => Navigator.pop(ctx, 'choose'),
            ),
            ListTile(
              leading: const Icon(Icons.play_arrow),
              title: const Text('Skip — just start'),
              onTap: () => Navigator.pop(ctx, 'skip'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'all':
        await _pingUsernames(routine, usernames);
      case 'choose':
        await _showPingParticipants(routine);
      case 'skip':
        break;
    }
    if (mounted) _launchByType(routine);
  }

  /// FAB: the quick-add type picker in a bottom sheet. Tapping a type
  /// opens the editor prefilled with that type (?type= query param).
  void _showQuickAddSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          const SafeArea(child: SingleChildScrollView(child: _QuickAdd())),
    );
  }

  /// Buddy-search picker for the routine accountability invite. Uses the
  /// same GET /profiles/search/ endpoint as Discover/Wallet; returns the
  /// chosen username (without '@') or null when dismissed.
  Future<String?> _pickBuddyUsername() async {
    final controller = TextEditingController();
    var results = <Map<String, dynamic>>[];
    var searching = false;
    Timer? debounce;

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          void onQuery(String value) {
            debounce?.cancel();
            final query = value.trim().replaceAll('@', '');
            if (query.length < 2) {
              setSheetState(() => results = []);
              return;
            }
            debounce = Timer(const Duration(milliseconds: 300), () async {
              setSheetState(() => searching = true);
              try {
                final repo = ref.read(profileRepositoryProvider);
                final raw = await repo.searchProfiles(query, null, 1);
                final data = raw is Map
                    ? (raw['data'] as List? ?? raw['results'] as List? ?? [])
                    : const [];
                if (sheetCtx.mounted) {
                  setSheetState(
                    () => results = data
                        .whereType<Map>()
                        .map((e) => Map<String, dynamic>.from(e))
                        .toList(),
                  );
                }
              } catch (_) {
                if (sheetCtx.mounted) setSheetState(() => results = []);
              } finally {
                if (sheetCtx.mounted) setSheetState(() => searching = false);
              }
            });
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(sheetCtx).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Find a buddy to invite',
                    style: TextStyle(
                      color: Theme.of(sheetCtx).colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Only buddies you have confirmed can accept a routine invite.',
                    style: TextStyle(
                      color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    onChanged: onQuery,
                    decoration: InputDecoration(
                      hintText: 'Search by name or @username',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: searching
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (results.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Type at least 2 characters to search.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(
                            sheetCtx,
                          ).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: results.length,
                        itemBuilder: (_, i) {
                          final person = results[i];
                          final username = '${person['username'] ?? ''}'
                              .replaceAll('@', '');
                          final name = '${person['display_name'] ?? username}';
                          return ListTile(
                            leading: CircleAvatar(
                              child: Text(
                                name.isEmpty ? '?' : name[0].toUpperCase(),
                              ),
                            ),
                            title: Text(name),
                            subtitle: Text('@$username'),
                            onTap: username.isEmpty
                                ? null
                                : () => Navigator.of(sheetCtx).pop(username),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    debounce?.cancel();
    controller.dispose();
    return picked;
  }

  Future<void> _confirmDelete(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete routine?'),
        content: const Text(
          'The streak and check-in history disappear with it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(routinesProvider.notifier).deleteRoutine(id);
    }
  }

  /// Highlights studio — photo, video or voice files attached to a routine.
  /// Mirrors the web studio's Highlights tab; the media is what the share
  /// sheet then uses as the post's image.
  Future<void> _showHighlights(Routine routine) async {
    var highlights = List<RoutineHighlight>.of(routine.highlights);
    var kind = 'photo';
    var busy = false;
    var highlightMode = await logSyncMode();
    final locals = await ref.read(routinesProvider.notifier).localRoutineHighlights(routine.id);
    if (locals.isNotEmpty) {
      final serverClientIds = {
        for (final h in highlights)
          if (h.clientId.isNotEmpty) h.clientId,
      };
      highlights = [
        for (final h in locals)
          if (!serverClientIds.contains(h.clientId)) h,
        ...highlights,
      ];
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> refresh() async {
            try {
              final raw = await ref
                  .read(routineRepositoryProvider)
                  .getHighlights(routine.id);
              final data = raw is Map ? raw['data'] : raw;
              final list = (data is List ? data : const [])
                  .whereType<Map>()
                  .map(
                    (e) =>
                        RoutineHighlight.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList();
              if (ctx.mounted) {
                final locals = await ref
                    .read(routinesProvider.notifier)
                    .localRoutineHighlights(routine.id);
                final serverClientIds = {
                  for (final h in list)
                    if (h.clientId.isNotEmpty) h.clientId,
                };
                setSheetState(() => highlights = [
                      for (final h in locals)
                        if (!serverClientIds.contains(h.clientId)) h,
                      ...list,
                    ]);
              }
            } catch (_) {
              // Offline: keep the current (possibly optimistic) list.
            }
          }

          Future<void> add() async {
            setSheetState(() => busy = true);
            try {
              String? path;
              String filename = '';
              if (kind == 'photo') {
                final picked = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 88,
                );
                path = picked?.path;
                filename = picked?.name ?? '';
              } else if (kind == 'video') {
                final picked = await ImagePicker().pickVideo(
                  source: ImageSource.gallery,
                );
                path = picked?.path;
                filename = picked?.name ?? '';
              } else {
                final result = await FilePicker.pickFiles(type: FileType.audio);
                path = result.firstOrNull?.path;
                filename = result.firstOrNull?.name ?? '';
              }
              if (path == null) {
                setSheetState(() => busy = false);
                return;
              }
              final saved = await ref
                  .read(routinesProvider.notifier)
                  .uploadHighlight(
                    routineId: routine.id,
                    filePath: path,
                    filename: filename,
                    kind: kind,
                    syncMode: highlightMode,
                  );
              await refresh();
              await ref.read(routinesProvider.notifier).load();
              if (!saved && ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(
                      ref.read(routinesProvider).error ??
                          'Could not upload that highlight.',
                    ),
                  ),
                );
              } else if (ctx.mounted &&
                  (ref.read(routinesProvider).error ?? '').startsWith(
                    'Saved',
                  )) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(ref.read(routinesProvider).error!)),
                );
              }
            } catch (e) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Could not upload that highlight.'),
                  ),
                );
              }
            } finally {
              if (ctx.mounted) setSheetState(() => busy = false);
            }
          }

          Future<void> remove(RoutineHighlight highlight) async {
            try {
              await ref
                  .read(routineRepositoryProvider)
                  .deleteHighlight(routine.id, highlight.id);
              await refresh();
              await ref.read(routinesProvider.notifier).load();
            } catch (e) {
              if (ctx.mounted && isRetryableOutboxError(e)) {
                final auth = ref.read(authProvider);
                final ownerId = auth.user?.id ?? auth.profile?.userId;
                if (ownerId != null) {
                  await ref
                      .read(outboxStoreProvider)
                      .add(
                        ownerId: ownerId,
                        kind: 'routine.highlight_delete',
                        method: 'DELETE',
                        path:
                            '/countdowns/routines/${routine.id}/highlights/${highlight.id}/',
                        dedupeKey: 'highlight.delete:${highlight.id}',
                      );
                  await ref
                      .read(offlineSyncServiceProvider)
                      .refreshCount(ownerId);
                  if (ctx.mounted) {
                    setSheetState(() {
                      highlights = highlights
                          .where((h) => h.id != highlight.id)
                          .toList();
                    });
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Removed on this device — it will sync when you reconnect.',
                        ),
                      ),
                    );
                  }
                  return;
                }
              }
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Could not remove that highlight.'),
                  ),
                );
              }
            }
          }

          final visible = highlights.where((h) => h.kind == kind).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Highlights',
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    routine.displayName,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in const ['photo', 'video', 'voice'])
                        ChoiceChip(
                          label: Text(switch (option) {
                            'photo' => 'Photos',
                            'video' => 'Videos',
                            _ => 'Voice',
                          }),
                          selected: kind == option,
                          selectedColor: Theme.of(
                            ctx,
                          ).colorScheme.primary.withValues(alpha: 0.2),
                          onSelected: (_) => setSheetState(() => kind = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<LogSyncMode>(
                    segments: const [
                      ButtonSegment(
                        value: LogSyncMode.online,
                        icon: Icon(Icons.cloud_upload_outlined, size: 16),
                        label: Text('Sync'),
                      ),
                      ButtonSegment(
                        value: LogSyncMode.offline,
                        icon: Icon(Icons.phone_android_outlined, size: 16),
                        label: Text('This device'),
                      ),
                      ButtonSegment(
                        value: LogSyncMode.hybrid,
                        icon: Icon(Icons.cloud_done_outlined, size: 16),
                        label: Text('Both'),
                      ),
                    ],
                    selected: {highlightMode},
                    onSelectionChanged: (selection) {
                      final mode = selection.first;
                      if (mode == LogSyncMode.hybrid &&
                          !logSyncPremiumEnabled) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Both (online + device) is a premium option.',
                            ),
                          ),
                        );
                        return;
                      }
                      setSheetState(() => highlightMode = mode);
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 220,
                    child: visible.isEmpty
                        ? Center(
                            child: Text(
                              'No $kind highlights yet.',
                              style: TextStyle(
                                color: Theme.of(
                                  ctx,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final highlight = visible[i];
                              return Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Theme.of(ctx).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Theme.of(
                                      ctx,
                                    ).colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (highlight.kind == 'photo' &&
                                        highlight.fileUrl.isNotEmpty)
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child:
                                            (highlight.fileUrl.startsWith('/') ||
                                                highlight.fileUrl.startsWith('file://'))
                                            ? Image.file(
                                                File(
                                                  highlight.fileUrl.startsWith('file://')
                                                      ? Uri.parse(
                                                          highlight.fileUrl,
                                                        ).toFilePath()
                                                      : highlight.fileUrl,
                                                ),
                                                width: 44,
                                                height: 44,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    const Icon(Icons.image_outlined),
                                              )
                                            : Image.network(
                                                highlight.fileUrl,
                                                width: 44,
                                                height: 44,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    const Icon(Icons.image_outlined),
                                              ),
                                      )
                                    else
                                      Icon(
                                        highlight.kind == 'video'
                                            ? Icons.videocam_outlined
                                            : Icons.mic_none,
                                        color: Theme.of(
                                          ctx,
                                        ).colorScheme.primary,
                                      ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            highlight.caption.isNotEmpty
                                                ? highlight.caption
                                                : highlight.fileUrl
                                                      .split('/')
                                                      .last,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Theme.of(
                                                ctx,
                                              ).colorScheme.onSurface,
                                              fontSize: 12,
                                            ),
                                          ),
                                          if ((highlight.createdAt ?? '')
                                              .isNotEmpty)
                                            Text(
                                              _formatLogTime(
                                                highlight.createdAt,
                                              ),
                                              style: TextStyle(
                                                color: Theme.of(
                                                  ctx,
                                                ).colorScheme.onSurfaceVariant,
                                                fontSize: 11,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove highlight',
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                      ),
                                      onPressed: () => remove(highlight),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: busy ? null : add,
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 18,
                          ),
                    label: Text(busy ? 'Uploading…' : 'Add a $kind highlight'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Share studio — a routine becomes a moment (story) or a workout-log post.
  /// The server owns the metrics card; the overlay position and visibility are
  /// the choices the web studio exposes.
  Future<void> _showShare(Routine routine) async {
    var asStory = true;
    var overlay = 'middle';
    var visibility = 'public';
    var busy = false;
    String? message;
    // Accountability partners: current list (loaded lazily for this sheet
    // only) plus buddies picked/typed for the next bulk invite.
    var partners = <Map<String, dynamic>>[];
    var partnersLoading = false;
    var partnersLoadStarted = false;
    final selectedInvitees = <String>[];
    final partnerController = TextEditingController();
    final bodyController = TextEditingController(
      text:
          '${routine.displayName} — ${routine.streak} day streak '
          '(${routine.target} ${routine.unit}).',
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> loadPartners(StateSetter setSheetState) async {
            setSheetState(() => partnersLoading = true);
            final rows = await ref
                .read(routinesProvider.notifier)
                .getRoutinePartners(routine.id);
            if (!ctx.mounted) return;
            setSheetState(() {
              partners = rows;
              partnersLoading = false;
            });
          }

          Future<void> share() async {
            setSheetState(() {
              busy = true;
              message = null;
            });

            // Typed/picked-but-unsent accountability buddies go out first
            // via the bulk endpoint (the field's own invite button clears
            // them on success, so this never double-sends). A refused
            // invite stops the share with the reason on screen instead of
            // silently dropping it.
            final typedPartner = partnerController.text.trim().replaceFirst(
              '@',
              '',
            );
            final invitees = <String>{
              ...selectedInvitees,
              if (typedPartner.isNotEmpty) typedPartner,
            }.toList();
            if (invitees.isNotEmpty) {
              final bulk = await ref
                  .read(routinesProvider.notifier)
                  .inviteRoutinePartnersBulk(routine.id, invitees);
              if (!ctx.mounted) return;
              if (bulk.invited == 0) {
                setSheetState(() {
                  busy = false;
                  message = bulk.errors.isNotEmpty
                      ? bulk.errors.first
                      : 'Could not invite that buddy.';
                });
                return;
              }
              selectedInvitees.clear();
              partnerController.clear();
              await loadPartners(setSheetState);
              if (!ctx.mounted) return;
            }

            // Feed shares go through a prepared draft (countdown pattern):
            // finish destination (feed/gym) + publish in the composer.
            // Story moments can't be feed drafts, so they keep the direct
            // shareRoutine path below — as does a failed prepare.
            Object? prepareError;
            if (!asStory) {
              try {
                final draftId = await prepareShareDraft(
                  ref.read(analyticsRepositoryProvider),
                  kind: 'routine',
                  objId: routine.id,
                  visibility: visibility,
                  body: bodyController.text,
                  extra: {'overlay_position': overlay},
                );
                if (!ctx.mounted) return;
                if (draftId != null && draftId.isNotEmpty) {
                  Navigator.of(ctx).pop();
                  if (!mounted) return;
                  navigateToShareDraft(context, draftId);
                  return;
                }
                prepareError = StateError(
                  'no draft_id in sharePrepare response',
                );
              } catch (e) {
                prepareError = e;
              }
              if (!ctx.mounted) return;
            }

            final result = await ref
                .read(routinesProvider.notifier)
                .shareRoutine(
                  routine.id,
                  asStory: asStory,
                  overlayPosition: overlay,
                  visibility: visibility,
                  body: bodyController.text,
                  mediaUrl: routine.highlights.isNotEmpty
                      ? routine.highlights.first.fileUrl
                      : null,
                );
            if (!ctx.mounted) return;
            final directError = ref.read(routinesProvider).error;
            final failureMessage =
                directError ??
                (prepareError == null
                    ? 'Could not share the routine.'
                    : apiErrorMessage(
                        prepareError,
                        fallback: 'Could not share the routine.',
                      ));
            setSheetState(() {
              busy = false;
              message = result == null
                  ? failureMessage
                  : 'Shared as ${result == 'moment' ? 'a story' : 'a post'} ($result).';
            });
            // When the draft prepare failed and the direct fallback did
            // too, surface the prepare failure's server wording as well —
            // it names the draft problem the copy didn't.
            if (result == null && prepareError != null) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  content: Text(
                    apiErrorMessage(prepareError, fallback: failureMessage),
                  ),
                ),
              );
            }
          }

          Future<void> invitePartner() async {
            final typed = partnerController.text.trim().replaceFirst('@', '');
            final invitees = <String>{
              ...selectedInvitees,
              if (typed.isNotEmpty) typed,
            }.toList();
            if (invitees.isEmpty) return;
            setSheetState(() {
              busy = true;
              message = null;
            });
            final bulk = await ref
                .read(routinesProvider.notifier)
                .inviteRoutinePartnersBulk(routine.id, invitees);
            if (!ctx.mounted) return;
            if (bulk.invited == 0) {
              setSheetState(() {
                busy = false;
                message = bulk.errors.isNotEmpty
                    ? bulk.errors.first
                    : 'Could not invite that buddy.';
              });
              return;
            }
            selectedInvitees.clear();
            partnerController.clear();
            setSheetState(() {
              busy = false;
              message =
                  'Invited ${bulk.invited} ${bulk.invited == 1 ? 'buddy' : 'buddies'}.'
                  '${bulk.errors.isEmpty ? '' : ' Could not invite: ${bulk.errors.join('; ')}'}';
            });
            await loadPartners(setSheetState);
          }

          Future<void> shareCard() async {
            setSheetState(() => busy = true);
            try {
              final file = await RoutineShareCardRenderer().render(routine);
              await SharePlus.instance.share(
                ShareParams(
                  files: [XFile(file.path)],
                  text: 'My ${routine.displayName} routine on BuddyUp Fit',
                  subject: 'BuddyUp Fit routine',
                ),
              );
              if (ctx.mounted) {
                setSheetState(() => message = 'Routine card ready to share.');
              }
            } catch (_) {
              if (ctx.mounted) {
                setSheetState(
                  () => message = 'Could not build the routine card.',
                );
              }
            } finally {
              if (ctx.mounted) setSheetState(() => busy = false);
            }
          }

          Future<void> downloadCard() async {
            setSheetState(() => busy = true);
            try {
              // Render, copy to a temp file, and hand it to the system
              // share/save sheet — never surface the app-private path.
              final rendered = await RoutineShareCardRenderer().render(routine);
              final dir = await getTemporaryDirectory();
              final tempFile = File(
                '${dir.path}/buddyup_routine_${routine.id}.png',
              );
              await tempFile.writeAsBytes(
                await rendered.readAsBytes(),
                flush: true,
              );
              await SharePlus.instance.share(
                ShareParams(
                  files: [XFile(tempFile.path)],
                  text: 'My ${routine.displayName} routine on BuddyUp Fit',
                  subject: 'BuddyUp Fit routine',
                ),
              );
              if (ctx.mounted) {
                setSheetState(() => message = 'Routine card ready to share.');
              }
            } catch (_) {
              if (ctx.mounted) {
                setSheetState(
                  () => message = 'Could not save the routine card.',
                );
              }
            } finally {
              if (ctx.mounted) setSheetState(() => busy = false);
            }
          }

          if (!partnersLoadStarted) {
            partnersLoadStarted = true;
            Future.microtask(() => loadPartners(setSheetState));
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Share routine',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      partners.isEmpty
                          ? routine.displayName
                          : '${routine.displayName} · ${partners.length} '
                                '${partners.length == 1 ? 'partner' : 'partners'}',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Metrics overlay',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'top', label: Text('Top')),
                        ButtonSegment(value: 'middle', label: Text('Middle')),
                        ButtonSegment(value: 'bottom', label: Text('Bottom')),
                      ],
                      selected: {overlay},
                      onSelectionChanged: (value) =>
                          setSheetState(() => overlay = value.first),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Share as a story (moment)'),
                      value: asStory,
                      activeThumbColor: Theme.of(ctx).colorScheme.primary,
                      onChanged: (value) => setSheetState(() {
                        asStory = value;
                        // Story shares keep their own visibility set
                        // (gym_members, no followers); feed drafts use the
                        // shared draft options. Reset when the current
                        // pick doesn't exist in the new mode's set.
                        const storyOptions = [
                          'public',
                          'buddies',
                          'gym_members',
                          'private',
                        ];
                        final valid = value
                            ? storyOptions
                            : shareDraftVisibilityOptions;
                        if (!valid.contains(visibility)) {
                          visibility = 'public';
                        }
                      }),
                    ),
                    const SizedBox(height: 4),
                    ShareVisibilityChips(
                      value: visibility,
                      enabled: !busy,
                      options: asStory
                          ? const [
                              'public',
                              'buddies',
                              'gym_members',
                              'private',
                            ]
                          : shareDraftVisibilityOptions,
                      onChanged: (value) =>
                          setSheetState(() => visibility = value),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: partnerController,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Accountability buddy (optional)',
                        helperText:
                            'Search with the magnifier, or type @username '
                            'manually. Only confirmed buddies can be invited.',
                        hintText: '@username',
                        prefixIcon: IconButton(
                          tooltip: 'Find a buddy',
                          onPressed: busy
                              ? null
                              : () async {
                                  // The picker returns one buddy at a time;
                                  // collect several as chips and invite them
                                  // together with the bulk endpoint.
                                  final picked = await _pickBuddyUsername();
                                  if (!ctx.mounted ||
                                      picked == null ||
                                      picked.isEmpty) {
                                    return;
                                  }
                                  setSheetState(() {
                                    if (!selectedInvitees.any(
                                      (name) =>
                                          name.toLowerCase() ==
                                          picked.toLowerCase(),
                                    )) {
                                      selectedInvitees.add(picked);
                                    }
                                  });
                                },
                          icon: const Icon(Icons.person_search),
                        ),
                        suffixIcon: IconButton(
                          tooltip: 'Invite buddies',
                          onPressed: busy ? null : invitePartner,
                          icon: const Icon(Icons.person_add_alt_1),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => invitePartner(),
                    ),
                    if (selectedInvitees.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final name in selectedInvitees)
                            InputChip(
                              label: Text('@$name'),
                              onDeleted: busy
                                  ? null
                                  : () => setSheetState(
                                      () => selectedInvitees.remove(name),
                                    ),
                            ),
                        ],
                      ),
                    ],
                    if (partnersLoading)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'Loading partners…',
                          style: TextStyle(fontSize: 12),
                        ),
                      )
                    else if (partners.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Partners',
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      for (final partner in partners)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundImage:
                                '${partner['avatar_url'] ?? ''}'.isNotEmpty
                                ? NetworkImage('${partner['avatar_url']}')
                                : null,
                            child: '${partner['avatar_url'] ?? ''}'.isNotEmpty
                                ? null
                                : Text(
                                    ('${partner['display_name'] ?? partner['username'] ?? '?'}'
                                            .trim()
                                            .isEmpty
                                        ? '?'
                                        : '${partner['display_name'] ?? partner['username'] ?? '?'}'
                                              .trim()[0]
                                              .toUpperCase()),
                                  ),
                          ),
                          title: Text(
                            '${partner['display_name'] ?? ''}'.isNotEmpty
                                ? '${partner['display_name']}'
                                : '@${partner['username'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text('@${partner['username'] ?? ''}'),
                          trailing: Chip(
                            label: Text('${partner['status'] ?? 'pending'}'),
                          ),
                        ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: bodyController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Caption',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (routine.highlights.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Using your ${routine.highlights.first.kind} highlight '
                        'as media (${routine.highlights.length} saved).',
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: busy ? null : downloadCard,
                            icon: const Icon(Icons.download_outlined),
                            label: const Text('Save card'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: busy ? null : shareCard,
                            icon: const Icon(Icons.ios_share_outlined),
                            label: const Text('Share card'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (message != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          message!,
                          style: TextStyle(
                            color: message!.startsWith('Shared')
                                ? Theme.of(ctx).colorScheme.primary
                                : Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    FilledButton(
                      onPressed: busy ? null : share,
                      child: busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Share'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    bodyController.dispose();
    partnerController.dispose();
  }
}

class _QuickAddType {
  final String key;
  final String label;
  final String hint;
  final IconData icon;
  final Color color;
  final int target;
  final String unit;

  const _QuickAddType({
    required this.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.color,
    required this.target,
    required this.unit,
  });
}

class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd();

  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  static const _types = <_QuickAddType>[
    _QuickAddType(
      key: 'walk',
      label: 'Walking',
      hint: '5,000 steps',
      icon: Icons.directions_walk,
      color: Color(0xFF00C896),
      target: 5000,
      unit: 'steps',
    ),
    _QuickAddType(
      key: 'run',
      label: 'Running',
      hint: '5 km',
      icon: Icons.directions_run,
      color: Color(0xFFFF4757),
      target: 5,
      unit: 'km',
    ),
    _QuickAddType(
      key: 'cycle',
      label: 'Cycling',
      hint: '10 km',
      icon: Icons.directions_bike,
      color: BuddyColors.electric,
      target: 10,
      unit: 'km',
    ),
    _QuickAddType(
      key: 'hike',
      label: 'Hiking',
      hint: '5 km',
      icon: Icons.terrain,
      color: Color(0xFFFF6B35),
      target: 5,
      unit: 'km',
    ),
    _QuickAddType(
      key: 'workout',
      label: 'Workout',
      hint: '30 min',
      icon: LucideIcons.dumbbell,
      color: BuddyColors.gold,
      target: 30,
      unit: 'min',
    ),
    _QuickAddType(
      key: 'gym',
      label: 'Gym',
      hint: '4 sessions',
      icon: Icons.warehouse_outlined,
      color: Color(0xFF3B82F6),
      target: 4,
      unit: 'sessions',
    ),
    _QuickAddType(
      key: 'other',
      label: 'Other',
      hint: 'Custom',
      icon: Icons.repeat_rounded,
      color: BuddyColors.textSecondary,
      target: 10,
      unit: 'min',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Routine types',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pick one to start tracking',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 700;
              final crossAxisCount = isWide ? 7 : 2;
              return GridView.count(
                crossAxisCount: crossAxisCount,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: crossAxisCount == 7 ? 0.82 : 0.98,
                children: [
                  for (final t in _types)
                    _QuickAddTile(
                      key: ValueKey(t.key),
                      icon: t.icon,
                      label: t.label,
                      hint: t.hint,
                      color: t.color,
                      onTap: () => _quickAdd(context, t),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _quickAdd(BuildContext context, _QuickAddType t) async {
    // Tap -> editor prefilled with this type (?type= is read by
    // RoutineEditorScreen). The editor owns target/unit/days/reminders, so
    // quick-add no longer creates a half-configured routine behind the
    // user's back. 'other' lands on the editor's custom-name field.
    Navigator.of(context).pop();
    await context.push('/routines/create?type=${t.key}');
  }
}

class _QuickAddTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final Color color;
  final VoidCallback onTap;

  const _QuickAddTile({
    super.key,
    required this.icon,
    required this.label,
    required this.hint,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              hint,
              style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBar extends StatelessWidget {
  final List<Routine> routines;

  const _SummaryBar({required this.routines});

  @override
  Widget build(BuildContext context) {
    final active = routines.where((r) => r.isActive).length;
    final totalStreak = routines.fold<int>(0, (prev, r) => prev + r.streak);
    final doneToday = routines.where((r) => r.completedToday).length;
    final cs = Theme.of(context).colorScheme;
    final onGradient = cs.onPrimary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [cs.primary, cs.tertiary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(child: _stat('Active routines', '$active', onGradient)),
          Container(
            width: 1,
            height: 36,
            color: onGradient.withValues(alpha: .35),
          ),
          Expanded(child: _stat('Total streak', '$totalStreak', onGradient)),
          Container(
            width: 1,
            height: 36,
            color: onGradient.withValues(alpha: .35),
          ),
          Expanded(child: _stat('Done today', '$doneToday', onGradient)),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color.withValues(alpha: 0.9),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Public / partner-seeking routines with a real Join action
/// (POST /countdowns/routines/{id}/join/ — direct accepted join, owner
/// notified). On success the workspace reloads: the routine moves into the
/// main list as a partner routine and drops out of this discovery list.
class _PublicRoutineList extends ConsumerStatefulWidget {
  final List<Routine> routines;

  const _PublicRoutineList({required this.routines});

  @override
  ConsumerState<_PublicRoutineList> createState() => _PublicRoutineListState();
}

class _PublicRoutineListState extends ConsumerState<_PublicRoutineList> {
  final Set<String> _joining = {};
  final Set<String> _joined = {};

  Future<void> _join(Routine routine) async {
    setState(() => _joining.add(routine.id));
    final ok = await ref
        .read(routinesProvider.notifier)
        .joinRoutine(routine.id);
    if (!mounted) return;
    setState(() {
      _joining.remove(routine.id);
      if (ok) _joined.add(routine.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Joined ${routine.displayName} — you will get check-in pings.'
              : 'Could not join that routine. Try again.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final routines = widget.routines;
    if (routines.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 48),
        child: EmptyState(
          icon: Icons.public_outlined,
          title: 'No public routines yet',
          subtitle: 'Public routines from the community will appear here.',
        ),
      );
    }
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final routine in routines)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: cs.primary.withValues(alpha: 0.15),
                child: Icon(Icons.public, color: cs.primary),
              ),
              title: Text(routine.displayName),
              subtitle: Text(
                '${routine.typeLabel} • ${routine.target} ${routine.unit}\n'
                '${routine.days.length} days per week',
              ),
              isThreeLine: true,
              trailing: _joined.contains(routine.id)
                  ? const Chip(
                      avatar: Icon(Icons.check, size: 14),
                      label: Text('Joined'),
                    )
                  : FilledButton(
                      onPressed: _joining.contains(routine.id)
                          ? null
                          : () => _join(routine),
                      child: Text(
                        _joining.contains(routine.id) ? 'Joining…' : 'Join',
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}

class _RoutineCard extends ConsumerWidget {
  final Routine routine;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onHighlights;
  final VoidCallback onShare;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onPingParticipants;
  final VoidCallback? onStartRoutine;

  const _RoutineCard({
    required this.routine,
    required this.onEdit,
    required this.onDelete,
    required this.onHighlights,
    required this.onShare,
    this.onToggleVisibility,
    this.onPingParticipants,
    this.onStartRoutine,
  });

  Widget _cardActionsRow(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isPublic = routine.visibility == 'public';
    return Row(
      children: [
        InkWell(
          onTap: routine.isOwner ? onToggleVisibility : null,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(isPublic ? Icons.public : Icons.lock_outline, size: 12),
                const SizedBox(width: 4),
                Text(
                  isPublic ? 'Public' : 'Private',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (routine.id.startsWith('client:')) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text('Pending sync', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
        const SizedBox(width: 8),
        if (routine.isOwner)
          TextButton.icon(
            onPressed: onShare,
            icon: const Icon(Icons.share_outlined, size: 14),
            label: const Text('Invite'),
          ),
        TextButton.icon(
          onPressed: onPingParticipants,
          icon: const Icon(Icons.notifications_none, size: 14),
          label: const Text('Ping'),
        ),
      ],
    );
  }

  static IconData _iconFor(String type) {
    switch (type) {
      case 'walk':
        return Icons.directions_walk;
      case 'run':
        return Icons.directions_run;
      case 'cycle':
        return Icons.directions_bike;
      case 'hike':
        return Icons.terrain;
      case 'workout':
        return LucideIcons.dumbbell;
      case 'gym':
        return Icons.warehouse_outlined;
      default:
        return Icons.repeat_rounded;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final days = routine.days;
    final completedToday = routine.completedToday;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: completedToday
              ? cs.primary.withValues(alpha: 0.5)
              : cs.outlineVariant,
        ),
      ),
      // IntrinsicHeight + stretch gives the rail the card's height without
      // an unbounded `height: double.infinity` (which overflowed in tests
      // and would layout-crash in an unbounded parent).
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 56,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.12),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
              child: Center(
                child: Icon(
                  _iconFor(routine.type),
                  color: cs.primary,
                  size: 26,
                ),
              ),
            ),
            Expanded(
              child: InkWell(
                // Partner routines are log/read-only: no editor access.
                onTap: routine.isOwner ? onEdit : null,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              routine.displayName.isNotEmpty
                                  ? routine.displayName
                                  : (routine.name.isNotEmpty
                                        ? routine.name
                                        : 'Other'),
                              style: TextStyle(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          if (routine.autoGenerated) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Auto',
                                style: TextStyle(
                                  color: cs.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.local_fire_department_outlined,
                            size: 13,
                            color: BuddyColors.gold,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${routine.streak} streak',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.75),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${routine.target} ${routine.unit}',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.6),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var i = 0; i < 7; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: days.contains(i)
                                      ? cs.primary.withValues(alpha: 0.2)
                                      : cs.surfaceContainerHighest,
                                ),
                                child: Text(
                                  _dayShort[i],
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: days.contains(i)
                                        ? cs.primary
                                        : cs.onSurface.withValues(alpha: 0.4),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _cardActionsRow(context),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    onPressed: completedToday
                        ? null
                        : () => _checkIn(context, ref, routine.id),
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.primary,
                      foregroundColor: cs.onPrimary,
                      disabledBackgroundColor: cs.primary.withValues(
                        alpha: 0.25,
                      ),
                      disabledForegroundColor: Theme.of(
                        context,
                      ).colorScheme.surface.withValues(alpha: 0.6),
                      minimumSize: const Size(88, 40),
                    ),
                    icon: Icon(
                      completedToday ? Icons.check_rounded : Icons.check,
                      size: 18,
                    ),
                    label: Text(completedToday ? 'Done' : 'Check in'),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Routine options',
                    icon: const Icon(Icons.more_vert, size: 20),
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          onEdit();
                        case 'highlights':
                          onHighlights();
                        case 'share':
                          onShare();
                        case 'visibility':
                          onToggleVisibility?.call();
                        case 'invite':
                          onShare();
                        case 'ping':
                          onPingParticipants?.call();
                        case 'start':
                          onStartRoutine?.call();
                        case 'delete':
                          onDelete();
                      }
                    },
                    itemBuilder: (_) => [
                      if (routine.isOwner)
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 16),
                              SizedBox(width: 8),
                              Text('Edit'),
                            ],
                          ),
                        ),
                      if (routine.isOwner)
                        const PopupMenuItem(
                          value: 'highlights',
                          child: Row(
                            children: [
                              Icon(Icons.photo_library_outlined, size: 16),
                              SizedBox(width: 8),
                              Text('Highlights'),
                            ],
                          ),
                        ),
                      if (routine.isOwner)
                        const PopupMenuItem(
                          value: 'share',
                          child: Row(
                            children: [
                              Icon(Icons.share_outlined, size: 16),
                              SizedBox(width: 8),
                              Text('Share'),
                            ],
                          ),
                        ),
                      if (routine.isOwner)
                        PopupMenuItem(
                          value: 'visibility',
                          child: Row(
                            children: [
                              Icon(
                                routine.visibility == 'public'
                                    ? Icons.lock_outline
                                    : Icons.public,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                routine.visibility == 'public'
                                    ? 'Make private'
                                    : 'Make public',
                              ),
                            ],
                          ),
                        ),
                      if (routine.isOwner)
                        const PopupMenuItem(
                          value: 'invite',
                          child: Row(
                            children: [
                              Icon(Icons.person_add_outlined, size: 16),
                              SizedBox(width: 8),
                              Text('Invite buddies'),
                            ],
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'ping',
                        child: Row(
                          children: [
                            Icon(Icons.notifications_none, size: 16),
                            SizedBox(width: 8),
                            Text('Ping participants'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'start',
                        child: Row(
                          children: [
                            Icon(Icons.play_arrow, size: 16),
                            SizedBox(width: 8),
                            Text('Start routine'),
                          ],
                        ),
                      ),
                      if (routine.isOwner)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, size: 16),
                              SizedBox(width: 8),
                              Text('Delete'),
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

  Future<void> _checkIn(BuildContext context, WidgetRef ref, String id) async {
    final created = await ref.read(routinesProvider.notifier).checkIn(id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            created == null ? 'Check-in failed' : 'Checked in — nice work!',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
