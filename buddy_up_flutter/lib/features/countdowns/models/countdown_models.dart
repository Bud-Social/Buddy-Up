import 'package:freezed_annotation/freezed_annotation.dart';

part 'countdown_models.freezed.dart';
part 'countdown_models.g.dart';

/// The serializer emits the FK as `template` (a pk string); tolerate a
/// nested `{id,…}` payload and the legacy camelCase key as well.
String? _readTemplateId(Map<dynamic, dynamic> json, String key) {
  final value = json['template'] ?? json['template_id'] ?? json['templateId'];
  if (value is Map) return value['id']?.toString();
  return value?.toString();
}

/// A platform template for a countdown reason (sobriety, gym attendance, etc.).
@freezed
abstract class CountdownTemplate with _$CountdownTemplate {
  const factory CountdownTemplate({
    @Default('') String id,
    @Default('') String code,
    @Default('') String title,
    @Default('') String description,
    @Default('days') String unit,
    @JsonKey(name: 'default_target') @Default(0) int defaultTarget,
    @Default('📅') String icon,
    @Default('#6366f1') String color,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
    @JsonKey(name: 'sort_order') @Default(0) int sortOrder,
    /// Template grouping (`health`/`habits`/`challenges`/`events`/…).
    /// Older payloads omit it; the server default is `habits`.
    @Default('habits') String category,
  }) = _CountdownTemplate;

  factory CountdownTemplate.fromJson(Map<String, dynamic> json) =>
      _$CountdownTemplateFromJson(json);
}

/// A user's active countdown instance.
///
/// The serializer speaks snake_case (`custom_reason`, …); every multi-word
/// field carries an explicit `@JsonKey` so the generated parser reads the
/// wire names instead of silently falling back to defaults.
@freezed
abstract class UserCountdown with _$UserCountdown {
  const factory UserCountdown({
    @Default('') String id,
    @JsonKey(name: 'template', readValue: _readTemplateId)
    @Default(null)
    String? templateId,
    @JsonKey(name: 'template_detail')
    @Default(null)
    CountdownTemplate? templateDetail,
    @JsonKey(name: 'custom_reason') @Default('') String customReason,
    @JsonKey(name: 'countdown_type') @Default('manual') String countdownType,
    @Default('days') String unit,
    @JsonKey(name: 'current_count') @Default(0) int currentCount,
    @JsonKey(name: 'target_count') @Default(0) int targetCount,
    @JsonKey(name: 'start_date') @Default('') String startDate,
    @JsonKey(name: 'last_checkin_at') @Default(null) String? lastCheckinAt,
    @JsonKey(name: 'last_auto_advance_at')
    @Default(null)
    String? lastAutoAdvanceAt,
    @JsonKey(name: 'auto_advance_signal')
    @Default(null)
    String? autoAdvanceSignal,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
    @JsonKey(name: 'completed_at') @Default(null) String? completedAt,
    @JsonKey(name: 'days_since_start') @Default(0) int daysSinceStart,
    @JsonKey(name: 'display_reason') @Default('') String displayReason,
    @JsonKey(name: 'display_icon') @Default('📅') String displayIcon,
    @JsonKey(name: 'created_at') @Default('') String createdAt,
    @JsonKey(name: 'updated_at') @Default('') String updatedAt,
    // Backend serializer additions (defensive: older payloads omit them and
    // the generated parser falls back to these defaults).
    @Default('private') String visibility,
    @Default('forward') String direction,
    @JsonKey(name: 'highest_count') @Default(0) int highestCount,
    @JsonKey(name: 'checkin_count') @Default(0) int checkinCount,
    @JsonKey(name: 'missed_checkins') @Default(0) int missedCheckins,
    @JsonKey(name: 'current_run_checkins') @Default(0) int currentRunCheckins,
    @JsonKey(name: 'resets_count') @Default(0) int resetsCount,

    /// When the next manual check-in unlocks (ISO string), or null when it
    /// is open now. The serializer emits `next_checkin_at` as iso|null.
    @JsonKey(name: 'next_checkin_at') @Default(null) String? nextCheckinAt,
    @JsonKey(name: 'seeking_partner') @Default(false) bool seekingPartner,
    @JsonKey(name: 'is_owner') @Default(true) bool isOwner,
    @JsonKey(name: 'partners_count') @Default(0) int partnersCount,
    /// Future target date (ISO) when `targetMode == 'date'`; the server
    /// derives `target_count` from it. Null for count/no-target countdowns.
    @JsonKey(name: 'target_date') @Default(null) String? targetDate,
    /// `date` | `count` | `none` — how the target was specified.
    @JsonKey(name: 'target_mode') @Default('none') String targetMode,
  }) = _UserCountdown;

  factory UserCountdown.fromJson(Map<String, dynamic> json) =>
      _$UserCountdownFromJson(json);
}

/// Computed properties on UserCountdown.
extension UserCountdownExtensions on UserCountdown {
  /// Human-readable progress percentage (0-100) towards [targetCount].
  /// Returns 0 when there is no target — callers must not present that as a
  /// real percentage; show a neutral "no target" state instead.
  double get progressPercent {
    if (targetCount > 0) {
      return (currentCount / targetCount).clamp(0.0, 1.0) * 100;
    }
    return 0;
  }

  /// Real advances recorded by the server. Falls back to days tracked only
  /// when the backend hasn't sent `checkin_count` yet (older payloads carry
  /// no such field, so generated parsing yields 0 like a missing field).
  int get effectiveCheckinCount =>
      checkinCount > 0 ? checkinCount : daysSinceStart;

  /// Whether the countdown has reached its target (or is complete).
  bool get isCompleted => completedAt != null;
}

