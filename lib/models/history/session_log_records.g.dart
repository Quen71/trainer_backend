// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_log_records.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SessionLogRecords _$SessionLogRecordsFromJson(Map<String, dynamic> json) =>
    SessionLogRecords(
      exercises: (json['exercises'] as List<dynamic>)
          .map((e) => ExerciseRecords.fromJson(e as Map<String, dynamic>))
          .toList(),
      amrapScore: json['amrap_score'] == null
          ? null
          : AmrapScore.fromJson(json['amrap_score'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$SessionLogRecordsToJson(SessionLogRecords instance) =>
    <String, dynamic>{
      'exercises': instance.exercises.map((e) => e.toJson()).toList(),
      'amrap_score': instance.amrapScore?.toJson(),
    };

ExerciseRecords _$ExerciseRecordsFromJson(
  Map<String, dynamic> json,
) => ExerciseRecords(
  exerciseId: (json['exercise_id'] as num).toInt(),
  exerciseName: json['exercise_name'] as String,
  records: (json['records'] as List<dynamic>)
      .map((e) => ExerciseRecord.fromJson(e as Map<String, dynamic>))
      .toList(),
  sinceLastTime: json['since_last_time'] == null
      ? null
      : SinceLastTime.fromJson(json['since_last_time'] as Map<String, dynamic>),
  histogram: LoadHistogram.fromJson(json['histogram'] as Map<String, dynamic>),
  hasSheet: json['has_sheet'] as bool,
);

Map<String, dynamic> _$ExerciseRecordsToJson(ExerciseRecords instance) =>
    <String, dynamic>{
      'exercise_id': instance.exerciseId,
      'exercise_name': instance.exerciseName,
      'records': instance.records.map((e) => e.toJson()).toList(),
      'since_last_time': instance.sinceLastTime?.toJson(),
      'histogram': instance.histogram.toJson(),
      'has_sheet': instance.hasSheet,
    };

ExerciseRecord _$ExerciseRecordFromJson(Map<String, dynamic> json) =>
    ExerciseRecord(
      kind: $enumDecode(_$ExerciseRecordKindEnumMap, json['kind']),
      value: (json['value'] as num).toDouble(),
      weight: (json['weight'] as num).toDouble(),
      isMain: json['is_main'] as bool,
      previous: (json['previous'] as num?)?.toDouble(),
      position: RecordPosition.fromJson(
        json['position'] as Map<String, dynamic>,
      ),
      reps: (json['reps'] as num?)?.toInt(),
      beatenSince: json['beaten_since'] == null
          ? null
          : BeatenSince.fromJson(json['beaten_since'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$ExerciseRecordToJson(ExerciseRecord instance) =>
    <String, dynamic>{
      'kind': _$ExerciseRecordKindEnumMap[instance.kind]!,
      'value': instance.value,
      'previous': instance.previous,
      'weight': instance.weight,
      'reps': instance.reps,
      'is_main': instance.isMain,
      'position': instance.position.toJson(),
      'beaten_since': instance.beatenSince?.toJson(),
    };

const _$ExerciseRecordKindEnumMap = {
  ExerciseRecordKind.maxWeight: 'max_weight',
  ExerciseRecordKind.maxRepsAtWeight: 'max_reps_at_weight',
  ExerciseRecordKind.equalled: 'equalled',
};

BeatenSince _$BeatenSinceFromJson(Map<String, dynamic> json) => BeatenSince(
  current: ElementPerformance.fromJson(json['current'] as Map<String, dynamic>),
  sessionLogId: (json['session_log_id'] as num).toInt(),
  startedAt: DateTime.parse(json['started_at'] as String),
  localDay: _$JsonConverterFromJson<String, DateTime>(
    json['local_day'],
    const CalendarDayConverter().fromJson,
  ),
  gap: ElementPerformance.fromJson(json['gap'] as Map<String, dynamic>),
);

Map<String, dynamic> _$BeatenSinceToJson(BeatenSince instance) =>
    <String, dynamic>{
      'current': instance.current.toJson(),
      'session_log_id': instance.sessionLogId,
      'started_at': instance.startedAt.toIso8601String(),
      'local_day': _$JsonConverterToJson<String, DateTime>(
        instance.localDay,
        const CalendarDayConverter().toJson,
      ),
      'gap': instance.gap.toJson(),
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

RecordPosition _$RecordPositionFromJson(Map<String, dynamic> json) =>
    RecordPosition(
      roundNumber: (json['round_number'] as num).toInt(),
      orderInRoundLog: (json['order_in_round_log'] as num).toInt(),
      setNumber: (json['set_number'] as num?)?.toInt(),
    );

Map<String, dynamic> _$RecordPositionToJson(RecordPosition instance) =>
    <String, dynamic>{
      'round_number': instance.roundNumber,
      'order_in_round_log': instance.orderInRoundLog,
      'set_number': instance.setNumber,
    };

SinceLastTime _$SinceLastTimeFromJson(
  Map<String, dynamic> json,
) => SinceLastTime(
  verdict: $enumDecode(_$SinceLastTimeVerdictEnumMap, json['verdict']),
  previous: ElementPerformance.fromJson(
    json['previous'] as Map<String, dynamic>,
  ),
  current: ElementPerformance.fromJson(json['current'] as Map<String, dynamic>),
  position: RecordPosition.fromJson(json['position'] as Map<String, dynamic>),
  beatenSince: json['beaten_since'] == null
      ? null
      : BeatenSince.fromJson(json['beaten_since'] as Map<String, dynamic>),
);

Map<String, dynamic> _$SinceLastTimeToJson(SinceLastTime instance) =>
    <String, dynamic>{
      'verdict': _$SinceLastTimeVerdictEnumMap[instance.verdict]!,
      'previous': instance.previous.toJson(),
      'current': instance.current.toJson(),
      'position': instance.position.toJson(),
      'beaten_since': instance.beatenSince?.toJson(),
    };

const _$SinceLastTimeVerdictEnumMap = {
  SinceLastTimeVerdict.progress: 'progress',
  SinceLastTimeVerdict.equal: 'equal',
  SinceLastTimeVerdict.heavierWithFewerReps: 'heavier_fewer_reps',
};

ElementPerformance _$ElementPerformanceFromJson(Map<String, dynamic> json) =>
    ElementPerformance(
      weight: (json['weight'] as num).toDouble(),
      reps: (json['reps'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ElementPerformanceToJson(ElementPerformance instance) =>
    <String, dynamic>{'weight': instance.weight, 'reps': instance.reps};

AmrapScore _$AmrapScoreFromJson(Map<String, dynamic> json) => AmrapScore(
  rounds: (json['rounds'] as num).toInt(),
  reps: (json['reps'] as num).toInt(),
  record: json['record'] == null
      ? null
      : AmrapScoreRecord.fromJson(json['record'] as Map<String, dynamic>),
  sinceLastTime: json['since_last_time'] == null
      ? null
      : AmrapScoreSinceLastTime.fromJson(
          json['since_last_time'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$AmrapScoreToJson(AmrapScore instance) =>
    <String, dynamic>{
      'rounds': instance.rounds,
      'reps': instance.reps,
      'record': instance.record?.toJson(),
      'since_last_time': instance.sinceLastTime?.toJson(),
    };

AmrapScoreValue _$AmrapScoreValueFromJson(Map<String, dynamic> json) =>
    AmrapScoreValue(
      rounds: (json['rounds'] as num).toInt(),
      reps: (json['reps'] as num).toInt(),
    );

Map<String, dynamic> _$AmrapScoreValueToJson(AmrapScoreValue instance) =>
    <String, dynamic>{'rounds': instance.rounds, 'reps': instance.reps};

AmrapScoreRecord _$AmrapScoreRecordFromJson(Map<String, dynamic> json) =>
    AmrapScoreRecord(
      kind: $enumDecode(_$AmrapScoreRecordKindEnumMap, json['kind']),
      previous: json['previous'] == null
          ? null
          : AmrapScoreValue.fromJson(json['previous'] as Map<String, dynamic>),
      beatenSince: json['beaten_since'] == null
          ? null
          : AmrapScoreBeatenSince.fromJson(
              json['beaten_since'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$AmrapScoreRecordToJson(AmrapScoreRecord instance) =>
    <String, dynamic>{
      'kind': _$AmrapScoreRecordKindEnumMap[instance.kind]!,
      'previous': instance.previous?.toJson(),
      'beaten_since': instance.beatenSince?.toJson(),
    };

const _$AmrapScoreRecordKindEnumMap = {
  AmrapScoreRecordKind.maxScore: 'max_score',
  AmrapScoreRecordKind.equalled: 'equalled',
};

AmrapScoreSinceLastTime _$AmrapScoreSinceLastTimeFromJson(
  Map<String, dynamic> json,
) => AmrapScoreSinceLastTime(
  verdict: $enumDecode(_$AmrapScoreVerdictEnumMap, json['verdict']),
  previous: AmrapScoreValue.fromJson(json['previous'] as Map<String, dynamic>),
  beatenSince: json['beaten_since'] == null
      ? null
      : AmrapScoreBeatenSince.fromJson(
          json['beaten_since'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$AmrapScoreSinceLastTimeToJson(
  AmrapScoreSinceLastTime instance,
) => <String, dynamic>{
  'verdict': _$AmrapScoreVerdictEnumMap[instance.verdict]!,
  'previous': instance.previous.toJson(),
  'beaten_since': instance.beatenSince?.toJson(),
};

const _$AmrapScoreVerdictEnumMap = {AmrapScoreVerdict.progress: 'progress'};

AmrapScoreBeatenSince _$AmrapScoreBeatenSinceFromJson(
  Map<String, dynamic> json,
) => AmrapScoreBeatenSince(
  current: AmrapScoreValue.fromJson(json['current'] as Map<String, dynamic>),
  sessionLogId: (json['session_log_id'] as num).toInt(),
  startedAt: DateTime.parse(json['started_at'] as String),
  localDay: _$JsonConverterFromJson<String, DateTime>(
    json['local_day'],
    const CalendarDayConverter().fromJson,
  ),
  gap: AmrapScoreValue.fromJson(json['gap'] as Map<String, dynamic>),
);

Map<String, dynamic> _$AmrapScoreBeatenSinceToJson(
  AmrapScoreBeatenSince instance,
) => <String, dynamic>{
  'current': instance.current.toJson(),
  'session_log_id': instance.sessionLogId,
  'started_at': instance.startedAt.toIso8601String(),
  'local_day': _$JsonConverterToJson<String, DateTime>(
    instance.localDay,
    const CalendarDayConverter().toJson,
  ),
  'gap': instance.gap.toJson(),
};

LoadHistogram _$LoadHistogramFromJson(Map<String, dynamic> json) =>
    LoadHistogram(
      unit: $enumDecode(_$LoadHistogramUnitEnumMap, json['unit']),
      currentRecord: json['current_record'] == null
          ? null
          : HistogramRecord.fromJson(
              json['current_record'] as Map<String, dynamic>,
            ),
      sessions: (json['sessions'] as List<dynamic>)
          .map((e) => LoadHistogramSession.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$LoadHistogramToJson(LoadHistogram instance) =>
    <String, dynamic>{
      'unit': _$LoadHistogramUnitEnumMap[instance.unit]!,
      'current_record': instance.currentRecord?.toJson(),
      'sessions': instance.sessions.map((e) => e.toJson()).toList(),
    };

const _$LoadHistogramUnitEnumMap = {
  LoadHistogramUnit.weight: 'weight',
  LoadHistogramUnit.reps: 'reps',
};

HistogramRecord _$HistogramRecordFromJson(Map<String, dynamic> json) =>
    HistogramRecord(
      value: (json['value'] as num).toDouble(),
      weight: (json['weight'] as num).toDouble(),
      reps: (json['reps'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HistogramRecordToJson(HistogramRecord instance) =>
    <String, dynamic>{
      'value': instance.value,
      'weight': instance.weight,
      'reps': instance.reps,
    };

LoadHistogramSession _$LoadHistogramSessionFromJson(
  Map<String, dynamic> json,
) => LoadHistogramSession(
  sessionLogId: (json['session_log_id'] as num).toInt(),
  startedAt: DateTime.parse(json['started_at'] as String),
  localDay: _$JsonConverterFromJson<String, DateTime>(
    json['local_day'],
    const CalendarDayConverter().fromJson,
  ),
  sessionName: json['session_name'] as String,
  isSameSession: json['is_same_session'] as bool,
  value: (json['value'] as num).toDouble(),
  volume: (json['volume'] as num?)?.toDouble(),
  star: $enumDecodeNullable(
    _$LoadHistogramStarEnumMap,
    json['star'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  elements: (json['elements'] as List<dynamic>)
      .map((e) => HistogramElement.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$LoadHistogramSessionToJson(
  LoadHistogramSession instance,
) => <String, dynamic>{
  'session_log_id': instance.sessionLogId,
  'started_at': instance.startedAt.toIso8601String(),
  'local_day': _$JsonConverterToJson<String, DateTime>(
    instance.localDay,
    const CalendarDayConverter().toJson,
  ),
  'session_name': instance.sessionName,
  'is_same_session': instance.isSameSession,
  'value': instance.value,
  'volume': instance.volume,
  'star': _$LoadHistogramStarEnumMap[instance.star],
  'elements': instance.elements.map((e) => e.toJson()).toList(),
};

const _$LoadHistogramStarEnumMap = {
  LoadHistogramStar.full: 'full',
  LoadHistogramStar.empty: 'empty',
};

HistogramElement _$HistogramElementFromJson(Map<String, dynamic> json) =>
    HistogramElement(
      weight: (json['weight'] as num).toDouble(),
      reps: (json['reps'] as num?)?.toInt(),
      roundNumber: (json['round_number'] as num).toInt(),
      orderInRoundLog: (json['order_in_round_log'] as num).toInt(),
      setNumber: (json['set_number'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HistogramElementToJson(HistogramElement instance) =>
    <String, dynamic>{
      'weight': instance.weight,
      'reps': instance.reps,
      'round_number': instance.roundNumber,
      'order_in_round_log': instance.orderInRoundLog,
      'set_number': instance.setNumber,
    };
