import 'package:flutter/material.dart';

import '../../../data/models/live.dart';

/// Host-only actions for your own live card (long-press in the browser):
/// end with/without replay (the caller confirms, then calls
/// `endLive(save_replay: ...)`), share, or copy the link.
Future<void> showHostLiveMenu(
  BuildContext context, {
  required BuddyLive live,
  required VoidCallback onEndWithReplay,
  required VoidCallback onEndWithoutReplay,
  required VoidCallback onShare,
  required VoidCallback onCopyLink,
}) {
  final cs = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: cs.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text(
                live.title.isNotEmpty ? live.title : 'Your live',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ListTile(
              leading: Icon(Icons.stop_circle_outlined, color: cs.error),
              title: const Text('End live with replay'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                onEndWithReplay();
              },
            ),
            ListTile(
              leading: Icon(Icons.stop_circle_outlined, color: cs.error),
              title: const Text('End live without replay'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                onEndWithoutReplay();
              },
            ),
            ListTile(
              leading: Icon(Icons.share_outlined, color: cs.onSurfaceVariant),
              title: const Text('Share'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                onShare();
              },
            ),
            ListTile(
              leading: Icon(Icons.link, color: cs.onSurfaceVariant),
              title: const Text('Copy link'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                onCopyLink();
              },
            ),
          ],
        ),
      ),
    ),
  );
}
