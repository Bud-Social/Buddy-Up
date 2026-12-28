import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Toggles Android OS picture-in-picture for an active live session.
/// When enabled, leaving the app (home/recents) keeps the live visible
/// as a system PiP window.
abstract final class PipService {
  static const MethodChannel _channel = MethodChannel('com.buddyup.fit/pip');

  static Future<void> setLiveEnabled(bool enabled) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setLivePipEnabled', {'enabled': enabled});
    } catch (_) {}
  }

  static Future<void> enter() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('enterPip');
    } catch (_) {}
  }
}
