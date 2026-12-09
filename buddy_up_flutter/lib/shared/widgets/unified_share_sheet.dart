import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_error.dart';
import '../../features/analytics/utils/analytics_share.dart'
    show buddyUpWebOrigin;

/// Where a generated share card is going: back into BuddyUp Fit (a prepared
/// draft the composer finishes) or out to social apps via the OS sheet.
enum ShareDestination { buddyUp, social }

/// Builds the branded card image for [UnifiedShareSheet]. Called lazily —
/// once when the sheet opens (for the preview) and cached for sharing.
typedef ShareCardBuilder = Future<File?> Function();

/// Prepares a BuddyUp draft for the chosen audience/caption and returns its
/// draft id (the sheet then opens the composer on it), or null on failure.
typedef BuddyUpShareAction =
    Future<String?> Function({
      required String visibility,
      required String caption,
    });

/// One consistent share flow for countdowns, activities, routines and
/// workouts:
///
/// 1. the branded card is generated and previewed,
/// 2. the user picks **BuddyUp Fit** or **Social apps**,
/// 3. BuddyUp continues into the composer on a prepared draft (caption,
///    visibility and feed/gym/community destination are finished there),
///    while Social shares the card image + text through the OS sheet, with
///    copy-text and download fallbacks.
Future<void> showUnifiedShareSheet({
  required BuildContext context,
  required String title,
  required String previewText,
  String initialCaption = '',
  String captionHint = 'Say something…',
  List<String> visibilityOptions = const [
    'public',
    'followers',
    'buddies',
    'private',
  ],
  String initialVisibility = 'public',
  required ShareCardBuilder buildCard,
  required BuddyUpShareAction onBuddyUp,
  String shareUrl = buddyUpWebOrigin,
  Rect? sharePositionOrigin,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _UnifiedShareSheet(
      title: title,
      previewText: previewText,
      initialCaption: initialCaption,
      captionHint: captionHint,
      visibilityOptions: visibilityOptions,
      initialVisibility: initialVisibility,
      buildCard: buildCard,
      onBuddyUp: onBuddyUp,
      shareUrl: shareUrl,
      sharePositionOrigin: sharePositionOrigin,
    ),
  );
}

String _visibilityLabel(String value) => switch (value) {
  'public' => 'Public',
  'followers' => 'Followers',
  'buddies' => 'Buddies',
  'gym_members' => 'Gym members',
  'private' => 'Private',
  _ => value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}',
};

class _UnifiedShareSheet extends StatefulWidget {
  final String title;
  final String previewText;
  final String initialCaption;
  final String captionHint;
  final List<String> visibilityOptions;
  final String initialVisibility;
  final ShareCardBuilder buildCard;
  final BuddyUpShareAction onBuddyUp;
  final String shareUrl;
  final Rect? sharePositionOrigin;

  const _UnifiedShareSheet({
    required this.title,
    required this.previewText,
    required this.initialCaption,
    required this.captionHint,
    required this.visibilityOptions,
    required this.initialVisibility,
    required this.buildCard,
    required this.onBuddyUp,
    required this.shareUrl,
    this.sharePositionOrigin,
  });

  @override
  State<_UnifiedShareSheet> createState() => _UnifiedShareSheetState();
}

class _UnifiedShareSheetState extends State<_UnifiedShareSheet> {
  ShareDestination _destination = ShareDestination.buddyUp;
  late String _visibility =
      widget.visibilityOptions.contains(widget.initialVisibility)
      ? widget.initialVisibility
      : widget.visibilityOptions.first;
  late final TextEditingController _captionController = TextEditingController(
    text: widget.initialCaption,
  );
  Future<File?>? _cardFuture;
  File? _cardFile;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cardFuture = widget.buildCard().then((file) {
      _cardFile = file;
      return file;
    });
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  String get _shareText {
    final caption = _captionController.text.trim();
    final body = caption.isEmpty ? widget.previewText.trim() : caption;
    return body.isEmpty ? widget.shareUrl : '$body\n${widget.shareUrl}';
  }

  Future<void> _shareToBuddyUp() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final draftId = await widget.onBuddyUp(
        visibility: _visibility,
        caption: _captionController.text.trim(),
      );
      if (!mounted) return;
      if (draftId == null || draftId.isEmpty) {
        setState(() {
          _busy = false;
          _error = 'Could not prepare that share for posting.';
        });
        return;
      }
      Navigator.of(context).pop();
      if (mounted) context.go('/create?draft=$draftId');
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

  Future<void> _shareToSocial() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = _cardFile ?? await _cardFuture;
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          subject: widget.title,
          text: _shareText,
          files: [if (file != null) XFile(file.path)],
          sharePositionOrigin: widget.sharePositionOrigin,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      // No share sheet on this platform: copying is the honest fallback.
      try {
        await Clipboard.setData(ClipboardData(text: _shareText));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Copied — share it anywhere.')),
          );
          Navigator.of(context).pop();
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = 'Could not share that card.';
          });
        }
      }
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
        child: SingleChildScrollView(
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
              const SizedBox(height: 12),
              // Generated card preview.
              FutureBuilder<File?>(
                future: _cardFuture,
                builder: (context, snapshot) {
                  final file = snapshot.data;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 180,
                      color: cs.surfaceContainerHighest,
                      alignment: Alignment.center,
                      child: snapshot.connectionState != ConnectionState.done
                          ? const CircularProgressIndicator()
                          : file != null && file.existsSync()
                          ? Image.file(
                              file,
                              fit: BoxFit.contain,
                              width: double.infinity,
                            )
                          : Text(
                              widget.previewText,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              SegmentedButton<ShareDestination>(
                segments: const [
                  ButtonSegment(
                    value: ShareDestination.buddyUp,
                    label: Text('BuddyUp Fit'),
                    icon: Icon(Icons.fitness_center, size: 16),
                  ),
                  ButtonSegment(
                    value: ShareDestination.social,
                    label: Text('Social apps'),
                    icon: Icon(Icons.share, size: 16),
                  ),
                ],
                selected: {_destination},
                onSelectionChanged: _busy
                    ? null
                    : (value) => setState(() => _destination = value.first),
              ),
              const SizedBox(height: 12),
              if (_destination == ShareDestination.buddyUp) ...[
                Wrap(
                  spacing: 8,
                  children: [
                    for (final v in widget.visibilityOptions)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _visibility = v),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: _visibility == v
                                ? cs.primary
                                : cs.outlineVariant,
                          ),
                          foregroundColor: _visibility == v
                              ? cs.primary
                              : cs.onSurfaceVariant,
                        ),
                        child: Text(
                          _visibilityLabel(v),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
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
                Text(_error!, style: TextStyle(color: cs.error, fontSize: 12)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy
                    ? null
                    : _destination == ShareDestination.buddyUp
                    ? _shareToBuddyUp
                    : _shareToSocial,
                child: _busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: cs.onPrimary,
                        ),
                      )
                    : Text(
                        _destination == ShareDestination.buddyUp
                            ? 'Continue to composer'
                            : 'Share card',
                      ),
              ),
              if (_destination == ShareDestination.social) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(text: _shareText),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Copied — paste it anywhere.'),
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy text & link'),
                ),
              ],
              if (_destination == ShareDestination.buddyUp)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Next you choose the feed, gym or community and publish.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
