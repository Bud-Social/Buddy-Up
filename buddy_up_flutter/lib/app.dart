import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/app_theme.dart';
import 'core/updates/update_prompt.dart';
import 'core/auth/auth_provider.dart';
import 'core/auth/biometric_provider.dart';
import 'core/offline/offline_providers.dart';
import 'features/analytics/providers/analytics_provider.dart';
import 'features/countdowns/providers/countdown_provider.dart';
import 'features/feed/providers/feed_provider.dart';
import 'features/routines/providers/routines_provider.dart';
import 'features/notifications/services/push_notification_service.dart';
import 'features/messaging/widgets/call_host.dart';
import 'features/messaging/providers/messaging_provider.dart';
import 'core/notifications/background_sync_service.dart';
import 'core/notifications/daily_sync_scheduler.dart';
import 'features/settings/widgets/alarm_ring_host.dart';
import 'router.dart';

// ── Theme notifier — the four palettes the web app offers ───────────────────────
class BuddyThemeNotifier extends Notifier<BuddyTheme> {
  static const _key = 'buddyup-theme';

  @override
  BuddyTheme build() => BuddyTheme.dark;

  /// Restore the web-equivalent persisted palette on cold start.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == null) return;
    state = BuddyTheme.values.firstWhere(
      (theme) => theme.name == saved,
      orElse: () => BuddyTheme.dark,
    );
  }

  Future<void> setTheme(BuddyTheme theme) async {
    state = theme;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, theme.name);
  }

  Future<void> toggle() =>
      setTheme(state == BuddyTheme.dark ? BuddyTheme.light : BuddyTheme.dark);
}

final themeModeProvider = NotifierProvider<BuddyThemeNotifier, BuddyTheme>(
  BuddyThemeNotifier.new,
);

class BuddyUpApp extends ConsumerStatefulWidget {
  const BuddyUpApp({super.key});

  @override
  ConsumerState<BuddyUpApp> createState() => _BuddyUpAppState();
}

