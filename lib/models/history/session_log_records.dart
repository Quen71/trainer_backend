import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';

part 'session_log_records.g.dart';

/// [json] when its [key] holds one of the [known] values the server writes,
/// otherwise `null`: a record of a kind, or a comparison with a verdict, this
/// package does not know is left out, so that a rule added on the server
/// never breaks an older app.
Map<String, dynamic>? _ifKnown(
  Object? json,
  String key,
  Iterable<String> known,
) {
  final Map<String, dynamic>? map = json as Map<String, dynamic>?;
  return map != null && known.contains(map[key]) ? map : null;
}

/// The records content of a recorded session (« contenu d'une note »),
/// computed by the backend (ADR 0005 in the app repository): the verdicts of
/// each of its exercises, decided at the date of the session against the
/// athlete's whole history in the same format.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class SessionLogRecords {
  /// Creates a [SessionLogRecords].
  const SessionLogRecords({required this.exercises, this.amrapScore});

  /// Creates a [SessionLogRecords] from a JSON object.
  factory SessionLogRecords.fromJson(Map<String, dynamic> json) =>
      _$SessionLogRecordsFromJson(json);

  /// One entry per exercise of the session, in the order of its first place;
  /// an exercise found at two places has a single entry.
  final List<ExerciseRecords> exercises;

  /// The score of an AMRAP session; `null` in the other formats.
  final AmrapScore? amrapScore;

  /// Converts this [SessionLogRecords] to a JSON object.
  Map<String, dynamic> toJson() => _$SessionLogRecordsToJson(this);
}

/// The verdicts of one exercise of a recorded session, and its Histogramme
/// des charges.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class ExerciseRecords {
  /// Creates an [ExerciseRecords].
  const ExerciseRecords({
    required this.exerciseId,
    required this.exerciseName,
    required this.records,
    this.sinceLastTime,
    required this.histogram,
    required this.hasSheet,
  });

  /// Creates an [ExerciseRecords] from a JSON object.
  ///
  /// A record of a kind, or a comparison with a verdict, this package does
  /// not know is left out, so that a rule added on the server never breaks an
  /// older app.
  factory ExerciseRecords.fromJson(Map<String, dynamic> json) =>
      _$ExerciseRecordsFromJson(<String, dynamic>{
        ...json,
        'records': (json['records'] as List<dynamic>)
            .map(
              (dynamic r) => _ifKnown(
                r,
                'kind',
                ExerciseRecordKind.values.map(
                  (ExerciseRecordKind k) => k.jsonValue,
                ),
              ),
            )
            .nonNulls
            .toList(),
        'since_last_time': _ifKnown(
          json['since_last_time'],
          'verdict',
          SinceLastTimeVerdict.values.map(
            (SinceLastTimeVerdict v) => v.jsonValue,
          ),
        ),
      });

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

  /// The exercise's whole history in the session's format, later sessions
  /// included.
  final LoadHistogram histogram;

  /// Whether the exercise has a sheet to open: not when it was performed in
  /// this session only, nor in HIIT never loaded.
  final bool hasSheet;

  /// Converts this [ExerciseRecords] to a JSON object.
  Map<String, dynamic> toJson() => _$ExerciseRecordsToJson(this);
}

/// The kind of an [ExerciseRecord].
@JsonEnum(valueField: 'jsonValue')
enum ExerciseRecordKind {
  /// The heaviest weight performed beats every earlier session of the same
  /// exercise in the same format.
  maxWeight('max_weight'),

  /// More repetitions in one element at a weight already practiced than
  /// ever at that weight, with no heavier weight ever performed with as many
  /// repetitions. At body weight (0 kg), the most repetitions in one set.
  /// Never in HIIT.
  maxRepsAtWeight('max_reps_at_weight'),

  /// Record égalé: the best element equals the record (its weight and its
  /// repetitions) after a last time below it. Doing the same performance
  /// again from one time to the next is not one.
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
    this.beatenSince,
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

