import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/training/converters/duration_converter.dart';
import 'package:trainer_backend/models/training/enums/session_type.dart';

part 'exercise_log.g.dart';

/// Represents a single set performed within a [ClassicExerciseLog].
@JsonSerializable(fieldRename: FieldRename.snake)
@CopyWith()
class SetLog {
  /// Creates an instance of [SetLog].
  const SetLog({
    required this.number,
    required this.weight,
    required this.reps,
    required this.restDuration,
    this.isSkipped = false,
    this.startingObjective,
    this.startingObjectiveMissed,
  });

  /// Creates a [SetLog] from a JSON object.
  factory SetLog.fromJson(Map<String, dynamic> json) => _$SetLogFromJson(json);

  /// Converts this [SetLog] to a JSON object.
  Map<String, dynamic> toJson() => _$SetLogToJson(this);

  /// The order number of the set within the exercise (e.g., 1, 2, 3).
  final int number;

  /// The weight used for the set, in kilograms.
  final double weight;

  /// The number of repetitions performed in the set.
  final int reps;

  /// The duration of rest after the set.
  @DurationConverter()
  final Duration restDuration;

  /// Whether the athlete skipped this set: its [reps] and [weight] then hold
  /// the last target the athlete set, not a performance.
  ///
  /// Absent from older sets, which read as performed.
  @JsonKey(defaultValue: false)
  final bool isSkipped;

  /// The starting objective of this set's place, as the planned session
  /// snapshot holds it, read only: sent by the server, never written back.
  ///
  /// `null` when the session was recorded without a snapshot, with one of an
  /// unknown version, or when the snapshot has no objective for this place.
  @JsonKey(includeToJson: false)
  final StartingObjective? startingObjective;

  /// Whether the set missed its [startingObjective] (« objectif de départ
  /// non atteint »): a lower weight, or the same weight with fewer
  /// repetitions. A heavier weight never misses it, and neither does a
  /// skipped set. Read only, judged by the server.
  ///
  /// `null` when there is no [startingObjective] to judge against.
  @JsonKey(includeToJson: false)
  final bool? startingObjectiveMissed;
}

/// The starting objective of one element (« objectif de départ »): the
/// repetitions and weight planned for its place when the session started,
/// from the planned session snapshot.
@JsonSerializable(fieldRename: FieldRename.snake)
class StartingObjective {
  /// Creates a [StartingObjective].
  const StartingObjective({required this.weight, this.reps});

  /// Creates a [StartingObjective] from a JSON object.
  factory StartingObjective.fromJson(Map<String, dynamic> json) =>
      _$StartingObjectiveFromJson(json);

  /// The planned number of repetitions; `null` in HIIT, which plans none.
  final int? reps;

  /// The planned weight, in kilograms.
  final double weight;

  /// Converts this [StartingObjective] to a JSON object.
  Map<String, dynamic> toJson() => _$StartingObjectiveToJson(this);
}

/// A sealed class representing a log for a single exercise performance.
///
/// This serves as a base class for different types of exercise logs,
/// corresponding to the different [SessionType] values. It uses a factory
/// constructor to deserialize the correct subclass from JSON.
@JsonSerializable(
  fieldRename: FieldRename.snake,
  createFactory: false,
  createToJson: false,
)
sealed class ExerciseLog {
  /// Creates an instance of [ExerciseLog].
  const ExerciseLog({
    required this.id,
    required this.sessionExerciseId,
    required this.exerciseName,
    required this.orderInRoundLog,
  });

  /// A factory for creating an [ExerciseLog] instance from a JSON object.
  ///
  /// It determines the concrete type of the log based on the `type` field
  /// in the JSON and delegates deserialization to the appropriate subclass.
  factory ExerciseLog.fromJson(Map<String, dynamic> json) {
    final String type = json['type'] as String;
    switch (SessionType.fromJson(type)) {
      case SessionType.classic:
        return ClassicExerciseLog.fromJson(json);
      case SessionType.amrap:
        return AmrapExerciseLog.fromJson(json);
      case SessionType.emom:
        return EmomExerciseLog.fromJson(json);
      case SessionType.hiit:
        return HiitExerciseLog.fromJson(json);
    }
  }

  /// The unique identifier for this specific exercise log entry.
  final int id;

  /// The ID of the planned exercise this log was recorded from.
  ///
  /// `null` once that planned exercise, its session or its program is
  /// deleted: the log outlives it.
  final int? sessionExerciseId;

  /// The name of the exercise on the day it was recorded.
  final String exerciseName;

  /// The order of this exercise within the round.
  final int orderInRoundLog;

  /// The ID of the exercise performed: the same exercise has the same ID
  /// across sessions, programs and formats (names are normalized per
  /// athlete).
  ///
  /// Read only: sent by the server, `null` in a log built for creation.
  int? get exerciseId;

