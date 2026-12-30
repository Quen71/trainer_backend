import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';

part 'weekly_goal.g.dart';

/// The Objectif de la semaine of the athlete: the program sessions they
/// placed on the days of the week, the same every week.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class WeeklyGoal {
  /// Creates a [WeeklyGoal].
  const WeeklyGoal({required this.sessions});

  /// Creates a [WeeklyGoal] from a JSON object.
  factory WeeklyGoal.fromJson(Map<String, dynamic> json) =>
      _$WeeklyGoalFromJson(json);

  /// The placed sessions, in the order they were sent; never empty. Two
  /// sessions of one weekday are in the order they were placed.
  final List<WeeklyGoalSession> sessions;

  /// Converts this [WeeklyGoal] to a JSON object.
  Map<String, dynamic> toJson() => _$WeeklyGoalToJson(this);
}

/// A program session placed on a weekday, as the server keeps it.
@JsonSerializable(fieldRename: FieldRename.snake)
class WeeklyGoalSession {
  /// Creates a [WeeklyGoalSession].
  const WeeklyGoalSession({
    required this.weekday,
    required this.sessionId,
    required this.sessionName,
    required this.programId,
    required this.programName,
    required this.placedOn,
  });

  /// Creates a [WeeklyGoalSession] from a JSON object.
  factory WeeklyGoalSession.fromJson(Map<String, dynamic> json) =>
      _$WeeklyGoalSessionFromJson(json);

  /// From [DateTime.monday] to [DateTime.sunday].
  final int weekday;

  /// The program session placed.
  final int sessionId;

  /// Its current name.
  final String sessionName;

  /// Its program.
  final int programId;

  /// The current name of its program.
  final String programName;

  /// The day it was placed on this weekday. Saving the goal again leaves it
  /// unchanged as long as the session stays in its place.
  @CalendarDayConverter()
  final DateTime placedOn;

  /// Converts this [WeeklyGoalSession] to a JSON object.
  Map<String, dynamic> toJson() => _$WeeklyGoalSessionToJson(this);
}

/// A program session to place on a weekday, to save an Objectif de la
/// semaine.
@JsonSerializable(fieldRename: FieldRename.snake)
class WeeklyGoalPlacement {
  /// Creates a [WeeklyGoalPlacement].
  const WeeklyGoalPlacement({required this.weekday, required this.sessionId});

  /// Creates a [WeeklyGoalPlacement] from a JSON object.
  factory WeeklyGoalPlacement.fromJson(Map<String, dynamic> json) =>
      _$WeeklyGoalPlacementFromJson(json);

  /// From [DateTime.monday] to [DateTime.sunday].
  final int weekday;

  /// The program session to place.
  final int sessionId;

  /// Converts this [WeeklyGoalPlacement] to a JSON object.
  Map<String, dynamic> toJson() => _$WeeklyGoalPlacementToJson(this);
}
