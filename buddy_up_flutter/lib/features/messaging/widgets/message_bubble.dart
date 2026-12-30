import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import '../../../data/models/messaging.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/contrast_helper.dart';
import '../providers/messaging_provider.dart'
    show
        kPendingUploadKey,
        kUploadFailedKey,
        kLocalPathKey,
        kUploadProgressKey,
        kQueuedOfflineKey;
import 'message_reaction_bar.dart';

/// Colours resolved once per bubble from its *effective* fill (custom
/// appearance colour composited over the conversation background, or the
/// theme default). Every text/icon colour inside the bubble derives from
/// this palette via the contrast helper, so a white appearance bubble in
/// the dark theme (or vice versa) never renders white-on-white.
class _BubblePalette {
  final Color fill;

  /// Non-null only for the default (no custom appearance) own bubble:
  /// the green gradient. [fill] then holds the gradient's base green,
  /// which is what every contrast computation runs against.
  final Gradient? fillGradient;
  final Color text;
  final Color secondary;
  final Color accent;
  final Color danger;
  final Color innerFill;
  final Color innerText;
  final Color innerSecondary;
  final Color previewFill;
  final Color previewText;
  final Color previewSecondary;

  const _BubblePalette({
    required this.fill,
    this.fillGradient,
    required this.text,
    required this.secondary,
    required this.accent,
    required this.danger,
    required this.innerFill,
    required this.innerText,
    required this.innerSecondary,
    required this.previewFill,
    required this.previewText,
    required this.previewSecondary,
  });

  factory _BubblePalette.resolve({
    required ThemeData theme,
    required bool isMine,
    required Color? senderBubbleColor,
    required Color? receiverBubbleColor,
    required Color conversationBackground,
  }) {
    final cs = theme.colorScheme;
    // Defaults (no custom appearance): own bubbles are the brand green
    // gradient on the right; theirs are the raised surface on the left.
    // A custom appearance colour still wins and stays contrast-derived.
    final useDefaultMineGradient = isMine && senderBubbleColor == null;
    final rawFill = useDefaultMineGradient
        ? BuddyColors.green
        : isMine
        ? senderBubbleColor!
        : (receiverBubbleColor ?? cs.surfaceContainerHighest);
    final fill = useDefaultMineGradient
        ? rawFill
        : compositeOver(rawFill, conversationBackground);
    final fillGradient = useDefaultMineGradient
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [BuddyColors.green, BuddyColors.greenDeep],
          )
        : null;
    // Own (brand-green) bubble: prefer white text, but keep AA contrast.
    // Custom chat colors still compute contrast dynamically.
    final text = useDefaultMineGradient
        ? readableTextColor(fill, preferred: Colors.white, minRatio: 4.5)
        : readableTextColor(fill);
    final secondary = useDefaultMineGradient
        ? readableTextColor(fill, preferred: Colors.white, minRatio: 4.5)
        : contrastingColor(
            fill,
            cs.onSurfaceVariant,
            minRatio: 4.5,
          );
    final accent = useDefaultMineGradient
        ? readableTextColor(fill, preferred: Colors.white, minRatio: 3.0)
        : contrastingColor(fill, BuddyColors.green, minRatio: 3.0);
    final danger = contrastingColor(fill, cs.error, minRatio: 3.0);
    final innerFill = compositeOver(
      cs.surfaceContainerHighest.withValues(alpha: 0.6),
      fill,
    );
    final innerText = contrastingColor(innerFill, cs.onSurface);
    final innerSecondary = contrastingColor(
      innerFill,
      cs.onSurfaceVariant,
      minRatio: 3.0,
    );
    final previewFill = compositeOver(
      cs.onSurface.withValues(alpha: 0.08),
      fill,
    );
    return _BubblePalette(
      fill: fill,
      fillGradient: fillGradient,
      text: text,
      secondary: secondary,
      accent: accent,
      danger: danger,
      innerFill: innerFill,
      innerText: innerText,
      innerSecondary: innerSecondary,
      previewFill: previewFill,
      previewText: contrastingColor(previewFill, cs.onSurface),
      previewSecondary: contrastingColor(
        previewFill,
        cs.onSurfaceVariant,
        minRatio: 3.0,
      ),
    );
  }
}

class MessageBubble extends StatelessWidget {
  final Message message;
  final bool isMine;
  final bool showSender;
  final void Function()? onReply;
  final void Function(String emoji)? onReact;
  final void Function()? onDelete;
  final void Function()? onForward;
  final void Function(Message message)? onOpenViewOnce;
  final void Function(Message message)? onCallAgain;

