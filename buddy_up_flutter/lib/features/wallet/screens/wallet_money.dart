import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/wallet_provider.dart';

/// Live cash-wallet balance; invalidated after top-up / send / withdrawal.
final cashBalanceProvider = FutureProvider.autoDispose<double>(
  (ref) => WalletMoneyApi().cashBalance(),
);

/// Compact "Cash $x.xx" label for the wallet header.
class CashBalancePill extends ConsumerWidget {
  const CashBalancePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(cashBalanceProvider).asData?.value;
    if (value == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: BuddyColors.electric.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.account_balance_wallet, size: 14, color: BuddyColors.electric),
          const SizedBox(width: 6),
          Text(
            'Cash \$${value.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: BuddyColors.electric),
          ),
        ],
      ),
    );
  }
}

/// Thin raw-Dio client for the cash-wallet / saved-method / automation
/// endpoints. The rest of the wallet uses Retrofit; these newer endpoints
/// return dynamic envelopes, so a small client avoids a build_runner cycle.
class WalletMoneyApi {
  WalletMoneyApi([Dio? dio]) : _dio = dio ?? ApiClient().dio;

  final Dio _dio;

  Map<String, dynamic> _map(Response<dynamic> r) {
    final body = r.data;
    if (body is Map && body['data'] is Map) {
      return Map<String, dynamic>.from(body['data'] as Map);
    }
    if (body is Map) return Map<String, dynamic>.from(body);
    return <String, dynamic>{};
  }

  List<dynamic> _list(Response<dynamic> r) {
    final body = r.data;
    if (body is Map && body['data'] is List) return body['data'] as List;
    if (body is List) return body;
    return const [];
  }

  Future<double> cashBalance() async {
    final r = await _dio.get<dynamic>('/wallet/balance/');
    final v = _map(r)['cash_balance'];
    return v is num ? v.toDouble() : 0;
  }

  Future<Map<String, dynamic>> createTopUp({
    required double amount,
    required String method,
    String? phone,
  }) async {
    final r = await _dio.post<dynamic>('/wallet/topups/', data: {
      'amount': amount,
      'payment_method': method,
      if (phone != null && phone.trim().isNotEmpty) 'mpesa_phone': phone.trim(),
    });
    return _map(r);
  }

  Future<Map<String, dynamic>> confirmTopUp(String txRef) async {
    final r = await _dio.post<dynamic>(
      '/wallet/topups/confirm/',
      data: {'tx_ref': txRef},
    );
    return _map(r);
  }

  Future<Map<String, dynamic>> sendCash({
    required String username,
    required double amount,
    String? note,
    String? idempotencyKey,
  }) async {
    final r = await _dio.post<dynamic>(
      '/wallet/send-cash/',
      data: {
        'username': username,
        'amount': amount,
        if (note != null && note.trim().isNotEmpty) 'message': note.trim(),
      },
      options: idempotencyKey == null
          ? null
          : Options(headers: {'Idempotency-Key': idempotencyKey}),
    );
    return _map(r);
  }

  Future<List<Map<String, dynamic>>> listMethods() async {
    final r = await _dio.get<dynamic>('/wallet/saved-payment-methods/');
    return _list(r).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> saveMethod(String provider, Map<String, String> payload) async {
    await _dio.post<dynamic>('/wallet/saved-payment-methods/', data: {
      'provider': provider,
      'payload': payload,
    });
  }

  Future<void> deleteMethod(String id) async {
    await _dio.delete<dynamic>('/wallet/saved-payment-methods/$id/');
  }

  Future<List<Map<String, dynamic>>> listAutomations() async {
    final r = await _dio.get<dynamic>('/wallet/withdrawal-automations/');
    return _list(r).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> createAutomation(Map<String, dynamic> data) async {
    await _dio.post<dynamic>('/wallet/withdrawal-automations/', data: data);
  }

  Future<void> updateAutomation(String id, {required bool active}) async {
    await _dio.patch<dynamic>(
      '/wallet/withdrawal-automations/$id/',
      data: {'is_active': active},
    );
  }

  Future<void> deleteAutomation(String id) async {
    await _dio.delete<dynamic>('/wallet/withdrawal-automations/$id/');
  }

  Future<Map<String, dynamic>> runAutomation(String id) async {
    final r = await _dio.post<dynamic>('/wallet/withdrawal-automations/$id/run/');
    return _map(r);
  }
}

/* ─────────────────────────── Top-up sheet ─────────────────────────── */

Future<void> showTopUpSheet(BuildContext context, {VoidCallback? onChanged}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
      ),
      child: _TopUpSheet(onChanged: onChanged),
    ),
  );
}

