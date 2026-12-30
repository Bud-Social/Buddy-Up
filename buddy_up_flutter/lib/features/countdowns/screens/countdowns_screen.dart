import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../shared/navigation/main_header.dart';
import '../../../shared/widgets/post_share_card.dart';
import '../../../shared/widgets/unified_share_sheet.dart';
import '../../analytics/providers/analytics_provider.dart';
import '../../together/buddy_multi_picker.dart';
import '../models/countdown_colors.dart';
import '../models/countdown_models.dart';
import '../providers/countdown_provider.dart';
import '../../../core/offline/offline_sync_banner.dart';

/// Color map for template codes (falls back to template.color if not matched).
const Map<String, Color> _templateColors = {
  'sobriety': Color(0xFFEF4444),
  'no_artificial_sugars': Color(0xFFF59E0B),
  'no_animal_proteins': Color(0xFF22C55E),
  'gym_attendance': Color(0xFF3B82F6),
  'walking_days': Color(0xFF10B981),
  'no_drugs': Color(0xFFDC2626),
  'no_nut_month': Color(0xFFA855F7),
  'custom': Color(0xFF6B7280),
};

class _CountdownMetric extends StatelessWidget {
  final String label;
  final String value;
  final String detail;
  final Color color;

  const _CountdownMetric({
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.syne(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

Widget _metricDivider(ColorScheme cs) => Container(
  width: 1,
  height: 42,
  margin: const EdgeInsets.symmetric(horizontal: 8),
  color: cs.outlineVariant,
);

class CountdownsScreen extends ConsumerStatefulWidget {
  const CountdownsScreen({super.key});

  @override
  ConsumerState<CountdownsScreen> createState() => _CountdownsScreenState();
}

enum _CountdownFilter { all, active, completed, archived }

class _CountdownsScreenState extends ConsumerState<CountdownsScreen> {
  String? _creatingTemplateId;
  final TextEditingController _customReasonController = TextEditingController();
  int _targetCount = 0;
  final Set<String> _expandedIds = {};
  _CountdownFilter _filter = _CountdownFilter.all;
  String? _historyId;
  List<CountdownEvent> _history = const [];
  bool _historyLoading = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(countdownsProvider.notifier).load());
  }

  @override
  void dispose() {
    _customReasonController.dispose();
    super.dispose();
  }

  Color _colorFor(CountdownTemplate template) =>
      _templateColors[template.code] ??
      Color(int.tryParse(template.color.replaceAll('#', '0xFF')) ?? 0xFF6366f1);

  /// Counter colour by progress band (see [progressBandColor]): completed
  /// or >=75% green, >=50% amber, >=25% pink, otherwise blue — except a
  /// countdown with no target (or 0% progress), which keeps its template
  /// colour. Backward countdowns use the same bands on elapsed percent
  /// (`progressPercent` is current/target either way), so the colour warms
  /// as the run elapses towards the target. Missed-checkin text stays
  /// error-coloured regardless.
  Color _progressColor(UserCountdown c, ColorScheme cs) {
    if (c.completedAt != null) return countdownProgressGreen;
    final template = c.templateDetail;
    final fallback = template != null ? _colorFor(template) : cs.primary;
    if (c.targetCount <= 0) return fallback;
    return progressBandColor(c.progressPercent, fallback);
  }

  String _signalLabel(List<({String key, String label})> signals, String? key) {
    if (key == null || key.isEmpty) return '';
    for (final signal in signals) {
      if (signal.key == key) return signal.label;
    }
    for (final signal in fallbackCountdownSignals) {
      if (signal.key == key) return signal.label;
    }
    return key;
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    try {
      return DateFormat('MMM d, yyyy').format(DateTime.parse(iso).toLocal());
    } catch (_) {
      return iso;
    }
  }

  /// Pick a future target date+time: from tomorrow for day countdowns, from
  /// the next hour for hour countdowns (the server revalidates either way).
  Future<DateTime?> _pickTargetDateTime(
    BuildContext context,
    String unit,
  ) async {
    final now = DateTime.now();
    final isDays = unit != 'hours';
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = isDays ? today.add(const Duration(days: 1)) : today;
    final initial = isDays ? firstDate : now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  /// Show the "new countdown" bottom sheet.
  Future<void> _showCreateSheet() async {
    _customReasonController.clear();
    _targetCount = 0;
    setState(() => _creatingTemplateId = null);
    final targetController = TextEditingController();
    // Sheet-local state for the advanced sections (type/unit/signal/start/
    // visibility): mutated through the StatefulBuilder's setSheetState so
    // only the sheet subtree rebuilds.
    var selectedCountdownType = 'manual';
    // 'Other' card selection: custom reason without requiring a platform
    // custom template to exist (mapped to its id when one does).
    var creatingIsOther = false;
    var selectedUnit = 'days';
    String? selectedSignal;
    var selectedStartDate = DateTime.now();
    var selectedVisibility = 'private';
    var selectedDirection = 'forward';
    var selectedTargetType = 'count';
    DateTime? selectedTargetDate;
    List<({String key, String label})> knownSignals = fallbackCountdownSignals;
    final signalsFuture = ref.read(countdownsProvider.notifier).fetchSignals();
    signalsFuture.then((s) => knownSignals = s);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      // Chip selection must rebuild the SHEET subtree, not the page — a
      // page-level setState never reaches the overlay route, which left the
      // selected template visually unselected.
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => Consumer(
          // Use the sheet Consumer's own ref for watching so provider
          // changes (loading/error/templates) rebuild the sheet subtree
          // in its overlay route, not just the page behind it.
          builder: (_, sheetRef, _) {
            final countdownState = sheetRef.watch(countdownsProvider);
            final templates = countdownState.templates;
            final isLoading = countdownState.isLoading;
            // Active countdowns block their template (the server also
            // 400s duplicates; this is the friendly client-side gate) and
            // provide the custom-reason duplicate candidates.
            final activeCountdowns = countdownState.countdowns
                .where((c) => c.isActive && c.completedAt == null)
                .toList();
            final activeTemplateIds = <String>{
              for (final c in activeCountdowns) ...[
                if (c.templateId != null && c.templateId!.isNotEmpty)
                  c.templateId!,
                if (c.templateDetail?.id.isNotEmpty ?? false)
                  c.templateDetail!.id,
              ],
            };
            // The platform custom template is represented by the trailing
            // 'Other' card rather than its own card.
            CountdownTemplate? customTemplate;
            final templateCards = <CountdownTemplate>[];
            for (final t in templates) {
              if (t.code == 'custom') {
                customTemplate ??= t;
              } else {
                templateCards.add(t);
              }
            }
            final selectedTemplate = creatingIsOther
                ? customTemplate
                : templates
                      .where((t) => t.id == _creatingTemplateId)
                      .firstOrNull;
            final showCustomReason =
                creatingIsOther || selectedTemplate?.code == 'custom';
            final customDuplicate =
                showCustomReason &&
                hasDuplicateCustomReason(_customReasonController.text, [
                  for (final c in activeCountdowns) ...[
                    c.customReason,
                    c.displayReason,
                  ],
                ]);
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 20,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'New Countdown',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.onSurface,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Choose a reason',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _createTemplateRow(
                      templates: templateCards,
                      hasAnyTemplates: templates.isNotEmpty,
                      isLoading: isLoading,
                      error: countdownState.error,
                      activeTemplateIds: activeTemplateIds,
                      selectedTemplateId: _creatingTemplateId,
                      isOtherSelected: creatingIsOther,
                      onRetry: () =>
                          sheetRef.read(countdownsProvider.notifier).load(),
                      onSelectTemplate: (id) => setSheetState(() {
                        _creatingTemplateId = id;
                        creatingIsOther = false;
                      }),
                      onSelectOther: () => setSheetState(() {
                        creatingIsOther = true;
                        _creatingTemplateId = customTemplate?.id;
                      }),
                    ),
                    const SizedBox(height: 16),
                    if (showCustomReason) ...[
                      _customField(onChanged: () => setSheetState(() {})),
                      const SizedBox(height: 4),
                      Text(
                        'Custom reason — required for a custom countdown.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      if (customDuplicate) ...[
                        const SizedBox(height: 6),
                        Text(
                          'You already have an active countdown with this reason.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'How it advances',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: 'manual',
                          label: Text('Manual check-ins'),
                        ),
                        ButtonSegment(
                          value: 'automatic',
                          label: Text('Automatic'),
                        ),
                      ],
                      selected: {selectedCountdownType},
                      onSelectionChanged: (selection) => setSheetState(() {
                        selectedCountdownType = selection.first;
                        if (selectedCountdownType == 'manual') {
                          selectedSignal = null;
                        }
                      }),
                    ),
                    const SizedBox(height: 8),
                    if (selectedCountdownType == 'manual') ...[
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'days', label: Text('Days')),
                          ButtonSegment(value: 'hours', label: Text('Hours')),
                        ],
                        selected: {selectedUnit},
                        onSelectionChanged: (selection) => setSheetState(() {
                          selectedUnit = selection.first;
                          selectedSignal = resolveCompatibleSignal(
                            knownSignals,
                            selectedUnit,
                            selectedSignal,
                          );
                        }),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        selectedUnit == 'days'
                            ? 'You check in once a day to advance this countdown.'
                            : 'You check in once an hour to advance this countdown.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selectedUnit == 'days'
                            ? 'One check-in per day keeps it alive — missed days are counted as missed check-ins.'
                            : 'One check-in per hour keeps it alive — missed hours are counted as missed check-ins.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ] else ...[
                      FutureBuilder<List<({String key, String label})>>(
                        future: signalsFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Row(
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Text('Loading signals…'),
                              ],
                            );
                          }
                          final allSignals =
                              snapshot.data ?? fallbackCountdownSignals;
                          knownSignals = allSignals;
                          var signals = compatibleSignals(
                            allSignals,
                            selectedUnit,
                          );
                          if (signals.isEmpty && selectedUnit == 'hours') {
                            signals = const [
                              (
                                key: 'calendar_hour',
                                label: 'Time passing — each hour',
                              ),
                            ];
                          }
                          final effectiveSignal = resolveCompatibleSignal(
                            allSignals,
                            selectedUnit,
                            selectedSignal,
                          );
                          final selectedLabel = effectiveSignal == null
                              ? null
                              : _signalLabel(allSignals, effectiveSignal);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SegmentedButton<String>(
                                showSelectedIcon: false,
                                segments: const [
                                  ButtonSegment(
                                    value: 'days',
                                    label: Text('Days'),
                                  ),
                                  ButtonSegment(
                                    value: 'hours',
                                    label: Text('Hours'),
                                  ),
                                ],
                                selected: {selectedUnit},
                                onSelectionChanged: (selection) =>
                                    setSheetState(() {
                                      selectedUnit = selection.first;
                                      selectedSignal = resolveCompatibleSignal(
                                        allSignals,
                                        selectedUnit,
                                        selectedSignal,
                                      );
                                    }),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                key: ValueKey(
                                  'create-signal-$selectedUnit-$effectiveSignal',
                                ),
                                initialValue: effectiveSignal,
                                decoration: const InputDecoration(
                                  labelText: 'Advance signal',
                                  hintText: 'Choose a signal',
                                  border: OutlineInputBorder(),
                                ),
                                items: [
                                  for (final signal in signals)
                                    DropdownMenuItem(
                                      value: signal.key,
                                      // Cadence suffix is labelled under the
                                      // dropdown via automaticCadenceLabel.
                                      child: Text(signal.label),
                                    ),
                                ],
                                onChanged: (value) =>
                                    setSheetState(() => selectedSignal = value),
                              ),
                              if (selectedUnit == 'hours') ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Hourly countdowns advance on time passing only — activities advance day countdowns.',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                selectedLabel == null
                                    ? 'Pick what should advance this countdown.'
                                    : 'Advances automatically on $selectedLabel — no manual check-ins needed.',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              // Server gates automatic advances by unit
                              // (local day / hour bucket); label it here.
                              Text(
                                automaticCadenceLabel(selectedUnit),
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Direction',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: 'forward',
                          label: Text('Count up'),
                        ),
                        ButtonSegment(
                          value: 'backward',
                          label: Text('Count down'),
                        ),
                      ],
                      selected: {selectedDirection},
                      onSelectionChanged: (selection) => setSheetState(
                        () => selectedDirection = selection.first,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Target type',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'count', label: Text('Number')),
                        ButtonSegment(
                          value: 'date',
                          label: Text('Future date'),
                        ),
                      ],
                      selected: {selectedTargetType},
                      onSelectionChanged: (selection) => setSheetState(
                        () => selectedTargetType = selection.first,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (selectedTargetType == 'count')
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Target (optional)',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 100,
                            child: TextField(
                              controller: targetController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                hintText: '0 = no target',
                                hintStyle: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant
                                      .withValues(alpha: 0.5),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: Theme.of(
                                      ctx,
                                    ).colorScheme.outlineVariant,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: Theme.of(
                                      ctx,
                                    ).colorScheme.outlineVariant,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: Theme.of(ctx).colorScheme.primary,
                                  ),
                                ),
                                fillColor: Theme.of(
                                  ctx,
                                ).colorScheme.surfaceContainerHighest,
                                filled: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              style: TextStyle(
                                color: Theme.of(ctx).colorScheme.onSurface,
                              ),
                              onChanged: (v) {
                                _targetCount = int.tryParse(v) ?? 0;
                              },
                            ),
                          ),
                        ],
                      ),
                    if (selectedTargetType == 'date') ...[
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await _pickTargetDateTime(
                            sheetCtx,
                            selectedUnit,
                          );
                          if (picked != null) {
                            setSheetState(() => selectedTargetDate = picked);
                          }
                        },
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          selectedTargetDate == null
                              ? 'Pick a future date'
                              : DateFormat(
                                  'MMM d, yyyy HH:mm',
                                ).format(selectedTargetDate!),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (selectedTargetDate != null &&
                          targetDatePreview(
                                selectedTargetDate!,
                                selectedUnit,
                                DateTime.now(),
                              ) !=
                              null)
                        Text(
                          targetDatePreview(
                            selectedTargetDate!,
                            selectedUnit,
                            DateTime.now(),
                          )!,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        )
                      else
                        Text(
                          selectedUnit == 'hours'
                              ? 'Pick a time at least an hour from now.'
                              : 'Pick a date from tomorrow onwards.',
                          style: TextStyle(
                            color: selectedTargetDate == null
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Start date',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final today = DateTime.now();
                            final picked = await showDatePicker(
                              context: sheetCtx,
                              initialDate: selectedStartDate.isAfter(today)
                                  ? today
                                  : selectedStartDate,
                              firstDate: DateTime(2000),
                              lastDate: today,
                            );
                            if (picked != null) {
                              setSheetState(() => selectedStartDate = picked);
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text(
                            DateFormat('MMM d, yyyy').format(selectedStartDate),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Who can see this',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in const [
                          (value: 'public', label: 'Public'),
                          (value: 'followers', label: 'Followers'),
                          (value: 'buddies', label: 'Buddies'),
                          (value: 'private', label: 'Private'),
                        ])
                          ChoiceChip(
                            label: Text(option.label),
                            selected: selectedVisibility == option.value,
                            onSelected: (_) => setSheetState(
                              () => selectedVisibility = option.value,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isLoading
                                ? null
                                : () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              side: BorderSide(
                                color: Theme.of(ctx).colorScheme.outlineVariant,
                              ),
                              minimumSize: const Size(double.infinity, 44),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed:
                                (!creatingIsOther &&
                                        _creatingTemplateId == null) ||
                                    isLoading ||
                                    customDuplicate ||
                                    (selectedTargetType == 'date' &&
                                        (selectedTargetDate == null ||
                                            targetDatePreview(
                                                  selectedTargetDate!,
                                                  selectedUnit,
                                                  DateTime.now(),
                                                ) ==
                                                null)) ||
                                    (selectedCountdownType == 'automatic' &&
                                        (selectedSignal == null ||
                                            selectedSignal!.isEmpty))
                                ? null
                                : () async {
                                    // 'Other' maps to the platform custom
                                    // template when one exists, else an
                                    // empty template id + custom reason
                                    // (the provider sends template: null).
                                    final isCustom =
                                        creatingIsOther ||
                                        selectedTemplate?.code == 'custom';
                                    final custom = isCustom
                                        ? _customReasonController.text.trim()
                                        : null;
                                    if (isCustom && custom!.isEmpty) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Please enter a custom reason',
                                            style: TextStyle(
                                              color: Theme.of(
                                                ctx,
                                              ).colorScheme.onErrorContainer,
                                            ),
                                          ),
                                          backgroundColor: Theme.of(
                                            ctx,
                                          ).colorScheme.errorContainer,
                                        ),
                                      );
                                      return;
                                    }
                                    final templateIdToUse = creatingIsOther
                                        ? (customTemplate?.id ?? '')
                                        : (selectedTemplate?.id ??
                                              _creatingTemplateId ??
                                              '');
                                    Navigator.pop(ctx);
                                    await sheetRef
                                        .read(countdownsProvider.notifier)
                                        .create(
                                          templateId: templateIdToUse,
                                          customReason: custom,
                                          countdownType: selectedCountdownType,
                                          unit: selectedUnit,
                                          direction: selectedDirection,
                                          targetDate:
                                              selectedTargetType == 'date'
                                              ? selectedTargetDate!
                                                    .toIso8601String()
                                              : null,
                                          targetMode:
                                              selectedTargetType == 'date'
                                              ? 'date'
                                              : (_targetCount > 0
                                                    ? 'count'
                                                    : 'none'),
                                          targetCount:
                                              selectedTargetType == 'date'
                                              ? 0
                                              : _targetCount,
                                          startDate: DateFormat(
                                            'yyyy-MM-dd',
                                          ).format(selectedStartDate),
                                          autoAdvanceSignal:
                                              selectedCountdownType ==
                                                  'automatic'
                                              ? selectedSignal
                                              : null,
                                          visibility: selectedVisibility,
                                        );
                                    _customReasonController.clear();
                                    _targetCount = 0;
                                    setState(() => _creatingTemplateId = null);
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.onPrimary,
                              minimumSize: const Size(double.infinity, 44),
                            ),
                            child: isLoading
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Create'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    targetController.dispose();
  }

  /// Fixed-height horizontal card row for the create sheet. Templates the
  /// user already has an active countdown for render disabled with an
  /// 'Active' ribbon; the row always ends with an 'Other' card that
  /// reveals the custom-reason typer. Loading shows skeletons, a failed
  /// load shows retry, and an empty template list shows an empty state
  /// (plus 'Other', so a custom countdown is always possible).
  Widget _createTemplateRow({
    required List<CountdownTemplate> templates,
    required bool hasAnyTemplates,
    required bool isLoading,
    required String? error,
    required Set<String> activeTemplateIds,
    required String? selectedTemplateId,
    required bool isOtherSelected,
    required VoidCallback onRetry,
    required ValueChanged<String> onSelectTemplate,
    required VoidCallback onSelectOther,
  }) {
    final cs = Theme.of(context).colorScheme;
    const rowHeight = 124.0;

    if (isLoading && templates.isEmpty && !hasAnyTemplates) {
      return SizedBox(
        key: const ValueKey('template-loading-skeleton'),
        height: rowHeight,
        child: Row(
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 96,
                height: rowHeight,
                margin: EdgeInsets.only(right: i == 2 ? 0 : 8),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
          ],
        ),
      );
    }

    if (templates.isEmpty && !hasAnyTemplates && error != null) {
      return SizedBox(
        height: rowHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Could not load templates.',
              style: TextStyle(color: cs.error, fontSize: 13),
            ),
            const SizedBox(height: 4),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
    }

    Widget templateCard({
      required String icon,
      required String title,
      required Color accent,
      required bool selected,
      required bool disabled,
      required VoidCallback? onTap,
      double width = 96,
      bool showActiveRibbon = true,
      String? chipLabel,
    }) {
      return SizedBox(
        width: width,
        height: rowHeight,
        child: Stack(
          children: [
            Positioned.fill(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onTap,
                child: Container(
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: 0.18)
                        : cs.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? accent : cs.outlineVariant,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                  child: Opacity(
                    opacity: disabled ? 0.55 : 1,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(icon, style: const TextStyle(fontSize: 26)),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: disabled
                                  ? cs.onSurfaceVariant
                                  : selected
                                  ? accent
                                  : cs.onSurface,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (chipLabel != null) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              chipLabel,
                              style: TextStyle(
                                color: accent,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (disabled && showActiveRibbon)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Active',
                    style: TextStyle(
                      color: cs.onErrorContainer,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    Widget cardRow(List<Widget> cards) => SizedBox(
      height: rowHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => cards[i],
      ),
    );

    final otherCard = templateCard(
      icon: '➕',
      title: 'Other',
      accent: cs.primary,
      selected: isOtherSelected,
      disabled: false,
      onTap: onSelectOther,
    );

    if (templates.isEmpty && !hasAnyTemplates) {
      return cardRow([
        templateCard(
          icon: '📭',
          title: 'No templates available',
          accent: cs.onSurfaceVariant,
          selected: false,
          disabled: true,
          onTap: null,
          width: 120,
          showActiveRibbon: false,
        ),
        otherCard,
      ]);
    }

    Widget templateCardFor(CountdownTemplate t) {
      final disabled = activeTemplateIds.contains(t.id);
      return templateCard(
        icon: t.icon,
        title: t.title,
        accent: _colorFor(t),
        selected: !isOtherSelected && selectedTemplateId == t.id,
        disabled: disabled,
        onTap: disabled ? null : () => onSelectTemplate(t.id),
        chipLabel: t.defaultTarget > 0
            ? 'Target ${t.defaultTarget} ${t.unit}'
            : null,
      );
    }

    final groups = groupTemplatesByCategory(templates);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in groups) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              group.label,
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          cardRow([for (final t in group.templates) templateCardFor(t)]),
          const SizedBox(height: 12),
        ],
        cardRow([otherCard]),
      ],
    );
  }

  Widget _customField({VoidCallback? onChanged}) {
    return TextField(
      controller: _customReasonController,
      onChanged: onChanged == null ? null : (_) => onChanged(),
      maxLines: 2,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      decoration: InputDecoration(
        hintText: 'e.g. Days without coffee',
        hintStyle: TextStyle(
          color: Theme.of(
            context,
          ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
        ),
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        filled: true,
        contentPadding: const EdgeInsets.all(14),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(countdownsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        title: 'Countdowns & Streaks',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(countdownsProvider.notifier).load(),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: ref.watch(countdownsProvider).isLoading
                ? null
                : _showCreateSheet,
            tooltip: 'New countdown',
          ),
        ],
      ),
      body:
          ref.watch(countdownsProvider).isLoading &&
              ref.watch(countdownsProvider).countdowns.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const OfflineSyncBanner(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ref.read(countdownsProvider.notifier).load(),
                    child: _buildBody(state),
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: ref.watch(countdownsProvider).isLoading
            ? null
            : _showCreateSheet,
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody(CountdownsState state) {
    final cs = Theme.of(context).colorScheme;
    if (state.error != null && state.countdowns.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              state.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.read(countdownsProvider.notifier).load(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    bool matches(UserCountdown c) => switch (_filter) {
      _CountdownFilter.all => true,
      _CountdownFilter.active => c.isActive && c.completedAt == null,
      _CountdownFilter.completed => c.completedAt != null,
      _CountdownFilter.archived => !c.isActive && c.completedAt == null,
    };

    final visible = state.countdowns.where(matches).toList();
    final active = visible
        .where((c) => c.isActive && c.completedAt == null)
        .toList();
    final completed = visible.where((c) => c.completedAt != null).toList();
    final archived = visible
        .where((c) => !c.isActive && c.completedAt == null)
        .toList();

    Widget sectionHeader(String label) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in _CountdownFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(switch (filter) {
                      _CountdownFilter.all => 'All',
                      _CountdownFilter.active => 'Active',
                      _CountdownFilter.completed => 'Completed',
                      _CountdownFilter.archived => 'Archived',
                    }),
                    selected: _filter == filter,
                    selectedColor: cs.primary.withValues(alpha: 0.2),
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (state.fromCache) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.cloud_off, size: 14, color: cs.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Offline — showing saved countdowns. Changes sync when you reconnect.',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_filter == _CountdownFilter.all) ...[
          if (active.isNotEmpty) ...[
            sectionHeader('Active'),
            ...active.map(_countdownCard),
            const SizedBox(height: 24),
          ],
          if (completed.isNotEmpty) ...[
            sectionHeader('Completed'),
            ...completed.map(_countdownCard),
            const SizedBox(height: 24),
          ],
          if (archived.isNotEmpty) ...[
            sectionHeader('Archived'),
            ...archived.map(_countdownCard),
          ],
        ] else ...[
          ...visible.map(_countdownCard),
        ],
        if (visible.isEmpty)
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  state.countdowns.isEmpty
                      ? 'No countdowns yet'
                      : 'Nothing in this view',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  state.countdowns.isEmpty
                      ? 'Track sobriety, gym attendance, walking days and more.'
                      : 'Try another filter, or start a new countdown.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _countdownCard(UserCountdown c) {
    final cs = Theme.of(context).colorScheme;
    final isCompleted = c.completedAt != null;
    // Hero counter + progress bar follow the progress bands; the missed
    // sub-line below deliberately stays error-coloured.
    final color = _progressColor(c, cs);
    final progress = c.progressPercent;
    final expanded = _expandedIds.contains(c.id);
    final nextCheckin = DateTime.tryParse(c.nextCheckinAt ?? '')?.toLocal();
    final checkinLocked =
        nextCheckin != null && nextCheckin.isAfter(DateTime.now());

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCompleted
              ? cs.primary.withValues(alpha: 0.3)
              : cs.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Collapsed card: title + the big day counter only. Everything
            // else lives behind the dropdown.
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() {
                if (expanded) {
                  _expandedIds.remove(c.id);
                } else {
                  _expandedIds.add(c.id);
                }
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.displayReason,
                                  style: TextStyle(
                                    color: cs.onSurface,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (c.id.startsWith('client:'))
                                Container(
                                  margin: const EdgeInsets.only(left: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text('Pending sync', style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                                ),
                            ],
                          ),
                          if (c.startDate.isNotEmpty ||
                              (c.countdownType == 'manual' &&
                                  c.missedCheckins > 0)) ...[
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 4,
                              children: [
                                if (c.startDate.isNotEmpty)
                                  Text(
                                    'Started ${_formatDate(c.startDate)}',
                                    style: TextStyle(
                                      color: cs.onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                                  ),
                                if (c.countdownType == 'manual' &&
                                    c.missedCheckins > 0)
                                  Text(
                                    '· ${c.missedCheckins} missed',
                                    style: TextStyle(
                                      color: cs.error,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${c.currentCount}',
                          style: GoogleFonts.syne(
                            color: color,
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          c.direction == 'backward'
                              ? '${c.unit} to go'
                              : c.unit,
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              if (isCompleted)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Completed',
                    style: TextStyle(
                      color: cs.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (c.templateDetail != null &&
                  c.templateDetail!.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    c.templateDetail!.description,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _CountdownMetric(
                        label: 'Streak',
                        value: '${c.currentCount}',
                        detail: 'current ${c.unit}',
                        color: cs.primary,
                      ),
                    ),
                    _metricDivider(cs),
                    Expanded(
                      child: _CountdownMetric(
                        label: 'Check-ins',
                        value: '${c.effectiveCheckinCount}',
                        detail: 'real advances',
                        color: cs.onSurface,
                      ),
                    ),
                    _metricDivider(cs),
                    Expanded(
                      child: _CountdownMetric(
                        label: 'Resets',
                        value: '${c.resetsCount}',
                        detail: 'restarts',
                        color: cs.onSurface,
                      ),
                    ),
                    _metricDivider(cs),
                    Expanded(
                      child: _CountdownMetric(
                        label: 'Highest',
                        value: '${c.highestCount}',
                        detail: 'best ${c.unit}',
                        color: cs.tertiary,
                      ),
                    ),
                  ],
                ),
              ),
              if (c.countdownType == 'manual') ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    avatar: Icon(
                      Icons.warning_amber_outlined,
                      size: 16,
                      color: cs.error,
                    ),
                    label: Text('Missed: ${c.missedCheckins}'),
                    labelStyle: TextStyle(
                      color: cs.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (c.targetCount > 0) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress / 100,
                    minHeight: 6,
                    backgroundColor: cs.outlineVariant,
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${c.currentCount} ${c.unit}${c.currentCount != 1 ? 's' : ''}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'of ${c.targetCount} · ${progress.toStringAsFixed(0)}%',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ] else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'No target set',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (!isCompleted && c.countdownType == 'manual') ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            ref.watch(countdownsProvider).isLoading ||
                                checkinLocked
                            ? null
                            : () => _checkIn(c),
                        icon: const Icon(Icons.check_circle, size: 16),
                        label: Text(
                          checkinLocked
                              ? 'Next ${DateFormat('MMM d, HH:mm').format(nextCheckin)}'
                              : 'Check in',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: cs.primary,
                          side: BorderSide(color: cs.primary),
                          minimumSize: const Size(double.infinity, 36),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: ref.watch(countdownsProvider).isLoading
                          ? null
                          : () => _edit(c),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Edit'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant,
                        side: BorderSide(color: cs.outlineVariant),
                        minimumSize: const Size(double.infinity, 36),
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: ref.watch(countdownsProvider).isLoading
                          ? null
                          : () => _reset(c),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Reset'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.error,
                        ),
                        minimumSize: const Size(double.infinity, 36),
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (isCompleted)
                    TextButton.icon(
                      onPressed: ref.watch(countdownsProvider).isLoading
                          ? null
                          : () => _recreate(c),
                      icon: const Icon(Icons.replay, size: 14),
                      label: const Text('Recreate'),
                      style: TextButton.styleFrom(
                        textStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => _toggleHistory(c),
                    icon: const Icon(Icons.history, size: 14),
                    label: Text(
                      _historyId == c.id ? 'Hide history' : 'History',
                    ),
                    style: TextButton.styleFrom(
                      textStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: ref.watch(countdownsProvider).isLoading
                        ? null
                        : () => _delete(c),
                    icon: const Icon(Icons.delete_outline, size: 14),
                    label: const Text('Delete'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isCompleted || c.countdownType == 'manual')
                    TextButton.icon(
                      onPressed: ref.watch(countdownsProvider).isLoading
                          ? null
                          : () => _shareCountdown(c),
                      icon: const Icon(Icons.share, size: 14),
                      label: const Text('Share'),
                      style: TextButton.styleFrom(
                        textStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: cs.primary,
                        ),
                      ),
                    ),
                ],
              ),
              if (_historyId == c.id) _historyPanel(c),
              const SizedBox(height: 8),
              _partnersRow(c),
              const SizedBox(height: 8),
              Text(
                'Started ${_formatDate(c.startDate)}',
                style: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  fontSize: 11,
                ),
              ),
              if (c.targetDate != null &&
                  DateTime.tryParse(c.targetDate!) != null &&
                  targetDatePreview(
                        DateTime.parse(c.targetDate!),
                        c.unit,
                        DateTime.now(),
                      ) !=
                      null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Target: ${targetDatePreview(DateTime.parse(c.targetDate!), c.unit, DateTime.now())}',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                  ),
                ),
            ], // expanded details
          ],
        ),
      ),
    );
  }

  Widget _partnersRow(UserCountdown c) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.handshake_outlined, size: 16, color: cs.onSurfaceVariant),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            c.partnersCount > 0
                ? '${c.partnersCount} accountability ${c.partnersCount == 1 ? 'buddy' : 'buddies'}'
                : 'No accountability buddies yet',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
        ),
        TextButton(
          onPressed: () => _showCountdownPartners(c),
          child: const Text('Buddies together'),
        ),
      ],
    );
  }

  Future<void> _showCountdownPartners(UserCountdown c) async {
    final notifier = ref.read(countdownsProvider.notifier);
    final dio = ref.read(countdownApiClientProvider).dio;
    var partners = await notifier.getCountdownPartners(c.id);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Future<void> reload() async {
            final fresh = await notifier.getCountdownPartners(c.id);
            if (sheetContext.mounted) setSheetState(() => partners = fresh);
          }

          Future<void> invite() async {
            final picked = await showBuddyMultiPicker(
              context: sheetContext,
              ref: ref,
              title: 'Invite buddies to this countdown',
            );
            if (picked.isEmpty || !sheetContext.mounted) return;
            final result = await notifier.inviteCountdownPartnersBulk(
              c.id,
              picked,
            );
            if (!sheetContext.mounted) return;
            ScaffoldMessenger.of(sheetContext).showSnackBar(
              SnackBar(
                content: Text(
                  result.invited > 0
                      ? 'Invited ${result.invited} ${result.invited == 1 ? 'buddy' : 'buddies'}.'
                      : (result.errors.isNotEmpty
                            ? result.errors.first
                            : 'Could not invite those buddies.'),
                ),
              ),
            );
            await reload();
          }

          Future<void> pingPartner(String username) async {
            try {
              await dio.post(
                '/profiles/$username/ping/',
                data: {
                  'message':
                      'Join me on ${c.displayReason} — ${_formatDate(DateTime.now().toIso8601String())} check-in?',
                  'target_type': 'countdown',
                  'target_id': c.id,
                },
              );
              if (sheetContext.mounted) {
                ScaffoldMessenger.of(
                  sheetContext,
                ).showSnackBar(SnackBar(content: Text('Pinged @$username.')));
              }
            } catch (_) {
              if (sheetContext.mounted) {
                ScaffoldMessenger.of(sheetContext).showSnackBar(
                  SnackBar(content: Text('Could not ping @$username.')),
                );
              }
            }
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Buddies together',
                    style: Theme.of(sheetContext).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    c.displayReason,
                    style: TextStyle(
                      color: Theme.of(
                        sheetContext,
                      ).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (partners.isEmpty)
                    const Text(
                      'No accountability buddies yet. Invite one or more.',
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final p in partners)
                            ListTile(
                              leading: CircleAvatar(
                                child: Text(
                                  '${p['display_name'] ?? p['username'] ?? '?'}'
                                      .characters
                                      .first
                                      .toUpperCase(),
                                ),
                              ),
                              title: Text(
                                '${p['display_name'] ?? p['username'] ?? 'Buddy'}',
                              ),
                              subtitle: Text(
                                '@${p['username'] ?? ''} · ${p['status'] ?? ''}',
                              ),
                              trailing: p['status'] == 'accepted'
                                  ? IconButton(
                                      tooltip: 'Ping',
                                      icon: const Icon(Icons.bolt_outlined),
                                      onPressed: () =>
                                          pingPartner('${p['username'] ?? ''}'),
                                    )
                                  : null,
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: invite,
                    icon: const Icon(Icons.person_add_outlined, size: 18),
                    label: const Text('Invite buddies'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Load a countdown's stream — the log of every check-in, automatic advance,
  /// reset and completion. Mirrors the web History disclosure.
  Future<void> _toggleHistory(UserCountdown c) async {
    if (_historyId == c.id) {
      setState(() {
        _historyId = null;
        _history = const [];
      });
      return;
    }
    setState(() {
      _historyId = c.id;
      _history = const [];
      _historyLoading = true;
    });
    await _loadHistory(c);
  }

  Future<void> _loadHistory(UserCountdown c) async {
    try {
      final raw = await ref
          .read(countdownRepositoryProvider)
          .listEvents(c.id, limit: 50);
      final data = raw is Map ? raw['data'] : raw;
      final events = (data is List ? data : const [])
          .whereType<Map>()
          .map((e) => CountdownEvent.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (mounted && _historyId == c.id) {
        setState(() => _history = events);
      }
    } catch (_) {
      if (mounted && _historyId == c.id) {
        setState(() => _history = const []);
      }
    } finally {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  String _eventLabel(String type) => switch (type) {
    'create' => 'Created',
    'checkin' => 'Checked in',
    'reset' => 'Reset',
    'auto_advance' => 'Advanced automatically',
    'complete' => 'Completed',
    'edit' => 'Edited',
    'note' => 'Note',
    _ => type,
  };

  Widget _historyPanel(UserCountdown c) {
    final cs = Theme.of(context).colorScheme;
    if (_historyLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              'Loading history…',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }
    if (_history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'No history yet — check in and it will appear here.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'History',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _historyLoading ? null : () => _addNote(c),
                icon: const Icon(Icons.note_add_outlined, size: 14),
                label: const Text('Add note'),
                style: TextButton.styleFrom(
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          for (final event in _history)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _eventLabel(event.eventType),
                          style: TextStyle(
                            color: event.eventType == 'reset'
                                ? cs.error
                                : event.eventType == 'complete'
                                ? cs.primary
                                : Theme.of(context).colorScheme.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${event.countAfter} ${event.unit}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        event.occurredAt == null
                            ? ''
                            : DateFormat(
                                'MMM d, HH:mm',
                              ).format(event.occurredAt!.toLocal()),
                        style: TextStyle(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  if (event.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        event.note,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Add a free-text note to this countdown's event stream. The backend
  /// endpoint is landing in parallel, so failures surface the server error
  /// (via the provider state) instead of pretending the note saved.
  Future<void> _addNote(UserCountdown c) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surface,
        title: const Text('Add a note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          maxLength: 280,
          decoration: const InputDecoration(
            hintText: 'How is it going?',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save note'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || note.isEmpty || !mounted) return;
    final ok = await ref.read(countdownsProvider.notifier).addNote(c.id, note);
    if (!mounted) return;
    if (ok) {
      setState(() => _historyLoading = true);
      await _loadHistory(c);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Note added to history.')));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(countdownsProvider).error ??
                'Could not add that note — notes may not be available yet.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
        ),
      );
    }
  }

  /// Delete a countdown after confirmation.
  Future<void> _delete(UserCountdown c) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Delete countdown?'),
        content: Text(
          '“${c.displayReason}” and its history will be permanently removed.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final ok = await ref.read(countdownsProvider.notifier).delete(c.id);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(countdownsProvider).error ??
                'Could not delete that countdown.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
        ),
      );
    } else if (_historyId == c.id) {
      setState(() {
        _historyId = null;
        _history = const [];
      });
    }
  }

  /// Start a fresh run from a completed countdown — the web "Recreate" action.
  Future<void> _recreate(UserCountdown c) async {
    final created = await ref
        .read(countdownsProvider.notifier)
        .create(
          templateId: c.templateId ?? '',
          customReason: c.customReason,
          countdownType: c.countdownType,
          unit: c.unit,
          targetCount: c.targetCount,
          autoAdvanceSignal: c.countdownType == 'automatic'
              ? c.autoAdvanceSignal
              : null,
          visibility: c.visibility,
        );
    if (created == null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(countdownsProvider).error ??
                'Could not recreate that countdown.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
        ),
      );
    }
  }

  /// Share a countdown: generated card first, then a destination selector —
  /// BuddyUp Fit (prepared draft finished in the composer) or social apps
  /// (card image via the OS share sheet). Same flow as activities.
  Future<void> _shareCountdown(UserCountdown c) async {
    final profile = ref.read(authProvider).profile;
    final pct = c.progressPercent;
    final target = c.targetCount;
    final preview = [
      c.displayReason,
      target > 0
          ? '${c.currentCount} / $target ${c.unit}'
          : '${c.currentCount} ${c.unit}',
      if (target > 0) 'Progress: ${pct.toStringAsFixed(0)}%',
      '#BuddyUp #Countdown #Streak',
    ].join('\n');
    final anchorContext = context;
    // iOS needs the button's rect to present the share sheet from.
    final box = anchorContext.findRenderObject() as RenderBox?;
    final shareOrigin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    await showUnifiedShareSheet(
      context: context,
      title: 'Share countdown',
      previewText: preview,
      initialCaption: preview,
      captionHint: 'Say something about this countdown…',
      buildCard: () => PostShareCardRenderer().renderShareCard(
        authorName: profile?.displayName ?? '',
        username: profile?.username ?? '',
        avatarUrl: profile?.avatarUrl.isNotEmpty == true
            ? profile!.avatarUrl
            : null,
        body: preview,
        workout: {
          'countdown_reason': c.displayReason,
          'count': c.currentCount,
          'target_count': c.targetCount,
          'countdown_unit': c.unit,
          'elapsed_units': c.daysSinceStart,
          'highest_count': c.highestCount,
          'countdown_type': c.countdownType,
        },
        postType: 'countdown',
        fileName: 'buddyup_countdown_${c.id}.png',
      ),
      onBuddyUp: ({required visibility, required caption}) async {
        final prepared = await ref
            .read(analyticsRepositoryProvider)
            .sharePrepare({
              'kind': 'countdown',
              'obj_id': c.id,
              'visibility': visibility,
              'body': caption,
            });
        final data = prepared is Map ? prepared['data'] : null;
        final draftId = data is Map ? data['draft_id']?.toString() : null;
        return draftId != null && draftId.isNotEmpty ? draftId : null;
      },
      sharePositionOrigin: shareOrigin,
    );
  }

  Future<void> _checkIn(UserCountdown c) async {
    final ok = await ref.read(countdownsProvider.notifier).checkIn(c.id);
    if (!mounted) return;
    final message = ref.read(countdownsProvider).error;
    final offline = ok && (message?.startsWith('Saved offline') ?? false);
    if (offline) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message!)));
      return;
    }
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message ?? 'Check-in failed',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
        ),
      );
    }
  }

  Future<void> _reset(UserCountdown c) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Reset countdown?'),
        content: Text(
          'This will set your progress back to zero.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref.read(countdownsProvider.notifier).reset(c.id);
    }
  }

  Future<void> _edit(UserCountdown c) async {
    _customReasonController.text = c.customReason;
    _targetCount = c.targetCount;
    setState(() => _creatingTemplateId = c.templateId);
    final targetController = TextEditingController(
      text: c.targetCount > 0 ? c.targetCount.toString() : '',
    );
    // Sheet-local edit state for type/signal, prefilled from the countdown.
    var editCountdownType = c.countdownType == 'automatic'
        ? 'automatic'
        : 'manual';
    String? editSignal = editCountdownType == 'automatic'
        ? ((c.autoAdvanceSignal != null && c.autoAdvanceSignal!.isNotEmpty)
              ? c.autoAdvanceSignal
              : null)
        : null;
    var editUnit = c.unit == 'hours' ? 'hours' : 'days';
    var editDirection = c.direction == 'backward' ? 'backward' : 'forward';
    final parsedTargetDate = DateTime.tryParse(c.targetDate ?? '');
    var editTargetType = (c.targetMode == 'date' && parsedTargetDate != null)
        ? 'date'
        : 'count';
    DateTime? editTargetDate = parsedTargetDate;
    List<({String key, String label})> editKnownSignals =
        fallbackCountdownSignals;
    final signalsFuture = ref.read(countdownsProvider.notifier).fetchSignals();
    signalsFuture.then((s) => editKnownSignals = s);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Edit Countdown',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Reason',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _customReasonController,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface),
                  decoration: InputDecoration(
                    hintText: c.displayReason,
                    hintStyle: TextStyle(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Theme.of(ctx).colorScheme.outlineVariant,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Theme.of(ctx).colorScheme.primary,
                      ),
                    ),
                    fillColor: Theme.of(
                      ctx,
                    ).colorScheme.surfaceContainerHighest,
                    filled: true,
                    contentPadding: const EdgeInsets.all(14),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'How it advances',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: 'manual',
                      label: Text('Manual check-ins'),
                    ),
                    ButtonSegment(value: 'automatic', label: Text('Automatic')),
                  ],
                  selected: {editCountdownType},
                  onSelectionChanged: (selection) => setSheetState(() {
                    editCountdownType = selection.first;
                    if (editCountdownType == 'manual') editSignal = null;
                  }),
                ),
                const SizedBox(height: 8),
                if (editCountdownType == 'automatic')
                  FutureBuilder<List<({String key, String label})>>(
                    future: signalsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('Loading signals…'),
                          ],
                        );
                      }
                      final allSignals =
                          snapshot.data ?? fallbackCountdownSignals;
                      editKnownSignals = allSignals;
                      var items = compatibleSignals(allSignals, editUnit);
                      if (items.isEmpty && editUnit == 'hours') {
                        items = const [
                          (
                            key: 'calendar_hour',
                            label: 'Time passing — each hour',
                          ),
                        ];
                      }
                      final effectiveEditSignal = resolveCompatibleSignal(
                        allSignals,
                        editUnit,
                        editSignal,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: 'days', label: Text('Days')),
                              ButtonSegment(
                                value: 'hours',
                                label: Text('Hours'),
                              ),
                            ],
                            selected: {editUnit},
                            onSelectionChanged: (selection) =>
                                setSheetState(() {
                                  editUnit = selection.first;
                                  editSignal = resolveCompatibleSignal(
                                    allSignals,
                                    editUnit,
                                    editSignal,
                                  );
                                }),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            key: ValueKey(
                              'edit-signal-$editUnit-$effectiveEditSignal',
                            ),
                            initialValue: effectiveEditSignal,
                            decoration: const InputDecoration(
                              labelText: 'Advance signal',
                              hintText: 'Choose a signal',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final signal in items)
                                DropdownMenuItem(
                                  value: signal.key,
                                  child: Text(signal.label),
                                ),
                            ],
                            onChanged: (value) =>
                                setSheetState(() => editSignal = value),
                          ),
                          if (editUnit == 'hours') ...[
                            const SizedBox(height: 8),
                            Text(
                              'Hourly countdowns advance on time passing only — activities advance day countdowns.',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            effectiveEditSignal == null
                                ? 'Pick what should advance this countdown.'
                                : 'Advances automatically on ${_signalLabel(allSignals, effectiveEditSignal)} — no manual check-ins needed.',
                            style: TextStyle(
                              color: effectiveEditSignal == null
                                  ? Theme.of(context).colorScheme.error
                                  : Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            automaticCadenceLabel(editUnit),
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      );
                    },
                  )
                else ...[
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'days', label: Text('Days')),
                      ButtonSegment(value: 'hours', label: Text('Hours')),
                    ],
                    selected: {editUnit},
                    onSelectionChanged: (selection) => setSheetState(() {
                      editUnit = selection.first;
                      editSignal = resolveCompatibleSignal(
                        editKnownSignals,
                        editUnit,
                        editSignal,
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You check in manually to advance this countdown.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Direction',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'forward', label: Text('Count up')),
                    ButtonSegment(value: 'backward', label: Text('Count down')),
                  ],
                  selected: {editDirection},
                  onSelectionChanged: (selection) =>
                      setSheetState(() => editDirection = selection.first),
                ),
                const SizedBox(height: 16),
                Text(
                  'Target type',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'count', label: Text('Number')),
                    ButtonSegment(value: 'date', label: Text('Future date')),
                  ],
                  selected: {editTargetType},
                  onSelectionChanged: (selection) =>
                      setSheetState(() => editTargetType = selection.first),
                ),
                const SizedBox(height: 16),
                if (editTargetType == 'count')
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Target',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: targetController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: '0 = no target',
                            hintStyle: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant
                                  .withValues(alpha: 0.5),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Theme.of(ctx).colorScheme.outlineVariant,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Theme.of(ctx).colorScheme.outlineVariant,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Theme.of(ctx).colorScheme.primary,
                              ),
                            ),
                            fillColor: Theme.of(
                              ctx,
                            ).colorScheme.surfaceContainerHighest,
                            filled: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                          style: TextStyle(
                            color: Theme.of(ctx).colorScheme.onSurface,
                          ),
                          onChanged: (v) {
                            _targetCount = int.tryParse(v) ?? 0;
                          },
                        ),
                      ),
                    ],
                  ),
                if (editTargetType == 'date') ...[
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await _pickTargetDateTime(ctx, editUnit);
                      if (picked != null) {
                        setSheetState(() => editTargetDate = picked);
                      }
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(
                      editTargetDate == null
                          ? 'Pick a future date'
                          : DateFormat(
                              'MMM d, yyyy HH:mm',
                            ).format(editTargetDate!),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (editTargetDate != null &&
                      targetDatePreview(
                            editTargetDate!,
                            editUnit,
                            DateTime.now(),
                          ) !=
                          null)
                    Text(
                      targetDatePreview(
                        editTargetDate!,
                        editUnit,
                        DateTime.now(),
                      )!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    )
                  else
                    Text(
                      editUnit == 'hours'
                          ? 'Pick a time at least an hour from now.'
                          : 'Pick a date from tomorrow onwards.',
                      style: TextStyle(
                        color: editTargetDate == null
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.onSurfaceVariant,
                          side: BorderSide(
                            color: Theme.of(ctx).colorScheme.outlineVariant,
                          ),
                          minimumSize: const Size(double.infinity, 44),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed:
                            ref.watch(countdownsProvider).isLoading ||
                                (editTargetType == 'date' &&
                                    (editTargetDate == null ||
                                        targetDatePreview(
                                              editTargetDate!,
                                              editUnit,
                                              DateTime.now(),
                                            ) ==
                                            null)) ||
                                (editCountdownType == 'automatic' &&
                                    (editSignal == null || editSignal!.isEmpty))
                            ? null
                            : () async {
                                final reason = _customReasonController.text
                                    .trim();
                                await ref
                                    .read(countdownsProvider.notifier)
                                    .update(
                                      c.id,
                                      UpdateUserCountdown(
                                        customReason: reason.isNotEmpty
                                            ? reason
                                            : null,
                                        countdownType: editCountdownType,
                                        unit: editUnit,
                                        direction: editDirection,
                                        targetDate: editTargetType == 'date'
                                            ? editTargetDate!.toIso8601String()
                                            : null,
                                        targetMode: editTargetType == 'date'
                                            ? 'date'
                                            : (_targetCount > 0
                                                  ? 'count'
                                                  : 'none'),
                                        // '' clears the signal when switching to
                                        // manual (backend forbids manual+signal).
                                        autoAdvanceSignal:
                                            editCountdownType == 'automatic'
                                            ? editSignal
                                            : '',
                                        targetCount: editTargetType == 'date'
                                            ? 0
                                            : (_targetCount > 0
                                                  ? _targetCount
                                                  : null),
                                      ),
                                    );
                                if (ctx.mounted) Navigator.pop(ctx);
                                _customReasonController.clear();
                                _targetCount = 0;
                                setState(() => _creatingTemplateId = null);
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary,
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.onPrimary,
                          minimumSize: const Size(double.infinity, 44),
                        ),
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    targetController.dispose();
  }
}