  /// What has beaten this record since, in a later session of any program
  /// (« Record de l'époque »); `null` while it still holds. A max weight
  /// record is beaten by a heavier element; a repetitions record at [weight]
  /// by as many repetitions or more at that weight or a heavier one, with
  /// more of either; a record equalled by a better element, heavier or as
  /// heavy with more repetitions.
  final BeatenSince? beatenSince;

  /// Converts this [ExerciseRecord] to a JSON object.
  Map<String, dynamic> toJson() => _$ExerciseRecordToJson(this);
}

/// What has beaten a verdict of a note since its session: the verdict is
/// « de l'époque ». It carries the current record, its date and the gap.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class BeatenSince {
  /// Creates a [BeatenSince].
  const BeatenSince({
    required this.current,
    required this.sessionLogId,
    required this.startedAt,
    this.localDay,
    required this.gap,
  });

  /// Creates a [BeatenSince] from a JSON object.
  factory BeatenSince.fromJson(Map<String, dynamic> json) =>
      _$BeatenSinceFromJson(json);

  /// The current record: the best element of the later sessions beating the
  /// verdict, the heaviest, then, at equal weight, the one with the most
  /// repetitions.
  final ElementPerformance current;

  /// The first session that performed [current].
  final int sessionLogId;

  /// When the session [sessionLogId] started: the current record's date.
  final DateTime startedAt;

  /// The day kept with the session [sessionLogId], as `SessionLog.localDay`:
  /// the date on the athlete's phone when it really started, pauses included.
  /// Read back at midnight; it can differ from the day of [startedAt].
  ///
  /// `null` only from a server that does not give it yet.
  @CalendarDayConverter()
  final DateTime? localDay;

  /// [current] minus the element of the verdict: the kg gained, and the
  /// repetitions gained (negative when fewer; `null` in HIIT).
  final ElementPerformance gap;

  /// Converts this [BeatenSince] to a JSON object.
  Map<String, dynamic> toJson() => _$BeatenSinceToJson(this);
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
    this.beatenSince,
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

  /// What has beaten [current] since in the same program session, redone
  /// with a better performance (« de l'époque »): heavier with at least as
  /// many repetitions, or as heavy with more; `null` while no later time of
  /// the session did better. Another program session never beats it.
  final BeatenSince? beatenSince;

  /// Converts this [SinceLastTime] to a JSON object.
  Map<String, dynamic> toJson() => _$SinceLastTimeToJson(this);
}

/// The verdict of a [SinceLastTime]: only progress and equality are
/// verdicts, a drop is never one.
@JsonEnum(valueField: 'jsonValue')
enum SinceLastTimeVerdict {
  /// Heavier with at least as many repetitions, or the same weight with more
  /// repetitions.
  progress('progress'),

  /// The same weight and the same repetitions.
  equal('equal'),

  /// Heavier with fewer repetitions: both performances are shown, without a
  /// judgement (« 80 kg × 8 → 82,5 kg × 6 »).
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

/// What an AMRAP session accomplished (« Score AMRAP »): its rounds, then the
/// repetitions performed in its unfinished round (« 5 tours + 12 reps »).
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class AmrapScore {
  /// Creates an [AmrapScore].
  const AmrapScore({
    required this.rounds,
    required this.reps,
    this.record,
    this.sinceLastTime,
  });

  /// Creates an [AmrapScore] from a JSON object.
  ///
  /// A record of a kind, or a comparison with a verdict, this package does
  /// not know is left out.
  factory AmrapScore.fromJson(Map<String, dynamic> json) =>
      _$AmrapScoreFromJson(<String, dynamic>{
        ...json,
        'record': _ifKnown(
          json['record'],
          'kind',
          AmrapScoreRecordKind.values.map(
            (AmrapScoreRecordKind k) => k.jsonValue,
          ),
        ),
        'since_last_time': _ifKnown(
          json['since_last_time'],
          'verdict',
          AmrapScoreVerdict.values.map((AmrapScoreVerdict v) => v.jsonValue),
        ),
      });

  /// The completed rounds holding at least one performed exercise.
  final int rounds;

  /// The repetitions performed in the unfinished round; 0 without one.
  final int reps;

  /// The record this score made against the earlier times of the same
  /// program session at equal duration; `null` when it made none.
  final AmrapScoreRecord? record;

  /// The progress since the most recent of these earlier times; `null` when
  /// there is none, or the score is the same or lower.
  final AmrapScoreSinceLastTime? sinceLastTime;

  /// Converts this [AmrapScore] to a JSON object.
  Map<String, dynamic> toJson() => _$AmrapScoreToJson(this);
}

/// A score of an AMRAP session: its rounds, then the repetitions of its
/// unfinished round. More rounds wins, then, at equal rounds, more
/// repetitions.
@JsonSerializable(fieldRename: FieldRename.snake)
class AmrapScoreValue {
  /// Creates an [AmrapScoreValue].
  const AmrapScoreValue({required this.rounds, required this.reps});

