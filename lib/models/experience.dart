import 'package:json_annotation/json_annotation.dart';
import 'package:myportofolio_mobile/utils/experience_validators.dart';

part 'experience.g.dart';

/// Portfolio experience synchronized with the Django REST Framework API.
@JsonSerializable(fieldRename: FieldRename.snake)
class Experience {
  const Experience({
    required this.title,
    required this.category,
    required this.description,
    this.startedAt,
    this.endedAt,
    this.id,
    this.categoryDisplay = '',
    this.isOngoing = false,
    this.starCount = 0,
    this.isStarred = false,
    this.starredByNames = '',
  });

  factory Experience.fromJson(Map<String, dynamic> json) =>
      _$ExperienceFromJson(json);

  @JsonKey(includeToJson: false)
  final String? id;

  final String title;

  /// Choice key expected by DRF (`full-time`, `part-time`, `internship`,
  /// `research`, `volunteer`, `freelance`).
  final String category;

  @JsonKey(includeToJson: false, defaultValue: '')
  final String categoryDisplay;

  final String description;

  /// ISO-8601 calendar date (`YYYY-MM-DD`) matching Django `DateField`.
  final String? startedAt;

  /// ISO-8601 calendar date (`YYYY-MM-DD`), or `null` when ongoing.
  final String? endedAt;

  @JsonKey(includeToJson: false, defaultValue: false)
  final bool isOngoing;

  @JsonKey(includeToJson: false, defaultValue: 0)
  final int starCount;

  @JsonKey(includeToJson: false, defaultValue: false)
  final bool isStarred;

  @JsonKey(includeToJson: false, defaultValue: '')
  final String starredByNames;

  /// Human-readable category label from server or local fallback mapping.
  String get displayCategory => categoryDisplay.trim().isNotEmpty
      ? categoryDisplay
      : ExperienceValidators.categoryLabel(category);

  /// Parsed start date if [startedAt] is a valid `YYYY-MM-DD` string.
  DateTime? get startedAtDate => ExperienceValidators.parseIsoDate(startedAt);

  /// Parsed end date if [endedAt] is a valid `YYYY-MM-DD` string.
  DateTime? get endedAtDate => ExperienceValidators.parseIsoDate(endedAt);

  /// Whether this experience is currently ongoing (`endedAt == null`).
  bool get effectiveIsOngoing => isOngoing || endedAt == null;

  Map<String, dynamic> toJson() => _$ExperienceToJson(this);
}
