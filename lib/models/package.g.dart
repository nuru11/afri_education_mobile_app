// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'package.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Package _$PackageFromJson(Map<String, dynamic> json) => Package(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  description: json['description'] as String,
  price: (json['price'] as num).toDouble(),
  durationDays: (json['duration_days'] as num).toInt(),
  exams: (json['exams'] as List<dynamic>)
      .map((e) => (e as num).toInt())
      .toList(),
  subjects: (json['subjects'] as List<dynamic>)
      .map((e) => (e as num).toInt())
      .toList(),
  examCategories:
      (json['exam_categories'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      const [],
  grade: (json['grade'] as num?)?.toInt(),
  includesPlanner: json['includes_planner'] as bool? ?? false,
  isLocked: json['is_locked'] as bool,
  trialEnabled: json['trial_enabled'] as bool? ?? false,
  trialPrice: (json['trial_price'] as num?)?.toDouble(),
  trialHours: (json['trial_hours'] as num?)?.toInt() ?? 24,
  trialAvailable: json['trial_available'] as bool? ?? false,
  trialExpiresAt: json['trial_expires_at'] as String?,
  trialSecondsRemaining: (json['trial_seconds_remaining'] as num?)?.toInt(),
);

Map<String, dynamic> _$PackageToJson(Package instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'description': instance.description,
  'price': instance.price,
  'duration_days': instance.durationDays,
  'exams': instance.exams,
  'subjects': instance.subjects,
  'exam_categories': instance.examCategories,
  'grade': instance.grade,
  'includes_planner': instance.includesPlanner,
  'is_locked': instance.isLocked,
  'trial_enabled': instance.trialEnabled,
  'trial_price': instance.trialPrice,
  'trial_hours': instance.trialHours,
  'trial_available': instance.trialAvailable,
  'trial_expires_at': instance.trialExpiresAt,
  'trial_seconds_remaining': instance.trialSecondsRemaining,
};
