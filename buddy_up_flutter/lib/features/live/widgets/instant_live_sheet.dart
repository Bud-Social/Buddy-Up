import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/live_provider.dart';
import 'start_live_error.dart';

/// Quality preference persisted locally only — the server picks the
/// encoding ladder; this is the host's stated preference for next time.
const liveQualityPreferenceKey = 'live_quality_preference';

const liveQualityOptions = ['Auto', '720p', '1080p'];

/// "Go live instantly" preflight sheet: camera/mic permission rows,
/// quality + category + access chips, an OPTIONAL title (blank becomes
/// "Instant Live" server-side), and the replay consent choice.
Future<void> showInstantLiveSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const InstantLiveSheet(),
  );
}

class InstantLiveSheet extends ConsumerStatefulWidget {
  /// Test hook: when set, a successful start reports the new live id here
  /// instead of popping + navigating.
  final ValueChanged<String>? onLiveStarted;

  const InstantLiveSheet({super.key, this.onLiveStarted});

  @override
  ConsumerState<InstantLiveSheet> createState() => _InstantLiveSheetState();
}

class _InstantLiveSheetState extends ConsumerState<InstantLiveSheet> {
  final _titleController = TextEditingController();
  PermissionStatus? _camera;
  PermissionStatus? _microphone;
  String _quality = 'Auto';
  String? _category;
  String _mediaMode = 'host_video';
  String _access = 'public';
  String _recordingConsent = 'auto_record';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _loadQuality();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _loadPermissions() async {
    try {
      final camera = await Permission.camera.status;
      final mic = await Permission.microphone.status;
      if (!mounted) return;
      setState(() {
        _camera = camera;
        _microphone = mic;
      });
    } catch (_) {
      // Plugin unavailable (e.g. tests): rows show an unchecked state and
      // still offer Open settings.
    }
  }

  Future<void> _loadQuality() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(liveQualityPreferenceKey);
      if (saved != null && liveQualityOptions.contains(saved) && mounted) {
        setState(() => _quality = saved);
      }
    } catch (_) {
      // Preference storage unavailable: keep the Auto default.
    }
  }

  Future<void> _setQuality(String quality) async {
    setState(() => _quality = quality);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(liveQualityPreferenceKey, quality);
    } catch (_) {
      // Best-effort persistence only.
    }
  }

  Future<void> _request(Permission permission) async {
    try {
      final status = await permission.request();
      if (!mounted) return;
      setState(() {
        if (permission == Permission.camera) _camera = status;
        if (permission == Permission.microphone) _microphone = status;
      });
    } catch (_) {
      await _loadPermissions();
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a title before starting your live.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final repo = ref.read(liveRepositoryProvider);
      final data = <String, dynamic>{
        'title': _titleController.text.trim(),
        'live_type': 'open_sweat',
        'media_mode': _mediaMode,
        'category': _category ?? 'strength',
        'access': _access,
        'recording_consent': _recordingConsent,
      };
      final raw = await repo.startLive(data);
      Map<String, dynamic> payload = const {};
      if (raw is Map && raw['data'] is Map) {
        payload = Map<String, dynamic>.from(raw['data'] as Map);
      }
      final liveMap = payload['live'] is Map
          ? Map<String, dynamic>.from(payload['live'] as Map)
          : payload;
      final liveId = liveMap['id']?.toString() ?? '';
      if (liveId.isEmpty) {
        throw const FormatException('The server did not return the new live.');
      }
      if (!mounted) return;
      final hook = widget.onLiveStarted;
      if (hook != null) {
        hook(liveId);
        return;
      }
      Navigator.of(context).pop();
      context.push('/lives/$liveId');
    } catch (e) {
      if (mounted) showStartLiveError(context, e);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final categoriesAsync = ref.watch(liveCategoriesProvider);
    final categories = categoriesAsync.value ?? fallbackLiveCategories();
    final selectedCategory = _category ?? categories.first.value;
    final blankTitle = _titleController.text.trim().isEmpty;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Go live instantly',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'No title needed — just pick your setup and go.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 14),
            _permissionRow(
              icon: Icons.videocam_outlined,
              label: 'Camera',
              status: _camera,
              permission: Permission.camera,
            ),
            _permissionRow(
              icon: Icons.mic_none,
              label: 'Microphone',
              status: _microphone,
              permission: Permission.microphone,
            ),
            const SizedBox(height: 14),
            _sectionLabel('Quality'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final q in liveQualityOptions)
                  _chip(
                    label: q,
                    selected: _quality == q,
                    onSelected: () => _setQuality(q),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionLabel('Live title'),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'e.g. Evening strength session',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              blankTitle
                  ? 'Give your live a clear title.'
                  : 'This title appears on the live card.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
            ),
            const SizedBox(height: 16),
            _sectionLabel('Audio and video'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in const {
                  'audio_only': 'Audio only',
                  'host_video': 'Host video',
                  'speaker_stage': 'Approved speakers can speak',
                  'everyone_av': 'Everyone audio + video',
                }.entries)
                  _chip(
                    label: mode.value,
                    selected: _mediaMode == mode.key,
                    onSelected: () => setState(() => _mediaMode = mode.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionLabel('Category'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in categories)
                  _chip(
                    label: c.label.isNotEmpty
                        ? c.label
                        : liveCategoryLabel(c.value),
                    selected: selectedCategory == c.value,
                    onSelected: () => setState(() => _category = c.value),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionLabel('Who can watch'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in const ['public', 'buddies', 'private'])
                  _chip(
                    label: a[0].toUpperCase() + a.substring(1),
                    selected: _access == a,
                    onSelected: () => setState(() => _access = a),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionLabel('Recording'),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'auto_record',
                  label: Text('Publish replay'),
                ),
                ButtonSegment(value: 'opt_out', label: Text('Private master')),
              ],
              selected: {_recordingConsent},
              onSelectionChanged: (v) =>
                  setState(() => _recordingConsent = v.first),
            ),
            const SizedBox(height: 6),
            Text(
              _recordingConsent == 'auto_record'
                  ? 'This live is recorded and saved as a replay everyone can watch.'
                  : 'Only moderators keep a private recording to review this live — it is never shown to anyone.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: const Icon(Icons.videocam),
                label: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Go live'),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _submitting
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        context.push('/lives/create');
                      },
                child: const Text('Schedule for later instead'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    final cs = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: cs.primary,
      backgroundColor: cs.surfaceContainerHighest,
      side: BorderSide(color: selected ? cs.primary : cs.outlineVariant),
      labelStyle: TextStyle(
        color: selected ? cs.onPrimary : cs.onSurfaceVariant,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }

  Widget _permissionRow({
    required IconData icon,
    required String label,
    required PermissionStatus? status,
    required Permission permission,
  }) {
    final cs = Theme.of(context).colorScheme;
    final (text, ok) = switch (status) {
      PermissionStatus.granted => ('Allowed', true),
      PermissionStatus.denied => ('Not granted', false),
      PermissionStatus.permanentlyDenied => ('Blocked in settings', false),
      PermissionStatus.restricted => ('Restricted by device', false),
      PermissionStatus.provisional => ('Provisional', true),
      PermissionStatus.limited => ('Limited', true),
      null => ('Checking…', false),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: cs.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  text,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          if (ok)
            Icon(Icons.check_circle, size: 18, color: cs.primary)
          else if (status == PermissionStatus.permanentlyDenied)
            const TextButton(
              onPressed: openAppSettings,
              child: Text('Open settings'),
            )
          else
            TextButton(
              onPressed: () => _request(permission),
              child: const Text('Allow'),
            ),
        ],
      ),
    );
  }
}
