import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart'
    show VideoTrackRenderer, VideoViewFit;

import '../../../core/theme/app_theme.dart';
import '../providers/livekit_call_provider.dart';

/// Composed call stage: how participant tiles are arranged during a call.
///
/// * 2 tiles — one large focus tile (the remote participant by default;
///   their avatar when the call is audio-only) with the other tile as a
///   small overlay bottom-right at 28% of the stage width. Tapping either
///   tile swaps focus.
/// * 3–6 tiles — equal 2-column grid; a screen-share tile always takes the
///   first (main) slot.
/// * 7+ tiles — the first six fill the same grid and the rest sit in a
///   horizontal mini-strip below; tapping a strip tile swaps it into the
///   first slot.
///
/// A speaking tile (audioLevel > 0.05) gets the BuddyColors.green ring. A subtle
/// "Bud Calls" watermark chip sits top-left inside the stage so composed
/// snapshots carry it. Focus/swap state is internal and resets whenever
/// the tile count changes.
class CallStage extends StatefulWidget {
  final List<CallTile> tiles;

  /// Chip drawn top-left inside the stage so composed snapshots carry it.
  /// Null hides it — a live room brands the stage itself and would
  /// otherwise read "Bud Calls" over a stream.
  final String? watermarkLabel;

  /// Where the 2-tile mini overlay sits. Live rooms keep an action rail
  /// bottom-right, so they inset the tile clear of it.
  final EdgeInsets miniOverlayInset;

  const CallStage({
    super.key,
    required this.tiles,
    this.watermarkLabel = 'Bud Calls',
    this.miniOverlayInset = const EdgeInsets.only(right: 10, bottom: 10),
  });

  @override
  State<CallStage> createState() => _CallStageState();
}

class _CallStageState extends State<CallStage> {
  /// Identity of the tile pinned as the 2-tile focus. Null = default: the
  /// remote participant, or the first tile when every tile is remote (a
  /// live audience view has no self tile to prefer).
  String? _focusId;

  /// Identities swapped by a strip tap in the >6 layout: the strip tile
  /// takes the first slot, the displaced tile takes the strip tile's slot.
  String? _swapFirstId;
  String? _swapStripId;

