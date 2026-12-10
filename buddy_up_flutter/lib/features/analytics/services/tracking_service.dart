import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Starts/stops the native Android foreground service that keeps the
/// process (and the Dart GPS stream) alive while the screen is locked or
/// another app is in front. iOS keeps tracking via its location background
/// mode (already declared in Info.plist); other platforms are no-ops.
/// Best-effort: any failure leaves tracking to run in the foreground only.
abstract final class TrackingService {
  static const MethodChannel _channel = MethodChannel(
    'com.buddyup.fit/tracking_service',
  );

  static Future<void> start() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    if (!Platform.isAndroid) return; // iOS: background mode handles it.
    try {
      await _channel.invokeMethod<void>('start');
    } catch (_) {
      // No native side (tests/desktop) — tracking continues best-effort.
    }
  }

  static Future<void> stop() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}