class _BuddyUpAppState extends ConsumerState<BuddyUpApp>
    with WidgetsBindingObserver {
  Timer? _activitySyncTimer;
  Timer? _presencePollTimer;
  final BackgroundSyncService _backgroundSync = const BackgroundSyncService();
  final DailySyncScheduler _dailySyncScheduler = DailySyncScheduler();

  /// One GoRouter for the lifetime of the app. Recreating it whenever auth
  /// state changes wipes the Navigator stack — Android back then exits the
  /// app instead of returning to the previously visited page.
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = buildRouter(ref);
    ref.listenManual(authProvider, (_, _) => _router.refresh());
    Future.microtask(() => ref.read(themeModeProvider.notifier).load());
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      ref.read(pushNotificationServiceProvider).initialize();
    });
    // Trigger biometric state load (and lock if enabled) at startup.
    ref.read(biometricProvider.notifier);
    // Activities recorded offline replay as soon as a session exists, then on
    // a slow tick while the app is open and whenever it returns to the
    // foreground (the connection may only come back while backgrounded).
    Future.microtask(_syncPendingActivities);
    _activitySyncTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _syncPendingActivities(),
    );
    _startPresencePoll();
    _backgroundSync.startIfEnabled();
    unawaited(_dailySyncScheduler.scheduleNext6am());
    // Reconnect flushes immediately instead of waiting for the next tick.
    ref.listenManual(connectivityProvider, (_, next) {
      if (hasNetwork(next.value)) _syncPendingActivities();
    });
  }

  void _startPresencePoll() {
    _presencePollTimer?.cancel();
    _presencePollTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _pollMessagesAndNotifications(),
    );
  }

  void _stopPresencePoll() {
    _presencePollTimer?.cancel();
    _presencePollTimer = null;
  }

  Future<void> _pollMessagesAndNotifications() async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return;
    try {
      await ref.read(conversationsProvider.notifier).load();
    } catch (_) {}
    try {
      await _syncPendingActivities();
    } catch (_) {}
  }

  Future<void> _syncPendingActivities() async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return;
    try {
      final result = await ref
          .read(activityQueueServiceProvider)
          .flush(ownerId);
      if (!mounted) return;
      if (result.synced > 0) {
        ref.invalidate(pendingActivityIdsProvider);
        await ref.read(analyticsSummaryProvider.notifier).refresh();
      }
    } catch (_) {
      // Storage or transport trouble — the queue stays for the next attempt.
    }
    // Offline mutations for routines and countdowns share one outbox.
    try {
      final sync = ref.read(offlineSyncServiceProvider);
      final before = sync.syncedTotal.value;
      await sync.flush(ownerId);
      if (!mounted) return;
      if (sync.syncedTotal.value != before) {
        await ref.read(countdownsProvider.notifier).load();
        await ref.read(routinesProvider.notifier).load();
        ref.invalidate(feedProvider);
      }
    } catch (_) {
      // The ops stay queued for the next attempt.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final biometric = ref.read(biometricProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      biometric.onAppPaused();
      // Keep polling while the optional foreground sync service is active;
      // otherwise timers may be throttled by the OS.
      unawaited(_backgroundSync.isEnabled().then((enabled) {
        if (!enabled) _stopPresencePoll();
      }));
    } else if (state == AppLifecycleState.resumed) {
      biometric.onAppResumed();
      _syncPendingActivities();
      _startPresencePoll();
      _pollMessagesAndNotifications();
      _backgroundSync.startIfEnabled();
    }
  }

  @override
  void dispose() {
    _activitySyncTimer?.cancel();
    _stopPresencePoll();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider.select((s) => s.user?.id), (previous, next) {
      if (next != null && next != previous) {
        // Drop any cached messaging state from a previous account/session.
        ref.invalidate(conversationsProvider);
        ref.invalidate(messagesProvider);
        ref.invalidate(viewOnceOpenedSignalProvider);
        Future.microtask(_syncPendingActivities);
        Future.microtask(_backgroundSync.startIfEnabled);
      }
      if (next == null && previous != null) {
        ref.invalidate(conversationsProvider);
        ref.invalidate(messagesProvider);
        ref.invalidate(viewOnceOpenedSignalProvider);
        Future.microtask(_backgroundSync.stop);
      }
    });
    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeModeProvider);
    final biometric = ref.watch(biometricProvider);

    return CallHost(
      child: MaterialApp.router(
        title: 'BuddyUp Fit',
        debugShowCheckedModeBanner: false,
        theme: buildBuddyThemeFor(themeMode),
        darkTheme: buildBuddyTheme(),
        // The selected palette is supplied explicitly via `theme`; keeping the
        // platform mode light makes Material use it on every device.
        themeMode: ThemeMode.light,
        routerConfig: _router,
        builder: (context, child) {
          // Biometric app-lock overlay: blocks the UI until unlocked.
          final showLock =
              authState.user != null && biometric.enabled && biometric.locked;
          if (showLock && child != null) {
            return Stack(
              children: [
                Offstage(child: child),
                _BiometricLock(locked: biometric.locked),
              ],
            );
          }
          return Stack(
            children: [
              AlarmRingHost(child: child ?? const SizedBox.shrink()),
              // Best-effort in-app updater for the sideloaded Android APK.
              const UpdatePrompt(),
            ],
          );
        },
      ),
    );
  }
}

class _BiometricLock extends ConsumerWidget {
  final bool locked;
  const _BiometricLock({required this.locked});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: BuddyColors.black,
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 56,
                color: BuddyColors.green,
              ),
              const SizedBox(height: 16),
              const Text(
                'BuddyUp is locked',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Verify it\'s you to continue — you\'re still signed in.',
                style: TextStyle(
                  color: BuddyColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: BuddyColors.green,
                  foregroundColor: BuddyColors.black,
                ),
                onPressed: locked
                    ? () async {
                        final ok = await ref.read(biometricProvider.notifier).unlock();
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Could not verify. Try again.')),
                          );
                        }
                      }
                    : null,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Unlock'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