class _TopUpSheet extends StatefulWidget {
  const _TopUpSheet({this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<_TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<_TopUpSheet> {
  final _amount = TextEditingController(text: '20');
  final _phone = TextEditingController();
  final _api = WalletMoneyApi();
  String _method = 'card';
  bool _busy = false;
  bool _confirming = false;
  String? _error;
  String? _txRef;

  @override
  void dispose() {
    _amount.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount < 1) {
      setState(() => _error = 'Enter an amount of at least \$1.');
      return;
    }
    if (_method == 'mpesa' && _phone.text.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(() => _error = 'Enter a valid M-Pesa phone number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await _api.createTopUp(
        amount: amount,
        method: _method,
        phone: _method == 'mpesa' ? _phone.text : null,
      );
      final url = data['checkout_url']?.toString();
      if (url != null && url.isNotEmpty) {
        final uri = Uri.tryParse(url);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }
      if (!mounted) return;
      setState(() => _txRef = data['tx_ref']?.toString());
    } catch (e) {
      if (mounted) {
        setState(() => _error = apiErrorMessage(e, fallback: 'Could not start the top-up.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final ref = _txRef;
    if (ref == null) return;
    setState(() {
      _confirming = true;
      _error = null;
    });
    try {
      final data = await _api.confirmTopUp(ref);
      if (data['payment_state'] == 'completed') {
        widget.onChanged?.call();
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Wallet topped up.')),
          );
        }
      } else {
        setState(() => _error = 'Payment is still pending. Complete the checkout, then try again.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = apiErrorMessage(e, fallback: 'Confirmation failed. Try again shortly.'));
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_txRef != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.account_balance_wallet, size: 44, color: BuddyColors.green),
          const SizedBox(height: 12),
          const Text('Complete your top-up', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            _method == 'mpesa'
                ? 'Approve the M-Pesa prompt, then confirm below.'
                : 'Complete the secure checkout, then confirm below.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text('Ref: $_txRef', style: const TextStyle(fontSize: 11, color: BuddyColors.textSecondary)),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: BuddyColors.red, fontSize: 12)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _confirming ? null : _confirm,
              child: Text(_confirming ? 'Checking…' : "I've paid — update wallet"),
            ),
          ),
          TextButton(onPressed: () => setState(() => _txRef = null), child: const Text('Cancel')),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Deposit to wallet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(
          'Add money to your cash balance — no artifacts are bought.',
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Amount (USD)', prefixText: '\$ '),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final m in const [('card', 'Card'), ('mpesa', 'M-Pesa')])
              ChoiceChip(
                label: Text(m.$2),
                selected: _method == m.$1,
                onSelected: (_) => setState(() => _method = m.$1),
              ),
          ],
        ),
        if (_method == 'mpesa') ...[
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'M-Pesa phone', hintText: '+254 712 345 678'),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.shield_outlined, size: 14, color: BuddyColors.green),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Secure checkout; your details are never stored by BuddyUp Fit.',
                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: BuddyColors.red, fontSize: 12)),
        ],
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _start,
            child: Text(_busy ? 'Starting…' : 'Continue to payment'),
          ),
        ),
      ],
    );
  }
}

/* ─────────────────────────── Cash send card ─────────────────────────── */

class CashSendCard extends ConsumerStatefulWidget {
  const CashSendCard({super.key});

  @override
  ConsumerState<CashSendCard> createState() => _CashSendCardState();
}

