import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

/// Subscriber-only LiveKit credentials returned by
/// `GET /lives/<id>/preview/`.
class LiveKitPreviewCredentials {
  final String url;
  final String token;

  const LiveKitPreviewCredentials(this.url, this.token);
}

/// Parses the `getLivePreview` retrofit response payload:
/// `{success, data: {credentials: {livekit: {url, token}}}}`.
LiveKitPreviewCredentials? parsePreviewCredentials(dynamic response) {
  if (response is! Map) return null;
  final data = response['data'];
  if (data is! Map) return null;
  final credentials = data['credentials'];
  if (credentials is! Map) return null;
  final livekit = credentials['livekit'];
  if (livekit is! Map) return null;
  final url = livekit['url'];
  final token = livekit['token'];
  if (url is! String || token is! String || url.isEmpty || token.isEmpty) {
    return null;
  }
  return LiveKitPreviewCredentials(url, token);
}

/// Inline live preview for list cards (mirrors the web's `LivePreviewArea`).
///
/// The gradient placeholder is shown by default. While the card is at
/// least 60% visible in the viewport and the live is active, a
/// subscribe-only LiveKit room (preview credentials) is connected and
/// the host's video tracks are rendered.
class LiveCardPreview extends StatefulWidget {
  final String liveId;
  final bool isLive;
  final List<Color> gradient;
  final String? hostAvatar;
  final String? hostName;
  final Future<LiveKitPreviewCredentials?> Function(String liveId)
      fetchPreview;

  const LiveCardPreview({
    super.key,
    required this.liveId,
    required this.isLive,
    required this.gradient,
    required this.fetchPreview,
    this.hostAvatar,
    this.hostName,
  });

  @override
  State<LiveCardPreview> createState() => _LiveCardPreviewState();
}

class _LiveCardPreviewState extends State<LiveCardPreview> {
  static const double _viewportRatio = 0.6;

  final GlobalKey _containerKey = GlobalKey();
  final List<lk.VideoTrack> _videoTracks = <lk.VideoTrack>[];
  lk.Room? _room;
  bool _inView = false;
  bool _connecting = false;
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Ticker(_checkInView);
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.stop();
    _disposePreview();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LiveCardPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isLive && (_room != null || _inView)) {
      _inView = false;
      _disposePreview();
    }
  }

  void _checkInView(Duration _) {
    final ctx = _containerKey.currentContext;
    if (ctx == null || !mounted) return;
    final RenderBox? box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.width <= 0 || box.size.height <= 0) {
      return;
    }
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final viewport = MediaQuery.of(context).size;
    final intersection = rect.intersect(
      Rect.fromLTWH(0, 0, viewport.width, viewport.height),
    );
    if (intersection.isEmpty) return;
    final cardArea = (rect.width * rect.height).abs();
    final interArea = (intersection.width * intersection.height).abs();
    if (cardArea <= 0) return;
    final ratio = interArea / cardArea;
    if (ratio >= _viewportRatio && !_inView) {
      setState(() {
        _inView = true;
      });
      _connectPreview();
    } else if (ratio < _viewportRatio && _inView) {
      setState(() {
        _inView = false;
      });
      _disposePreview();
    }
  }

  Future<void> _connectPreview() async {
    if (!widget.isLive || _connecting || _room != null) return;
    _connecting = true;
    try {
      final credentials = await widget.fetchPreview(widget.liveId);
      if (credentials == null || !mounted) return;
      final room = lk.Room();
      try {
        await room.connect(
          credentials.url,
          credentials.token,
          connectOptions: const lk.ConnectOptions(autoSubscribe: true),
        );
      } catch (_) {
        await room.dispose();
        return;
      }
      room.events.on<lk.TrackSubscribedEvent>((event) {
        final track = event.track;
        if (track is lk.VideoTrack && mounted) {
          setState(() {
            if (!_videoTracks.contains(track)) {
              _videoTracks.add(track);
            }
          });
        }
      });
      if (mounted) {
        setState(() {
          _room = room;
        });
      }
    } catch (_) {
      // Best-effort preview: keep the gradient fallback.
    } finally {
      _connecting = false;
    }
  }

  Future<void> _disposePreview() async {
    _videoTracks.clear();
    final room = _room;
    _room = null;
    if (room != null) {
      await room.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: _containerKey,
      height: 180,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: widget.gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: _videoTracks.isNotEmpty
          ? SizedBox.expand(
              child: lk.VideoTrackRenderer(
                _videoTracks.first,
                fit: lk.VideoViewFit.cover,
              ),
            )
          : Center(
              child: widget.hostAvatar != null
                  ? CircleAvatar(
                      radius: 26,
                      backgroundImage: NetworkImage(widget.hostAvatar!),
                    )
                  : const Icon(
                      Icons.videocam,
                      size: 52,
                      color: Colors.white,
                    ),
            ),
    );
  }
}
