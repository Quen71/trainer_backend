import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';
import 'package:trainer_backend/models/history/session_log_records.dart';
import 'package:trainer_backend/models/training/converters/duration_converter.dart';

part 'latest_training.g.dart';

/// What the You screen shows of the athlete's latest training
/// (« Dernièrement »): the last session and the last record, within the
/// history their offer gives access to.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class LatestTraining {
  /// Creates a [LatestTraining].
  const LatestTraining({
    this.session,
    required this.isSessionHidden,
    this.record,
  });

  /// Creates a [LatestTraining] from a JSON object.
  factory LatestTraining.fromJson(Map<String, dynamic> json) =>
      _$LatestTrainingFromJson(json);

  /// The last session holding at least one performed element; `null` when
  /// there is none, or when the offer hides it ([isSessionHidden]).
  final LatestSession? session;

  /// Whether there is a last session, older than the history the athlete's
  /// offer gives access to: the server says only that it exists.
  final bool isSessionHidden;

  /// The last record; `null` when the athlete has none, or when the offer
  /// hides it, which the server does not tell.
  @JsonKey(fromJson: LatestRecord.fromJsonIfKnown)
  final LatestRecord? record;

  /// Converts this [LatestTraining] to a JSON object.
  Map<String, dynamic> toJson() => _$LatestTrainingToJson(this);
}

/// The last session of the athlete, with what is needed to name it and to
/// open its note.
@JsonSerializable(fieldRename: FieldRename.snake)
class LatestSession {
  /// Creates a [LatestSession].
  const LatestSession({
    required this.sessionLogId,
    required this.sessionName,
    required this.localDay,
    required this.duration,
  });

  /// Creates a [LatestSession] from a JSON object.
  factory LatestSession.fromJson(Map<String, dynamic> json) =>
      _$LatestSessionFromJson(json);

  /// The note of the session.
  final int sessionLogId;

  /// The session name on the day it was done.
  final String sessionName;

  /// The day kept with the session, as `SessionLog.localDay`.
  @CalendarDayConverter()
  final DateTime localDay;

  /// The active time of the session, pauses left out.
  @DurationConverter()
  final Duration duration;

  /// Converts this [LatestSession] to a JSON object.
  Map<String, dynamic> toJson() => _$LatestSessionToJson(this);
}

/// The last record of the athlete: the one record shown of the last session
/// that made any. The AMRAP score first ([LatestAmrapRecord]), otherwise a
/// max weight, otherwise repetitions at a weight ([LatestExerciseRecord]); at
/// equality, the first exercise of the session. A record equalled never
/// counts.
sealed class LatestRecord {
  /// Creates a [LatestRecord].
  const LatestRecord({
    required this.sessionLogId,
    required this.sessionName,
    required this.localDay,
  });

  /// Creates the [LatestRecord] of the kind [json] holds, or `null` without a
  /// record or for a kind this package does not know, so that a rule added on
  /// the server never breaks an older app.
  static LatestRecord? fromJsonIfKnown(Map<String, dynamic>? json) =>
      switch (json?['kind']) {
        LatestAmrapRecord.jsonKind => LatestAmrapRecord.fromJson(json!),
        final String kind
            when ExerciseRecordKind.values.any(
              (ExerciseRecordKind k) => k.jsonValue == kind,
            ) =>
          LatestExerciseRecord.fromJson(json!),
        _ => null,
      };

  /// The note of the session that made the record.
  final int sessionLogId;

  /// The name of that session on the day it was done.
  final String sessionName;

  /// The day kept with that session, as `SessionLog.localDay`.
  @CalendarDayConverter()
  final DateTime localDay;

  /// Converts this [LatestRecord] to a JSON object.
  Map<String, dynamic> toJson();
}

/// A last record made by one exercise.
@JsonSerializable(fieldRename: FieldRename.snake)
class LatestExerciseRecord extends LatestRecord {
  /// Creates a [LatestExerciseRecord].
  const LatestExerciseRecord({
    required super.sessionLogId,
    required super.sessionName,
    required super.localDay,
    required this.kind,
    required this.exerciseId,
    required this.exerciseName,
    required this.value,
    required this.weight,
    this.reps,
  });

  /// Creates a [LatestExerciseRecord] from a JSON object.
  factory LatestExerciseRecord.fromJson(Map<String, dynamic> json) =>
      _$LatestExerciseRecordFromJson(json);

  /// What the record is about; never [ExerciseRecordKind.equalled].
  final ExerciseRecordKind kind;

  /// The athlete's exercise.
  final int exerciseId;

  /// The exercise name on the day of the session.
  final String exerciseName;

  /// The value reached, as [ExerciseRecord.value]: the weight in kg for
  /// [ExerciseRecordKind.maxWeight], the repetitions at [weight] for
  /// [ExerciseRecordKind.maxRepsAtWeight].
  final double value;

  /// The weight in kg of the element that made the record; 0 at body weight.
  final double weight;

  /// The repetitions of the element that made the record; `null` in HIIT,
  /// which records none.
  final int? reps;

  @override
  Map<String, dynamic> toJson() => _$LatestExerciseRecordToJson(this);
}

/// A last record made by the score of an AMRAP session. It has no exercise:
/// [sessionName] names it.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class LatestAmrapRecord extends LatestRecord {
  /// Creates a [LatestAmrapRecord].
  const LatestAmrapRecord({
    required super.sessionLogId,
    required super.sessionName,
    required super.localDay,
    required this.score,
  });

  /// Creates a [LatestAmrapRecord] from a JSON object.
  factory LatestAmrapRecord.fromJson(Map<String, dynamic> json) =>
      _$LatestAmrapRecordFromJson(json);

  /// The kind of this record as the server writes it.
  static const String jsonKind = 'max_score';

  /// The score that made the record.
  final AmrapScoreValue score;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
    'kind': jsonKind,
    ..._$LatestAmrapRecordToJson(this),
  };
}