class _CashSendCardState extends ConsumerState<CashSendCard> {
  final _username = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _api = WalletMoneyApi();
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _username.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final username = _username.text.trim().replaceAll('@', '');
    final amount = double.tryParse(_amount.text.trim());
    if (username.isEmpty) {
      setState(() => _error = 'Enter a recipient @username.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      final idem = 'cash-${DateTime.now().millisecondsSinceEpoch}';
      final data = await _api.sendCash(
        username: username,
        amount: amount,
        note: _note.text,
        idempotencyKey: idem,
      );
      if (!mounted) return;
      setState(() => _success = 'Sent \$${(data['amount'] as num?)?.toStringAsFixed(2) ?? amount.toStringAsFixed(2)} to @${data['recipient'] ?? username}.');
      _username.clear();
      _amount.clear();
      _note.clear();
      ref.read(balanceProvider.notifier).loadBalance();
      ref.invalidate(cashBalanceProvider);
    } catch (e) {
      if (mounted) {
        setState(() => _error = apiErrorMessage(e, fallback: 'Could not send cash.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_success != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Text('💸', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 8),
              const Text('Cash sent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(_success!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => setState(() => _success = null), child: const Text('Send more')),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: const Border(left: BorderSide(color: BuddyColors.electric, width: 3)),
            color: Theme.of(context).colorScheme.surface,
          ),
          child: const Row(
            children: [
              Icon(Icons.send, size: 18, color: BuddyColors.electric),
              SizedBox(width: 8),
              Expanded(child: Text('Send from wallet', style: TextStyle(fontWeight: FontWeight.w600))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _username,
          decoration: const InputDecoration(labelText: 'To (@username)', prefixText: '@'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Amount (USD)', prefixText: '\$ '),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLines: 2,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
        if (_error != null) ...[
          Text(_error!, style: const TextStyle(color: BuddyColors.red, fontSize: 12)),
          const SizedBox(height: 8),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _busy ? null : _send,
            icon: const Icon(Icons.send, size: 16),
            label: Text(_busy ? 'Sending…' : 'Send cash'),
          ),
        ),
      ],
    );
  }
}

/* ───────────── Payout methods + automations management ───────────── */

class PayoutMethodsScreen extends StatefulWidget {
  const PayoutMethodsScreen({super.key});

  @override
  State<PayoutMethodsScreen> createState() => _PayoutMethodsScreenState();
}

class _PayoutMethodsScreenState extends State<PayoutMethodsScreen> {
  final _api = WalletMoneyApi();
  List<Map<String, dynamic>> _methods = [];
  List<Map<String, dynamic>> _autos = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([_api.listMethods(), _api.listAutomations()]);
      if (!mounted) return;
      setState(() {
        _methods = results[0];
        _autos = results[1];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e, fallback: 'Could not load payout methods.');
        _loading = false;
      });
    }
  }

  Future<void> _addMethod() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: const _AddMethodSheet(),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _addAutomation() async {
    if (_methods.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connect a payout method first.')),
      );
      return;
    }
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _AddAutomationSheet(methods: _methods),
      ),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payout methods & automations')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'For creators, shops, businesses and gyms. Connect M-Pesa, PayPal or a Kenyan bank, then withdraw manually or automate on a schedule or balance.',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: BuddyColors.red, fontSize: 12)),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(child: Text('Saved methods', style: TextStyle(fontWeight: FontWeight.bold))),
                      TextButton.icon(onPressed: _addMethod, icon: const Icon(Icons.add, size: 16), label: const Text('Add')),
                    ],
                  ),
                  if (_methods.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('No saved payout methods yet.', style: TextStyle(fontSize: 12)),
                    ),
                  ..._methods.map(_methodTile),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(child: Text('Automations', style: TextStyle(fontWeight: FontWeight.bold))),
                      TextButton.icon(onPressed: _addAutomation, icon: const Icon(Icons.bolt, size: 16), label: const Text('New rule')),
                    ],
                  ),
                  if (_autos.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('No automatic withdrawal rules.', style: TextStyle(fontSize: 12)),
                    ),
                  ..._autos.map(_automationCard),
                ],
              ),
            ),
    );
  }

  Widget _methodTile(Map<String, dynamic> m) {
    final provider = (m['provider'] ?? '').toString();
    final hint = (m['display_hint'] ?? 'Saved securely').toString();
    IconData icon;
    Color color;
    if (provider == 'mpesa') {
      icon = Icons.smartphone;
      color = BuddyColors.green;
    } else if (provider == 'paypal') {
      icon = Icons.account_balance_wallet;
      color = BuddyColors.electric;
    } else {
      icon = Icons.account_balance;
      color = BuddyColors.gold;
    }
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(_providerLabel(provider)),
        subtitle: Text(hint),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: BuddyColors.red),
          onPressed: () async {
            try {
              await _api.deleteMethod(m['id'].toString());
              await _load();
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(apiErrorMessage(e, fallback: 'Could not remove.'))),
                );
              }
            }
          },
        ),
      ),
    );
  }

  Widget _automationCard(Map<String, dynamic> a) {
    final active = a['is_active'] == true;
    final trigger = (a['trigger'] ?? 'interval').toString();
    final title = trigger == 'interval'
        ? 'Every ${a['interval_days']} day(s)'
        : 'When wallet reaches \$${a['minimum_allowed']}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(trigger == 'interval' ? Icons.repeat : Icons.speed, size: 16, color: BuddyColors.electric),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: (active ? BuddyColors.green : BuddyColors.textSecondary).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(active ? 'Active' : 'Paused',
                      style: TextStyle(fontSize: 10, color: active ? BuddyColors.green : BuddyColors.textSecondary)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${a['quantity']} ${a['artifact_type']} from ${a['source']} → ${_providerLabel((a['provider'] ?? '').toString())}',
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            if ((a['last_run_message'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(a['last_run_message'].toString(),
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: BuddyColors.textSecondary)),
              ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _api.runAutomation(a['id'].toString());
                      await _load();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(apiErrorMessage(e, fallback: 'Run failed.'))),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: const Text('Run now'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _api.updateAutomation(a['id'].toString(), active: !active);
                      await _load();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(apiErrorMessage(e, fallback: 'Update failed.'))),
                        );
                      }
                    }
                  },
                  icon: Icon(active ? Icons.pause : Icons.play_arrow, size: 16),
                  label: Text(active ? 'Pause' : 'Resume'),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: BuddyColors.red),
                  onPressed: () async {
                    try {
                      await _api.deleteAutomation(a['id'].toString());
                      await _load();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(apiErrorMessage(e, fallback: 'Delete failed.'))),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _providerLabel(String p) {
  switch (p) {
    case 'mpesa':
      return 'M-Pesa';
    case 'paypal':
      return 'PayPal';
    case 'bank':
      return 'Bank account';
    default:
      return p.isEmpty ? 'Method' : p;
  }
}

/* ─────────────────────── Add method bottom sheet ─────────────────────── */

class _AddMethodSheet extends StatefulWidget {
  const _AddMethodSheet();

  @override
  State<_AddMethodSheet> createState() => _AddMethodSheetState();
}

class _AddMethodSheetState extends State<_AddMethodSheet> {
  final _api = WalletMoneyApi();
  String _provider = 'mpesa';
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _account = TextEditingController();
  final _accountName = TextEditingController();
  String _bankCode = '';
  List<Map<String, dynamic>> _banks = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    try {
      final dio = ApiClient().dio;
      final r = await dio.get<dynamic>('/wallet/withdraw/banks/');
      final body = r.data;
      final list = (body is Map && body['data'] is List) ? body['data'] as List : const [];
      if (!mounted) return;
      setState(() => _banks = list.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {
      // Bank list is optional; the user can still save M-Pesa/PayPal.
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    _account.dispose();
    _accountName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    Map<String, String> payload;
    if (_provider == 'mpesa') {
      if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 9) {
        setState(() => _error = 'Enter a valid M-Pesa number.');
        return;
      }
      payload = {'phone': _phone.text.trim()};
    } else if (_provider == 'paypal') {
      if (!_email.text.contains('@')) {
        setState(() => _error = 'Enter a valid PayPal email.');
        return;
      }
      payload = {'email': _email.text.trim()};
    } else {
      if (_bankCode.isEmpty || _account.text.replaceAll(RegExp(r'\D'), '').length < 6 || _accountName.text.trim().isEmpty) {
        setState(() => _error = 'Select a bank and enter account number and name.');
        return;
      }
      payload = {
        'bank_code': _bankCode,
        'account_number': _account.text.trim(),
        'account_name': _accountName.text.trim(),
      };
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.saveMethod(_provider, payload);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = apiErrorMessage(e, fallback: 'Could not save method.');
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Connect payout account', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final p in const [('mpesa', 'M-Pesa'), ('bank', 'Bank'), ('paypal', 'PayPal')])
                ChoiceChip(
                  label: Text(p.$2),
                  selected: _provider == p.$1,
                  onSelected: (_) => setState(() => _provider = p.$1),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_provider == 'mpesa')
            TextField(controller: _phone, keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'M-Pesa phone', hintText: '+254 712 345 678')),
          if (_provider == 'paypal')
            TextField(controller: _email, keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'PayPal email')),
          if (_provider == 'bank') ...[
            DropdownButtonFormField<String>(
              initialValue: _bankCode.isEmpty ? null : _bankCode,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Bank'),
              items: _banks
                  .map((b) => DropdownMenuItem(value: b['code']?.toString(), child: Text(b['name']?.toString() ?? '')))
                  .toList(),
              onChanged: (v) => setState(() => _bankCode = v ?? ''),
            ),
            const SizedBox(height: 12),
            TextField(controller: _account, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Account number')),
            const SizedBox(height: 12),
            TextField(controller: _accountName,
                decoration: const InputDecoration(labelText: 'Account name')),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: BuddyColors.red, fontSize: 12)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save securely'),
            ),
          ),
        ],
      ),
    );
  }
}

