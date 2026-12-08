import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../data/repositories/analytics_repository.dart';

/// In-app share-draft flow shared by activity, workout and routine shares.
///
/// Mirrors the countdown sheet in `countdowns_screen.dart`: the user picks a
/// visibility and caption, `sharePrepare({kind, obj_id, visibility, body})`
/// creates a server draft, and the composer opens on that exact draft
/// (`/create?draft=<id>`) where destination (feed / gym), caption and
/// visibility are finished and publishing goes through `sharePublish`.
/// The backend kinds are being added in parallel, so responses are read
/// defensively ([extractShareDraftId]) and callers keep their previous
/// direct/OS share as a fallback.

/// Visibility choices for a prepared feed draft — same set as the countdown
/// sheet (gym destination is picked in the composer, not here).
const List<String> shareDraftVisibilityOptions = [
  'public',
  'followers',
  'buddies',
  'private',
];

/// Human label for a visibility wire value.
String shareVisibilityLabel(String value) => switch (value) {
  'public' => 'Public',
  'followers' => 'Followers',
  'buddies' => 'Buddies',
  'gym_members' => 'Gym members',
  'private' => 'Private',
  _ => value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}',
};

/// Reads the prepared draft id out of a `sharePrepare` response.
///
/// Defensive about the still-landing backend shapes: the canonical envelope
/// is `{data: {draft_id}}` (what countdowns read), but a bare `{draft_id}`
/// or `{data: {id}}` is accepted too. Returns null when there is no usable
/// id — callers treat that as "prepare failed" and fall back.
String? extractShareDraftId(dynamic prepared) {
  if (prepared is! Map) return null;
  final data = prepared['data'];
  if (data is Map) {
    final nested = data['draft_id'] ?? data['id'];
    if (nested != null && nested.toString().isNotEmpty) {
      return nested.toString();
    }
  }
  final direct = prepared['draft_id'] ?? prepared['id'];
  if (direct != null && direct.toString().isNotEmpty) {
    return direct.toString();
  }
  return null;
}

/// Prepares a share draft server-side and returns its draft id (or null
/// when the response carries none). Throws whatever the repository throws
/// on a failed call so callers can surface `apiErrorMessage` and fall back
/// to their previous direct share.
Future<String?> prepareShareDraft(
  AnalyticsRepository repository, {
  required String kind,
  required String objId,
  required String visibility,
  required String body,
  Map<String, dynamic> extra = const {},
}) async {
  final prepared = await repository.sharePrepare({
    'kind': kind,
    'obj_id': objId,
    'visibility': visibility,
    'body': body,
    ...extra,
  });
  return extractShareDraftId(prepared);
}

/// Opens the composer on a prepared draft — the countdown hand-off.
void navigateToShareDraft(BuildContext context, String draftId) {
  context.go('/create?draft=$draftId');
}

/// Visibility chips, styled exactly like the countdown share sheet.
class ShareVisibilityChips extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final List<String> options;
  final bool enabled;

  const ShareVisibilityChips({
    super.key,
    required this.value,
    required this.onChanged,
    this.options = shareDraftVisibilityOptions,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      children: [
        for (final v in options)
          OutlinedButton(
            onPressed: enabled ? () => onChanged(v) : null,
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: value == v ? cs.primary : cs.outlineVariant,
              ),
              foregroundColor: value == v ? cs.primary : cs.onSurfaceVariant,
            ),
            child: Text(
              shareVisibilityLabel(v),
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }
}

/// Shows the share-draft sheet (preview, visibility chips, caption) and, on
/// a successful prepare, pops it and navigates to the composer on the draft.
///
/// Returns the prepared draft id, or null when the sheet was dismissed or
/// the secondary action was used. A failed prepare keeps the sheet open
/// with the server's message so the user can retry or fall back to
/// [onSecondary] (the previous OS/card share) instead of losing the tap.
Future<String?> showShareDraftSheet({
  required BuildContext context,
  required AnalyticsRepository repository,
  required String kind,
  required String objId,
  required String title,
  String? preview,
  String initialBody = '',
  String captionHint = 'Say something…',
  String initialVisibility = 'public',
  List<String> visibilityOptions = shareDraftVisibilityOptions,
  Future<void> Function()? onSecondary,
  String secondaryLabel = 'Save/Share image',
}) async {
  final draftId = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ShareDraftSheet(
      repository: repository,
      kind: kind,
      objId: objId,
      title: title,
      preview: preview,
      initialBody: initialBody,
      captionHint: captionHint,
      initialVisibility: initialVisibility,
      visibilityOptions: visibilityOptions,
      onSecondary: onSecondary,
      secondaryLabel: secondaryLabel,
    ),
  );
  if (draftId != null && draftId.isNotEmpty && context.mounted) {
    navigateToShareDraft(context, draftId);
  }
  return draftId;
}

class _ShareDraftSheet extends StatefulWidget {
  final AnalyticsRepository repository;
  final String kind;
  final String objId;
  final String title;
  final String? preview;
  final String initialBody;
  final String captionHint;
  final String initialVisibility;
  final List<String> visibilityOptions;
  final Future<void> Function()? onSecondary;
  final String secondaryLabel;

  const _ShareDraftSheet({
    required this.repository,
    required this.kind,
    required this.objId,
    required this.title,
    this.preview,
    required this.initialBody,
    required this.captionHint,
    required this.initialVisibility,
    required this.visibilityOptions,
    this.onSecondary,
    required this.secondaryLabel,
  });

  @override
  State<_ShareDraftSheet> createState() => _ShareDraftSheetState();
}

class _ShareDraftSheetState extends State<_ShareDraftSheet> {
  late String _visibility = widget.initialVisibility;
  late final TextEditingController _captionController = TextEditingController(
    text: widget.initialBody,
  );
  bool _busy = false;
  bool _secondaryBusy = false;
  String? _error;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final draftId = await prepareShareDraft(
        widget.repository,
        kind: widget.kind,
        objId: widget.objId,
        visibility: _visibility,
        body: _captionController.text,
      );
      if (!mounted) return;
      if (draftId == null || draftId.isEmpty) {
        setState(() {
          _busy = false;
          _error = 'Could not prepare that share for posting.';
        });
        return;
      }
      Navigator.of(context).pop(draftId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = apiErrorMessage(
          e,
          fallback: 'Could not prepare that share for posting.',
        );
      });
    }
  }

  Future<void> _secondary() async {
    final action = widget.onSecondary;
    if (action == null || _busy || _secondaryBusy) return;
    setState(() => _secondaryBusy = true);
    try {
      await action();
    } catch (_) {
      // The secondary actions handle their own failures (snackbars / copy
      // fallback); never strand the sheet in a busy state over them.
    } finally {
      if (mounted) setState(() => _secondaryBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            if (widget.preview != null && widget.preview!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                widget.preview!,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            ShareVisibilityChips(
              value: widget.visibilityOptions.contains(_visibility)
                  ? _visibility
                  : widget.visibilityOptions.first,
              options: widget.visibilityOptions,
              enabled: !_busy && !_secondaryBusy,
              onChanged: (v) => setState(() => _visibility = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _captionController,
              maxLines: 3,
              enabled: !_busy,
              decoration: InputDecoration(
                labelText: 'Caption',
                hintText: widget.captionHint,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || _secondaryBusy ? null : _share,
              child: _busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onPrimary,
                      ),
                    )
                  : const Text('Share'),
            ),
            if (widget.onSecondary != null) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy || _secondaryBusy ? null : _secondary,
                child: _secondaryBusy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: cs.primary,
                        ),
                      )
                    : Text(widget.secondaryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
