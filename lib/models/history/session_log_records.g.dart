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
    );

Map<String, dynamic> _$SessionLogRecordsToJson(SessionLogRecords instance) =>
    <String, dynamic>{
      'exercises': instance.exercises.map((e) => e.toJson()).toList(),
    };

ExerciseRecords _$ExerciseRecordsFromJson(Map<String, dynamic> json) =>
    ExerciseRecords(
      exerciseId: (json['exercise_id'] as num).toInt(),
      exerciseName: json['exercise_name'] as String,
      records: (json['records'] as List<dynamic>)
          .map((e) => ExerciseRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      sinceLastTime: json['since_last_time'] == null
          ? null
          : SinceLastTime.fromJson(
              json['since_last_time'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$ExerciseRecordsToJson(ExerciseRecords instance) =>
    <String, dynamic>{
      'exercise_id': instance.exerciseId,
      'exercise_name': instance.exerciseName,
      'records': instance.records.map((e) => e.toJson()).toList(),
      'since_last_time': instance.sinceLastTime?.toJson(),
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
    };

const _$ExerciseRecordKindEnumMap = {
  ExerciseRecordKind.maxWeight: 'max_weight',
  ExerciseRecordKind.maxRepsAtWeight: 'max_reps_at_weight',
  ExerciseRecordKind.equalled: 'equalled',
};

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
);

Map<String, dynamic> _$SinceLastTimeToJson(SinceLastTime instance) =>
    <String, dynamic>{
      'verdict': _$SinceLastTimeVerdictEnumMap[instance.verdict]!,
      'previous': instance.previous.toJson(),
      'current': instance.current.toJson(),
      'position': instance.position.toJson(),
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
