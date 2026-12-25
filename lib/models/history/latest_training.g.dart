// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'latest_training.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LatestTraining _$LatestTrainingFromJson(Map<String, dynamic> json) =>
    LatestTraining(
      session: json['session'] == null
          ? null
          : LatestSession.fromJson(json['session'] as Map<String, dynamic>),
      isSessionHidden: json['is_session_hidden'] as bool,
      record: LatestRecord.fromJsonIfKnown(
        json['record'] as Map<String, dynamic>?,
      ),
    );

Map<String, dynamic> _$LatestTrainingToJson(LatestTraining instance) =>
    <String, dynamic>{
      'session': instance.session?.toJson(),
      'is_session_hidden': instance.isSessionHidden,
      'record': instance.record?.toJson(),
    };

LatestSession _$LatestSessionFromJson(Map<String, dynamic> json) =>
    LatestSession(
      sessionLogId: (json['session_log_id'] as num).toInt(),
      sessionName: json['session_name'] as String,
      localDay: const CalendarDayConverter().fromJson(
        json['local_day'] as String,
      ),
      duration: const DurationConverter().fromJson(
        (json['duration'] as num).toInt(),
      ),
    );

Map<String, dynamic> _$LatestSessionToJson(LatestSession instance) =>
    <String, dynamic>{
      'session_log_id': instance.sessionLogId,
      'session_name': instance.sessionName,
      'local_day': const CalendarDayConverter().toJson(instance.localDay),
      'duration': const DurationConverter().toJson(instance.duration),
    };

LatestExerciseRecord _$LatestExerciseRecordFromJson(
  Map<String, dynamic> json,
) => LatestExerciseRecord(
  sessionLogId: (json['session_log_id'] as num).toInt(),
  sessionName: json['session_name'] as String,
  localDay: const CalendarDayConverter().fromJson(json['local_day'] as String),
  kind: $enumDecode(_$ExerciseRecordKindEnumMap, json['kind']),
  exerciseId: (json['exercise_id'] as num).toInt(),
  exerciseName: json['exercise_name'] as String,
  value: (json['value'] as num).toDouble(),
  weight: (json['weight'] as num).toDouble(),
  reps: (json['reps'] as num?)?.toInt(),
);

Map<String, dynamic> _$LatestExerciseRecordToJson(
  LatestExerciseRecord instance,
) => <String, dynamic>{
  'session_log_id': instance.sessionLogId,
  'session_name': instance.sessionName,
  'local_day': const CalendarDayConverter().toJson(instance.localDay),
  'kind': _$ExerciseRecordKindEnumMap[instance.kind]!,
  'exercise_id': instance.exerciseId,
  'exercise_name': instance.exerciseName,
  'value': instance.value,
  'weight': instance.weight,
  'reps': instance.reps,
};

const _$ExerciseRecordKindEnumMap = {
  ExerciseRecordKind.maxWeight: 'max_weight',
  ExerciseRecordKind.maxRepsAtWeight: 'max_reps_at_weight',
  ExerciseRecordKind.equalled: 'equalled',
};

LatestAmrapRecord _$LatestAmrapRecordFromJson(Map<String, dynamic> json) =>
    LatestAmrapRecord(
      sessionLogId: (json['session_log_id'] as num).toInt(),
      sessionName: json['session_name'] as String,
      localDay: const CalendarDayConverter().fromJson(
        json['local_day'] as String,
      ),
      score: AmrapScoreValue.fromJson(json['score'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$LatestAmrapRecordToJson(LatestAmrapRecord instance) =>
    <String, dynamic>{
      'session_log_id': instance.sessionLogId,
      'session_name': instance.sessionName,
      'local_day': const CalendarDayConverter().toJson(instance.localDay),
      'score': instance.score.toJson(),
    };