  /// Converts this [ExerciseLog] to a JSON object.
  ///
  /// This method must be implemented by all subclasses.
  Map<String, dynamic> toJson();
}

/// A log for a 'Classic' style exercise, composed of multiple sets.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class ClassicExerciseLog extends ExerciseLog {
  /// Creates an instance of [ClassicExerciseLog].
  const ClassicExerciseLog({
    required super.id,
    required super.sessionExerciseId,
    required super.exerciseName,
    required super.orderInRoundLog,
    this.exerciseId,
    required this.sets,
  });

  /// A factory for creating a [ClassicExerciseLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0. The [exerciseName] is empty: the backend
  /// records the planned exercise's current name.
  factory ClassicExerciseLog.forCreation({
    required int sessionExerciseId,
    required int orderInRoundLog,
    required List<SetLog> sets,
  }) => ClassicExerciseLog(
    id: 0,
    sessionExerciseId: sessionExerciseId,
    exerciseName: '',
    orderInRoundLog: orderInRoundLog,
    sets: sets,
  );

  /// Creates a [ClassicExerciseLog] from a JSON object.
  factory ClassicExerciseLog.fromJson(Map<String, dynamic> json) =>
      _$ClassicExerciseLogFromJson(json);

  /// The list of sets performed for this exercise.
  final List<SetLog> sets;

  @override
  @JsonKey(includeToJson: false)
  final int? exerciseId;

  @override
  Map<String, dynamic> toJson() => _$ClassicExerciseLogToJson(this);
}

/// A log for an 'AMRAP' style exercise performance.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class AmrapExerciseLog extends ExerciseLog {
  /// Creates an instance of [AmrapExerciseLog].
  const AmrapExerciseLog({
    required super.id,
    required super.sessionExerciseId,
    required super.exerciseName,
    required super.orderInRoundLog,
    this.exerciseId,
    required this.repsNumber,
    required this.weight,
    this.isSkipped = false,
    this.startingObjective,
    this.startingObjectiveMissed,
  });

  /// A factory for creating an [AmrapExerciseLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0. The [exerciseName] is empty: the backend
  /// records the planned exercise's current name.
  factory AmrapExerciseLog.forCreation({
    required int sessionExerciseId,
    required int orderInRoundLog,
    required int repsNumber,
    required double weight,
  }) => AmrapExerciseLog(
    id: 0,
    sessionExerciseId: sessionExerciseId,
    exerciseName: '',
    orderInRoundLog: orderInRoundLog,
    repsNumber: repsNumber,
    weight: weight,
  );

  /// Creates an [AmrapExerciseLog] from a JSON object.
  factory AmrapExerciseLog.fromJson(Map<String, dynamic> json) =>
      _$AmrapExerciseLogFromJson(json);

  /// The number of repetitions performed.
  final int repsNumber;

  /// The weight used, in kilograms.
  final double weight;

  /// Whether the athlete skipped this exercise: its values then hold the last
  /// target the athlete set, not a performance.
  ///
  /// Absent from older logs, which read as performed.
  @JsonKey(defaultValue: false)
  final bool isSkipped;

  @override
  @JsonKey(includeToJson: false)
  final int? exerciseId;

  /// The starting objective of this exercise's place, as the planned session
  /// snapshot holds it, read only: sent by the server, never written back.
  ///
  /// `null` when the session was recorded without a snapshot, with one of an
  /// unknown version, or when the snapshot has no objective for this place.
  @JsonKey(includeToJson: false)
  final StartingObjective? startingObjective;

  /// Whether the exercise missed its [startingObjective] (« objectif de départ
  /// non atteint »): a lower weight, or the same weight with fewer
  /// repetitions. A heavier weight never misses it, and neither does a
  /// skipped exercise. Read only, judged by the server.
  ///
  /// `null` when there is no [startingObjective] to judge against.
  @JsonKey(includeToJson: false)
  final bool? startingObjectiveMissed;

  @override
  Map<String, dynamic> toJson() => _$AmrapExerciseLogToJson(this);
}

