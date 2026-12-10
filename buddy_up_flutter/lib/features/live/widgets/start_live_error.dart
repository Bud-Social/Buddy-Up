import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../providers/live_parse.dart';

/// Surfaces a start-live failure with clean server wording (never raw
/// exception text). A 409 ("already live") gets a **Return to live**
/// action: straight into the existing live when the server carried its
/// id, otherwise into the Lives tab.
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
  final existingLiveId = liveIdFromStartError(error);
  messenger.showSnackBar(
    SnackBar(
      content: const Text('You already have an active live.'),
      action: SnackBarAction(
        label: existingLiveId != null ? 'Return to live' : 'Go to Lives',
        onPressed: () {
          if (existingLiveId != null) {
            context.push('/lives/$existingLiveId');
          } else {
            context.go('/lives');
          }
        },
      ),
    ),
  );
}
