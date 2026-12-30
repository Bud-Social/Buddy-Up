import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_error.dart';
import '../../core/media/gallery_saver.dart';
import '../../features/analytics/utils/analytics_share.dart'
    show buddyUpWebOrigin;
import 'post_share_card.dart'
    show ShareCardOptions, ShareCardOptionsBuilder, ShareLayout, ShareMapMode;

export 'post_share_card.dart'
    show ShareCardOptions, ShareCardOptionsBuilder, ShareLayout, ShareMapMode;

/// One highlight photo offered in the unified sheet's Card options:
/// [filePath] is the local path (or http(s) URL) handed to the card
/// renderer, [thumbnail] an optional preview URL/path (initials are shown
/// when it is absent/unloadable).
class ShareHighlightOption {
  const ShareHighlightOption({
    required this.label,
    required this.filePath,
    this.thumbnail,
  });

  final String label;
  final String filePath;
  final String? thumbnail;

  @override
  bool operator ==(Object other) =>
      other is ShareHighlightOption &&
      other.label == label &&
      other.filePath == filePath &&
      other.thumbnail == thumbnail;

  @override
  int get hashCode => Object.hash(label, filePath, thumbnail);
}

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
  List<ShareHighlightOption>? highlightOptions,
  bool routeAvailable = false,
  ShareCardOptionsBuilder? buildCardWithOptions,
  ShareCardOptions? initialOptions,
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
      highlightOptions: highlightOptions,
      routeAvailable: routeAvailable,
      buildCardWithOptions: buildCardWithOptions,
      initialOptions: initialOptions,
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
  final List<ShareHighlightOption>? highlightOptions;
  final bool routeAvailable;
  final ShareCardOptionsBuilder? buildCardWithOptions;
  final ShareCardOptions? initialOptions;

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
    this.highlightOptions,
    this.routeAvailable = false,
    this.buildCardWithOptions,
    this.initialOptions,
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

  late ShareMapMode _mapMode;
  late ShareLayout _layout;
  int? _highlightIndex;

  bool get _hasHighlightOptions =>
      widget.highlightOptions != null && widget.highlightOptions!.isNotEmpty;
  bool get _showCardOptions => _hasHighlightOptions || widget.routeAvailable;

  ShareCardOptions get _currentOptions => ShareCardOptions(
    highlightFilePath: _highlightIndex != null && _hasHighlightOptions
        ? widget.highlightOptions![_highlightIndex!].filePath
        : null,
    mapMode: _mapMode,
    layout: _highlightIndex == null ? ShareLayout.classic : _layout,
  );

  @override
  void initState() {
    super.initState();
    final initial = widget.initialOptions;
    _mapMode =
        initial?.mapMode ??
        (widget.routeAvailable ? ShareMapMode.grid : ShareMapMode.none);
    _layout = initial?.layout ?? ShareLayout.classic;
    _highlightIndex = null;
    final initialHighlight = initial?.highlightFilePath;
    if (initialHighlight != null && _hasHighlightOptions) {
      final idx = widget.highlightOptions!.indexWhere(
        (o) => o.filePath == initialHighlight,
      );
      if (idx >= 0) _highlightIndex = idx;
    }
    if (_highlightIndex == null) _layout = ShareLayout.classic;
    _regenerateCard();
  }

  Future<File?> _generateCard(ShareCardOptions options) async {
    final builder = widget.buildCardWithOptions;
    if (builder != null) {
      final file = await builder(options);
      if (file != null) return file;
    }
    return widget.buildCard();
  }

  void _regenerateCard() {
    _cardFuture = _generateCard(_currentOptions).then((file) {
      _cardFile = file;
      return file;
    });
  }

  void _selectHighlight(int? index) {
    if (_busy || _highlightIndex == index) return;
    setState(() {
      _highlightIndex = index;
      if (index == null) _layout = ShareLayout.classic;
    });
    _regenerateCard();
  }

  void _selectMapMode(ShareMapMode mode) {
    if (_busy || _mapMode == mode) return;
    setState(() => _mapMode = mode);
    _regenerateCard();
  }

  void _selectLayout(ShareLayout layout) {
    if (_busy || _layout == layout) return;
    if (layout != ShareLayout.classic && _highlightIndex == null) return;
    setState(() => _layout = layout);
    _regenerateCard();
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

  Future<void> _saveToDevice() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = _cardFile ?? await _cardFuture;
      if (!mounted) return;
      if (file == null) {
        setState(() {
          _busy = false;
          _error = 'Could not render the card to save.';
        });
        return;
      }
      final result = await saveImageFileToGallery(file);
      if (!mounted) return;
      setState(() => _busy = false);
      final message = result.savedToGallery
          ? 'Saved to your device.'
          : 'Could not save to gallery. The card file is still available.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not save that card.';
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

  static String _initials(String label) {
    final words = label.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return '?';
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  Widget _highlightAvatar(ShareHighlightOption option, ColorScheme cs) {
    final thumb = option.thumbnail;
    final initials = CircleAvatar(
      radius: 11,
      backgroundColor: cs.surfaceContainerHighest,
      child: Text(
        _initials(option.label),
        style: TextStyle(fontSize: 9, color: cs.onSurface),
      ),
    );
    if (thumb == null || thumb.isEmpty) return initials;
    final image = thumb.contains('://')
        ? Image.network(
            thumb,
            width: 22,
            height: 22,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => initials,
          )
        : Image.file(
            File(thumb),
            width: 22,
            height: 22,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => initials,
          );
    return ClipOval(child: image);
  }

  Widget _layoutThumb(
    BuildContext context,
    ColorScheme cs, {
    required ShareLayout value,
    required String label,
    required String short,
  }) {
    final selected = _layout == value;
    final enabled =
        !_busy && (value == ShareLayout.classic || _highlightIndex != null);
    final isTop =
        value == ShareLayout.overlayTopLeft ||
        value == ShareLayout.overlayTopRight;
    final isLeft =
        value == ShareLayout.overlayTopLeft ||
        value == ShareLayout.overlayBottomLeft;
    final dot = Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
    );
    final Widget cornerDot;
    if (value == ShareLayout.classic) {
      cornerDot = Center(child: dot);
    } else {
      cornerDot = Positioned(
        top: isTop ? 6 : null,
        bottom: isTop ? null : 6,
        left: isLeft ? 6 : null,
        right: isLeft ? null : 6,
        child: dot,
      );
    }
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      enabled: enabled,
      child: Opacity(
        opacity: enabled || selected ? 1 : 0.35,
        child: InkWell(
          key: ValueKey('share-layout-${value.name}'),
          borderRadius: BorderRadius.circular(8),
          onTap: enabled ? () => _selectLayout(value) : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected ? cs.primary : cs.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Stack(
                  children: [
                    cornerDot,
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 3,
                      child: Text(
                        short,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 56,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardSectionLabel(ColorScheme cs, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 10),
    child: Text(
      text,
      style: TextStyle(
        color: cs.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _buildCardOptions(BuildContext context, ColorScheme cs) {
    final options = widget.highlightOptions ?? const <ShareHighlightOption>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Card',
          style: TextStyle(
            color: cs.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        if (_hasHighlightOptions) ...[
          _cardSectionLabel(cs, 'Photo'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                key: const ValueKey('share-highlight-none'),
                label: const Text('None'),
                selected: _highlightIndex == null,
                onSelected: _busy
                    ? null
                    : (selected) {
                        if (selected) _selectHighlight(null);
                      },
              ),
              for (var i = 0; i < options.length; i++)
                ChoiceChip(
                  key: ValueKey('share-highlight-$i'),
                  avatar: _highlightAvatar(options[i], cs),
                  label: Text(options[i].label),
                  selected: _highlightIndex == i,
                  onSelected: _busy
                      ? null
                      : (selected) {
                          if (selected) _selectHighlight(i);
                        },
                ),
            ],
          ),
        ],
        if (widget.routeAvailable) ...[
          _cardSectionLabel(cs, 'Route map'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                key: const ValueKey('share-map-none'),
                label: const Text('None'),
                selected: _mapMode == ShareMapMode.none,
                onSelected: _busy
                    ? null
                    : (selected) {
                        if (selected) _selectMapMode(ShareMapMode.none);
                      },
              ),
              ChoiceChip(
                key: const ValueKey('share-map-grid'),
                label: const Text('Grid'),
                selected: _mapMode == ShareMapMode.grid,
                onSelected: _busy
                    ? null
                    : (selected) {
                        if (selected) _selectMapMode(ShareMapMode.grid);
                      },
              ),
              Semantics(
                label: 'Actual map',
                child: ChoiceChip(
                  key: const ValueKey('share-map-actual'),
                  label: const Text('Map'),
                  selected: _mapMode == ShareMapMode.actual,
                  onSelected: _busy
                      ? null
                      : (selected) {
                          if (selected) _selectMapMode(ShareMapMode.actual);
                        },
                ),
              ),
            ],
          ),
        ],
        if (_hasHighlightOptions) ...[
          _cardSectionLabel(cs, 'Layout'),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _layoutThumb(
                context,
                cs,
                value: ShareLayout.classic,
                label: 'Classic',
                short: 'Classic',
              ),
              _layoutThumb(
                context,
                cs,
                value: ShareLayout.overlayTopLeft,
                label: 'Top left',
                short: 'TL',
              ),
              _layoutThumb(
                context,
                cs,
                value: ShareLayout.overlayTopRight,
                label: 'Top right',
                short: 'TR',
              ),
              _layoutThumb(
                context,
                cs,
                value: ShareLayout.overlayBottomLeft,
                label: 'Bottom left',
                short: 'BL',
              ),
              _layoutThumb(
                context,
                cs,
                value: ShareLayout.overlayBottomRight,
                label: 'Bottom right',
                short: 'BR',
              ),
            ],
          ),
        ],
      ],
    );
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
              if (_showCardOptions) ...[
                const SizedBox(height: 16),
                _buildCardOptions(context, cs),
              ],
              const SizedBox(height: 12),
              SegmentedButton<ShareDestination>(
                segments: const [
                  ButtonSegment(
                    value: ShareDestination.buddyUp,
                    label: Text('BuddyUp Fit'),
                    icon: Icon(LucideIcons.dumbbell, size: 16),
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
                  onPressed: _busy ? null : _saveToDevice,
                  icon: const Icon(LucideIcons.download, size: 16),
                  label: const Text('Save to device'),
                ),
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
