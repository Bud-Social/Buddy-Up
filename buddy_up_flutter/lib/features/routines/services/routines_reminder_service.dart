import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../data/models/routine.dart';

/// Local (on-device) routine reminders via flutter_local_notifications.
///
/// For every active routine that has a `time_of_day` and at least one
/// `reminder_minutes` entry, schedule a notification at
/// (time_of_day − reminder_minutes), next occurrence. `reminder_mode ==
/// 'alarm'` uses the high-importance `routine_alarm` channel with alarm
/// semantics; anything else uses the default `routine_ping` channel.
///
/// Everything here is best-effort: permission denials, missing exact-alarm
/// access, or a platform without the plugin must never break loading or
/// saving routines, so every public entry point swallows its errors.
class RoutinesReminderService {
  RoutinesReminderService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static bool _timezonesReady = false;

  static const MethodChannel _exactAlarmChannel = MethodChannel(
    'com.buddyup.fit/exact_alarm',
  );

  /// Initialize the plugin + timezone database once. Safe to call often.
  static Future<void> ensureInitialized() async {
    if (!_initialized && !_timezonesReady) {
      try {
        tz_data.initializeTimeZones();
      } catch (_) {
        _timezonesReady = true;
      }
      _timezonesReady = true;
    }
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  /// Whether exact alarms can be scheduled (Android 12+ gate). True on
  /// platforms without the concept. Never throws.
  static Future<bool> canScheduleExactAlarms() async {
    try {
      await ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Explicit user action: ask the system for exact-alarm access. On
  /// Android this opens the system exact-alarm settings screen.
  static Future<void> requestExactAlarmsPermission() async {
    try {
      await ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  /// Deep-link to the Android exact-alarm settings for this app (via the
  /// MainActivity channel), falling back to the plugin request. Never throws.
  static Future<void> openExactAlarmSettings() async {
    try {
      final opened = await _exactAlarmChannel.invokeMethod<bool>(
        'openExactAlarmSettings',
      );
      if (opened == true) return;
    } catch (_) {}
    await requestExactAlarmsPermission();
  }

  /// Best-effort permission requests (notifications on Android,
  /// alert/sound/badge on iOS). Exact alarms are deliberately NOT requested
  /// here — that opens a system settings screen, so it only happens from an
  /// explicit user action ([requestExactAlarmsPermission]). Never throws.
  static Future<void> requestPermissions() async {
    try {
      await ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      try {
        await android?.requestNotificationsPermission();
      } catch (_) {}
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      try {
        await ios?.requestPermissions(alert: true, badge: true, sound: true);
      } catch (_) {}
    } catch (e) {
      debugPrint('RoutinesReminderService.requestPermissions skipped: $e');
    }
  }

  /// (Re)schedule reminders for [routines]. Cancels all previously
  /// scheduled local notifications first so edits/deletes don't leave
  /// stale reminders behind. Never throws.
  static Future<void> scheduleForRoutines(List<Routine> routines) async {
    try {
      await ensureInitialized();
      await requestPermissions();
      await _plugin.cancelAll();

      final now = DateTime.now();
      for (final routine in routines) {
        if (!routine.isActive) continue;
        final timeOfDay = _parseTimeOfDay(routine.timeOfDay);
        if (timeOfDay == null || routine.reminderMinutes.isEmpty) continue;

        final isAlarm = routine.reminderMode == 'alarm';
        final title = routine.displayName.isNotEmpty
            ? routine.displayName
            : routine.name;
        for (final minutes in routine.reminderMinutes) {
          final when = _nextOccurrence(now, timeOfDay, minutes);
          final id = _notificationId(routine.id, minutes, isAlarm);
          await _plugin.zonedSchedule(
            id: id,
            title: title.isEmpty ? 'Routine reminder' : title,
            body: 'Time for your routine — ${routine.target} ${routine.unit}.',
            scheduledDate: tz.TZDateTime.from(when, tz.local),
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                isAlarm ? 'routine_alarm' : 'routine_ping',
                isAlarm ? 'Routine alarms' : 'Routine reminders',
                channelDescription: isAlarm
                    ? 'Loud reminders for scheduled routines'
                    : 'Gentle reminders for scheduled routines',
                importance: isAlarm
                    ? Importance.max
                    : Importance.defaultImportance,
                priority: isAlarm ? Priority.max : Priority.defaultPriority,
                category: isAlarm ? AndroidNotificationCategory.alarm : null,
                fullScreenIntent: isAlarm,
              ),
              iOS: const DarwinNotificationDetails(
                presentAlert: true,
                presentSound: true,
              ),
              macOS: const DarwinNotificationDetails(
                presentAlert: true,
                presentSound: true,
              ),
            ),
            androidScheduleMode: isAlarm
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
            payload: routine.id,
          );
        }
      }
    } catch (e) {
      debugPrint('RoutinesReminderService.scheduleForRoutines skipped: $e');
    }
  }

  static int _notificationId(String routineId, int minutes, bool isAlarm) {
    // Stable, positive 31-bit id per (routine, reminder, mode).
    final seed = Object.hash(routineId, minutes, isAlarm);
    return seed & 0x7fffffff;
  }

  static ({int hour, int minute})? _parseTimeOfDay(String? value) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(
      parts[1].substring(0, parts[1].length >= 2 ? 2 : parts[1].length),
    );
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return (hour: hour, minute: minute);
  }

  static DateTime _nextOccurrence(
    DateTime now,
    ({int hour, int minute}) timeOfDay,
    int reminderMinutes,
  ) {
    var candidate = DateTime(
      now.year,
      now.month,
      now.day,
      timeOfDay.hour,
      timeOfDay.minute,
    ).subtract(Duration(minutes: reminderMinutes));
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }
}
