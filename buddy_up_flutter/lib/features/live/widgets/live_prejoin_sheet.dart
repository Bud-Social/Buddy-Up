import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../data/models/live.dart';
import '../providers/live_provider.dart';
import '../../../shared/widgets/avatar.dart';
import 'live_card.dart';

/// Pre-join sheet shown before entering a live room: host/title summary,
/// camera & microphone permission states, and the Join action. Scheduled
/// lives that have not started yet show Remind instead of Join.
Future<void> showLivePreJoinSheet(
  BuildContext context,
  BuddyLive live, {
  Future<void> Function(String liveId)? onRsvp,
  VoidCallback? onJoin,
  bool isHost = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _LivePreJoinSheet(
      live: live,
      onRsvp: onRsvp,
      onJoin: onJoin,
      isHost: isHost,
    ),
  );
}

class _LivePreJoinSheet extends StatefulWidget {
  final BuddyLive live;
  final Future<void> Function(String liveId)? onRsvp;
  final VoidCallback? onJoin;
  final bool isHost;

  const _LivePreJoinSheet({
    required this.live,
    this.onRsvp,
    this.onJoin,
    this.isHost = false,
  });

  @override
  State<_LivePreJoinSheet> createState() => _LivePreJoinSheetState();
}

class _LivePreJoinSheetState extends State<_LivePreJoinSheet> {
  PermissionStatus? _camera;
  PermissionStatus? _microphone;
  bool _joinMic = true;
  bool _joinCamera = false;

  BuddyLive get live => widget.live;
  bool get _isHost => widget.isHost;
  bool get _canPublishMic => _isHost || live.mediaMode == 'everyone_av';
  bool get _canPublishCamera =>
      _isHost ||
      live.mediaMode == 'speaker_stage' ||
      live.mediaMode == 'everyone_av';

  @override
  void initState() {
    super.initState();
    _joinMic = _canPublishMic;
    _joinCamera = _isHost && live.mediaMode != 'audio_only';
    _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    try {
      final camera = await Permission.camera.status;
      final mic = await Permission.microphone.status;
      if (!mounted) return;
      setState(() {
        _camera = camera;
        _microphone = mic;
      });
    } catch (_) {
      // Plugin unavailable (e.g. tests): rows show an unchecked state and
      // still offer Open settings.
    }
  }

  Future<void> _request(Permission permission) async {
    final status = await permission.request();
    await _loadPermissions();
    if (!mounted) return;
    setState(() {
      if (permission == Permission.camera) _camera = status;
      if (permission == Permission.microphone) _microphone = status;
    });
  }

  bool get _canJoin {
    if (live.status == 'live') return true;
    if (live.status != 'scheduled') return false;
    final at = DateTime.tryParse(live.scheduledFor ?? '');
    return at != null && !at.isAfter(DateTime.now());
  }

  void _join() {
    liveJoinMediaChoices[live.id] = LiveJoinMediaChoice(
      microphone: _joinMic,
      camera: _joinCamera && live.mediaMode != 'audio_only',
    );
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    if (widget.onJoin != null) {
      widget.onJoin!();
    } else {
      router.push('/lives/${live.id}');
    }
  }

