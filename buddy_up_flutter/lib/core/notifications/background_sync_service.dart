import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Android foreground-service bridge that keeps the app process alive so
/// Dart timers can poll for calls/messages and flush offline changes.
/// Push notifications remain the primary delivery path; this is a fallback.
class BackgroundSyncService {
  static const _channel = MethodChannel('com.buddyup.fit/background_sync_service');
  static const _enabledKey = 'background_sync_foreground_enabled_v1';

  const BackgroundSyncService();

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    // Default off: the always-on foreground notification can be intrusive.
    // Push is the primary delivery path; users can opt in if needed.
    return prefs.getBool(_enabledKey) ?? false;
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  Future<void> startIfEnabled() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (!await isEnabled()) return;
    try {
      await _channel.invokeMethod<bool>('start');
    } catch (_) {}
  }

  Future<void> stop() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}
