import 'package:json_annotation/json_annotation.dart';

part 'session_log_records.g.dart';

/// The records content of a recorded session (« contenu d'une note »),
/// computed by the backend (ADR 0005 in the app repository): the verdicts of
/// each of its exercises, decided at the date of the session against the
/// athlete's whole history in the same format.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class SessionLogRecords {
  /// Creates a [SessionLogRecords].
  const SessionLogRecords({required this.exercises});

  /// Creates a [SessionLogRecords] from a JSON object.
  factory SessionLogRecords.fromJson(Map<String, dynamic> json) =>
      _$SessionLogRecordsFromJson(json);

  /// One entry per exercise of the session, in the order of its first place;
  /// an exercise found at two places has a single entry.
  final List<ExerciseRecords> exercises;

  /// Converts this [SessionLogRecords] to a JSON object.
  Map<String, dynamic> toJson() => _$SessionLogRecordsToJson(this);
}

/// The verdicts of one exercise of a recorded session.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class ExerciseRecords {
  /// Creates an [ExerciseRecords].
  const ExerciseRecords({
    required this.exerciseId,
    required this.exerciseName,
    required this.records,
    this.sinceLastTime,
  });

  /// Creates an [ExerciseRecords] from a JSON object.
  ///
  /// A record of a kind, or a comparison with a verdict, this package does
  /// not know is left out, so that a rule added on the server never breaks an
  /// older app.
  factory ExerciseRecords.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? sinceLastTime =
        json['since_last_time'] as Map<String, dynamic>?;
    return _$ExerciseRecordsFromJson(<String, dynamic>{
      ...json,
      'records': (json['records'] as List<dynamic>)
          .where(
            (dynamic r) => ExerciseRecordKind.values.any(
              (ExerciseRecordKind k) =>
                  k.jsonValue == (r as Map<String, dynamic>)['kind'],
            ),
          )
          .toList(),
      'since_last_time':
          sinceLastTime != null &&
              SinceLastTimeVerdict.values.any(
                (SinceLastTimeVerdict v) =>
                    v.jsonValue == sinceLastTime['verdict'],
              )
          ? sinceLastTime
          : null,
    });
  }

  /// The athlete's exercise.
  final int exerciseId;

  /// The exercise name on the day of the session.
  final String exerciseName;

  /// The records the session made for this exercise; empty when it made none.
  final List<ExerciseRecord> records;

  /// The progress or the equality since the last time (« la dernière fois »)
  /// the athlete performed this exercise in the same program session; `null`
  /// when there is no last time or the session did worse.
  final SinceLastTime? sinceLastTime;

  /// Converts this [ExerciseRecords] to a JSON object.
  Map<String, dynamic> toJson() => _$ExerciseRecordsToJson(this);
}

/// The kind of an [ExerciseRecord].
enum ExerciseRecordKind {
  /// The heaviest weight performed beats every earlier session of the same
  /// exercise in the same format.
  @JsonValue('max_weight')
  maxWeight('max_weight'),

  /// More repetitions in one element at a weight already practiced than
  /// ever at that weight, with no heavier weight ever performed with as many
  /// repetitions. At body weight (0 kg), the most repetitions in one set.
  /// Never in HIIT.
  @JsonValue('max_reps_at_weight')
  maxRepsAtWeight('max_reps_at_weight'),

  /// Record égalé: the best element equals the record (its weight and its
  /// repetitions) after a last time below it. Doing the same performance
  /// again from one time to the next is not one.
  @JsonValue('equalled')
  equalled('equalled');

  const ExerciseRecordKind(this.jsonValue);

  /// The kind as the server writes it.
  final String jsonValue;
}

