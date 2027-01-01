import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/wallet_provider.dart';
import '../../../data/models/wallet.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/api/api_client.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/button.dart';
import '../../../shared/widgets/input.dart' show BuddyInput;
import '../../../shared/navigation/main_header.dart';
import '../../../core/api/api_error.dart';
import 'wallet_money.dart';
import 'package:url_launcher/url_launcher.dart';

final _walletProfileRepoProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ApiClient().dio);
});

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    Future.microtask(() => ref.read(balanceProvider.notifier).loadBalance());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MainAppBar(title: 'Wallet'),
      body: Column(
        children: [
          _BalanceHeader(),
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: const [
              Tab(text: 'Overview'),
              Tab(text: 'Deposit'),
              Tab(text: 'Send'),
              Tab(text: 'History'),
              Tab(text: 'Withdraw'),
            ],
            indicatorColor: BuddyColors.green,
            labelColor: BuddyColors.green,
            unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _OverviewTab(
                  onQuickAction: (index) => _tabController.animateTo(index),
                ),
                const _BuyTab(),
                _SendTab(),
                const _HistoryTab(),
                _WithdrawTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceHeader extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(balanceProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      color: Theme.of(context).colorScheme.surface,
      child: balanceAsync.when(
        data: (balance) {
          if (balance == null) return const SizedBox.shrink();
          // Headline is the *spendable* figure only. `total_label` is the
          // combined regular + creator number, and creator tokens are locked
          // until they are transferred — showing it up here would promise
          // checkout money the user cannot spend.
          final headlineLabel = balance.regularTotalLabel.isNotEmpty
              ? balance.regularTotalLabel
              : balance.totalLabel;
          final earningsLabel = balance.creatorTotalLabel;
          return Column(
            children: [
              Text(
                '\$${balance.regularTotalFiat.toStringAsFixed(2)}',
                style: GoogleFonts.syne(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '$headlineLabel · spendable',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              if (earningsLabel.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '$earningsLabel earnings',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
              const CashBalancePill(),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  // Spendable artifacts only — creator tokens are not in this
                  // wallet until they are transferred into it.
                  children: balance.regularBalance
                      .map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Chip(
                            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                            label: Text(
                              '${item.quantity} ${item.label}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Text('Error loading balance'),
      ),
    );
  }
}

class _OverviewTab extends ConsumerStatefulWidget {
  const _OverviewTab({this.onQuickAction});

  /// Switches the parent wallet TabBar to Buy / Send / Withdraw.
  final void Function(int index)? onQuickAction;

  @override
  ConsumerState<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends ConsumerState<_OverviewTab> {
  void _openTransfer(BalanceItem item) {
    showDialog(
      context: context,
      builder: (ctx) => _TransferDialog(item: item),
    ).then((_) {
      if (mounted) ref.read(balanceProvider.notifier).loadBalance();
    });
  }

  void _openCreatorNameEdit(String current) {
    showDialog(
      context: context,
      builder: (ctx) => _CreatorNameEditDialog(current: current),
    ).then((_) {
      if (mounted) ref.read(balanceProvider.notifier).loadBalance();
    });
  }

  @override
  Widget build(BuildContext context) {
    final balanceAsync = ref.watch(balanceProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Artifact Breakdown',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          balanceAsync.when(
            data: (balance) {
              if (balance == null) return const SizedBox.shrink();
              return Column(
                children: balance.balance
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          color: Theme.of(context).colorScheme.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            leading: _artifactIcon(context, item.artifactType),
                            title: Text(item.label),
                            trailing: Text(
                              '${item.quantity} (${balance.fiatCurrency} ${item.usdValue.toStringAsFixed(2)})',
                              style: TextStyle(color: buddyGreenText(context)),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
            loading: () => const CircularProgressIndicator(),
            error: (e, _) => Text('$e'),
          ),
          const SizedBox(height: 24),
          balanceAsync.when(
            data: (balance) {
              if (balance == null) return const SizedBox.shrink();
              final hasCreatorBalance = balance.creatorBalance.any(
                (i) => i.quantity > 0,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Wallet Balance',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...balance.regularBalance
                      .where((i) => i.quantity > 0)
                      .map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${item.quantity} × ${item.label}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                  if (balance.regularBalance
                      .where((i) => i.quantity > 0)
                      .isEmpty)
                    Text(
                      'No tokens in wallet.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  Text(
                    '${balance.fiatCurrency} ${balance.regularTotalFiat.toStringAsFixed(2)}'
                    '${balance.regularTotalLabel.isEmpty ? '' : ' · ${balance.regularTotalLabel}'}'
                    ' — spendable',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (hasCreatorBalance ||
                      balance.creatorDisplayName.isNotEmpty) ...[
                    Row(
                      children: [
                        Icon(
                          Icons.star,
                          size: 18,
                          color: Colors.amber.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            balance.creatorDisplayName.isNotEmpty
                                ? '${balance.creatorDisplayName}\'s Creator Wallet'
                                : 'Creator Wallet',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.edit,
                            size: 16,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () =>
                              _openCreatorNameEdit(balance.creatorDisplayName),
                          tooltip: 'Edit creator name',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...balance.creatorBalance
                        .where((i) => i.quantity > 0)
                        .map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: InkWell(
                              onTap: () => _openTransfer(item),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 4,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.star,
                                      size: 14,
                                      color: Colors.amber.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        '${item.quantity} × ${item.label}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.amber.withValues(
                                            alpha: 0.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.swap_horiz,
                                      size: 14,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant
                                          .withValues(alpha: 0.7),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    if (balance.creatorBalance
                        .where((i) => i.quantity > 0)
                        .isEmpty)
                      Text(
                        'No marketplace earnings yet.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    Text(
                      '${balance.fiatCurrency} ${balance.creatorTotalFiat.toStringAsFixed(2)}'
                      '${balance.creatorTotalLabel.isEmpty ? '' : ' · ${balance.creatorTotalLabel}'}'
                      ' — earnings',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap an item to transfer to your wallet.',
                      style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),
          const Text(
            'Quick Actions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: BuddyButton(
                  label: 'Buy',
                  variant: BuddyButtonVariant.secondary,
                  icon: Icons.add,
                  onPressed: () => widget.onQuickAction?.call(1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BuddyButton(
                  label: 'Send',
                  variant: BuddyButtonVariant.secondary,
                  icon: Icons.send,
                  onPressed: () => widget.onQuickAction?.call(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BuddyButton(
                  label: 'Withdraw',
                  variant: BuddyButtonVariant.secondary,
                  icon: Icons.download,
                  onPressed: () => widget.onQuickAction?.call(4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WalletTopUpEntry extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: BuddyColors.electric, width: 0.6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: BuddyColors.electric.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.account_balance_wallet, color: BuddyColors.electric),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Wallet balance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  Text(
                    'Top up cash — no artifacts bought.',
                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: () => showTopUpSheet(
                context,
                onChanged: () {
                  ref.read(balanceProvider.notifier).loadBalance();
                  ref.invalidate(cashBalanceProvider);
                },
              ),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BuyTab extends ConsumerWidget {
  const _BuyTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundlesAsync = ref.watch(bundlesProvider);
    final ratesAsync = ref.watch(exchangeRatesProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Deposit',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Add cash to your wallet balance first, or buy artifact bundles. The fastest available payment provider is selected automatically.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _WalletTopUpEntry(),
          const SizedBox(height: 20),
          const Text(
            'Buy artifacts',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Bundle purchases with Card or M-Pesa.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          ratesAsync.when(
            data: (rates) => Column(
              children: [
                const SizedBox(height: 8),
                Text(
                  'Prices shown in ${rates.localCurrency} (1 USD ≈ ${rates.conversionRate.toStringAsFixed(2)} ${rates.localCurrency}).',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                bundlesAsync.when(
                  data: (bundles) => Column(
                    children: bundles
                        .map(
                          (bundle) => Card(
                            color: Theme.of(context).colorScheme.surface,
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              leading: _artifactIcon(context, bundle.artifactType),
                              title: Text(
                                '${bundle.quantity} × ${bundle.artifactLabel}',
                              ),
                              subtitle: Text(
                                'Save ${bundle.savings.toStringAsFixed(0)}%',
                              ),
                              trailing: Text(
                                '${rates.localCurrency} ${(bundle.priceUsd * rates.conversionRate).toStringAsFixed(2)}',
                                style: TextStyle(
                                  color: buddyGreenText(context),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onTap: () {
                                showDialog(
                                  context: context,
                                  builder: (_) => _PurchaseDialog(bundle: bundle),
                                );
                              },
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  loading: () => const CircularProgressIndicator(),
                  error: (e, _) => Text('$e'),
                ),
              ],
            ),
            loading: () => bundlesAsync.when(
              data: (_) => const CircularProgressIndicator(),
              error: (e, _) => Text('$e'),
              loading: () => const CircularProgressIndicator(),
            ),
            error: (e, _) => Text('$e'),
          ),
        ],
      ),
    );
  }
}

class _PurchaseDialog extends ConsumerStatefulWidget {
  final BundleInfo bundle;
  const _PurchaseDialog({required this.bundle});

  @override
  ConsumerState<_PurchaseDialog> createState() => _PurchaseDialogState();
}

class _PurchaseDialogState extends ConsumerState<_PurchaseDialog> {
  String _method = 'mpesa';
  String _provider = 'auto';
  String _providerRef = '';
  final _phone = TextEditingController();
  bool _reviewed = false;
  bool _loading = false;
  String? _txRef;
  String? _message;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_method == 'mpesa' && _phone.text.trim().isEmpty) {
      setState(() => _message = 'Enter your M-Pesa phone number.');
      return;
    }
    setState(() { _loading = true; _message = null; });
    final repo = ref.read(walletRepositoryProvider);
    final payload = {
      'bundle': widget.bundle.id,
      'artifact_type': widget.bundle.artifactType,
      'quantity': widget.bundle.quantity,
      'payment_method': _method,
      'provider': _provider,
      'mpesa_phone': _phone.text.trim(),
      'purpose': 'deposit',
      'confirmed': true,
      'idempotency_key': 'dep-${DateTime.now().millisecondsSinceEpoch}',
    };
    try {
      final raw = await repo.initializePurchase(payload);
      final data = (raw is Map && raw['data'] is Map) ? Map<String, dynamic>.from(raw['data'] as Map) : <String, dynamic>{};
      _txRef = data['tx_ref']?.toString();
      final provider = (data['provider'] ?? _provider).toString();
      _provider = provider;
      _providerRef = (data['payment_intent_id'] ?? data['reference'] ?? data['tx_ref'] ?? '').toString();
      if (_method == 'mpesa') {
        setState(() => _message = 'M-Pesa prompt sent. Enter PIN on your phone, then tap "Confirm payment".');
      } else if (provider == 'paystack' && data['authorization_url'] != null) {
        setState(() => _message = 'Paystack checkout created. Open: ${data['authorization_url']} then confirm payment.');
      } else if (provider == 'stripe') {
        setState(() => _message = 'Stripe payment initialized (test). Ref: ${data['payment_intent_id'] ?? data['tx_ref']}. Complete payment then confirm.');
      } else if (provider == 'intasend' && data['checkout_url'] != null) {
        // IntaSend hosts the checkout page — hand the user straight to it, then
        // let "Confirm payment" verify the invoice on return.
        final uri = Uri.tryParse(data['checkout_url'].toString());
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        setState(() => _message = 'IntaSend checkout opened. Complete the payment, then tap "Confirm payment".');
      } else {
        setState(() => _message = 'Payment initialized (${provider.toUpperCase()}). Complete checkout then tap "Confirm payment". Ref: ${_txRef ?? ''}');
      }
    } catch (e) {
      // Surface the server's own message (e.g. "IntaSend payouts are not
      // configured") instead of Dio's generic exception string.
      setState(() => _message = apiErrorMessage(e, fallback: 'Could not start the payment.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm() async {
    if (_txRef == null) return;
    setState(() { _loading = true; });
    try {
      final repo = ref.read(walletRepositoryProvider);
      final raw = await repo.confirmPurchase({'tx_ref': _txRef, 'flutterwave_id': '', 'provider': _provider, 'provider_ref': _providerRef.isNotEmpty ? _providerRef : _txRef});
      // HTTP 200 with success:false is the server saying "not settled yet"
      // (IntaSend's PENDING/PROCESSING states) — not a confirmation.
      if (raw is Map && raw['success'] == false) {
        final data = raw['data'] is Map ? Map<String, dynamic>.from(raw['data'] as Map) : const <String, dynamic>{};
        final message = (raw['message'] ?? '').toString();
        setState(() => _message = data['payment_state'] == 'pending'
            ? (message.isNotEmpty ? message : 'Payment is still pending. Complete the checkout, then confirm again.')
            : (message.isNotEmpty ? message : 'Confirmation failed. Try again shortly.'));
        return;
      }
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deposit confirmed.')));
        ref.read(balanceProvider.notifier).loadBalance();
      }
    } catch (e) {
      setState(() => _message = apiErrorMessage(e, fallback: 'Confirmation failed. Try again shortly.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bundle;
    final ratesAsync = ref.watch(exchangeRatesProvider);
    final rates = ratesAsync.value;
    final localRate = rates?.conversionRate ?? 1.0;
    final localCur = rates?.localCurrency ?? 'USD';
    final localPrice = (b.priceUsd * localRate).toStringAsFixed(2);
    return AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      title: Text('Deposit ${b.quantity} ${b.artifactLabel}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Amount: $localCur $localPrice ($localCur)'),
            const SizedBox(height: 12),
            const Text('Payment method', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final m in ['mpesa', 'card', 'paypal'])
                ChoiceChip(label: Text(m == 'mpesa' ? 'M-Pesa' : m == 'card' ? 'Card' : 'PayPal'), selected: _method == m, onSelected: (_) => setState(() => _method = m)),
            ]),
            if (_method == 'mpesa') ...[
              const SizedBox(height: 12),
              TextField(controller: _phone, decoration: const InputDecoration(labelText: 'M-Pesa phone number', hintText: '+254712345678')),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
              child: Text(_reviewed
                  ? 'Review: ${b.quantity} ${b.artifactLabel} • $localCur $localPrice • ${_method.toUpperCase()}. Confirm only if correct.'
                  : 'Step 1 of 2: review details before payment is initiated.'),
            ),
            if (_message != null) ...[const SizedBox(height: 8), Text(_message!, style: const TextStyle(fontSize: 12))],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _loading ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        if (_txRef != null)
          BuddyButton(label: _loading ? '...' : 'Confirm payment', onPressed: _loading ? null : _confirm)
        else
          BuddyButton(
            label: _loading ? '...' : (_reviewed ? 'Confirm & pay' : 'Review deposit'),
            onPressed: _loading ? null : () {
              if (!_reviewed) { setState(() => _reviewed = true); return; }
              _submit();
            },
          ),
      ],
    );
  }
}

class _SendSourceToggle extends StatelessWidget {
  const _SendSourceToggle({required this.source, required this.onChanged});
  final String source;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget segment(String value, String label, IconData icon) {
      final active = source == value;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onChanged(value),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: active ? BuddyColors.green : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: active ? BuddyColors.black : Theme.of(context).colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: active ? BuddyColors.black : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          segment('wallet', 'From wallet', Icons.account_balance_wallet),
          segment('artifact', 'From artifacts', Icons.shopping_bag),
        ],
      ),
    );
  }
}

class _SendTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_SendTab> createState() => _SendTabState();
}

class _SendTabState extends ConsumerState<_SendTab> {
  String _source = 'wallet';
  final _usernameCtrl = TextEditingController();
  final _artifactTypeCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _msgCtrl = TextEditingController();
  bool _isSending = false;
  bool _isSearching = false;
  List<Map<String, dynamic>> _searchResults = [];
  String? _selectedUsername;
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _usernameCtrl.dispose();
    _artifactTypeCtrl.dispose();
    _qtyCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    setState(() {
      _selectedUsername = null;
      _searchResults = [];
    });
    _searchDebounce?.cancel();
    final query = value.trim().replaceAll('@', '');
    if (query.length < 2) {
      setState(() => _searchResults = []);
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => _isSearching = true);
      try {
        final repo = ref.read(_walletProfileRepoProvider);
        final result = await repo.searchProfiles(query, null, 1);
        final data =
            result['data'] as List? ?? result['results'] as List? ?? [];
        if (mounted) {
          setState(() => _searchResults = data.cast<Map<String, dynamic>>());
        }
      } catch (_) {
        if (mounted) setState(() => _searchResults = []);
      } finally {
        if (mounted) setState(() => _isSearching = false);
      }
    });
  }

  void _selectRecipient(Map<String, dynamic> p) {
    setState(() {
      _selectedUsername = (p['username'] as String?) ?? '';
      _usernameCtrl.text = p['username'] as String? ?? '';
      _searchResults = [];
    });
  }

  Future<void> _send(bool isGift) async {
    final username = (_selectedUsername ?? _usernameCtrl.text.trim())
        .replaceAll('@', '');
    final type = _artifactTypeCtrl.text.trim();
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 1;
    if (username.isEmpty || type.isEmpty) return;
    setState(() => _isSending = true);
    try {
      final repo = ref.read(walletRepositoryProvider);
      final data = {
        'username': username,
        'artifact_type': type,
        'quantity': qty,
        if (_msgCtrl.text.trim().isNotEmpty) 'message': _msgCtrl.text.trim(),
      };
      if (isGift) {
        await repo.gift(data);
      } else {
        await repo.tip(data);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isGift ? 'Gift sent!' : 'Tip sent!')),
        );
        _usernameCtrl.clear();
        _artifactTypeCtrl.clear();
        _qtyCtrl.text = '1';
        _msgCtrl.clear();
        setState(() {
          _selectedUsername = null;
          _searchResults = [];
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sourceToggle = _SendSourceToggle(
      source: _source,
      onChanged: (s) => setState(() => _source = s),
    );

    if (_source == 'wallet') {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            sourceToggle,
            const SizedBox(height: 16),
            const CashSendCard(),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sourceToggle,
          const SizedBox(height: 16),
          const Text(
            'Send Artifacts',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Text(
            _selectedUsername != null
                ? 'To: @$_selectedUsername'
                : 'Search for a recipient or type a @username',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          BuddyInput(
            label: 'Recipient',
            controller: _usernameCtrl,
            hint: '@username',
            suffixIcon: _isSearching ? Icons.sync : Icons.search,
            onChanged: _onUsernameChanged,
          ),
          if (_searchResults.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).colorScheme.surfaceContainerHighest),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _searchResults.length.clamp(0, 5),
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: Theme.of(context).colorScheme.surfaceContainerHighest),
                itemBuilder: (_, i) {
                  final p = _searchResults[i];
                  final name = p['display_name'] ?? p['username'] ?? '';
                  final username = p['username'] as String? ?? '';
                  return ListTile(
                    dense: true,
                    leading: Avatar(
                      src: p['avatar_url'] as String?,
                      alt: name,
                      size: AvatarSize.sm,
                    ),
                    title: Text(
                      name,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      '@$username',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => _selectRecipient(p),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Artifact Type',
            controller: _artifactTypeCtrl,
            hint: 'e.g. dumbbell, burpee, sprint',
          ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Quantity',
            controller: _qtyCtrl,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          BuddyInput(label: 'Message (optional)', controller: _msgCtrl),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: BuddyButton(
                  label: 'Send Tip',
                  variant: BuddyButtonVariant.secondary,
                  isLoading: _isSending,
                  onPressed: () => _send(false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BuddyButton(
                  label: 'Send Gift',
                  isLoading: _isSending,
                  onPressed: () => _send(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryTab extends ConsumerStatefulWidget {
  const _HistoryTab();

  @override
  ConsumerState<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends ConsumerState<_HistoryTab> {
  static const _typeFilters = <(String, String)>[
    ('', 'All'),
    ('purchase', 'Purchases'),
    ('tip_sent', 'Tips Sent'),
    ('tip_received', 'Tips'),
    ('live_fee', 'Live'),
    ('gym_subscription', 'Gym'),
    ('session_fee', 'Sessions'),
    ('marketplace', 'Marketplace'),
    ('creator_transfer', 'Creator'),
    ('withdrawal', 'Withdrawals'),
    ('gift_sent', 'Gifts'),
    ('platform_cut', 'Fees'),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(transactionHistoryProvider.notifier).load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(transactionHistoryProvider);
    if (state.isLoading && state.transactions.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            scrollDirection: Axis.horizontal,
            itemCount: _typeFilters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final (value, label) = _typeFilters[i];
              final selected = state.typeFilter == value;
              return ChoiceChip(
                label: Text(label, style: const TextStyle(fontSize: 12)),
                selected: selected,
                onSelected: (_) {
                  if (state.typeFilter == value) return;
                  ref
                      .read(transactionHistoryProvider.notifier)
                      .load(type: value.isEmpty ? null : value);
                },
                selectedColor: BuddyColors.green.withValues(alpha: 0.25),
                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                side: BorderSide(
                  color: selected ? BuddyColors.green : Colors.transparent,
                  width: 1,
                ),
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected
                      ? BuddyColors.green
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              );
            },
          ),
        ),
        Expanded(
          child: state.transactions.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No transactions yet',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: state.transactions.length,
                  itemBuilder: (_, i) {
                    final tx = state.transactions[i];
                    final isCredit = tx.direction == 'credit';
                    return Card(
                      color: Theme.of(context).colorScheme.surface,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        leading: _artifactIcon(context, tx.artifactType),
                        title: Text(
                          (tx.description?.isNotEmpty ?? false)
                              ? tx.description!
                              : tx.transactionType.replaceAll('_', ' '),
                        ),
                        subtitle: Text(
                          tx.artifactType,
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${isCredit ? '+' : '-'}${tx.quantity} ${tx.artifactType}',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: isCredit
                                    ? BuddyColors.green
                                    : BuddyColors.red,
                              ),
                            ),
                            if (tx.fiatAmount != null)
                              Text(
                                '${tx.fiatCurrency} ${tx.fiatAmount}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

String _savedProviderLabel(String provider) {
  switch (provider) {
    case 'mpesa':
      return 'M-Pesa';
    case 'paypal':
      return 'PayPal';
    case 'bank':
      return 'Bank';
    default:
      return provider;
  }
}

class _WithdrawTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_WithdrawTab> createState() => _WithdrawTabState();
}

class _WithdrawTabState extends ConsumerState<_WithdrawTab> {
  final _artifactTypeCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _phoneCtrl = TextEditingController();
  final _bankAccountCtrl = TextEditingController();
  final _paypalCtrl = TextEditingController();
  String _source = 'regular';
  String _method = 'mpesa';
  String _bankCode = '';
  bool _isWithdrawing = false;

  final _moneyApi = WalletMoneyApi();
  List<Map<String, dynamic>> _savedMethods = [];
  String _savedMethodId = '';
  bool _saveDetails = false;

  @override
  void initState() {
    super.initState();
    _moneyApi.listMethods().then((methods) {
      if (mounted) setState(() => _savedMethods = methods);
    }).catchError((_) {});
  }

  void _selectSavedMethod(String id) {
    setState(() {
      _savedMethodId = id;
      if (id.isEmpty) return;
      Map<String, dynamic>? match;
      for (final m in _savedMethods) {
        if (m['id']?.toString() == id) {
          match = m;
          break;
        }
      }
      final p = match?['provider']?.toString();
      if (p == 'mpesa') _method = 'mpesa';
      if (p == 'paypal') _method = 'paypal';
      if (p == 'bank') _method = 'bank_transfer';
    });
  }

  @override
  void dispose() {
    _artifactTypeCtrl.dispose();
    _qtyCtrl.dispose();
    _phoneCtrl.dispose();
    _bankAccountCtrl.dispose();
    _paypalCtrl.dispose();
    super.dispose();
  }

  Future<void> _withdraw() async {
    final type = _artifactTypeCtrl.text.trim();
    final qty = int.tryParse(_qtyCtrl.text.trim());
    if (type.isEmpty || qty == null || qty <= 0) return;
    if (_savedMethodId.isEmpty) {
      if (_method == 'mpesa' && _phoneCtrl.text.trim().isEmpty) return;
      if (_method == 'paypal' && _paypalCtrl.text.trim().isEmpty) return;
      if (_method == 'bank_transfer' &&
          (_bankCode.isEmpty || _bankAccountCtrl.text.trim().isEmpty)) {
        return;
      }
    }

    final destination = _savedMethodId.isNotEmpty
        ? 'your saved ${_method == 'bank_transfer' ? 'bank' : _method} account'
        : _method == 'mpesa'
            ? _phoneCtrl.text.trim()
            : _method == 'paypal'
                ? _paypalCtrl.text.trim()
                : '$_bankCode / ${_bankAccountCtrl.text.trim()}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Review withdrawal'),
        content: Text('Withdraw $qty $type from $_source wallet via ${_method.toUpperCase()} to $destination?\n\nFunds are reserved after confirmation and released after settlement/failure handling.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm withdrawal')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isWithdrawing = true);
    try {
      final repo = ref.read(walletRepositoryProvider);
      final raw = await repo.withdraw({
        'artifact_type': type,
        'quantity': qty,
        'phone_number': _phoneCtrl.text.trim(),
        'paypal_email': _paypalCtrl.text.trim(),
        'source': _source,
        'method': _method,
        'provider': 'auto',
        'bank_code': _bankCode,
        'bank_account': _bankAccountCtrl.text.trim(),
        'confirmed': true,
        if (_savedMethodId.isNotEmpty) 'saved_payment_method_id': _savedMethodId,
        if (_savedMethodId.isEmpty && _saveDetails) 'save_method': true,
        'idempotency_key': 'wd-${DateTime.now().millisecondsSinceEpoch}',
      });
      if (mounted) {
        final serverMessage = (raw is Map ? (raw['message'] ?? '').toString() : '').trim();
        final msg = (raw is Map && (raw['data'] is Map) && (raw['data']['status'] == 'pending'))
            ? (serverMessage.isNotEmpty
                ? serverMessage
                : 'Withdrawal submitted. Funds reserved; settlement pending confirmation.')
            : 'Withdrawal request submitted!';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        _artifactTypeCtrl.clear();
        _qtyCtrl.text = '1';
        _phoneCtrl.clear();
        _bankAccountCtrl.clear();
        _paypalCtrl.clear();
        ref.read(balanceProvider.notifier).loadBalance();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, fallback: 'Withdrawal failed.'))));
      }
    } finally {
      if (mounted) setState(() => _isWithdrawing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(balanceProvider);
    final balances = _source == 'creator'
        ? (balance.value?.creatorBalance ?? const [])
        : (balance.value?.regularBalance ?? const []);
    final available = balances
        .where((b) => b.artifactType == _artifactTypeCtrl.text.trim())
        .fold<int>(0, (sum, b) => sum + b.quantity);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Withdraw Artifacts',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Text(
            'Withdraw from',
            style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _sourceChip('regular', 'Regular Wallet')),
              const SizedBox(width: 8),
              Expanded(child: _sourceChip('creator', 'Creator Wallet')),
            ],
          ),
          if (available > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Available: $available ${_artifactTypeCtrl.text.trim()}',
              style: TextStyle(fontSize: 12, color: buddyGreenText(context)),
            ),
          ],
          const SizedBox(height: 16),
          BuddyInput(
            label: 'Artifact Type',
            controller: _artifactTypeCtrl,
            hint: 'e.g. dumbbell, burpee, sprint',
          ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Quantity',
            controller: _qtyCtrl,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          Text(
            'Payout method',
            style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _methodChip('mpesa', 'M-Pesa')),
              const SizedBox(width: 8),
              Expanded(child: _methodChip('bank_transfer', 'Bank')),
              const SizedBox(width: 8),
              Expanded(child: _methodChip('paypal', 'PayPal')),
            ],
          ),
          const SizedBox(height: 12),
          if (_savedMethods.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              initialValue: _savedMethodId.isEmpty ? null : _savedMethodId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Use saved account'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Enter new payout details')),
                ..._savedMethods.map((m) => DropdownMenuItem(
                      value: m['id']?.toString(),
                      child: Text(
                        '${_savedProviderLabel(m['provider']?.toString() ?? '')}${(m['display_hint'] ?? '').toString().isNotEmpty ? ' · ${m['display_hint']}' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    )),
              ],
              onChanged: (v) => _selectSavedMethod(v ?? ''),
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const PayoutMethodsScreen()),
              );
              final methods = await _moneyApi.listMethods();
              if (mounted) setState(() => _savedMethods = methods);
            },
            icon: const Icon(Icons.account_balance_wallet_outlined, size: 16),
            label: const Text('Manage payout methods & automations'),
          ),
          const SizedBox(height: 16),
          if (_savedMethodId.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BuddyColors.green.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BuddyColors.green.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_user_outlined, size: 16, color: BuddyColors.green),
                  SizedBox(width: 8),
                  Expanded(child: Text('Destination loaded from your securely saved account.', style: TextStyle(fontSize: 12))),
                ],
              ),
            )
          else if (_method == 'mpesa') ...[
            BuddyInput(
              label: 'M-Pesa phone number',
              controller: _phoneCtrl,
              hint: '+254...',
            ),
          ] else if (_method == 'paypal') ...[
            BuddyInput(
              label: 'PayPal email',
              controller: _paypalCtrl,
              hint: 'you@example.com',
            ),
          ] else ...[
            FutureBuilder<dynamic>(
              future: ref.read(walletRepositoryProvider).getBanks(),
              builder: (context, snapshot) {
                final banks =
                    ((snapshot.data?['data'] ?? snapshot.data?['banks'])
                        as List?) ??
                    const [];
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bank',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _bankCode.isEmpty ? null : _bankCode,
                      dropdownColor: Theme.of(context).colorScheme.surface,
                      isExpanded: true,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        hintText: 'Select bank',
                      ),
                      items: banks.map<DropdownMenuItem<String>>((b) {
                        final m = b as Map<String, dynamic>;
                        return DropdownMenuItem(
                          value: m['code'] as String,
                          child: Text(
                            '${m['name']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) => setState(() => _bankCode = v ?? ''),
                    ),
                    const SizedBox(height: 12),
                    BuddyInput(
                      label: 'Account number',
                      controller: _bankAccountCtrl,
                      keyboardType: TextInputType.number,
                    ),
                  ],
                );
              },
            ),
          ],
          if (_savedMethodId.isEmpty) ...[
            const SizedBox(height: 4),
            CheckboxListTile(
              value: _saveDetails,
              onChanged: (v) => setState(() => _saveDetails = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Save these payout details securely for next time', style: TextStyle(fontSize: 12)),
            ),
          ],
          const SizedBox(height: 12),
          BuddyButton(
            label: 'Withdraw',
            fullWidth: true,
            isLoading: _isWithdrawing,
            onPressed: _withdraw,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PayoutMethodsScreen()),
            ),
            icon: const Icon(Icons.repeat, size: 16),
            label: const Text('Automatic withdrawals'),
          ),
          const SizedBox(height: 12),
          Text(
            'Note: Withdrawals are processed via our payout partners. Creator wallet funds require clearance before withdrawal.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _sourceChip(String value, String label) {
    final active = _source == value;
    return InkWell(
      onTap: () => setState(() => _source = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active
              ? BuddyColors.green.withValues(alpha: 0.15)
              : Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: active ? BuddyColors.green : Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: active ? BuddyColors.green : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _methodChip(String value, String label) {
    final active = _method == value;
    const accent = BuddyColors.green;
    return InkWell(
      onTap: () => setState(() => _method = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.15) : Theme.of(context).colorScheme.surface,
          border: Border.all(color: active ? accent : Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: active ? accent : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

Widget _artifactIcon(BuildContext context, String type) {
  IconData icon;
  Color color;
  switch (type) {
    case 'dumbbell':
      icon = LucideIcons.dumbbell;
      color = BuddyColors.green;
    case 'barbell':
      icon = Icons.emoji_events;
      color = Colors.amber;
    case 'burpee':
      icon = Icons.local_fire_department;
      color = BuddyColors.red;
    case 'squat':
      icon = Icons.accessibility;
      color = Colors.blue;
    case 'sprint':
      icon = Icons.directions_run;
      color = Colors.purple;
    case 'pr':
      icon = Icons.diamond;
      color = Colors.cyan;
    case 'champion':
      icon = Icons.star;
      color = Colors.amber;
    case 'event':
      icon = Icons.event;
      color = Colors.teal;
    case 'meal_plan':
      icon = Icons.restaurant;
      color = Colors.orange;
    case 'training_programme':
      icon = LucideIcons.dumbbell;
      color = Colors.indigo;
    case 'product':
      icon = Icons.shopping_bag;
      color = Colors.pink;
    default:
      icon = Icons.receipt_long;
      color = Theme.of(context).colorScheme.onSurfaceVariant;
  }
  return Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, color: color, size: 22),
  );
}

class _TransferDialog extends ConsumerStatefulWidget {
  final BalanceItem item;
  const _TransferDialog({required this.item});

  @override
  ConsumerState<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends ConsumerState<_TransferDialog> {
  late final TextEditingController _qtyCtrl;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final qty = int.tryParse(_qtyCtrl.text) ?? 0;
    if (qty <= 0 || qty > widget.item.quantity) {
      setState(() => _error = 'Enter 1-${widget.item.quantity}.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final repo = ref.read(walletRepositoryProvider);
      await repo.transferFromCreator({
        'artifact_type': widget.item.artifactType,
        'quantity': qty,
      });
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      title: Row(
        children: [
          Icon(Icons.swap_horiz, color: Colors.amber.shade700),
          const SizedBox(width: 8),
          const Text('Transfer to Wallet'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Move ${widget.item.label} from your creator wallet to your regular wallet so you can withdraw them.',
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Quantity (available: ${widget.item.quantity})',
            keyboardType: TextInputType.number,
            controller: _qtyCtrl,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: BuddyColors.red, fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        BuddyButton(
          label: _submitting ? 'Transferring...' : 'Transfer',
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }
}

class _CreatorNameEditDialog extends ConsumerStatefulWidget {
  final String current;
  const _CreatorNameEditDialog({required this.current});

  @override
  ConsumerState<_CreatorNameEditDialog> createState() =>
      _CreatorNameEditDialogState();
}

class _CreatorNameEditDialogState
    extends ConsumerState<_CreatorNameEditDialog> {
  late final TextEditingController _nameCtrl;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.current);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final trimmed = _nameCtrl.text.trim();
    if (trimmed.isNotEmpty && (trimmed.length < 3 || trimmed.length > 50)) {
      setState(() => _error = 'Display name must be 3-50 characters.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final repo = ref.read(walletRepositoryProvider);
      await repo.updateCreatorProfile({'creator_display_name': trimmed});
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      title: const Text('Creator Display Name'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Shown to buyers alongside your marketplace services. Leave empty to clear.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          BuddyInput(
            label: 'Display name',
            hint: 'e.g. Coach Imani',
            controller: _nameCtrl,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: BuddyColors.red, fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        BuddyButton(
          label: _submitting ? 'Saving...' : 'Save',
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }
}
