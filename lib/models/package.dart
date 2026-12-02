import 'package:json_annotation/json_annotation.dart';

part 'package.g.dart';

@JsonSerializable()
class Package {
  final int id;
  final String name;
  final String description;
  final double price;
  @JsonKey(name: 'duration_days')
  final int durationDays;
  final List<int> exams;
  final List<int> subjects;
  @JsonKey(name: 'exam_categories')
  final List<int> examCategories;
  final int? grade;
  @JsonKey(name: 'includes_planner')
  final bool includesPlanner;
  @JsonKey(name: 'is_locked')
  final bool isLocked;
  @JsonKey(name: 'trial_enabled')
  final bool trialEnabled;
  @JsonKey(name: 'trial_price')
  final double? trialPrice;
  @JsonKey(name: 'trial_hours')
  final int trialHours;
  @JsonKey(name: 'trial_available')
  final bool trialAvailable;
  @JsonKey(name: 'trial_expires_at')
  final String? trialExpiresAt;
  @JsonKey(name: 'trial_seconds_remaining')
  final int? trialSecondsRemaining;

  Package({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.durationDays,
    required this.exams,
    required this.subjects,
    this.examCategories = const [],
    required this.grade,
    this.includesPlanner = false,
    required this.isLocked,
    this.trialEnabled = false,
    this.trialPrice,
    this.trialHours = 24,
    this.trialAvailable = false,
    this.trialExpiresAt,
    this.trialSecondsRemaining,
  });

  factory Package.fromJson(Map<String, dynamic> json) =>
      _$PackageFromJson(json);
  Map<String, dynamic> toJson() => _$PackageToJson(this);
}
