import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import '../theme/app_theme.dart';
import 'offline_providers.dart';

/// Shows pending offline outbox items (countdowns/routines) and sync progress.
/// Renders nothing when there is nothing queued.
class OfflineSyncBanner extends ConsumerStatefulWidget {
  const OfflineSyncBanner({super.key});

  @override
  ConsumerState<OfflineSyncBanner> createState() => _OfflineSyncBannerState();
}

class _OfflineSyncBannerState extends ConsumerState<OfflineSyncBanner>
    with WidgetsBindingObserver {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        _syncNow();
      }
    });
    Future.microtask(() async {
      if (!mounted) return;
      final ownerId = ref.read(authProvider).user?.id;
      await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
      await _syncNow();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncNow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySub?.cancel();
    super.dispose();
  }

  Future<void> _syncNow() async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return;
    try {
      await ref.read(offlineSyncServiceProvider).flush(ownerId);
    } catch (_) {
      // Stays queued for the next attempt.
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(offlineSyncServiceProvider);
    return ValueListenableBuilder<int>(
      valueListenable: service.pendingCount,
      builder: (context, pending, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: service.syncing,
          builder: (context, syncing, _) {
            if (pending == 0 && !syncing) return const SizedBox.shrink();
            final label = syncing
                ? (pending <= 1
                      ? 'Syncing your offline changes…'
                      : 'Syncing $pending offline changes…')
                : (pending == 1
                      ? '1 change is saved on this device. It will sync when you reconnect.'
                      : '$pending changes are saved on this device. They will sync when you reconnect.');
            return Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: BuddyColors.gold.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: BuddyColors.gold.withValues(alpha: .3),
                ),
              ),
              child: Row(
                children: [
                  if (syncing)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    const Icon(Icons.cloud_off, size: 16, color: BuddyColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: BuddyColors.gold,
                      ),
                    ),
                  ),
                  if (!syncing)
                    TextButton(
                      onPressed: _syncNow,
                      child: const Text(
                        'Sync now',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
