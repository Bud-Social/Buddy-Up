import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme/app_theme.dart';
import 'verification_badge.dart';

enum AvatarSize { xs, sm, md, lg, xl }

/// Round profile picture with an initials fallback.
///
/// A failed download used to stick on the placeholder for as long as the
/// widget stayed mounted — which is why a feed avatar showed "?" until the
/// user visited the profile page (that fetch primed the shared image cache
/// and the feed rebuilt on return). Now a failed load schedules a couple of
/// delayed retries, and while loading we show a neutral bubble instead of
/// the "?" glyph so *loading* and *failed* no longer look the same.
class Avatar extends StatefulWidget {
  final String? src;
  final String alt;
  final AvatarSize size;
  final String? verificationStatus;
  final bool isLive;

  const Avatar({
    super.key,
    this.src,
    required this.alt,
    this.size = AvatarSize.md,
    this.verificationStatus,
    this.isLive = false,
  });

  @override
  State<Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<Avatar> {
  /// Rebuild key for [CachedNetworkImage]; bumped to force a fresh fetch.
  int _attempt = 0;

  /// Stop retrying after this many failed attempts for the current URL.
  static const _maxAttempts = 3;

  double get _dimension {
    switch (widget.size) {
      case AvatarSize.xs:
        return 24;
      case AvatarSize.sm:
        return 32;
      case AvatarSize.md:
        return 40;
      case AvatarSize.lg:
        return 56;
      case AvatarSize.xl:
        return 80;
    }
  }

  void _scheduleRetry() {
    if (_attempt >= _maxAttempts) return;
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _attempt < _maxAttempts) {
        setState(() => _attempt += 1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final src = widget.src;
    final ring = widget.isLive ? 2.0 : 0.0;
    return SizedBox(
      width: _dimension + ring * 2,
      height: _dimension + ring * 2,
      child: Stack(
        children: [
          Container(
            padding: EdgeInsets.all(ring),
            decoration: widget.isLive
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: BuddyColors.red, width: ring),
                  )
                : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_dimension / 2),
              child: src != null && src.isNotEmpty
                  ? CachedNetworkImage(
                      key: ValueKey('$src#$_attempt'),
                      imageUrl: src,
                      fit: BoxFit.cover,
                      width: _dimension,
                      height: _dimension,
                      // Neutral bubble while loading — never the "?" glyph.
                      placeholder: (_, _) => _bubble(child: _spinner()),
                      errorWidget: (_, _, _) {
                        _scheduleRetry();
                        return _placeholder();
                      },
                    )
                  : _placeholder(),
            ),
          ),
          if (widget.verificationStatus != null &&
              widget.verificationStatus != 'none' &&
              widget.verificationStatus!.isNotEmpty &&
              widget.size != AvatarSize.xs)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: _dimension * 0.35,
                height: _dimension * 0.35,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: verificationBadgeColor(widget.verificationStatus),
                ),
                child: Icon(
                  Icons.verified,
                  size: _dimension * 0.22,
                  color: BuddyColors.black,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bubble({required Widget child}) =>
      Container(color: BuddyColors.surfaceRaised, child: Center(child: child));

  Widget _spinner() => SizedBox(
        width: _dimension * 0.4,
        height: _dimension * 0.4,
        child: const CircularProgressIndicator(strokeWidth: 2),
      );

  Widget _placeholder() => _bubble(
        child: Text(
          widget.alt.isNotEmpty ? widget.alt[0].toUpperCase() : '?',
          style: TextStyle(
            color: BuddyColors.textSecondary,
            fontSize: _dimension * 0.4,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