/// Request to create a new user countdown.
@freezed
abstract class CreateUserCountdown with _$CreateUserCountdown {
  const factory CreateUserCountdown({
    @Default(null) String? templateId,
    @Default(null) String? customReason,
    @Default('manual') String countdownType,
    @Default('days') String unit,
    @Default(0) int targetCount,
    @Default(null) String? startDate,
    @Default(null) String? visibility,
    @Default(null) String? direction,
    @JsonKey(name: 'auto_advance_signal')
    @Default(null)
    String? autoAdvanceSignal,
    @JsonKey(name: 'target_date') @Default(null) String? targetDate,
    @JsonKey(name: 'target_mode') @Default(null) String? targetMode,
  }) = _CreateUserCountdown;

  factory CreateUserCountdown.fromJson(Map<String, dynamic> json) =>
      _$CreateUserCountdownFromJson(json);
}

/// Extension with request serialization for CreateUserCountdown.
extension CreateUserCountdownRequest on CreateUserCountdown {
  Map<String, dynamic> toRequestJson() {
    final map = <String, dynamic>{
      'countdown_type': countdownType,
      'unit': unit,
    };
    if (templateId != null) map['template'] = templateId;
    if (customReason != null && customReason!.isNotEmpty) {
      map['custom_reason'] = customReason;
    }
    // Date mode: send target_count 0 explicitly — the backend derives the
    // real count from target_date. Count mode sends the entered count.
    if (targetMode == 'date') {
      map['target_count'] = 0;
    } else if (targetCount > 0) {
      map['target_count'] = targetCount;
    }
    if (targetDate != null && targetDate!.isNotEmpty) {
      map['target_date'] = targetDate;
    }
    if (targetMode != null && targetMode!.isNotEmpty) {
      map['target_mode'] = targetMode;
    }
    if (startDate != null && startDate!.isNotEmpty) {
      map['start_date'] = startDate;
    }
    if (visibility != null && visibility!.isNotEmpty) {
      map['visibility'] = visibility;
    }
    if (direction != null && direction!.isNotEmpty) {
      map['direction'] = direction;
    }
    if (autoAdvanceSignal != null && autoAdvanceSignal!.isNotEmpty) {
      map['auto_advance_signal'] = autoAdvanceSignal;
    }
    return map;
  }
}

/// Request to update a user countdown.
@freezed
abstract class UpdateUserCountdown with _$UpdateUserCountdown {
  const factory UpdateUserCountdown({
    @Default(null) String? customReason,
    @Default(null) String? countdownType,
    @Default(null) String? unit,
    @Default(null) int? targetCount,
    @Default(null) String? startDate,
    @Default(null) bool? isActive,
    @JsonKey(name: 'auto_advance_signal')
    @Default(null)
    String? autoAdvanceSignal,
    @Default(null) String? direction,
    @JsonKey(name: 'target_date') @Default(null) String? targetDate,
    @JsonKey(name: 'target_mode') @Default(null) String? targetMode,
  }) = _UpdateUserCountdown;

  factory UpdateUserCountdown.fromJson(Map<String, dynamic> json) =>
      _$UpdateUserCountdownFromJson(json);
}

/// One entry in a countdown's stream — a check-in, an automatic advance, a
/// reset or the completion that closed the run. Read-only; the server writes
/// these as the countdown moves.
class CountdownEvent {
  final String id;
  final String eventType;
  final int countAfter;
  final int? elapsedSeconds;
  final int? runElapsedSeconds;
  final String unit;
  final String note;
  final DateTime? occurredAt;

  const CountdownEvent({
    required this.id,
    required this.eventType,
    required this.countAfter,
    required this.unit,
    this.elapsedSeconds,
    this.runElapsedSeconds,
    this.note = '',
    this.occurredAt,
  });

  factory CountdownEvent.fromJson(Map<String, dynamic> json) {
    int? asInt(dynamic value) =>
        value is int ? value : int.tryParse('${value ?? ''}');
    return CountdownEvent(
      id: '${json['id'] ?? ''}',
      eventType: '${json['event_type'] ?? ''}',
      countAfter: asInt(json['count_after']) ?? 0,
      elapsedSeconds: asInt(json['elapsed_seconds']),
      runElapsedSeconds: asInt(json['run_elapsed_seconds']),
      unit: '${json['unit'] ?? ''}',
      note: '${json['note'] ?? ''}',
      occurredAt: DateTime.tryParse('${json['occurred_at'] ?? ''}'),
    );
  }
}

/// Extension with request serialization for UpdateUserCountdown.
extension UpdateUserCountdownRequest on UpdateUserCountdown {
  Map<String, dynamic> toRequestJson() {
    final map = <String, dynamic>{};
    if (customReason != null && customReason!.isNotEmpty) {
      map['custom_reason'] = customReason;
    }
    if (countdownType != null) {
      map['countdown_type'] = countdownType;
    }
    if (unit != null) {
      map['unit'] = unit;
    }
    if (targetCount != null) {
      map['target_count'] = targetCount;
    }
    if (startDate != null && startDate!.isNotEmpty) {
      map['start_date'] = startDate;
    }
    if (isActive != null) {
      map['is_active'] = isActive;
    }
    // Non-null (including '') is sent: '' clears a previously-set signal
    // when switching an automatic countdown back to manual, which the
    // backend requires (manual countdowns must not carry a signal).
    if (autoAdvanceSignal != null) {
      map['auto_advance_signal'] = autoAdvanceSignal;
    }
    if (direction != null && direction!.isNotEmpty) {
      map['direction'] = direction;
    }
    if (targetDate != null && targetDate!.isNotEmpty) {
      map['target_date'] = targetDate;
    }
    if (targetMode != null && targetMode!.isNotEmpty) {
      map['target_mode'] = targetMode;
    }
    return map;
  }
}
