import 'package:flutter/material.dart';

/// Horizontal distance (px, either direction) that turns a swipe on a
/// message row into a reply.
const double kSwipeReplyThreshold = 48;

/// Trigger rule for swipe-to-reply, with axis lock: fires when the
/// horizontal travel reached [threshold] (either direction) and the gesture
/// was genuinely horizontal — vertical travel must not dominate, and a
/// strong counter-velocity flick vetoes it. A short but fast horizontal
/// flick (>= 24px at > 300px/s in the drag direction) also fires.
///
/// [primaryVelocity] is the gesture's horizontal velocity at release
/// (px/s, sign = direction); null when the recognizer did not report one.
bool shouldTriggerSwipeReply({
  required double dx,
  double dy = 0,
  double? primaryVelocity,
  double threshold = kSwipeReplyThreshold,
}) {
  final adx = dx.abs();
  // Vertical intent wins: the list scroll recognizer usually takes these,
  // but a mostly-vertical drag that still produced horizontal deltas must
  // not reply.
  if (dy.abs() > adx) return false;
  if (primaryVelocity != null &&
      primaryVelocity.abs() > 50 &&
      primaryVelocity.sign != dx.sign &&
      adx < threshold) {
    // Flicking back against the drag direction cancels a sub-threshold drag.
    return false;
  }
  if (adx >= threshold) return true;
  // Fast flick short of the distance threshold.
  if (adx >= 24 &&
      primaryVelocity != null &&
      primaryVelocity.abs() > 300 &&
      primaryVelocity.sign == dx.sign) {
    return true;
  }
  return false;
}

/// Wraps a message row so a horizontal swipe slides it aside, reveals a
/// reply arrow on the side the row came from, and fires [onReply] past the
/// threshold. Vertical scrolling is unaffected: only horizontal drags are
/// recognised here, and the axis-lock in [shouldTriggerSwipeReply] vetoes
/// diagonal/vertical releases.
class SwipeToReply extends StatefulWidget {
  final Widget child;
  final VoidCallback? onReply;
  final Color? arrowColor;

  const SwipeToReply({
    super.key,
    required this.child,
    this.onReply,
    this.arrowColor,
  });

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply> {
  double _dx = 0;
  double _dy = 0;

  void _reset() {
    if (_dx != 0 || _dy != 0) {
      setState(() {
        _dx = 0;
        _dy = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_dx.abs() / kSwipeReplyThreshold).clamp(0.0, 1.0);
    final arrowColor =
        widget.arrowColor ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) {
        _dx = 0;
        _dy = 0;
      },
      onHorizontalDragUpdate: (details) {
        setState(() {
          _dx += details.delta.dx;
          _dy += details.delta.dy;
          // Keep the reveal bounded so a long swipe doesn't fling the row.
          _dx = _dx.clamp(-72.0, 72.0);
        });
      },
      onHorizontalDragEnd: (details) {
        final fire = shouldTriggerSwipeReply(
          dx: _dx,
          dy: _dy,
          primaryVelocity: details.primaryVelocity,
        );
        final reply = widget.onReply;
        _reset();
        if (fire) reply?.call();
      },
      onHorizontalDragCancel: _reset,
      child: Stack(
        children: [
          Positioned(
            // Arrow sits on the side the row is being dragged away from:
            // dragging right reveals it at the left edge (and vice versa).
            left: _dx > 0 ? 12 : null,
            right: _dx < 0 ? 12 : null,
            top: 0,
            bottom: 0,
            child: Center(
              child: AnimatedOpacity(
                opacity: progress,
                duration: const Duration(milliseconds: 80),
                child: Transform.translate(
                  offset: Offset(_dx > 0 ? -4 : 4, 0),
                  child: Icon(
                    Icons.reply,
                    key: const ValueKey('swipe-reply-arrow'),
                    size: 20,
                    color: arrowColor,
                  ),
                ),
              ),
            ),
          ),
          Transform.translate(offset: Offset(_dx, 0), child: widget.child),
        ],
      ),
    );
  }
}