/// A log for an 'EMOM' style exercise performance.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class EmomExerciseLog extends ExerciseLog {
  /// Creates an instance of [EmomExerciseLog].
  const EmomExerciseLog({
    required super.id,
    required super.sessionExerciseId,
    required super.exerciseName,
    required super.orderInRoundLog,
    this.exerciseId,
    required this.duration,
    required this.repsNumber,
    required this.weight,
    this.isSkipped = false,
    this.startingObjective,
    this.startingObjectiveMissed,
  });

  /// A factory for creating an [EmomExerciseLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0. The [exerciseName] is empty: the backend
  /// records the planned exercise's current name.
  factory EmomExerciseLog.forCreation({
    required int sessionExerciseId,
    required int orderInRoundLog,
    required Duration duration,
    required int repsNumber,
    required double weight,
  }) => EmomExerciseLog(
    id: 0,
    sessionExerciseId: sessionExerciseId,
    exerciseName: '',
    orderInRoundLog: orderInRoundLog,
    duration: duration,
    repsNumber: repsNumber,
    weight: weight,
  );

  /// Creates an [EmomExerciseLog] from a JSON object.
  factory EmomExerciseLog.fromJson(Map<String, dynamic> json) =>
      _$EmomExerciseLogFromJson(json);

  /// The duration of the performance.
  @DurationConverter()
  final Duration duration;

  /// The number of repetitions performed.
  final int repsNumber;

  /// The weight used, in kilograms.
  final double weight;

  /// Whether the athlete skipped this exercise: its values then hold the last
  /// target the athlete set, not a performance.
  ///
  /// Absent from older logs, which read as performed.
  @JsonKey(defaultValue: false)
  final bool isSkipped;

  @override
  @JsonKey(includeToJson: false)
  final int? exerciseId;

  /// The starting objective of this exercise's place, as the planned session
  /// snapshot holds it, read only: sent by the server, never written back.
  ///
  /// `null` when the session was recorded without a snapshot, with one of an
  /// unknown version, or when the snapshot has no objective for this place.
  @JsonKey(includeToJson: false)
  final StartingObjective? startingObjective;

  /// Whether the exercise missed its [startingObjective] (« objectif de départ
  /// non atteint »): a lower weight, or the same weight with fewer
  /// repetitions. A heavier weight never misses it, and neither does a
  /// skipped exercise. Read only, judged by the server.
  ///
  /// `null` when there is no [startingObjective] to judge against.
  @JsonKey(includeToJson: false)
  final bool? startingObjectiveMissed;

  @override
  Map<String, dynamic> toJson() => _$EmomExerciseLogToJson(this);
}

/// A log for a 'HIIT' style exercise performance.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class HiitExerciseLog extends ExerciseLog {
  /// Creates an instance of [HiitExerciseLog].
  const HiitExerciseLog({
    required super.id,
    required super.sessionExerciseId,
    required super.exerciseName,
    required super.orderInRoundLog,
    this.exerciseId,
    required this.effortDuration,
    required this.restDuration,
    required this.weight,
    this.isSkipped = false,
    this.startingObjective,
    this.startingObjectiveMissed,
  });

  /// A factory for creating a [HiitExerciseLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0. The [exerciseName] is empty: the backend
  /// records the planned exercise's current name.
  factory HiitExerciseLog.forCreation({
    required int sessionExerciseId,
    required int orderInRoundLog,
    required Duration effortDuration,
    required Duration restDuration,
    required double weight,
  }) => HiitExerciseLog(
    id: 0,
    sessionExerciseId: sessionExerciseId,
    exerciseName: '',
    orderInRoundLog: orderInRoundLog,
    effortDuration: effortDuration,
    restDuration: restDuration,
    weight: weight,
  );

  /// Creates a [HiitExerciseLog] from a JSON object.
  factory HiitExerciseLog.fromJson(Map<String, dynamic> json) =>
      _$HiitExerciseLogFromJson(json);

  /// The duration of the high-intensity effort.
  @DurationConverter()
  final Duration effortDuration;

  /// The duration of the rest period.
  @DurationConverter()
  final Duration restDuration;

  /// The weight used, in kilograms.
  final double weight;

  /// Whether the athlete skipped this exercise: its values then hold the last
  /// target the athlete set, not a performance.
  ///
  /// Absent from older logs, which read as performed.
  @JsonKey(defaultValue: false)
  final bool isSkipped;

  @override
  @JsonKey(includeToJson: false)
  final int? exerciseId;

  /// The starting objective of this exercise's place, as the planned session
  /// snapshot holds it, read only: sent by the server, never written back.
  ///
  /// `null` when the session was recorded without a snapshot, with one of an
  /// unknown version, or when the snapshot has no objective for this place.
  @JsonKey(includeToJson: false)
  final StartingObjective? startingObjective;

  /// Whether the exercise missed its [startingObjective] (« objectif de départ
  /// non atteint »): a lower weight, or the same weight with fewer
  /// repetitions. A heavier weight never misses it, and neither does a
  /// skipped exercise. Read only, judged by the server.
  ///
  /// `null` when there is no [startingObjective] to judge against.
  @JsonKey(includeToJson: false)
  final bool? startingObjectiveMissed;

  @override
  Map<String, dynamic> toJson() => _$HiitExerciseLogToJson(this);
}