/// A record made by a recorded session for one exercise.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class ExerciseRecord {
  /// Creates an [ExerciseRecord].
  const ExerciseRecord({
    required this.kind,
    required this.value,
    required this.weight,
    required this.isMain,
    this.previous,
    required this.position,
    this.reps,
  });

  /// Creates an [ExerciseRecord] from a JSON object.
  factory ExerciseRecord.fromJson(Map<String, dynamic> json) =>
      _$ExerciseRecordFromJson(json);

  /// What the record is about.
  final ExerciseRecordKind kind;

  /// The value reached in this session: for [ExerciseRecordKind.maxWeight],
  /// the weight in kg; for [ExerciseRecordKind.maxRepsAtWeight], the
  /// repetitions at [weight]; for [ExerciseRecordKind.equalled], the weight
  /// in kg of the record equalled.
  final double value;

  /// The best value of the earlier sessions, which [value] beats; `null` for
  /// [ExerciseRecordKind.equalled], which beats nothing.
  final double? previous;

  /// The weight in kg of the element that made the record; 0 at body weight.
  final double weight;

  /// The repetitions of the element that made the record; `null` in HIIT,
  /// which records none.
  final int? reps;

  /// Whether this is the main record of its exercise: the max weight record,
  /// otherwise the repetitions record at the heaviest weight. A record
  /// equalled never is. At most one record of an exercise is the main one.
  final bool isMain;

  /// Where in the session the record was made.
  final RecordPosition position;

  /// Converts this [ExerciseRecord] to a JSON object.
  Map<String, dynamic> toJson() => _$ExerciseRecordToJson(this);
}

/// The element of a recorded session that made a verdict: a set, an AMRAP
/// pass, an EMOM interval or a HIIT effort, found by its round, its place in
/// the round and, for a set, its number.
@JsonSerializable(fieldRename: FieldRename.snake)
class RecordPosition {
  /// Creates a [RecordPosition].
  const RecordPosition({
    required this.roundNumber,
    required this.orderInRoundLog,
    this.setNumber,
  });

  /// Creates a [RecordPosition] from a JSON object.
  factory RecordPosition.fromJson(Map<String, dynamic> json) =>
      _$RecordPositionFromJson(json);

  /// The round of the element.
  final int roundNumber;

  /// The place of the exercise in its round.
  final int orderInRoundLog;

  /// The set's number in its exercise, as recorded; `null` outside sets.
  final int? setNumber;

  /// Converts this [RecordPosition] to a JSON object.
  Map<String, dynamic> toJson() => _$RecordPositionToJson(this);
}

/// The best element of an exercise in a recorded session compared with its
/// best element the last time (« la dernière fois ») the athlete performed it
/// in the same program session. The best element is the heaviest, then, at
/// equal weight, the one with the most repetitions.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class SinceLastTime {
  /// Creates a [SinceLastTime].
  const SinceLastTime({
    required this.verdict,
    required this.previous,
    required this.current,
    required this.position,
  });

  /// Creates a [SinceLastTime] from a JSON object.
  factory SinceLastTime.fromJson(Map<String, dynamic> json) =>
      _$SinceLastTimeFromJson(json);

  /// How [current] compares with [previous].
  final SinceLastTimeVerdict verdict;

  /// The best element of the last time.
  final ElementPerformance previous;

  /// The best element of this session.
  final ElementPerformance current;

  /// Where in the session [current] was performed.
  final RecordPosition position;

  /// Converts this [SinceLastTime] to a JSON object.
  Map<String, dynamic> toJson() => _$SinceLastTimeToJson(this);
}

/// The verdict of a [SinceLastTime]: only progress and equality are
/// verdicts, a drop is never one.
enum SinceLastTimeVerdict {
  /// Heavier with at least as many repetitions, or the same weight with more
  /// repetitions.
  @JsonValue('progress')
  progress('progress'),

  /// The same weight and the same repetitions.
  @JsonValue('equal')
  equal('equal'),

  /// Heavier with fewer repetitions: both performances are shown, without a
  /// judgement (« 80 kg × 8 → 82,5 kg × 6 »).
  @JsonValue('heavier_fewer_reps')
  heavierWithFewerReps('heavier_fewer_reps');

  const SinceLastTimeVerdict(this.jsonValue);

  /// The verdict as the server writes it.
  final String jsonValue;
}

/// What the athlete performed in one element: a set, an EMOM interval, an
/// AMRAP pass or a HIIT effort.
@JsonSerializable(fieldRename: FieldRename.snake)
class ElementPerformance {
  /// Creates an [ElementPerformance].
  const ElementPerformance({required this.weight, this.reps});

  /// Creates an [ElementPerformance] from a JSON object.
  factory ElementPerformance.fromJson(Map<String, dynamic> json) =>
      _$ElementPerformanceFromJson(json);

  /// The weight in kg; 0 at body weight.
  final double weight;

  /// The repetitions; `null` in HIIT, which records none.
  final int? reps;

  /// Converts this [ElementPerformance] to a JSON object.
  Map<String, dynamic> toJson() => _$ElementPerformanceToJson(this);
}