  /// Retry tap for a failed optimistic (uploading) bubble.
  final void Function(Message message)? onRetry;

  /// Navigate to the sender's profile (DM participants and group members).
  final void Function(String username)? onOpenProfile;
  final Color? senderBubbleColor;
  final Color? receiverBubbleColor;

  /// Conversation (chat) background behind this bubble — translucent
  /// appearance fills are composited over it before text colours are
  /// computed. Defaults to the theme surface when not supplied.
  final Color? conversationBackground;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.showSender = true,
    this.onReply,
    this.onReact,
    this.onDelete,
    this.onForward,
    this.onOpenViewOnce,
    this.onCallAgain,
    this.onRetry,
    this.onOpenProfile,
    this.senderBubbleColor,
    this.receiverBubbleColor,
    this.conversationBackground,
  });

  void _openProfile() {
    final username = message.senderData.username;
    if (username.isNotEmpty) onOpenProfile?.call(username);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final chatBg = conversationBackground ?? cs.surface;
    final palette = _BubblePalette.resolve(
      theme: theme,
      isMine: isMine,
      senderBubbleColor: senderBubbleColor,
      receiverBubbleColor: receiverBubbleColor,
      conversationBackground: chatBg,
    );
    // Extra space above the first bubble of a run, tight space within it:
    // consecutive messages read as one thought instead of separate cards.
    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: showSender ? 12 : 2,
        bottom: 2,
      ),
      child: Column(
        crossAxisAlignment: isMine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (showSender && !isMine)
            Padding(
              padding: const EdgeInsets.only(left: 44, bottom: 4),
              child: GestureDetector(
                onTap: _openProfile,
                child: Text(
                  message.senderData.displayName,
                  style: TextStyle(
                    // Name sits on the conversation background, not the
                    // bubble fill — contrast against that.
                    color: contrastingColor(chatBg, BuddyColors.green),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          // Full-width row: alignment must hold even when sibling rows
          // (sender name, reply preview) are wider than the bubble.
          SizedBox(
            width: double.infinity,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: isMine
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.start,
              children: [
                if (!isMine && showSender)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: _openProfile,
                      child: Avatar(
                        src: message.senderData.avatarUrl,
                        alt: message.senderData.displayName,
                        size: AvatarSize.xs,
                      ),
                    ),
                  ),
                if (!isMine && !showSender) const SizedBox(width: 36),
                Flexible(
                  child: GestureDetector(
                    onLongPress: () => _showActions(context),
                    child: Container(
                      key: const ValueKey('message-bubble-container'),
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                      decoration: BoxDecoration(
                        color: palette.fillGradient == null
                            ? palette.fill
                            : null,
                        gradient: palette.fillGradient,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isMine ? 18 : 5),
                          bottomRight: Radius.circular(isMine ? 5 : 18),
                        ),
                        border: () {
                          final bg = chatBg;
                          final fill = palette.fill;
                          final same = (fill.toARGB32() == bg.toARGB32()) || (contrastRatio(fill, bg) < 1.25);
                          if (!same) return null;
                          final borderColor = isDarkColor(bg) ? Colors.white.withValues(alpha: 0.75) : Colors.black.withValues(alpha: 0.45);
                          return Border.all(color: borderColor, width: 1);
                        }(),
                      ),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.78,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (message.replyToId != null &&
                              message.replyData != null)
                            _buildReplyPreview(palette),
                          _buildContent(context, palette),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (message.metadata[kQueuedOfflineKey] ==
                                  true) ...[
                                Icon(
                                  Icons.schedule,
                                  size: 12,
                                  color: palette.secondary,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                _formatTime(message.createdAt),
                                style: TextStyle(
                                  color: palette.secondary,
                                  fontSize: 10,
                                ),
                              ),
                              if (isMine) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  message.isRead
                                      ? Icons.check_circle
                                      : Icons.check_circle_outline,
                                  size: 12,
                                  color: message.isRead
                                      ? palette.accent
                                      : palette.secondary,
                                ),
                              ],
                            ],
                          ),
                          if (message.reactions.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: isMine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: MessageReactionBar(
                                reactions: message.reactions,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReplyPreview(_BubblePalette palette) {
    final reply = message.replyData!;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: palette.previewFill,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(10),
          topRight: Radius.circular(10),
          bottomRight: Radius.circular(10),
          bottomLeft: Radius.circular(3),
        ),
        border: Border(left: BorderSide(color: palette.accent, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.reply, size: 12, color: palette.accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  reply.senderName.isEmpty
                      ? 'Original message'
                      : reply.senderName,
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            reply.body.isNotEmpty ? reply.body : '📎 ${reply.messageType}',
            style: TextStyle(color: palette.previewSecondary, fontSize: 12),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// View-once, recipient side: a pill until opened; a tombstone after. The
  /// sender always sees the media itself with a 1× badge.
  Widget? _buildViewOnceGate(_BubblePalette palette) {
    if (!message.viewOnce) return null;
    final opened = message.viewOnceOpenedAt != null;
    // The sender keeps the media until it is consumed, then it is removed
    // from storage server-side and both sides see a tombstone.
    if (isMine && !opened) return null;
    if (opened) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.visibility_off_outlined,
            size: 17,
            color: palette.secondary,
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Opened',
                style: TextStyle(
                  color: palette.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'View-once · media removed after viewing',
                style: TextStyle(color: palette.secondary, fontSize: 10),
              ),
            ],
          ),
        ],
      );
    }
    return InkWell(
      onTap: onOpenViewOnce == null ? null : () => onOpenViewOnce!(message),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.visibility_outlined,
                color: palette.accent,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'View once',
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Tap to view',
                  style: TextStyle(color: palette.secondary, fontSize: 10),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: BuddyColors.green,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '1×',
                  style: TextStyle(
                    color: readableTextColor(BuddyColors.green),
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Upload progress percent (0..100) for a pending bubble, or null when
  /// dio has not reported progress yet.
  int? get _uploadPercent {
    final raw = message.metadata[kUploadProgressKey];
    if (raw is! num) return null;
    return (raw.toDouble().clamp(0.0, 1.0) * 100).round();
  }

  /// Local file for an optimistic (still uploading) bubble, if any.
  File? get _localFile {
    final path = message.metadata[kLocalPathKey] as String?;
    if (message.mediaUrl.isNotEmpty || path == null || path.isEmpty) {
      return null;
    }
    return File(path);
  }

  Future<String?> _resolveLocalMedia(BuildContext context) async {
    final local = _localFile;
    if (local != null && local.existsSync()) return local.path;
    final url = message.mediaUrl;
    if (url.isEmpty) return null;

    final dir = await getTemporaryDirectory();
    final name = message.fileName.isNotEmpty
        ? message.fileName
        : url.split('/').last.split('?').first;
    final safeName = name.isEmpty ? 'attachment-${message.id}' : name;
    final savePath = '${dir.path}/msg_${message.id}_$safeName';
    final existing = File(savePath);
    if (existing.existsSync() && existing.lengthSync() > 0) return savePath;

    if (!context.mounted) return null;
    return showDialog<String?>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _DownloadDialog(
        url: url,
        savePath: savePath,
      ),
    );
  }

  Future<void> _openMedia(BuildContext context, {required String kind}) async {
    final localPath = await _resolveLocalMedia(context);
    if (localPath == null || !context.mounted) return;
    if (kind == 'image') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _FullScreenImagePage(path: localPath),
        ),
      );
      return;
    }
    await OpenFile.open(localPath);
  }

  Widget _buildPhoto(BuildContext context, _BubblePalette palette) {
    final local = _localFile;
    final image = local != null
        ? Image.file(
            local,
            fit: BoxFit.cover,
            width: 200,
            height: 200,
            errorBuilder: (_, _, _) => Container(
              width: 200,
              height: 200,
              color: palette.innerFill,
              child: Icon(Icons.broken_image, color: palette.innerSecondary),
            ),
          )
        : Image.network(
            message.mediaUrl,
            fit: BoxFit.cover,
            width: 200,
            height: 200,
            errorBuilder: (_, _, _) => Container(
              width: 200,
              height: 200,
              color: palette.innerFill,
              child: Icon(Icons.broken_image, color: palette.innerSecondary),
            ),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: GestureDetector(
        onTap: () => _openMedia(context, kind: 'image'),
        child: Stack(
          children: [
            image,
            if (message.mediaUrl.isNotEmpty && local == null)
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.download_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideo(BuildContext context, _BubblePalette palette) {
    final thumb = message.mediaUrl.isNotEmpty ? message.mediaUrl : null;
    final local = _localFile;
    return GestureDetector(
      onTap: () => _openMedia(context, kind: 'video'),
      child: Container(
        width: 200,
        height: 150,
        decoration: BoxDecoration(
          color: palette.innerFill,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (thumb != null)
              Image.network(
                thumb,
                fit: BoxFit.cover,
                width: 200,
                height: 150,
                errorBuilder: (_, _, _) => Container(color: palette.innerFill),
              )
            else if (local != null)
              Container(
                color: palette.innerFill,
                alignment: Alignment.center,
                child: Icon(
                  Icons.videocam_outlined,
                  color: palette.innerSecondary,
                  size: 36,
                ),
              ),
            Container(
              decoration: const BoxDecoration(
                color: Colors.black38,
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(8),
              child: const Icon(Icons.play_arrow, color: Colors.white, size: 28),
            ),
            if (message.mediaUrl.isNotEmpty && local == null)
              const Positioned(
                right: 6,
                bottom: 6,
                child: Icon(
                  Icons.download_rounded,
                  color: Colors.white70,
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Sender's own view-once media: normal media + a 1× badge + the state.
  Widget _withViewOnceBadge(Widget child) {
    if (!message.viewOnce || !isMine) return child;
    final opened = message.viewOnceOpenedAt != null;
    return Stack(
      alignment: Alignment.bottomLeft,
      children: [
        child,
        Padding(
          padding: const EdgeInsets.all(6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '1× · ${opened ? 'Opened' : 'Not opened'}',
              style: TextStyle(
                color: readableTextColor(Colors.black),
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Optimistic voice bubble (temp message): uploading spinner, or a
  /// failed state whose tap retries the upload via [onRetry].
  Widget _buildPendingVoice(_BubblePalette palette, int durMs) {
    final secs = durMs ~/ 1000;
    final formatted =
        '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
    final failed = message.metadata[kUploadFailedKey] == true;
    if (failed) {
      return InkWell(
        key: const ValueKey('voice-upload-failed'),
        onTap: onRetry == null ? null : () => onRetry!(message),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 20, color: palette.danger),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Voice note · $formatted',
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Failed to send — tap to retry',
                    style: TextStyle(color: palette.secondary, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Row(
      key: const ValueKey('voice-uploading'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: palette.accent,
          ),
        ),
        const SizedBox(width: 8),
        Icon(Icons.mic, size: 18, color: palette.accent),
        const SizedBox(width: 6),
        Text(
          formatted,
          style: TextStyle(color: palette.secondary, fontSize: 12),
        ),
        if (_uploadPercent != null) ...[
          const SizedBox(width: 6),
          Text(
            '· $_uploadPercent%',
            key: const ValueKey('voice-upload-progress'),
            style: TextStyle(color: palette.secondary, fontSize: 12),
          ),
        ],
      ],
    );
  }

  /// Pending-upload chrome for optimistic media bubbles (photo/video/
  /// document): spinner while sending, tappable failed chip on error.
  /// Voice bubbles render their own pending UI in [_buildPendingVoice].
  Widget _withPendingOverlay(Widget child, _BubblePalette palette) {
    if (message.metadata[kPendingUploadKey] != true) return child;
    final failed = message.metadata[kUploadFailedKey] == true;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (failed)
            const Icon(Icons.error_outline, size: 14, color: Colors.redAccent)
          else
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
          const SizedBox(width: 6),
          Text(
            failed
                ? 'Failed · tap retry'
                : _uploadPercent != null
                ? 'Sending · $_uploadPercent%'
                : 'Sending…',
            key: ValueKey(failed ? 'media-upload-failed' : 'media-uploading'),
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    );
    final stacked = Stack(
      children: [
        child,
        Positioned(right: 6, bottom: 6, child: chip),
      ],
    );
    if (!failed) return stacked;
    return InkWell(
      onTap: onRetry == null ? null : () => onRetry!(message),
      borderRadius: BorderRadius.circular(12),
      child: stacked,
    );
  }

  Widget _buildContent(BuildContext context, _BubblePalette palette) {
    final child = _buildContentInner(context, palette);
    final type = message.messageType;
    if (type == 'voice' ||
        type == 'text' ||
        type == 'location' ||
        type == 'event') {
      return child;
    }
    return _withPendingOverlay(child, palette);
  }

  Widget _buildContentInner(BuildContext context, _BubblePalette palette) {
    final gated = _buildViewOnceGate(palette);
    if (gated != null) return gated;

    switch (message.messageType) {
      case 'text':
        return Text(
          message.body,
          style: TextStyle(color: palette.text, fontSize: 15),
        );
      case 'image':
      case 'photo':
        return _withViewOnceBadge(_buildPhoto(context, palette));
      case 'video':
        return _withViewOnceBadge(_buildVideo(context, palette));
      case 'file':
      case 'document':
        return InkWell(
          onTap: () => _openMedia(context, kind: 'file'),
          borderRadius: BorderRadius.circular(8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insert_drive_file, color: palette.accent, size: 24),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message.fileName.isNotEmpty ? message.fileName : 'File',
                      style: TextStyle(color: palette.text, fontSize: 14),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      message.mediaMime.isNotEmpty
                          ? '${message.mediaMime} · tap to open'
                          : 'Tap to download & open',
                      style: TextStyle(color: palette.secondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.download_rounded, color: palette.secondary, size: 16),
            ],
          ),
        );
      case 'voice':
        final durMs =
            (message.metadata['duration_ms'] as num?)?.toInt() ??
            (message.metadata['duration'] as num?)?.toInt() ??
            0;
        if (message.metadata[kPendingUploadKey] == true) {
          return _buildPendingVoice(palette, durMs);
        }
        return _withViewOnceBadge(
          _VoiceBubble(
            message: message,
            durationMs: durMs,
            isMine: isMine,
            iconColor: palette.accent,
            foregroundColor: palette.text,
            secondaryColor: palette.secondary,
            trackColor: palette.innerFill,
          ),
        );
      case 'location':
        return Container(
          width: 200,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: palette.innerFill,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.location_on, color: palette.accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message.body.isNotEmpty ? message.body : 'Location',
                  style: TextStyle(color: palette.innerText, fontSize: 14),
                ),
              ),
            ],
          ),
        );
      case 'event':
        // Backend writes call logs as `event` messages with metadata.call —
        // render the call row, tap to call back (the web's "call again").
        final call = (message.metadata['call'] as Map?)
            ?.cast<String, dynamic>();
        if (call != null) {
          final isVideo = call['call_type'] == 'video';
          final missed = call['status'] == 'missed';
          final body = message.body.isNotEmpty
              ? message.body
              : (isVideo ? 'Video call' : 'Voice call');
          final rowColor = missed ? palette.danger : palette.text;
          return InkWell(
            onTap: onCallAgain == null ? null : () => onCallAgain!(message),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isVideo ? Icons.videocam_outlined : Icons.phone_outlined,
                    size: 18,
                    color: missed ? palette.danger : palette.accent,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      body,
                      style: TextStyle(
                        color: rowColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Text(
          message.body,
          style: TextStyle(color: palette.text, fontSize: 15),
        );
      case 'poll':
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: palette.innerFill,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.poll, color: palette.accent, size: 18),
              const SizedBox(height: 4),
              Text(
                message.body,
                style: TextStyle(color: palette.innerText, fontSize: 14),
              ),
            ],
          ),
        );
      default:
        return Text(
          message.body,
          style: TextStyle(color: palette.text, fontSize: 15),
        );
    }
  }

  void _showActions(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.reply, color: cs.onSurfaceVariant),
              title: Text('Reply', style: TextStyle(color: cs.onSurface)),
              onTap: () {
                Navigator.pop(context);
                onReply?.call();
              },
            ),
            // Forward only renders when a caller actually wires it — the
            // chat screen has no forward flow, and a dead menu item that
            // silently does nothing is worse than no item.
            if (onForward != null)
              ListTile(
                leading: Icon(Icons.forward, color: cs.onSurfaceVariant),
                title: Text('Forward', style: TextStyle(color: cs.onSurface)),
                onTap: () {
                  Navigator.pop(context);
                  onForward?.call();
                },
              ),
            if (isMine)
              ListTile(
                leading: Icon(Icons.delete, color: cs.error),
                title: Text('Delete', style: TextStyle(color: cs.error)),
                onTap: () {
                  Navigator.pop(context);
                  onDelete?.call();
                },
              ),
          ],
        ),
      ),
    );
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    return DateFormat.jm().format(dt);
  }
}

/// Compact voice bubble: play/pause + duration. Tap once to play.
class _VoiceBubble extends StatefulWidget {
  final Message message;
  final int durationMs;
  final bool isMine;
  final Color iconColor;
  final Color foregroundColor;
  final Color secondaryColor;
  final Color trackColor;

  const _VoiceBubble({
    required this.message,
    required this.durationMs,
    required this.isMine,
    required this.iconColor,
    required this.foregroundColor,
    required this.secondaryColor,
    required this.trackColor,
  });

  @override
  State<_VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<_VoiceBubble> {
  static const _playedPrefix = 'voice_played_';

  Player? _player;
  bool _playing = false;
  bool _loading = false;
  bool _played = false;
  StreamSubscription<bool>? _playingSub;

  @override
  void initState() {
    super.initState();
    _loadPlayed();
  }

  Future<void> _loadPlayed() async {
    final prefs = await SharedPreferences.getInstance();
    final played = prefs.getBool('$_playedPrefix${widget.message.id}') ?? false;
    if (mounted) setState(() => _played = played);
  }

  Future<void> _markPlayed() async {
    if (_played) return;
    _played = true;
    if (mounted) setState(() {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_playedPrefix${widget.message.id}', true);
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_loading) return;
    if (_player != null) {
      if (_playing) {
        await _player!.pause();
      } else {
        await _player!.play();
        unawaited(_markPlayed());
      }
      return;
    }
    setState(() => _loading = true);
    final player = Player();
    _playingSub = player.stream.playing.listen((playing) {
      if (mounted) setState(() => _playing = playing);
    });
    await player.setVolume(100);
    final localPath = widget.message.metadata[kLocalPathKey] as String?;
    final playable = widget.message.mediaUrl.isNotEmpty
        ? widget.message.mediaUrl
        : (localPath ?? '');
    await player.open(Media(playable), play: true);
    unawaited(_markPlayed());
    if (!mounted) {
      await player.dispose();
      return;
    }
    setState(() {
      _player = player;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dur = widget.durationMs ~/ 1000;
    final formatted =
        '${(dur ~/ 60).toString().padLeft(2, '0')}:${(dur % 60).toString().padLeft(2, '0')}';
    // Played notes read quieter than unplayed ones so the state is visible.
    final played = _played;
    final iconColor =
        played ? widget.iconColor.withValues(alpha: 0.55) : widget.iconColor;
    final trackColor = played
        ? widget.trackColor.withValues(alpha: 0.55)
        : widget.trackColor;
    final labelColor = played
        ? widget.secondaryColor.withValues(alpha: 0.6)
        : widget.secondaryColor;
    return Row(
      key: ValueKey('voice-played-${widget.message.id}-$played'),
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: _toggle,
          child: _loading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: iconColor,
                  ),
                )
              : Icon(
                  _playing
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_filled,
                  color: iconColor,
                  size: 26,
                ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 100,
          height: 6,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: played ? 100 : 34,
              height: 6,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: played ? 0.35 : 0.85),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          formatted,
          style: TextStyle(color: labelColor, fontSize: 11),
        ),
        if (!widget.isMine && !_played) ...[
          const SizedBox(width: 6),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: widget.iconColor,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ],
    );
  }
}

class _DownloadDialog extends StatefulWidget {
  final String url;
  final String savePath;

  const _DownloadDialog({required this.url, required this.savePath});

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  double _progress = 0;
  String? _error;
  late final CancelToken _cancel = CancelToken();

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final dio = Dio();
      await dio.download(
        widget.url,
        widget.savePath,
        cancelToken: _cancel,
        onReceiveProgress: (received, total) {
          if (!mounted) return;
          if (total > 0) {
            setState(() => _progress = received / total);
          }
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop(widget.savePath);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Download failed. Tap retry.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final percent = (_progress * 100).clamp(0, 100).round();
    return AlertDialog(
      title: const Text('Downloading'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(value: _progress <= 0 ? null : _progress),
          const SizedBox(height: 12),
          Text(_error ?? '$percent%'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            _cancel.cancel('cancelled');
            Navigator.of(context).pop(null);
          },
          child: const Text('Cancel'),
        ),
        if (_error != null)
          TextButton(
            onPressed: () {
              setState(() {
                _error = null;
                _progress = 0;
              });
              _start();
            },
            child: const Text('Retry'),
          ),
      ],
    );
  }
}

class _FullScreenImagePage extends StatelessWidget {
  final String path;
  const _FullScreenImagePage({required this.path});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Open with...',
            icon: const Icon(Icons.open_in_new),
            onPressed: () => OpenFile.open(path),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5,
          child: Image.file(
            File(path),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.broken_image,
              color: Colors.white70,
              size: 48,
            ),
          ),
        ),
      ),
    );
  }
}
