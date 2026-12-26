import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/marketplace_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../data/models/marketplace.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../shared/navigation/main_header.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _confirming = false;

  static const _trackSteps = [
    'Paid',
    'Processing',
    'Shipped',
    'In Transit',
    'Delivered',
  ];

  int get _currentStep {
    switch (_statusOf) {
      case 'pending':
        return -1;
      case 'paid':
        return 0;
      case 'processing':
        return 1;
      case 'shipped':
        return 2;
      case 'out_for_delivery':
      case 'ready_for_pickup':
        return 3;
      case 'delivered':
      case 'completed':
        return 4;
      default:
        return -1;
    }
  }

  String? _status;
  String get _statusOf => _status ?? '';

  Future<void> _confirmDelivery(String orderId) async {
    setState(() => _confirming = true);
    try {
      await ref.read(marketplaceRepositoryProvider).updateOrderFulfillment(
        orderId,
        {'status': 'delivered', 'note': 'Confirmed by buyer'},
      );
      ref.invalidate(orderDetailProvider(orderId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thanks! Order marked as delivered')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not confirm delivery: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderAsync = ref.watch(orderDetailProvider(widget.orderId));
    // Keep local status in sync once the order loads.
    final currentStatus = orderAsync.value?.status;
    if (currentStatus != null && currentStatus != _status) {
      _status = currentStatus;
    }

    return Scaffold(
      appBar: const MainAppBar(title: 'Order Details'),
      body: orderAsync.when(
        data: (order) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // A digital order has nothing to ship: the transit tracker and the
            // carrier/pickup card are noise on a receipt for a download.
            if (order.status != 'cancelled' &&
                order.fulfillmentType != 'digital') ...[
              _progressTracker(),
              const SizedBox(height: 12),
            ],
            _statusBanner(order),
            const SizedBox(height: 12),
            order.fulfillmentType == 'digital'
                ? _digitalCard()
                : _fulfillmentCard(order),
            const SizedBox(height: 12),
            _itemsCard(order),
            if (!order.isSeller &&
                const [
                  'shipped',
                  'out_for_delivery',
                  'ready_for_pickup',
                ].contains(order.status)) ...[
              const SizedBox(height: 12),
              _confirmDeliveryCard(order),
            ],
            if (order.statusHistory.isNotEmpty) ...[
              const SizedBox(height: 12),
              _timelineCard(order),
            ],
          ],
        ),
        loading: () => const PageLoader(),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }

  Widget _progressTracker() {
    final step = _currentStep;
    return _sectionCard([
      Row(
        children: List.generate(_trackSteps.length * 2 - 1, (i) {
          if (i.isOdd) {
            return Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: (i ~/ 2) < step
                    ? BuddyColors.green
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            );
          }
          final idx = i ~/ 2;
          final done = idx <= step;
          return Column(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? BuddyColors.green : Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                child: done
                    ? const Icon(
                        LucideIcons.check,
                        size: 14,
                        color: BuddyColors.black,
                      )
                    : null,
              ),
              const SizedBox(height: 4),
              Text(
                _trackSteps[idx],
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: done ? BuddyColors.green : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          );
        }),
      ),
    ]);
  }

  Widget _confirmDeliveryCard(Order order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: buddyGreenText(context).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: buddyGreenText(context).withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Received your order?',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  'Confirm delivery to let the seller know it arrived.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Theme.of(context).colorScheme.surface,
            ),
            onPressed: _confirming ? null : () => _confirmDelivery(order.id),
            child: _confirming
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Widget _statusBanner(Order order) {
    final color = _statusColor(order.status);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(LucideIcons.circleCheck, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.statusLabel.isNotEmpty
                      ? order.statusLabel
                      : order.status.replaceAll('_', ' '),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'Order ${order.orderNumber}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _digitalCard() {
    return _sectionCard([
      const Text(
        'Digital delivery',
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      const SizedBox(height: 8),
      Text(
        'Nothing ships. Your purchases are unlocked and stay in My Activity.',
        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 6),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => context.push('/sessions'),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'Open my library',
            style: TextStyle(color: buddyGreenText(context), fontSize: 12),
          ),
        ),
      ),
    ]);
  }

  Widget _fulfillmentCard(Order order) {
    final f = order.fulfillment;
    final fulfillmentLabel = order.fulfillmentType
        .replaceAll('_', ' ')
        .toUpperCase();
    return _sectionCard([
      const Text(
        'Fulfillment',
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            fulfillmentLabel,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (f != null && f.carrier.isNotEmpty)
            Text(
              f.carrier,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
        ],
      ),
      if (f != null && f.pickupLocation.isNotEmpty) ...[
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              LucideIcons.store,
              size: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                f.pickupLocation,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      if (f != null && f.trackingNumber.isNotEmpty) ...[
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              LucideIcons.truck,
              size: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Tracking: ${f.trackingNumber}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      if (order.courier != null) ...[
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              LucideIcons.bike,
              size: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Courier: ${order.courier!['display_name'] ?? 'Assigned'}'
                '${(order.courier!['vehicle_label'] ?? '') != '' ? ' · ${order.courier!['vehicle_label']}' : ''}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      if (order.deliveryAddress.isNotEmpty) ...[
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              LucideIcons.mapPin,
              size: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                order.deliveryAddress.values
                    .where((v) => v != null && '$v'.isNotEmpty)
                    .map((v) => '$v')
                    .join(', '),
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    ]);
  }

  Widget _itemsCard(Order order) {
    // Event tickets are not addressable from an OrderItem, so the order links to
    // the ticket wallet where they do appear.
    final hasTickets = order.items.any((it) => it.itemType == 'event_ticket');

    return _sectionCard([
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Items',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          if (hasTickets)
            TextButton.icon(
              onPressed: () => context.push('/marketplace/tickets'),
              icon: Icon(
                LucideIcons.ticket,
                size: 16,
                color: buddyGreenText(context),
              ),
              label: Text(
                'View tickets',
                style: TextStyle(color: buddyGreenText(context), fontSize: 12),
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      ...order.items.map((it) {
        // `detailRoute` is null once the bought listing is deleted; the purchase
        // record survives, so the row stays but is not tappable.
        final openable = it.detailRoute != null && it.detailRoute!.isNotEmpty;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: openable ? () => context.push(it.detailRoute!) : null,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  if (it.coverUrl != null && it.coverUrl!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        it.coverUrl!,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 40,
                          height: 40,
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${it.title} × ${it.quantity}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${it.itemType.replaceAll('_', ' ')}${it.creatorName != null && it.creatorName!.isNotEmpty ? ' · by ${it.creatorName}' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _artifactDisplay(it.paidArtifacts).isNotEmpty
                        ? _artifactDisplay(it.paidArtifacts)
                        : '-',
                    style: TextStyle(
                      color: buddyGreenText(context),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  if (openable) ...[
                    const SizedBox(width: 4),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }),
      Divider(color: Theme.of(context).colorScheme.outlineVariant, height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'You paid',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          Text(
            _artifactDisplay(order.totalArtifacts).isNotEmpty
                ? _artifactDisplay(order.totalArtifacts)
                : '\$0',
            style: TextStyle(
              color: buddyGreenText(context),
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
      if (order.spentUsd > 0) ...[
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Value (USD)',
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            Text(
              '\$${order.spentUsd.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    ]);
  }

  Widget _timelineCard(Order order) {
    final timeline = order.statusHistory.reversed.toList();
    return _sectionCard([
      const Text(
        'Order Timeline',
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      const SizedBox(height: 12),
      ...List.generate(timeline.length, (i) {
        final entry = timeline[i];
        final isLatest = i == 0;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isLatest
                          ? BuddyColors.green
                          : Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                  if (i < timeline.length - 1)
                    Expanded(
                      child: Container(
                        width: 1,
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.status.replaceAll('_', ' ').toUpperCase(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_formatDate(entry.at).isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(entry.at),
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (entry.note.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          entry.note,
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    ]);
  }

  Widget _sectionCard(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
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

  String _artifactDisplay(Map<String, int> artifacts) {
    return artifacts.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.value} ${e.key}')
        .join(', ');
  }

  String _formatDate(String? iso) {
    final dt = DateTime.tryParse(iso ?? '');
    if (dt == null) return '';
    return '${dt.month}/${dt.day}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
