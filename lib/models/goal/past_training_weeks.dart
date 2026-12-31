import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/goal/training_week.dart';

part 'past_training_weeks.g.dart';

/// A page of the finished weeks of an athlete older than
/// [TrainingWeekOverview.pastWeeks], judged by the server.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class PastTrainingWeeks {
  /// Creates a [PastTrainingWeeks].
  const PastTrainingWeeks({required this.weeks, required this.isLastPage});

  /// Creates a [PastTrainingWeeks] from a JSON object.
  factory PastTrainingWeeks.fromJson(Map<String, dynamic> json) =>
      _$PastTrainingWeeksFromJson(json);

  /// The weeks of this page, the most recent first: ten, or fewer on the last
  /// page, none before the week of the first Objectif de la semaine.
  ///
  /// [TrainingWeek.streakLength] is that of the whole Semaines de suite, even
  /// when they go on over another page.
  final List<TrainingWeek> weeks;

  /// Whether no older week follows this page.
  final bool isLastPage;

  /// Converts this [PastTrainingWeeks] to a JSON object.
  Map<String, dynamic> toJson() => _$PastTrainingWeeksToJson(this);
}
