import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/messaging.dart';
import '../../../data/models/post.dart';
import '../../../data/repositories/moderation_repository.dart';
import '../../feed/widgets/post_card.dart';

// Reused by community detail and the feed's Communities tab: the same
// community-tagged card, so both surfaces render identically.
extension CommunityPostToPost on CommunityPost {
  Post toPost() {
    return Post(
      id: id,
      authorData: AuthorData(
        userId: authorId,
        username: authorData.username,
        displayName: authorData.displayName.isNotEmpty
            ? authorData.displayName
            : authorData.username,
        avatarUrl: authorData.avatarUrl,
        verificationStatus: authorData.role,
      ),
      body: body,
      mediaUrls: mediaUrl.isNotEmpty ? [mediaUrl] : const [],
      // Community likes are surfaced as 💪 by the web client, matching the
      // backend payload (`like_count` -> reaction_counts['💪']).
      reactionCounts:
          likeCount > 0 ? {'💪': likeCount} : const <String, int>{},
      userReaction: isLiked ? '💪' : null,
      commentCount: commentCount,
      isPinned: isPinned,
      createdAt: createdAt,
      viewCount: viewCount,
      isRepostedByMe: isRepost,
      repostCount: repostCount,
      shareCount: shareCount,
      saveCount: saveCount,
    );
  }
}

String _reasonLabel(String reason) => switch (reason) {
      'medical_claim' => 'health claims',
      'toxic' => 'abusive language',
      'nsfw' => 'adult content',
      'misinfo' => 'misinformation',
      'undisclosed_sponsor' => 'sponsorship disclosure',
      'spam' => 'spam',
      _ => reason.replaceAll('_', ' '),
    };

class CommunityPostCardWithTag extends StatelessWidget {
  final Post post;
  final String communityName;
  final String? communityCoverUrl;

  /// The original community row. When present, the card also renders the
  /// review notice, check chips, disclosures and the report action that the
  /// flattened [Post] cannot carry.
  final CommunityPost? communityPost;
  final void Function(String)? onLike;
  final void Function(String)? onComment;
  final void Function(String)? onRepost;
  final void Function(String)? onSave;
  final void Function(String)? onShare;
  final void Function(String, String)? onReact;
  final void Function(String)? onPin;
  final void Function(String)? onDelete;

  const CommunityPostCardWithTag({
    super.key,
    required this.post,
    required this.communityName,
    this.communityCoverUrl,
    this.communityPost,
    this.onLike,
    this.onComment,
    this.onRepost,
    this.onSave,
    this.onShare,
    this.onReact,
    this.onPin,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final source = communityPost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: BuddyColors.green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (communityCoverUrl != null &&
                        communityCoverUrl!.isNotEmpty)
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context)
                                .colorScheme
                                .outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            communityCoverUrl!,
                            width: 16,
                            height: 16,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    if (communityCoverUrl != null &&
                        communityCoverUrl!.isNotEmpty)
                      const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        communityName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: BuddyColors.green,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (source != null)
              IconButton(
                key: const ValueKey('community-report-button'),
                visualDensity: VisualDensity.compact,
                tooltip: 'Report post',
                onPressed: () => _showReportSheet(context, source),
                icon: Icon(
                  Icons.flag_outlined,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (source?.moderationNotice != null)
          _ReviewNotice(notice: source!.moderationNotice!),
        PostCard(
          post: post,
          onLike: onLike,
          onComment: onComment,
          onRepost: onRepost,
          onSave: onSave,
          onShare: onShare,
          onReact: onReact,
          onPin: onPin,
          onDelete: onDelete,
        ),
        if (source != null) _TrustChips(post: source),
      ],
    );
  }

  void _showReportSheet(BuildContext context, CommunityPost source) {
    const reasons = [
      'spam',
      'harassment',
      'hate_speech',
      'nudity',
      'violence',
      'misinformation',
      'other',
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Report post',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              for (final reason in reasons)
                ListTile(
                  leading: Icon(
                    Icons.flag_outlined,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  title: Text(
                    reason[0].toUpperCase() +
                        reason.substring(1).replaceAll('_', ' '),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await ModerationRepository(ApiClient().dio)
                          .createReport({
                        'target_user': source.authorId,
                        'reason': reason,
                        'description':
                            'Community post ${source.id} in "$communityName"',
                        'content_url': '/community/${source.conversationId}',
                      });
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Report sent to moderation'),
                        ),
                      );
                    } catch (_) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Could not send the report'),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The author-visible explanation of a pending review, with the appeal path.
class _ReviewNotice extends StatelessWidget {
  final ModerationNotice notice;
  const _ReviewNotice({required this.notice});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final amber = Colors.amber.shade800;
    return Container(
      key: const ValueKey('community-review-notice'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amber),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.visibility_off_outlined, size: 16, color: amber),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Under review · ${_reasonLabel(notice.reason)}',
                  style: TextStyle(
                    color: amber,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notice.message,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
                if (notice.canAppeal && notice.appealPath.isNotEmpty)
                  GestureDetector(
                    onTap: () => context.push(notice.appealPath),
                    child: const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Appeal',
                        style: TextStyle(
                          color: BuddyColors.green,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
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
}

/// Credential, disclosure, evidence and check-outcome chips. They exist so a
/// missing check is never mistaken for a clean bill, and a personal anecdote
/// is never mistaken for professional advice.
class _TrustChips extends StatelessWidget {
  final CommunityPost post;
  const _TrustChips({required this.post});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chips = <Widget>[
      if (post.authorData.verificationStatus == 'practitioner')
        _chip(
          context,
          'Verified practitioner',
          BuddyColors.green,
          icon: Icons.verified_outlined,
        ),
      if (post.isPersonalExperience)
        _chip(
          context,
          'Personal experience',
          cs.onSurfaceVariant,
          icon: Icons.favorite_border,
        ),
      for (final badge in post.moderationBadges) ...[
        _chip(
          context,
          'Checked · ${_reasonLabel(badge.reason)}',
          Colors.amber.shade800,
          icon: Icons.fact_check_outlined,
        ),
        _chip(
          context,
          badge.biasAssessed ? 'Bias assessed' : 'Bias check unavailable',
          badge.biasAssessed ? BuddyColors.green : cs.onSurfaceVariant,
          icon: badge.biasAssessed
              ? Icons.balance_outlined
              : Icons.help_outline,
        ),
      ],
    ];
    if (chips.isEmpty && post.evidenceLinks.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ...chips,
          for (final link in post.evidenceLinks)
            GestureDetector(
              onTap: () => launchUrl(
                Uri.tryParse(link) ?? Uri(),
                mode: LaunchMode.externalApplication,
              ),
              child: _chip(
                context,
                'Evidence · ${Uri.tryParse(link)?.host ?? link}',
                BuddyColors.green,
                icon: Icons.link,
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    String label,
    Color color, {
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