  /// Creates an [AmrapScoreValue] from a JSON object.
  factory AmrapScoreValue.fromJson(Map<String, dynamic> json) =>
      _$AmrapScoreValueFromJson(json);

  /// The completed rounds.
  final int rounds;

  /// The repetitions performed in the unfinished round.
  final int reps;

  /// Converts this [AmrapScoreValue] to a JSON object.
  Map<String, dynamic> toJson() => _$AmrapScoreValueToJson(this);
}

/// The kind of an [AmrapScoreRecord].
@JsonEnum(valueField: 'jsonValue')
enum AmrapScoreRecordKind {
  /// The score beats every earlier time of the same program session at
  /// equal duration.
  maxScore('max_score'),

  /// Record égalé: the score equals the best earlier time after a most
  /// recent time below it.
  equalled('equalled');

  const AmrapScoreRecordKind(this.jsonValue);

  /// The kind as the server writes it.
  final String jsonValue;
}

/// A record made by the score of an AMRAP session, against the earlier times
/// of the same program session at equal duration, according to the planned
/// session snapshot. Never the first time.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class AmrapScoreRecord {
  /// Creates an [AmrapScoreRecord].
  const AmrapScoreRecord({required this.kind, this.previous, this.beatenSince});

  /// Creates an [AmrapScoreRecord] from a JSON object.
  factory AmrapScoreRecord.fromJson(Map<String, dynamic> json) =>
      _$AmrapScoreRecordFromJson(json);

  /// What the record is.
  final AmrapScoreRecordKind kind;

  /// The best earlier score, which the score beats; `null` for
  /// [AmrapScoreRecordKind.equalled], which beats nothing.
  final AmrapScoreValue? previous;

  /// What has beaten the score since (« Record de l'époque »): a better
  /// score at a later time of the same program session at equal duration;
  /// `null` while none did better.
  final AmrapScoreBeatenSince? beatenSince;

  /// Converts this [AmrapScoreRecord] to a JSON object.
  Map<String, dynamic> toJson() => _$AmrapScoreRecordToJson(this);
}

/// The score of an AMRAP session compared with the most recent earlier time
/// of the same program session at equal duration.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class AmrapScoreSinceLastTime {
  /// Creates an [AmrapScoreSinceLastTime].
  const AmrapScoreSinceLastTime({
    required this.verdict,
    required this.previous,
    this.beatenSince,
  });

  /// Creates an [AmrapScoreSinceLastTime] from a JSON object.
  factory AmrapScoreSinceLastTime.fromJson(Map<String, dynamic> json) =>
      _$AmrapScoreSinceLastTimeFromJson(json);

  /// How the score compares with [previous].
  final AmrapScoreVerdict verdict;

  /// The score of the most recent earlier time.
  final AmrapScoreValue previous;

  /// What has beaten the score since (« de l'époque »): a better score at a
  /// later time of the same program session at equal duration; `null` while
  /// none did better.
  final AmrapScoreBeatenSince? beatenSince;

  /// Converts this [AmrapScoreSinceLastTime] to a JSON object.
  Map<String, dynamic> toJson() => _$AmrapScoreSinceLastTimeToJson(this);
}