  Future<void> _remind() async {
    final onRsvp = widget.onRsvp;
    if (onRsvp == null) return;
    await onRsvp(live.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final canSelectMedia = _canPublishMic;
    final canSelectCamera =
        _canPublishCamera && live.mediaMode != 'audio_only';
    final scheduledAt = DateTime.tryParse(live.scheduledFor ?? '');
    final gradient = liveCategoryGradient(
      live.category.isNotEmpty ? live.category : live.liveType,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cs.surface,
                    ),
                    child: Avatar(
                      src: live.host.avatarUrl,
                      alt: live.host.displayName,
                      size: AvatarSize.lg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        live.title,
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${live.host.displayName}  ·  @${live.host.username}',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _metaChip(cs, live.status == 'live' ? 'LIVE' : live.status),
                if (live.category.isNotEmpty)
                  _metaChip(cs, live.category.replaceAll('_', ' ')),
                _metaChip(cs, live.liveType.replaceAll('_', ' ')),
                _metaChip(cs, switch (live.mediaMode) {
                  'audio_only' => 'Audio only',
                  'speaker_stage' => 'Host video · approved speakers may join',
                  'everyone_av' => 'Everyone may use mic + camera',
                  _ => 'Host video · audience listens or requests to speak',
                }),
                if (live.status == 'live' && live.viewerCount > 0)
                  _metaChip(cs, '${live.viewerCount} watching'),
                if (live.status == 'scheduled' && scheduledAt != null)
                  _metaChip(
                    cs,
                    '${liveStartsInLabel(scheduledAt, DateTime.now())} · '
                    '${DateFormat.MMMd().add_jm().format(scheduledAt)}',
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Before you join',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _permissionRow(
              cs,
              icon: Icons.videocam_outlined,
              label: 'Camera',
              status: _camera,
              permission: Permission.camera,
            ),
            _permissionRow(
              cs,
              icon: Icons.mic_none,
              label: 'Microphone',
              status: _microphone,
              permission: Permission.microphone,
            ),
            const SizedBox(height: 18),
            Text(
              'Join with',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              live.mediaMode == 'audio_only'
                  ? 'Audio only for this live.'
                  : live.mediaMode == 'everyone_av'
                  ? 'Choose whether to publish your mic or camera.'
                  : live.mediaMode == 'speaker_stage'
                  ? 'Join as a listener. Approved speakers can turn on their mic or camera.'
                  : 'Join as a listener. Request to speak if you want to join the audio stage.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Microphone'),
              subtitle: Text(
                canSelectMedia
                    ? 'Start with your mic on'
                    : 'Listen only until you are invited to speak',
              ),
              value: _joinMic && canSelectMedia,
              onChanged: canSelectMedia
                  ? (value) => setState(() => _joinMic = value)
                  : null,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Camera'),
              subtitle: Text(
                live.mediaMode == 'audio_only'
                    ? 'Camera is off for this live'
                    : canSelectCamera
                    ? 'Start with your camera on'
                    : 'Camera opens for the host or an approved speaker',
              ),
              value: _joinCamera && canSelectCamera,
              onChanged: !canSelectCamera
                  ? null
                  : (value) => setState(() => _joinCamera = value),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _canJoin ? _join : null,
                style: FilledButton.styleFrom(
                  backgroundColor: cs.primary,
                  foregroundColor: cs.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(_canJoin ? 'Join live' : 'Not started yet'),
              ),
            ),
            if (!_canJoin && live.status == 'scheduled') ...[
              const SizedBox(height: 10),
              if (live.hasRsvped)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check, size: 16, color: cs.primary),
                    const SizedBox(width: 6),
                    Text(
                      'You’re on the remind list',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                )
              else if (widget.onRsvp != null)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _remind,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.onSurface,
                      side: BorderSide(color: cs.outlineVariant),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Remind me'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metaChip(ColorScheme cs, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text(
        label,
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
      ),
    );
  }

  Widget _permissionRow(
    ColorScheme cs, {
    required IconData icon,
    required String label,
    required PermissionStatus? status,
    required Permission permission,
  }) {
    final (text, ok) = switch (status) {
      PermissionStatus.granted => ('Allowed', true),
      PermissionStatus.denied => ('Not granted', false),
      PermissionStatus.permanentlyDenied => ('Blocked in settings', false),
      PermissionStatus.restricted => ('Restricted by device', false),
      PermissionStatus.provisional => ('Provisional', true),
      PermissionStatus.limited => ('Limited', true),
      null => ('Checking…', false),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: cs.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  text,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          if (ok)
            Icon(Icons.check_circle, size: 18, color: cs.primary)
          else if (status == PermissionStatus.permanentlyDenied)
            const TextButton(
              onPressed: openAppSettings,
              child: Text('Open settings'),
            )
          else
            TextButton(
              onPressed: () => _request(permission),
              child: const Text('Allow'),
            ),
        ],
      ),
    );
  }
}
