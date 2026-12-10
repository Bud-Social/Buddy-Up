import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/marketplace_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/navigation/main_header.dart';
import '../../../data/models/marketplace.dart';

/// Where an order card should land.
///
/// Programmes and meal plans are content the buyer opens; a physical product
/// has no far end, so its destination is the order tracker. Mixed or unknown
/// orders stay on the tracker, which can never be the wrong page.
String orderDestination(Order order) {
  final items = order.items;
  final digital = items
      .where((item) =>
          (item.itemType == 'programme' || item.itemType == 'meal_plan') &&
          (item.detailRoute ?? '').isNotEmpty)
      .toList();
  if (digital.isNotEmpty && digital.length == items.length) {
    return digital.first.detailRoute!;
  }
  return '/marketplace/orders/${order.id}';
}

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(ordersProvider);
    return Scaffold(
      appBar: const MainAppBar(title: 'My Orders'),
      body: ordersAsync.when(
        data: (orders) => orders.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    Text('No orders yet',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Text('Your purchases and tracking will appear here',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: orders.length,
                itemBuilder: (_, i) {
                  final order = orders[i];
                  return _OrderCard(
                    order: order,
                    onTap: () => context.push(orderDestination(order)),
                  );
                },
              ),
        loading: () => const PageLoader(),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Order order;
  final VoidCallback onTap;

  const _OrderCard({required this.order, required this.onTap});

  String _artifactDisplay(Map<String, int> artifacts) {
    return artifacts.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.value} ${e.key}')
        .join(', ');
  }

  String _date(String? iso) {
    final dt = DateTime.tryParse(iso ?? '');
    if (dt == null) return '';
    return '${dt.month}/${dt.day}/${dt.year}';
  }

  Color _statusColor(BuildContext context) {
    switch (order.status) {
      case 'paid':
      case 'delivered':
      case 'completed':
        return BuddyColors.green;
      case 'processing':
      case 'ready_for_pickup':
        return BuddyColors.gold;
      case 'shipped':
      case 'out_for_delivery':
        return BuddyColors.gold;
      case 'cancelled':
        return BuddyColors.red;
      default:
        return Theme.of(context).colorScheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surface,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.orderNumber,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace'),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _statusColor(context).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      order.statusLabel.isNotEmpty
                          ? order.statusLabel
                          : order.status.replaceAll('_', ' '),
                      style: TextStyle(color: _statusColor(context), fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${order.items.length} item${order.items.length == 1 ? '' : 's'} · ${_date(order.createdAt)}',
                        style: TextStyle(
                            fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _artifactDisplay(order.totalArtifacts).isNotEmpty
                            ? _artifactDisplay(order.totalArtifacts)
                            : '\$0',
                        style: const TextStyle(
                            fontSize: 13,
                            color: BuddyColors.green,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () =>
                            context.push('/marketplace/orders/${order.id}'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Receipt',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