/// What has beaten the score of an AMRAP session since: its verdicts are
/// « de l'époque ». It carries the current best score, its date and the gap.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class AmrapScoreBeatenSince {
  /// Creates an [AmrapScoreBeatenSince].
  const AmrapScoreBeatenSince({
    required this.current,
    required this.sessionLogId,
    required this.startedAt,
    this.localDay,
    required this.gap,
  });

  /// Creates an [AmrapScoreBeatenSince] from a JSON object.
  factory AmrapScoreBeatenSince.fromJson(Map<String, dynamic> json) =>
      _$AmrapScoreBeatenSinceFromJson(json);

  /// The best score of the later times of the same program session at equal
  /// duration: the most rounds, then the most repetitions.
  final AmrapScoreValue current;

  /// The first session that scored [current].
  final int sessionLogId;

  /// When the session [sessionLogId] started: the current score's date.
  final DateTime startedAt;

  /// The day kept with the session [sessionLogId], as `SessionLog.localDay`:
  /// the date on the athlete's phone when it really started, pauses included.
  /// Read back at midnight; it can differ from the day of [startedAt].
  ///
  /// `null` only from a server that does not give it yet.
  @CalendarDayConverter()
  final DateTime? localDay;

  /// [current] minus the session's score: the rounds gained, and the
  /// repetitions gained (negative when fewer).
  final AmrapScoreValue gap;

  /// Converts this [AmrapScoreBeatenSince] to a JSON object.
  Map<String, dynamic> toJson() => _$AmrapScoreBeatenSinceToJson(this);
}

/// The verdict of an [AmrapScoreSinceLastTime]: only progress is a verdict;
/// the same score, or a lower one, is none.
@JsonEnum(valueField: 'jsonValue')
enum AmrapScoreVerdict {
  /// More rounds, or as many rounds with more repetitions.
  progress('progress');

  const AmrapScoreVerdict(this.jsonValue);

  /// The verdict as the server writes it.
  final String jsonValue;
}

/// What the bars of a [LoadHistogram] measure.
enum LoadHistogramUnit {
  /// The weight in kg: [LoadHistogramSession.value] is the max weight and
  /// [LoadHistogramSession.volume] the volume. Body-weight sessions are bars
  /// at 0 kg.
  @JsonValue('weight')
  weight,

  /// The repetitions, while the exercise was only ever performed at body
  /// weight: [LoadHistogramSession.value] is the most repetitions in one
  /// element and [LoadHistogramSession.volume] the total repetitions.
  @JsonValue('reps')
  reps,
}

/// The Histogramme des charges of an exercise in one format: one entry per
/// recorded session where the athlete performed it, from the first to the
/// most recent, sessions after the note's included, whatever their program.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class LoadHistogram {
  /// Creates a [LoadHistogram].
  const LoadHistogram({
    required this.unit,
    this.currentRecord,
    required this.sessions,
  });

  /// Creates a [LoadHistogram] from a JSON object.
  factory LoadHistogram.fromJson(Map<String, dynamic> json) =>
      _$LoadHistogramFromJson(json);

  /// What the bars measure, the same over the whole history.
  final LoadHistogramUnit unit;

  /// The best element of the whole history, for the record's dotted line;
  /// `null` when the exercise was never performed in this format.
  final HistogramRecord? currentRecord;

  /// The sessions, oldest first; empty when the exercise was never performed
  /// in this format.
  final List<LoadHistogramSession> sessions;

  /// Converts this [LoadHistogram] to a JSON object.
  Map<String, dynamic> toJson() => _$LoadHistogramToJson(this);
}

/// The current record of a [LoadHistogram]: the best element of the whole
/// history, the heaviest, then, at equal weight, the one with the most
/// repetitions.
@JsonSerializable(fieldRename: FieldRename.snake)
class HistogramRecord {
  /// Creates a [HistogramRecord].
  const HistogramRecord({required this.value, required this.weight, this.reps});

