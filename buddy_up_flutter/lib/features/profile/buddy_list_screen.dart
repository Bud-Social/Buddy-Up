import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../feed/providers/feed_provider.dart' show profileRepositoryProvider;
import '../../shared/widgets/avatar.dart';
import '../../shared/widgets/page_loader.dart';
import '../../shared/widgets/error_view.dart';

class BuddyListScreen extends ConsumerStatefulWidget {
  final String username;
  final String? initialTab;

  const BuddyListScreen({super.key, required this.username, this.initialTab});

  @override
  ConsumerState<BuddyListScreen> createState() => _BuddyListScreenState();
}

class _BuddyListScreenState extends ConsumerState<BuddyListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _error;
  List _buddies = [];
  List _followers = [];
  List _following = [];

  @override
  void initState() {
    super.initState();
    final initialIndex = switch (widget.initialTab) {
      'followers' => 1,
      'following' => 2,
      _ => 0,
    };
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: initialIndex,
    );
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // The router uses the stable `me` alias, while these public endpoints
      // are keyed by username. Passing `me` directly caused a 404 and made
      // every Connections tab show the generic failure screen.
      final repo = ref.read(profileRepositoryProvider);
      final username = widget.username == 'me'
          ? (await repo.getMyProfile()).username
          : widget.username;
      var failures = 0;
      Future<dynamic> safe(Future<dynamic> request) async {
        try {
          return await request;
        } catch (_) {
          failures++;
          return null;
        }
      }

      final results = await Future.wait([
        safe(repo.getBuddies(username)),
        safe(repo.getFollowers(username, 1)),
        safe(repo.getFollowing(username, 1)),
      ]);
      if (!mounted) return;
      // All three endpoints failing is a real outage, not three empty tabs:
      // surface the retry screen instead of masking it as "Nothing here yet".
      if (failures == 3) {
        setState(() {
          _error = 'Failed to load connections';
          _isLoading = false;
        });
        return;
      }
      final buddies = results[0];
      final followers = results[1];
      final following = results[2];
      List<dynamic> items(dynamic raw) {
        if (raw is List) return raw;
        if (raw is Map) {
          final data = raw['data'];
          if (data is List) return data;
          if (data is Map && data['results'] is List) {
            return data['results'] as List;
          }
          if (raw['results'] is List) return raw['results'] as List;
        }
        return const [];
      }

      setState(() {
        _buddies = items(buddies);
        _followers = items(followers);
        _following = items(following);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load connections';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.username == 'me' ? 'Connections' : '@${widget.username}',
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: BuddyColors.green,
          labelColor: BuddyColors.green,
          unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
          tabs: const [
            Tab(text: 'Buddies'),
            Tab(text: 'Followers'),
            Tab(text: 'Following'),
          ],
        ),
      ),
      body: _isLoading
          ? const PageLoader()
          : _error != null
          ? ErrorView(message: _error!, onRetry: _load)
          : TabBarView(
              controller: _tabController,
              children: [
                _buildList(_buddies, emptyHint: 'No buddies yet'),
                _buildList(_followers, emptyHint: 'No followers yet'),
                _buildList(_following, emptyHint: 'Not following anyone yet'),
              ],
            ),
    );
  }

  Widget _buildList(List items, {String emptyHint = 'Nothing here yet'}) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.people_outline,
              size: 48,
              color: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 8),
            Text(
              emptyHint,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final item = items[i];
        final name = item['display_name'] ?? item['username'] ?? 'Unknown';
        final username = item['username'] ?? '';
        final avatarUrl = item['avatar_url']?.toString();
        return ListTile(
          leading: Avatar(src: avatarUrl, alt: name, size: AvatarSize.md),
          title: Text(
            name,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: Text(
            '@$username',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
          onTap: username.isEmpty ? null : () => context.push('/$username'),
        );
      },
    );
  }
}
