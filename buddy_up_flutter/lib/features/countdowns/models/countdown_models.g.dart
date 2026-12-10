// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'countdown_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CountdownTemplate _$CountdownTemplateFromJson(Map<String, dynamic> json) =>
    _CountdownTemplate(
      id: json['id'] as String? ?? '',
      code: json['code'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      unit: json['unit'] as String? ?? 'days',
      defaultTarget: (json['default_target'] as num?)?.toInt() ?? 0,
      icon: json['icon'] as String? ?? '📅',
      color: json['color'] as String? ?? '#6366f1',
      isActive: json['is_active'] as bool? ?? true,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      category: json['category'] as String? ?? 'habits',
    );

Map<String, dynamic> _$CountdownTemplateToJson(_CountdownTemplate instance) =>
    <String, dynamic>{
      'id': instance.id,
      'code': instance.code,
      'title': instance.title,
      'description': instance.description,
      'unit': instance.unit,
      'default_target': instance.defaultTarget,
      'icon': instance.icon,
      'color': instance.color,
      'is_active': instance.isActive,
      'sort_order': instance.sortOrder,
      'category': instance.category,
    };

_UserCountdown _$UserCountdownFromJson(Map<String, dynamic> json) =>
    _UserCountdown(
      id: json['id'] as String? ?? '',
      templateId: _readTemplateId(json, 'template') as String? ?? null,
      templateDetail: json['template_detail'] == null
          ? null
          : CountdownTemplate.fromJson(
              json['template_detail'] as Map<String, dynamic>,
            ),
      customReason: json['custom_reason'] as String? ?? '',
      countdownType: json['countdown_type'] as String? ?? 'manual',
      unit: json['unit'] as String? ?? 'days',
      currentCount: (json['current_count'] as num?)?.toInt() ?? 0,
      targetCount: (json['target_count'] as num?)?.toInt() ?? 0,
      startDate: json['start_date'] as String? ?? '',
      lastCheckinAt: json['last_checkin_at'] as String? ?? null,
      lastAutoAdvanceAt: json['last_auto_advance_at'] as String? ?? null,
      autoAdvanceSignal: json['auto_advance_signal'] as String? ?? null,
      isActive: json['is_active'] as bool? ?? true,
      completedAt: json['completed_at'] as String? ?? null,
      daysSinceStart: (json['days_since_start'] as num?)?.toInt() ?? 0,
      displayReason: json['display_reason'] as String? ?? '',
      displayIcon: json['display_icon'] as String? ?? '📅',
      createdAt: json['created_at'] as String? ?? '',
      updatedAt: json['updated_at'] as String? ?? '',
      visibility: json['visibility'] as String? ?? 'private',
      direction: json['direction'] as String? ?? 'forward',
      highestCount: (json['highest_count'] as num?)?.toInt() ?? 0,
      checkinCount: (json['checkin_count'] as num?)?.toInt() ?? 0,
      missedCheckins: (json['missed_checkins'] as num?)?.toInt() ?? 0,
      currentRunCheckins: (json['current_run_checkins'] as num?)?.toInt() ?? 0,
      resetsCount: (json['resets_count'] as num?)?.toInt() ?? 0,
      nextCheckinAt: json['next_checkin_at'] as String? ?? null,
      seekingPartner: json['seeking_partner'] as bool? ?? false,
      isOwner: json['is_owner'] as bool? ?? true,
      partnersCount: (json['partners_count'] as num?)?.toInt() ?? 0,
      targetDate: json['target_date'] as String? ?? null,
      targetMode: json['target_mode'] as String? ?? 'none',
    );

Map<String, dynamic> _$UserCountdownToJson(_UserCountdown instance) =>
    <String, dynamic>{
      'id': instance.id,
      'template': instance.templateId,
      'template_detail': instance.templateDetail,
      'custom_reason': instance.customReason,
      'countdown_type': instance.countdownType,
      'unit': instance.unit,
      'current_count': instance.currentCount,
      'target_count': instance.targetCount,
      'start_date': instance.startDate,
      'last_checkin_at': instance.lastCheckinAt,
      'last_auto_advance_at': instance.lastAutoAdvanceAt,
      'auto_advance_signal': instance.autoAdvanceSignal,
      'is_active': instance.isActive,
      'completed_at': instance.completedAt,
      'days_since_start': instance.daysSinceStart,
      'display_reason': instance.displayReason,
      'display_icon': instance.displayIcon,
      'created_at': instance.createdAt,
      'updated_at': instance.updatedAt,
      'visibility': instance.visibility,
      'direction': instance.direction,
      'highest_count': instance.highestCount,
      'checkin_count': instance.checkinCount,
      'missed_checkins': instance.missedCheckins,
      'current_run_checkins': instance.currentRunCheckins,
      'resets_count': instance.resetsCount,
      'next_checkin_at': instance.nextCheckinAt,
      'seeking_partner': instance.seekingPartner,
      'is_owner': instance.isOwner,
      'partners_count': instance.partnersCount,
      'target_date': instance.targetDate,
      'target_mode': instance.targetMode,
    };

_CreateUserCountdown _$CreateUserCountdownFromJson(Map<String, dynamic> json) =>
    _CreateUserCountdown(
      templateId: json['templateId'] as String? ?? null,
      customReason: json['customReason'] as String? ?? null,
      countdownType: json['countdownType'] as String? ?? 'manual',
      unit: json['unit'] as String? ?? 'days',
      targetCount: (json['targetCount'] as num?)?.toInt() ?? 0,
      startDate: json['startDate'] as String? ?? null,
      visibility: json['visibility'] as String? ?? null,
      direction: json['direction'] as String? ?? null,
      autoAdvanceSignal: json['auto_advance_signal'] as String? ?? null,
      targetDate: json['target_date'] as String? ?? null,
      targetMode: json['target_mode'] as String? ?? null,
    );

Map<String, dynamic> _$CreateUserCountdownToJson(
  _CreateUserCountdown instance,
) => <String, dynamic>{
  'templateId': instance.templateId,
  'customReason': instance.customReason,
  'countdownType': instance.countdownType,
  'unit': instance.unit,
  'targetCount': instance.targetCount,
  'startDate': instance.startDate,
  'visibility': instance.visibility,
  'direction': instance.direction,
  'auto_advance_signal': instance.autoAdvanceSignal,
  'target_date': instance.targetDate,
  'target_mode': instance.targetMode,
};

_UpdateUserCountdown _$UpdateUserCountdownFromJson(Map<String, dynamic> json) =>
    _UpdateUserCountdown(
      customReason: json['customReason'] as String? ?? null,
      countdownType: json['countdownType'] as String? ?? null,
      unit: json['unit'] as String? ?? null,
      targetCount: (json['targetCount'] as num?)?.toInt() ?? null,
      startDate: json['startDate'] as String? ?? null,
      isActive: json['isActive'] as bool? ?? null,
      autoAdvanceSignal: json['auto_advance_signal'] as String? ?? null,
      direction: json['direction'] as String? ?? null,
      targetDate: json['target_date'] as String? ?? null,
      targetMode: json['target_mode'] as String? ?? null,
    );

Map<String, dynamic> _$UpdateUserCountdownToJson(
  _UpdateUserCountdown instance,
) => <String, dynamic>{
  'customReason': instance.customReason,
  'countdownType': instance.countdownType,
  'unit': instance.unit,
  'targetCount': instance.targetCount,
  'startDate': instance.startDate,
  'isActive': instance.isActive,
  'auto_advance_signal': instance.autoAdvanceSignal,
  'direction': instance.direction,
  'target_date': instance.targetDate,
  'target_mode': instance.targetMode,
};
