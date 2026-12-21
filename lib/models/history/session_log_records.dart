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
  });

  /// Creates an [ExerciseRecords] from a JSON object.
  ///
  /// A record of a kind this package does not know is left out, so that a
  /// rule added on the server never breaks an older app.
  factory ExerciseRecords.fromJson(Map<String, dynamic> json) =>
      _$ExerciseRecordsFromJson(<String, dynamic>{
        ...json,
        'records': (json['records'] as List<dynamic>)
            .where(
              (dynamic r) => ExerciseRecordKind.values.any(
                (ExerciseRecordKind k) =>
                    k.jsonValue == (r as Map<String, dynamic>)['kind'],
              ),
            )
            .toList(),
      });

  /// The athlete's exercise.
  final int exerciseId;

  /// The exercise name on the day of the session.
  final String exerciseName;

  /// The records the session made for this exercise; empty when it made none.
  final List<ExerciseRecord> records;

  /// Converts this [ExerciseRecords] to a JSON object.
  Map<String, dynamic> toJson() => _$ExerciseRecordsToJson(this);
}

/// The kind of an [ExerciseRecord].
enum ExerciseRecordKind {
  /// The heaviest weight performed beats every earlier session of the same
  /// exercise in the same format.
  @JsonValue('max_weight')
  maxWeight('max_weight');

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
    required this.previous,
    required this.position,
  });

  /// Creates an [ExerciseRecord] from a JSON object.
  factory ExerciseRecord.fromJson(Map<String, dynamic> json) =>
      _$ExerciseRecordFromJson(json);

  /// What the record is about.
  final ExerciseRecordKind kind;

  /// The value reached in this session: for [ExerciseRecordKind.maxWeight],
  /// the weight in kg.
  final double value;

  /// The best value of the earlier sessions, which [value] beats.
  final double previous;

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
