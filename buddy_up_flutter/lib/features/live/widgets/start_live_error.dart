import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../data/repositories/live_repository.dart';
import '../providers/live_parse.dart';
import 'instant_live_sheet.dart';

/// Surfaces a start-live failure with clean server wording (never raw
/// exception text). A 409 ("already live") opens a dialog offering
/// **Return to your live** or **End & start new** (with a segmented
/// replay choice for the old live) when the server carried the existing
/// live's id/title (`data.live.{id,title}`); otherwise it falls back to
/// the snackbar deep-link into the Lives tab.
void showStartLiveError(
  BuildContext context,
  Object error, {
  String fallback = 'Could not start this live.',
}) {
  final messenger = ScaffoldMessenger.of(context);
  if (apiStatusCode(error) != 409) {
    messenger.showSnackBar(
      SnackBar(content: Text(apiErrorMessage(error, fallback: fallback))),
    );
    return;
  }
  final existing = existingLiveFromStartError(error);
  final existingLiveId = existing.id ?? liveIdFromStartError(error);
  if (existingLiveId == null) {
    messenger.showSnackBar(
      SnackBar(
        content: const Text('You already have an active live.'),
        action: SnackBarAction(
          label: 'Go to Lives',
          onPressed: () => context.go('/lives'),
        ),
      ),
    );
    return;
  }

  // Capture the outer (sheet/screen) context: the dialog's own context is
  // gone once popped, but the caller context survives to open the instant
  // sheet after we end the old live.
  final outerContext = context;
  var saveReplay = true;
  showDialog<void>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('You already have an active live'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              existing.title != null && existing.title!.isNotEmpty
                  ? '"${existing.title}" is still live.'
                  : 'Your previous live is still running.',
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Save replay')),
                ButtonSegment(value: false, label: Text('No replay')),
              ],
              selected: {saveReplay},
              onSelectionChanged: (v) =>
                  setDialogState(() => saveReplay = v.first),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              outerContext.push('/lives/$existingLiveId');
            },
            child: const Text('Return to your live'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await LiveRepository(
                  ApiClient().dio,
                ).endLive(existingLiveId, {'save_replay': saveReplay});
              } catch (e) {
                if (outerContext.mounted) {
                  ScaffoldMessenger.of(outerContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        apiErrorMessage(
                          e,
                          fallback: 'Could not end your previous live.',
                        ),
                      ),
                    ),
                  );
                }
                return;
              }
              if (outerContext.mounted) {
                await showInstantLiveSheet(outerContext);
              }
            },
            child: const Text('End & start new'),
          ),
        ],
      ),
    ),
  );
}
