import 'package:json_annotation/json_annotation.dart';

part 'achievement.g.dart';

/// Achievement synchronized with the Django REST Framework API.
@JsonSerializable(fieldRename: FieldRename.snake)
class Achievement {
  const Achievement({
    required this.title,
    required this.event,
    required this.category,
    required this.description,
    required this.year,
    this.categoryDisplay = '',
    this.starCount = 0,
    this.id,
  });

  factory Achievement.fromJson(Map<String, dynamic> json) =>
      _$AchievementFromJson(json);

  /// UUID assigned by the server, so it is left out of request bodies.
  @JsonKey(includeToJson: false)
  final String? id;
  final String title;
  final String event;

  /// Stored value: `academic` or `non-academic`.
  final String category;

  /// Read-only label from the server, for example `Academic`.
  @JsonKey(includeToJson: false, defaultValue: '')
  final String categoryDisplay;
  final String description;
  final int year;

  /// Read-only number of stars from the server.
  @JsonKey(includeToJson: false, defaultValue: 0)
  final int starCount;

  Map<String, dynamic> toJson() => _$AchievementToJson(this);
}
