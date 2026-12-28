import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/api/api_client.dart';

class GymCheckinSheet extends ConsumerStatefulWidget {
  final String gymSlug;
  final String gymName;
  final bool canManage; // staff/owner sees QR
  final bool isMember;
  const GymCheckinSheet({
    super.key,
    required this.gymSlug,
    required this.gymName,
    required this.canManage,
    required this.isMember,
  });

  @override
  ConsumerState<GymCheckinSheet> createState() => _GymCheckinSheetState();
}

class _GymCheckinSheetState extends ConsumerState<GymCheckinSheet> {
  Map<String, dynamic>? _qr;
  String? _error;
  bool _loading = true;
  bool _scanning = false;
  bool _submitting = false;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() { _loading = true; _error = null; });
    try {
      final dio = ApiClient().dio;
      if (widget.canManage) {
        final res = await dio.get('/gyms/${widget.gymSlug}/checkin-qr/');
        final data = (res.data is Map && res.data['data'] is Map) ? Map<String, dynamic>.from(res.data['data']) : null;
        if (mounted) setState(() { _qr = data; _loading = false; });
      } else {
        final res = await dio.get('/gyms/${widget.gymSlug}/check-in/');
        final data = (res.data is Map && res.data['data'] is Map) ? Map<String, dynamic>.from(res.data['data']) : null;
        if (mounted) setState(() { _qr = data; _loading = false; });
      }
    } catch (e) {
      if (mounted && !silent) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _submitToken(String token) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final dio = ApiClient().dio;
      final res = await dio.post('/gyms/${widget.gymSlug}/checkin-qr/', data: {'token': token});
      final msg = (res.data is Map ? res.data['message'] : null)?.toString() ?? 'Checked in.';
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } on DioException catch (e) {
      final data = e.response?.data;
      final msg = data is Map ? (data['message'] ?? data['detail'])?.toString() : null;
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg ?? 'Could not check in.')));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not check in.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _loading
            ? const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))
            : _error != null
                ? SizedBox(height: 160, child: Center(child: Text('Could not load check-in.', style: TextStyle(color: cs.onSurfaceVariant))))
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Gym check-in', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(widget.gymName, style: TextStyle(color: cs.onSurfaceVariant)),
                        const SizedBox(height: 16),
                        if (widget.canManage) _staffQr(cs) else _memberScan(cs),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _staffQr(ColorScheme cs) {
    final token = _qr?['token']?.toString() ?? '';
    final expiresAt = _qr?['expires_at']?.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text('Show this QR at the gym desk. It rotates every hour.', style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 16),
        if (token.isNotEmpty)
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              color: Colors.white,
              child: QrImageView(data: token, size: 220, backgroundColor: Colors.white),
            ),
          ),
        const SizedBox(height: 12),
        if (expiresAt != null)
          Text('Rotates at ${DateTime.tryParse(expiresAt)?.toLocal().toString().substring(11, 16) ?? ''} (local)', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        const SizedBox(height: 8),
        TextButton.icon(onPressed: () => _load(), icon: const Icon(Icons.refresh), label: const Text('Refresh QR')),
      ],
    );
  }

  Widget _memberScan(ColorScheme cs) {
    final canCheckIn = _qr?['can_check_in'] == true;
    final isMember = _qr?['is_member'] == true;
    final nextAt = _qr?['next_check_in_at']?.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isMember)
          Text('You need an active membership to check in here.', style: TextStyle(color: cs.onSurfaceVariant))
        else if (!canCheckIn)
          Text('You already checked in. ${nextAt != null ? "Next check-in: ${DateTime.tryParse(nextAt)?.toLocal().toString().substring(0, 16) ?? ''}" : ''}', style: TextStyle(color: cs.onSurfaceVariant))
        else ...[
          Text('Scan the gym’s QR code to check in.', style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          if (_scanning)
            SizedBox(
              height: 280,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: MobileScanner(
                  onDetect: (capture) {
                    final value = capture.barcodes.firstOrNull?.rawValue;
                    if (value != null && value.isNotEmpty && !_submitting) {
                      setState(() => _scanning = false);
                      _submitToken(value);
                    }
                  },
                ),
              ),
            )
          else
            FilledButton.icon(
              onPressed: () => setState(() => _scanning = true),
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(_submitting ? 'Checking in…' : 'Scan gym QR'),
            ),
          if (_scanning)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton(onPressed: () => setState(() => _scanning = false), child: const Text('Cancel scan')),
            ),
        ],
      ],
    );
  }
}
