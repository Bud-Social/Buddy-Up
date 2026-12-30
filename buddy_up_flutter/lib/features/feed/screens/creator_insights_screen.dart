import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/navigation/main_header.dart';
import '../../feed/providers/feed_provider.dart';
import '../../feed/widgets/post_card.dart';
import '../../../data/models/post.dart';

/// Per-post performance for the signed-in creator: views, interactions,
/// watch time, average focus time, likes, comments, reposts, saves and
/// shares. Mirrors the web Creator Insights panel.
///
/// Posts are browsed on a rotary wheel (centre = focused post, neighbours
/// peek at reduced scale/opacity) and every row is a real preview card.
class CreatorInsightsScreen extends ConsumerStatefulWidget {
  const CreatorInsightsScreen({super.key});

  @override
  ConsumerState<CreatorInsightsScreen> createState() =>
      _CreatorInsightsScreenState();
}

class _CreatorInsightsScreenState
    extends ConsumerState<CreatorInsightsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];
  Map<String, int> _totals = const {};
  int _focusedIndex = 0;
  String _source = 'all';

  late final PageController _wheelController =
      PageController(viewportFraction: 0.32);

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _wheelController.dispose();
    super.dispose();
  }

  /// Human duration for watch/focus metrics: "1m 23s" / "12s" / "0s".
  static String _formatDuration(num ms) {
    final totalSec = (ms / 1000).round().clamp(0, 1 << 31);
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    if (m == 0) return '${s}s';
    return '${m}m ${s}s';
  }

  static String _timestamp(Map<String, dynamic> item) {
    final raw = item['created_at'] as String? ?? '';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return '';
    return DateFormat.MMMd().add_jm().format(dt);
  }

  static IconData _typeIcon(String type) => switch (type) {
        'short_video' || 'long_video' => Icons.play_circle_outline,
        'photo' => Icons.image_outlined,
        'moment' => Icons.auto_stories_outlined,
        'community' => Icons.groups_outlined,
        _ => Icons.article_outlined,
      };

  static const _sources = <(String, String)>[
    ('all', 'All'),
    ('post', 'Posts'),
    ('story', 'Stories'),
    ('gym', 'Gym'),
    ('community', 'Community'),
  ];

  void _selectSource(String source) {
    setState(() {
      _source = source;
      _focusedIndex = 0;
    });
    if (_wheelController.hasClients) _wheelController.jumpToPage(0);
  }

  static String _bodyLabel(Map<String, dynamic> item) {
    final body = (item['body'] as String? ?? '').trim();
    return body.isEmpty ? 'Post' : body;
  }

  static String _thumbUrl(Map<String, dynamic> item) {
    final media = item['media_url'] as String? ?? '';
    return media.isNotEmpty ? media : (item['poster_url'] as String? ?? '');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ref.read(feedRepositoryProvider).getCreatorInsights();
      final data = (raw['data'] as Map<String, dynamic>?) ?? {};
      final items = data['items'];
      // Prefer the server account-level rollup; fall back to client totals.
      final summary = (data['summary'] as Map?) == null
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(data['summary'] as Map);
      final totals = <String, int>{};
      for (final key in summary.keys) {
        final v = summary[key];
        if (v is num) totals[key] = v.toInt();
      }
      final parsed = <Map<String, dynamic>>[];
      if (items is List) {
        for (final item in items) {
          if (item is! Map) continue;
          final row = Map<String, dynamic>.from(item);
          parsed.add(row);
          // Server rollup wins; otherwise accumulate per-row client-side.
          if (totals['interactions'] == null) {
            final rowInteractions = (row['interactions'] as num?)?.toInt() ??
                ((row['likes'] as num?)?.toInt() ?? 0) +
                    ((row['comments'] as num?)?.toInt() ?? 0) +
                    ((row['reposts'] as num?)?.toInt() ?? 0) +
                    ((row['saves'] as num?)?.toInt() ?? 0) +
                    ((row['shares'] as num?)?.toInt() ?? 0);
            totals['interactions'] =
                (totals['interactions'] ?? 0) + rowInteractions;
          }
          for (final key in [
            'views',
            'likes',
            'comments',
            'reposts',
            'saves',
            'shares',
            'watch_ms',
          ]) {
            if (totals[key] != null) continue; // server rollup wins
            totals[key] =
                (totals[key] ?? 0) + ((row[key] as num?)?.toInt() ?? 0);
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _items = parsed;
        _totals = totals;
        _focusedIndex = 0;
        _loading = false;
      });
      if (_wheelController.hasClients) _wheelController.jumpToPage(0);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load insights. Check your connection.';
      });
    }
  }

  void _focusPost(String postId, List<Map<String, dynamic>> focusItems) {
    final index = focusItems.indexWhere((e) => e['post_id'] == postId);
    if (index < 0) return;
    setState(() => _focusedIndex = index);
    if (_wheelController.hasClients) {
      _wheelController.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visibleItems = _source == 'all'
        ? _items
        : _items.where((item) => item['source'] == _source).toList();
    final focusItems = [...visibleItems]
      ..sort((a, b) =>
          ((b['views'] as num?) ?? 0).compareTo((a['views'] as num?) ?? 0));
    final focusedIndex = focusItems.isEmpty
        ? 0
        : _focusedIndex.clamp(0, focusItems.length - 1);
    final focused = focusItems.isEmpty ? null : focusItems[focusedIndex];
    return Scaffold(
      appBar: const MainAppBar(title: 'Creator Insights'),
      body: _loading
          ? const PageLoader()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? Center(
                      child: Text(
                        'No posts yet — publish something to see performance.',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _Total('Views', _totals['views'] ?? 0, LucideIcons.eye),
                              _Total('Interactions', _totals['interactions'] ?? 0, LucideIcons.bolt),
                              _Total('Watch time', _totals['watch_ms'] ?? 0, LucideIcons.play, duration: true),
                              _Total('Avg focus', _totals['avg_focus_ms'] ?? 0, LucideIcons.timer, duration: true),
                              _Total('Likes', _totals['likes'] ?? 0, LucideIcons.heart),
                              _Total('Comments', _totals['comments'] ?? 0, LucideIcons.messageCircle),
                              _Total('Reposts', _totals['reposts'] ?? 0, LucideIcons.repeat2),
                              _Total('Saves', _totals['saves'] ?? 0, LucideIcons.bookmark),
                              _Total('Shares', _totals['shares'] ?? 0, LucideIcons.share),
                            ],
                          ),
                          const SizedBox(height: 18),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final (value, label) in _sources) ...[
                                  ChoiceChip(
                                    label: Text(
                                      label,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    selected: _source == value,
                                    onSelected: (_) => _selectSource(value),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (visibleItems.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: Text(
                                  'Nothing in this source yet.',
                                  style: TextStyle(color: cs.onSurfaceVariant),
                                ),
                              ),
                            ),
                          if (focused != null) ...[
                            Text(
                              'Post wheel',
                              style: TextStyle(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Swipe or tap a neighbour to turn the wheel, tap the centre post to open it.',
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _PostWheel(
                              items: focusItems,
                              focusedIndex: focusedIndex,
                              controller: _wheelController,
                              onFocused: (i) =>
                                  setState(() => _focusedIndex = i),
                              onOpen: (item) =>
                                  context.push('/feed/${item['post_id']}'),
                            ),
                            const SizedBox(height: 10),
                            _FocusedPostCard(
                              item: focused,
                              formatDuration: _formatDuration,
                              onOpen: () =>
                                  context.push('/feed/${focused['post_id']}'),
                            ),
                            const SizedBox(height: 18),
                          ],
                          Text(
                            'All posts',
                            style: TextStyle(
                              color: cs.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final item in visibleItems)
                            _InsightRow(
                              item: item,
                              formatDuration: _formatDuration,
                              onPreview: () => _focusPost(
                                item['post_id'] as String? ?? '',
                                focusItems,
                              ),
                              onOpen: () => context
                                  .push('/feed/${item['post_id']}'),
                            ),
                        ],
                      ),
                    ),
    );
  }
}

/// Rotary post wheel: posts ride an arc (centre focused, neighbours lower,
/// smaller and dimmer). Backed by a [PageView] so drag/fling/snap and
/// accessibility semantics come from the framework.
class _PostWheel extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final int focusedIndex;
  final PageController controller;
  final ValueChanged<int> onFocused;
  final ValueChanged<Map<String, dynamic>> onOpen;

  const _PostWheel({
    required this.items,
    required this.focusedIndex,
    required this.controller,
    required this.onFocused,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: PageView.builder(
        controller: controller,
        onPageChanged: onFocused,
        itemCount: items.length,
        itemBuilder: (context, index) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final page = controller.hasClients && controller.page != null
                ? controller.page!
                : focusedIndex.toDouble();
            final delta = (index - page).clamp(-2.5, 2.5);
            return _wheelItem(context, index, delta);
          },
        ),
      ),
    );
  }

  Widget _wheelItem(BuildContext context, int index, double delta) {
    final cs = Theme.of(context).colorScheme;
    final d = delta.abs();
    final scale =
        (1 - 0.22 * math.min(d, 1.0) - 0.18 * math.max(0.0, math.min(d - 1, 1)))
            .clamp(0.45, 1.0);
    final dy = math.min(30.0, 16 * delta * delta);
    final angle = delta * 0.18;
    final opacity = (1 - 0.4 * math.min(d, 2.2)).clamp(0.15, 1.0);
    final selected = d < 0.5;
    final item = items[index];
    final image = _CreatorInsightsScreenState._thumbUrl(item);
    final postType = item['post_type'] as String? ?? '';
    final body = _CreatorInsightsScreenState._bodyLabel(item);
    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Transform.rotate(
          angle: angle,
          child: Transform.scale(
            scale: scale,
            child: GestureDetector(
              key: ValueKey('wheel-post-$index'),
              onTap: () {
                if (selected) {
                  onOpen(item);
                } else {
                  controller.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                  );
                }
              },
              child: Semantics(
                button: true,
                label: 'Post ${index + 1} of ${items.length}: $body',
                child: Center(
                  child: Container(
                    width: 96,
                    height: 118,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: cs.surfaceContainerHighest,
                      border: Border.all(
                        color: selected ? BuddyColors.green : cs.outlineVariant,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: image.isNotEmpty
                              ? Image.network(
                                  image,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Center(
                                    child: Icon(
                                      _CreatorInsightsScreenState._typeIcon(postType),
                                      color: BuddyColors.green,
                                      size: 22,
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Icon(
                                    _CreatorInsightsScreenState._typeIcon(postType),
                                    color: BuddyColors.green,
                                    size: 22,
                                  ),
                                ),
                        ),
                        Container(
                          color: cs.surface,
                          padding: const EdgeInsets.all(5),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _CreatorInsightsScreenState._typeIcon(postType),
                                    size: 10,
                                    color: BuddyColors.green,
                                  ),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      body,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w600,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${item['views'] ?? 0} views',
                                style: TextStyle(
                                  fontSize: 8,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;

  /// When true, [value] is a millisecond duration rendered as "1m 23s".
  final bool duration;

  const _Total(this.label, this.value, this.icon, {this.duration = false});

  static String _count(int n) {
    if (n < 1000) return '$n';
    if (n < 1000000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '${(n / 1000000).toStringAsFixed(1)}m';
  }

  static String _duration(num ms) {
    final totalSec = (ms / 1000).round().clamp(0, 1 << 31);
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    if (m == 0) return '${s}s';
    return '${m}m ${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 104,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: BuddyColors.green),
          const SizedBox(height: 4),
          Text(
            duration ? _duration(value) : _count(value),
            style: TextStyle(
              color: cs.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _FocusedPostCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final String Function(num) formatDuration;
  final VoidCallback onOpen;

  const _FocusedPostCard({
    required this.item,
    required this.formatDuration,
    required this.onOpen,
  });

  String _count(String key) => '${item[key] ?? 0}';

  /// Rebuild the insight row as the real feed [Post] so the preview renders
  /// through the exact same [PostCard] the feed uses — same header, media,
  /// body, action bar and origin tags — instead of a one-off summary card.
  Post _post() {
    final media = (item['media_url'] as String?) ?? '';
    final likes = ((item['likes'] as num?) ?? 0).toInt();
    return Post(
      id: (item['post_id'] as String?) ?? '',
      authorData: AuthorData.fromJson(
        Map<String, dynamic>.from(item['author_data'] as Map? ?? const {}),
      ),
      postType: (item['post_type'] as String?) ?? 'text',
      body: (item['body'] as String?) ?? '',
      mediaUrls: media.isEmpty ? const [] : [media],
      viewCount: ((item['views'] as num?) ?? 0).toInt(),
      reactionCounts: likes > 0 ? {'💪': likes} : const {},
      commentCount: ((item['comments'] as num?) ?? 0).toInt(),
      repostCount: ((item['reposts'] as num?) ?? 0).toInt(),
      saveCount: ((item['saves'] as num?) ?? 0).toInt(),
      shareCount: ((item['shares'] as num?) ?? 0).toInt(),
      gymTagName: item['gym_tag_name'] as String?,
      createdAt: (item['created_at'] as String?) ?? '',
    );
  }

  /// Origin tag for community posts, mirroring the feed's community card.
  Widget? _sourceTag(BuildContext context) {
    final name = (item['community_name'] as String?) ?? '';
    if (name.isEmpty) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.users, size: 12, color: buddyGreenText(context)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: buddyGreenText(context),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final timestamp = _CreatorInsightsScreenState._timestamp(item);
    final metrics = [
      ('Views', _count('views')),
      ('Likes', _count('likes')),
      ('Comments', _count('comments')),
      ('Reposts', _count('reposts')),
      ('Saves', _count('saves')),
      ('Shares', _count('shares')),
      ('Focus', formatDuration((item['avg_focus_ms'] as num?) ?? 0)),
      ('Watch', formatDuration((item['watch_ms'] as num?) ?? 0)),
      ('Sessions', _count('focus_sessions')),
    ];
    return Column(
      key: ValueKey('focused-post-${item['post_id']}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The post itself, rendered by the real feed card so the preview is
        // visually identical to the post it is reporting on. Views/focus are
        // not recorded for the preview (see PostCard.trackViews).
        PostCard(
          post: _post(),
          trackViews: false,
          sourceTag: _sourceTag(context),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _CreatorInsightsScreenState._typeIcon(
                      item['post_type'] as String? ?? '',
                    ),
                    size: 15,
                    color: BuddyColors.green,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    (item['post_type'] as String? ?? 'post')
                        .replaceAll('_', ' '),
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (timestamp.isNotEmpty) ...[
                    Text(
                      ' · $timestamp',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const Spacer(),
                  InkWell(
                    onTap: onOpen,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Open post',
                            style: TextStyle(
                              color: buddyGreenText(context),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            LucideIcons.chevronRight,
                            size: 14,
                            color: buddyGreenText(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.9,
                children: [
                  for (final metric in metrics)
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            metric.$1,
                            style: TextStyle(
                              fontSize: 10,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            metric.$2,
                            style: const TextStyle(
                              color: BuddyColors.green,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One post in the "All posts" list: thumbnail, body snippet, type and time,
/// full metric line. Tapping the preview turns the wheel; the chevron opens
/// the post.
class _InsightRow extends StatelessWidget {
  final Map<String, dynamic> item;
  final String Function(num) formatDuration;
  final VoidCallback onPreview;
  final VoidCallback onOpen;

  const _InsightRow({
    required this.item,
    required this.formatDuration,
    required this.onPreview,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final image = _CreatorInsightsScreenState._thumbUrl(item);
    final timestamp = _CreatorInsightsScreenState._timestamp(item);
    final postType = item['post_type'] as String? ?? '';
    final metrics = '${item['views'] ?? 0} views · ${item['likes'] ?? 0} likes · '
        '${item['comments'] ?? 0} comments · ${item['reposts'] ?? 0} reposts · '
        '${item['saves'] ?? 0} saves · ${item['shares'] ?? 0} shares';
    final attention = 'Focus ${formatDuration((item['avg_focus_ms'] as num?) ?? 0)} · '
        'Watch ${formatDuration((item['watch_ms'] as num?) ?? 0)}';
    return Card(
      color: cs.surfaceContainerHighest,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onPreview,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 54,
                  height: 54,
                  child: image.isNotEmpty
                      ? Image.network(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: cs.surfaceContainerHighest,
                            child: Icon(
                              _CreatorInsightsScreenState._typeIcon(postType),
                              size: 22,
                              color: BuddyColors.green,
                            ),
                          ),
                        )
                      : Container(
                          color: cs.surfaceContainerHighest,
                          child: Icon(
                            _CreatorInsightsScreenState._typeIcon(postType),
                            size: 22,
                            color: BuddyColors.green,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _CreatorInsightsScreenState._typeIcon(postType),
                          size: 13,
                          color: BuddyColors.green,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          postType.replaceAll('_', ' '),
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (timestamp.isNotEmpty) ...[
                          Text(
                            ' · $timestamp',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _CreatorInsightsScreenState._bodyLabel(item),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      metrics,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      attention,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('open-post-${item['post_id']}'),
                onPressed: onOpen,
                icon: Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
                tooltip: 'Open post',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