  /// Creates a [HistogramRecord] from a JSON object.
  factory HistogramRecord.fromJson(Map<String, dynamic> json) =>
      _$HistogramRecordFromJson(json);

  /// The record in the histogram's unit: its weight, or its repetitions.
  final double value;

  /// The weight in kg; 0 at body weight.
  final double weight;

  /// The repetitions; `null` in HIIT, which records none.
  final int? reps;

  /// Converts this [HistogramRecord] to a JSON object.
  Map<String, dynamic> toJson() => _$HistogramRecordToJson(this);
}

/// The star of a [LoadHistogramSession] that made a record.
enum LoadHistogramStar {
  /// A record of the session still holds.
  @JsonValue('full')
  full,

  /// Every record of the session has been beaten since.
  @JsonValue('empty')
  empty,
}

/// One session of a [LoadHistogram]: one bar.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class LoadHistogramSession {
  /// Creates a [LoadHistogramSession].
  const LoadHistogramSession({
    required this.sessionLogId,
    required this.startedAt,
    this.localDay,
    required this.sessionName,
    required this.isSameSession,
    required this.value,
    this.volume,
    this.star,
    required this.elements,
  });

  /// Creates a [LoadHistogramSession] from a JSON object.
  factory LoadHistogramSession.fromJson(Map<String, dynamic> json) =>
      _$LoadHistogramSessionFromJson(json);

  /// The recorded session.
  final int sessionLogId;

  /// When the session started.
  final DateTime startedAt;

  /// The day kept with the session, as `SessionLog.localDay`: the date on the
  /// athlete's phone when it really started, pauses included. Read back at
  /// midnight; it can differ from the day of [startedAt].
  ///
  /// `null` only from a server that does not give it yet.
  @CalendarDayConverter()
  final DateTime? localDay;

  /// The session's name, as it was when recorded.
  final String sessionName;

  /// Whether it is the note's program session (a full bar, the others paler);
  /// the note itself always is.
  final bool isSameSession;

  /// The bar, in the histogram's unit: the max weight, or the most
  /// repetitions in one element.
  final double value;

  /// The volume in kg, or the total repetitions in [LoadHistogramUnit.reps];
  /// `null` in HIIT, which records no repetitions.
  final double? volume;

  /// The star of a session that made a record; `null` when it made none.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final LoadHistogramStar? star;

  /// Every element of the exercise the athlete performed in the session, in
  /// order: sets, EMOM intervals, AMRAP passes or HIIT efforts.
  final List<HistogramElement> elements;

  /// Converts this [LoadHistogramSession] to a JSON object.
  Map<String, dynamic> toJson() => _$LoadHistogramSessionToJson(this);
}

/// An element of a [LoadHistogramSession]: a set, an EMOM interval, an AMRAP
/// pass or a HIIT effort.
@JsonSerializable(fieldRename: FieldRename.snake)
class HistogramElement {
  /// Creates a [HistogramElement].
  const HistogramElement({
    required this.weight,
    this.reps,
    required this.roundNumber,
    required this.orderInRoundLog,
    this.setNumber,
  });

  /// Creates a [HistogramElement] from a JSON object.
  factory HistogramElement.fromJson(Map<String, dynamic> json) =>
      _$HistogramElementFromJson(json);

  /// The weight in kg; 0 at body weight.
  final double weight;

  /// The repetitions; `null` in HIIT, which records none.
  final int? reps;

  /// The round of the element.
  final int roundNumber;

  /// The place of the exercise in its round, as in [RecordPosition]: it tells
  /// apart the sets of two places of one exercise.
  final int orderInRoundLog;

  /// The set's number in its exercise, as recorded; `null` outside sets.
  final int? setNumber;

  /// Converts this [HistogramElement] to a JSON object.
  Map<String, dynamic> toJson() => _$HistogramElementToJson(this);
}