/* ───────────────────── Add automation bottom sheet ───────────────────── */

class _AddAutomationSheet extends StatefulWidget {
  const _AddAutomationSheet({required this.methods});
  final List<Map<String, dynamic>> methods;

  @override
  State<_AddAutomationSheet> createState() => _AddAutomationSheetState();
}

class _AddAutomationSheetState extends State<_AddAutomationSheet> {
  final _api = WalletMoneyApi();
  late String _methodId = widget.methods.first['id'].toString();
  String _trigger = 'interval';
  String _source = 'creator';
  String _artifact = 'burpee';
  final _days = TextEditingController(text: '7');
  final _minimum = TextEditingController(text: '50');
  final _qty = TextEditingController(text: '5');
  bool _busy = false;
  String? _error;

  static const _artifacts = ['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'];

  @override
  void dispose() {
    _days.dispose();
    _minimum.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(() => _error = 'Enter a valid quantity.');
      return;
    }
    if (_trigger == 'minimum' && (double.tryParse(_minimum.text.trim()) ?? 0) <= 0) {
      setState(() => _error = 'Set a minimum balance greater than zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.createAutomation({
        'saved_payment_method_id': _methodId,
        'trigger': _trigger,
        'interval_days': int.tryParse(_days.text.trim()) ?? 7,
        if (_trigger == 'minimum') 'minimum_allowed': _minimum.text.trim(),
        'source': _source,
        'artifact_type': _artifact,
        'quantity': qty,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = apiErrorMessage(e, fallback: 'Could not create automation.');
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('New automatic withdrawal', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _methodId,
              decoration: const InputDecoration(labelText: 'Pay out to'),
              items: widget.methods
                  .map((m) => DropdownMenuItem(
                        value: m['id'].toString(),
                        child: Text(_providerLabel((m['provider'] ?? '').toString())),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _methodId = v ?? _methodId),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(label: const Text('Every N days'), selected: _trigger == 'interval',
                    onSelected: (_) => setState(() => _trigger = 'interval')),
                ChoiceChip(label: const Text('Balance threshold'), selected: _trigger == 'minimum',
                    onSelected: (_) => setState(() => _trigger = 'minimum')),
              ],
            ),
            const SizedBox(height: 12),
            if (_trigger == 'interval')
              TextField(controller: _days, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Every how many days?'))
            else
              TextField(controller: _minimum, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Fire when wallet value reaches (USD)')),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _source,
                    decoration: const InputDecoration(labelText: 'Wallet'),
                    items: const [
                      DropdownMenuItem(value: 'creator', child: Text('Creator / earnings')),
                      DropdownMenuItem(value: 'regular', child: Text('Regular')),
                    ],
                    onChanged: (v) => setState(() => _source = v ?? 'creator'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(controller: _qty, keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Quantity')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Artifact', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: _artifacts
                  .map((a) => ChoiceChip(
                        label: Text(a),
                        selected: _artifact == a,
                        onSelected: (_) => setState(() => _artifact = a),
                      ))
                  .toList(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: BuddyColors.red, fontSize: 12)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _create,
                child: Text(_busy ? 'Creating…' : 'Create rule'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
