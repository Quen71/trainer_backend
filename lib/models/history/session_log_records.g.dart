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
    );

Map<String, dynamic> _$ExerciseRecordsToJson(ExerciseRecords instance) =>
    <String, dynamic>{
      'exercise_id': instance.exerciseId,
      'exercise_name': instance.exerciseName,
      'records': instance.records.map((e) => e.toJson()).toList(),
    };

ExerciseRecord _$ExerciseRecordFromJson(Map<String, dynamic> json) =>
    ExerciseRecord(
      kind: $enumDecode(_$ExerciseRecordKindEnumMap, json['kind']),
      value: (json['value'] as num).toDouble(),
      previous: (json['previous'] as num).toDouble(),
      position: RecordPosition.fromJson(
        json['position'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$ExerciseRecordToJson(ExerciseRecord instance) =>
    <String, dynamic>{
      'kind': _$ExerciseRecordKindEnumMap[instance.kind]!,
      'value': instance.value,
      'previous': instance.previous,
      'position': instance.position.toJson(),
    };

const _$ExerciseRecordKindEnumMap = {
  ExerciseRecordKind.maxWeight: 'max_weight',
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
