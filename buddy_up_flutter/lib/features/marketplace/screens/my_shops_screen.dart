import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/marketplace_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/marketplace.dart';
import '../widgets/gym_link_requests_panel.dart';
import '../../../shared/navigation/main_header.dart';

/// The seller hub: your shops, plus the gym-link approval queue.
class MyShopsScreen extends ConsumerStatefulWidget {
  /// `shops` (default) or `gym-links` — a deep link from a notification.
  final String initialTab;

  const MyShopsScreen({super.key, this.initialTab = 'shops'});

  @override
  ConsumerState<MyShopsScreen> createState() => _MyShopsScreenState();
}

class _MyShopsScreenState extends ConsumerState<MyShopsScreen> {
  String _tab = 'shops';

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab == 'gym-links' ? 'gym-links' : 'shops';
  }

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(myShopsProvider);
    final linksAsync = ref.watch(shopGymLinksProvider(null));

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        title: 'My Shops',
        actions: [
          IconButton(
            icon: const Icon(Icons.store_outlined, size: 20),
            tooltip: 'Manage pickup stations',
            onPressed: () => context.push('/marketplace/stations'),
          ),
          TextButton.icon(
            icon: const Icon(Icons.add, size: 18),
            label: const Text('New Shop'),
            onPressed: () => context.push('/marketplace/shops/create'),
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 8),
          // Two-tab console: shops list, or the gym-link inbox.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _ConsoleTab(
                  label: 'My shops',
                  selected: _tab == 'shops',
                  onTap: () => setState(() => _tab = 'shops'),
                ),
                const SizedBox(width: 8),
                _ConsoleTab(
                  label: 'Gym requests',
                  selected: _tab == 'gym-links',
                  badge: linksAsync.maybeWhen(
                    data: (links) => links.where((l) => l.status == 'pending').length,
                    orElse: () => 0,
                  ),
                  onTap: () => setState(() => _tab = 'gym-links'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: _tab == 'shops'
                ? shopsAsync.when(
                    data: (shops) => shops.isEmpty
                        ? _EmptyShopsState(
                            onCreateTap: () => context.push('/marketplace/shops/create'),
                            onRegisterTap: () => _registerCreator(context),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: shops.length,
                            itemBuilder: (_, i) => _ShopCard(shop: shops[i]),
                          ),
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline, size: 48,
                              color: Theme.of(context).colorScheme.onSurfaceVariant),
                          const SizedBox(height: 12),
                          Text('Failed to load shops',
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: () => ref.invalidate(myShopsProvider),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : const GymLinkRequestsPanel(),
          ),
        ],
      ),
    );
  }

  Future<void> _registerCreator(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(marketplaceRepositoryProvider).registerCreator({});
      messenger.showSnackBar(const SnackBar(
        content: Text('You are now a creator!'),
        backgroundColor: BuddyColors.green,
      ));
      ref.invalidate(myShopsProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('Registration failed: $e'),
        backgroundColor: Colors.red,
      ));
    }
  }
}

class _ConsoleTab extends StatelessWidget {
  final String label;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  const _ConsoleTab({
    required this.label,
    required this.selected,
    this.badge = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? BuddyColors.green.withValues(alpha: 0.12) : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? BuddyColors.green : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
                color: selected ? BuddyColors.green : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (badge > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: buddyGreenText(context),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('$badge',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.black)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShopCard extends StatelessWidget {
  final Shop shop;
  const _ShopCard({required this.shop});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surface,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/marketplace/shops/${shop.handle}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Logo
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                clipBehavior: Clip.antiAlias,
                child: shop.logoUrl != null && shop.logoUrl!.isNotEmpty
                    ? Image.network(shop.logoUrl!, fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(Icons.storefront, color: Theme.of(context).colorScheme.onSurfaceVariant))
                    : Icon(Icons.storefront, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(shop.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ),
                        if (shop.isCertified)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: buddyGreenText(context).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified, size: 12, color: buddyGreenText(context)),
                                const SizedBox(width: 4),
                                Text('Certified',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: buddyGreenText(context))),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('@${shop.handle}',
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 4),
                    Text(shop.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(Icons.settings_outlined, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    tooltip: 'Manage shop',
                    onPressed: () => context.push('/marketplace/shops/${shop.handle}/manage'),
                  ),
                  Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyShopsState extends StatelessWidget {
  final VoidCallback onCreateTap;
  final VoidCallback onRegisterTap;
  const _EmptyShopsState({required this.onCreateTap, required this.onRegisterTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: buddyGreenText(context).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.storefront_outlined, size: 48, color: buddyGreenText(context)),
            ),
            const SizedBox(height: 24),
            const Text('No Shops Yet',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'Create your first shop to start selling\nmeal plans, programmes, products, and events.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: const Icon(Icons.rocket_launch),
              label: const Text('Register as Creator'),
              onPressed: onRegisterTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: BuddyColors.green,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onCreateTap,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: buddyGreenText(context)),
                foregroundColor: buddyGreenText(context),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Set up a custom shop manually'),
            ),
          ],
        ),
      ),
    );
  }
}