  @override
  void didUpdateWidget(CallStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tiles.length != oldWidget.tiles.length) {
      _focusId = null;
      _swapFirstId = null;
      _swapStripId = null;
    }
  }

  List<CallTile> get _orderedTiles {
    final tiles = [...widget.tiles];
    // Screen share always owns the main (first) slot.
    final shareIdx = tiles.indexWhere((t) => t.isScreenSharing);
    if (shareIdx > 0) {
      final share = tiles.removeAt(shareIdx);
      tiles.insert(0, share);
    }
    final a = _swapFirstId;
    final b = _swapStripId;
    if (a != null && b != null) {
      final ia = tiles.indexWhere((t) => t.identity == a);
      final ib = tiles.indexWhere((t) => t.identity == b);
      if (ia >= 0 && ib >= 0) {
        final tmp = tiles[ia];
        tiles[ia] = tiles[ib];
        tiles[ib] = tmp;
      }
    }
    return tiles;
  }

  /// The tile shown large: a screen share always wins, then the tile the
  /// user tapped, then the remote participant — falling back to the first
  /// tile when everyone here is remote (a live audience view).
  CallTile _focusFor(List<CallTile> tiles) {
    final sharing = tiles.where((t) => t.isScreenSharing).firstOrNull;
    if (sharing != null) return sharing;
    final pinned = _focusId == null
        ? null
        : tiles.where((t) => t.identity == _focusId).firstOrNull;
    if (pinned != null) return pinned;
    return tiles.where((t) => !t.isLocal).firstOrNull ?? tiles.first;
  }

  /// Shows the other tile large. Focus state is per-identity so it works
  /// with or without a local participant in the room.
  void _toggleFocus(List<CallTile> tiles) {
    final focus = _focusFor(tiles);
    final other = tiles.firstWhere(
      (t) => t.identity != focus.identity,
      orElse: () => focus,
    );
    setState(() {
      _focusId = other.identity == focus.identity ? null : other.identity;
    });
  }

  void _swapStripTileIntoFirst(CallTile tile) {
    final ordered = _orderedTiles;
    final first = ordered.firstWhere(
      (t) => !t.isScreenSharing,
      orElse: () => ordered.first,
    );
    setState(() {
      _swapFirstId = first.identity;
      _swapStripId = tile.identity;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tiles = _orderedTiles;
    final cs = Theme.of(context).colorScheme;
    // Stage backdrop is the raised surface gradient — never white, so the
    // gaps between tiles read as card surface in both themes.
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cs.surfaceContainerHighest, cs.surface],
        ),
      ),
      child: Stack(
      fit: StackFit.expand,
      children: [
        if (tiles.isEmpty)
          const Center(
            child: CircularProgressIndicator(color: BuddyColors.green),
          )
        else if (tiles.length == 1)
          _StageTile(tile: tiles.first)
        else if (tiles.length == 2)
          _twoTileStage(tiles)
        else if (tiles.length <= 6)
          _grid(tiles)
        else
          _gridWithStrip(tiles),
        // Watermark: inside the stage so repaint-boundary snapshots
        // carry it. Subtle on purpose.
        if (widget.watermarkLabel != null)
          Positioned(
            top: 10,
            left: 10,
            child: Container(
              key: const ValueKey('call-stage-watermark'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                widget.watermarkLabel!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
      ),
    );
  }

  Widget _twoTileStage(List<CallTile> tiles) {
    final local = tiles.where((t) => t.isLocal).firstOrNull;
    final focus = _focusFor(tiles);
    // The small tile: our self-view when we have one and it is not already
    // the focus, otherwise any other participant. A live audience member has
    // no local tile, so this must never fall back to the focus tile itself —
    // otherwise the same participant is drawn twice.
    final CallTile overlay;
    if (local != null && local.identity != focus.identity) {
      overlay = local;
    } else {
      overlay = tiles.firstWhere(
        (t) => t.identity != focus.identity,
        orElse: () => focus,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final overlayWidth = constraints.maxWidth * 0.28;
        return Stack(
          fit: StackFit.expand,
          children: [
            // Focus tile fills the stage; tapping it swaps focus.
            GestureDetector(
              onTap: () => _toggleFocus(tiles),
              child: _StageTile(tile: focus),
            ),
            // Self-view (or the non-focused tile) bottom-right at 28% width.
            Positioned(
              right: widget.miniOverlayInset.right,
              bottom: widget.miniOverlayInset.bottom,
              width: overlayWidth,
              height: overlayWidth * 1.3,
              child: GestureDetector(
                onTap: () => _toggleFocus(tiles),
                child: _StageTile(tile: overlay, mini: true),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _grid(List<CallTile> tiles) {
    return GridView.builder(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tiles.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.85,
      ),
      itemBuilder: (_, i) => _StageTile(tile: tiles[i]),
    );
  }

  Widget _gridWithStrip(List<CallTile> tiles) {
    final stage = tiles.take(6).toList();
    final rest = tiles.skip(6).toList();
    return Column(
      children: [
        Expanded(child: _grid(stage)),
        const SizedBox(height: 8),
        SizedBox(
          key: const ValueKey('call-stage-strip'),
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: rest.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => SizedBox(
              width: 124,
              child: GestureDetector(
                onTap: () => _swapStripTileIntoFirst(rest[i]),
                child: _StageTile(tile: rest[i], mini: true),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One participant tile: video when available, avatar fallback otherwise,
/// name chip bottom-left INSIDE the tile, green ring while speaking.
class _StageTile extends StatelessWidget {
  final CallTile tile;
  final bool mini;

  const _StageTile({required this.tile, this.mini = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final speaking = tile.audioLevel > 0.05;
    final hasVideo = tile.videoTrack != null;
    return Container(
      key: ValueKey('call-stage-tile-${tile.identity}'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: speaking ? BuddyColors.green : Colors.transparent,
          width: speaking ? 3 : 0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [cs.surfaceContainerHighest, cs.surface],
                ),
              ),
              child: hasVideo
                  ? LayoutBuilder(
                      builder: (context, constraints) => FittedBox(
                        fit: BoxFit.cover,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox(
                          width: constraints.maxWidth > 0
                              ? constraints.maxWidth
                              : MediaQuery.of(context).size.width,
                          height: constraints.maxHeight > 0
                              ? constraints.maxHeight
                              : MediaQuery.of(context).size.width * 1.4,
                          child: VideoTrackRenderer(
                            tile.videoTrack!,
                            fit: VideoViewFit.cover,
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: mini ? 18 : 32,
                            backgroundColor: cs.surfaceContainerHighest,
                            child: Text(
                              tile.name.isNotEmpty
                                  ? tile.name[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: cs.onSurface,
                                fontSize: mini ? 14 : 22,
                              ),
                            ),
                          ),
                          if (!mini) ...[
                            const SizedBox(height: 8),
                            Icon(
                              Icons.videocam_off,
                              size: 18,
                              color: cs.onSurfaceVariant,
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
            Positioned(
              left: 8,
              bottom: 8,
              right: 8,
              child: Row(
                children: [
                  Flexible(
                    child: Container(
                      key: ValueKey('call-stage-name-chip-${tile.identity}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        // On-photo scrim (documented exception): the name
                        // chip sits over live video in both themes.
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        tile.isLocal ? 'You' : tile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  if (!tile.isAudioEnabled) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.mic_off, size: 13, color: Colors.redAccent),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
