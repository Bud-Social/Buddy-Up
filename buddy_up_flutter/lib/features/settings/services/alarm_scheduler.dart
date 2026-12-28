import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../data/models/alarm.dart';

/// Local alarm notifications so alarms can fire when the app is backgrounded
/// or offline. Best-effort: failures never break alarm CRUD.
class AlarmScheduler {
  AlarmScheduler._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _tzReady = false;
  static bool _localIsDevice = false;

  static Future<void> requestPermissions() async {
    try {
      await ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      await android?.requestExactAlarmsPermission();
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {}
  }

  static Future<void> ensureInitialized() async {
    if (!_tzReady) {
      try {
        tz_data.initializeTimeZones();
      } catch (_) {}
      try {
        final name = DateTime.now().timeZoneName;
        if (name.contains('/')) {
          tz.setLocalLocation(tz.getLocation(name));
          _localIsDevice = true;
        }
      } catch (_) {}
      _tzReady = true;
    }
    if (_initialized) return;
    try {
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
    } catch (_) {}
  }

  static int _idFor(String alarmId, int weekday) {
    // Stable positive 31-bit int.
    final base = alarmId.hashCode & 0x7fffffff;
    return (base ^ (weekday * 1000003)) & 0x7fffffff;
  }

  static Future<void> cancelAllFor(Alarm alarm) async {
    await ensureInitialized();
    for (var day = 0; day < 7; day++) {
      try {
        await _plugin.cancel(id: _idFor(alarm.id, day));
      } catch (_) {}
    }
    // one-off slot
    try {
      await _plugin.cancel(id: _idFor(alarm.id, 99));
    } catch (_) {}
  }

  static const _prefsKey = 'alarm_scheduled_notification_ids';

  static Future<Set<int>> _scheduledIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return <int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<num>().map((e) => e.toInt()).toSet();
      }
    } catch (_) {}
    return <int>{};
  }

  static Future<void> _saveScheduledIds(Set<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(ids.toList()));
  }

  static Future<void> syncAll(List<Alarm> alarms) async {
    await ensureInitialized();
    await requestPermissions();
    final previous = await _scheduledIds();
    // Cancel previously scheduled alarm notifications (including removed ones).
    for (final id in previous) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {}
    }
    final nextIds = <int>{};
    for (final alarm in alarms) {
      if (!alarm.enabled) continue;
      final ids = await schedule(alarm);
      nextIds.addAll(ids);
    }
    await _saveScheduledIds(nextIds);
  }

  static Future<List<int>> schedule(Alarm alarm) async {
    await ensureInitialized();
    if (!alarm.enabled) return const <int>[];
    final parts = alarm.time.split(':');
    if (parts.length < 2) return const <int>[];
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return const <int>[];

    final nowLocal = DateTime.now();
    tz.TZDateTime toTz(DateTime dt) {
      if (_localIsDevice) return tz.TZDateTime(tz.local, dt.year, dt.month, dt.day, dt.hour, dt.minute);
      // tz.local not set to device zone: convert the device-local wall time
      // into a UTC instant for scheduling.
      final utc = dt.toUtc();
      return tz.TZDateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute);
    }
    tz.TZDateTime nextForDay(int weekday) {
      var scheduled = DateTime(nowLocal.year, nowLocal.month, nowLocal.day, hour, minute);
      while (scheduled.weekday != weekday || !scheduled.isAfter(nowLocal)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
      return toTz(scheduled);
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'buddy_alarms',
        'Alarms',
        channelDescription: 'BuddyUp alarm reminders',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
      iOS: DarwinNotificationDetails(presentSound: true, presentAlert: true),
      macOS: DarwinNotificationDetails(presentSound: true, presentAlert: true),
    );

    final title = alarm.label.trim().isNotEmpty ? alarm.label.trim() : 'Alarm';
    final body = 'It\'s ${alarm.time.substring(0, 5)}';
    final scheduledIds = <int>[];

    Future<void> scheduleOne(int id, tz.TZDateTime when, DateTimeComponents? match) async {
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: when,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: match,
        );
        scheduledIds.add(id);
      } catch (_) {
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: title,
            body: body,
            scheduledDate: when,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: match,
          );
          scheduledIds.add(id);
        } catch (e) {
          debugPrint('[AlarmScheduler] schedule failed: $e');
        }
      }
    }

    if (alarm.daysMask == 0) {
      var when = DateTime(nowLocal.year, nowLocal.month, nowLocal.day, hour, minute);
      if (!when.isAfter(nowLocal)) when = when.add(const Duration(days: 1));
      await scheduleOne(_idFor(alarm.id, 99), toTz(when), null);
      return scheduledIds;
    }

    for (var i = 0; i < 7; i++) {
      if (alarm.daysMask & (1 << i) == 0) continue;
      final weekday = i + 1; // Mon=1
      final when = nextForDay(weekday);
      await scheduleOne(_idFor(alarm.id, weekday), when, DateTimeComponents.dayOfWeekAndTime);
    }
    return scheduledIds;
  }
}
