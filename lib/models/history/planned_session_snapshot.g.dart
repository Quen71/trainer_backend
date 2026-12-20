// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'planned_session_snapshot.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlannedSessionSnapshot<P> _$PlannedSessionSnapshotFromJson<P>(
  Map<String, dynamic> json,
  P Function(Object? json) fromJsonP,
) => PlannedSessionSnapshot<P>(
  exercises: (json['exercises'] as List<dynamic>)
      .map(
        (e) => PlannedExerciseSnapshot<P>.fromJson(
          e as Map<String, dynamic>,
          (value) => fromJsonP(value),
        ),
      )
      .toList(),
  duration: _$JsonConverterFromJson<int, Duration>(
    json['duration'],
    const DurationConverter().fromJson,
  ),
  roundNumber: (json['round_number'] as num?)?.toInt(),
  version:
      (json['version'] as num?)?.toInt() ??
      PlannedSessionSnapshot.currentVersion,
);

Map<String, dynamic> _$PlannedSessionSnapshotToJson<P>(
  PlannedSessionSnapshot<P> instance,
  Object? Function(P value) toJsonP,
) => <String, dynamic>{
  'version': instance.version,
  'duration': _$JsonConverterToJson<int, Duration>(
    instance.duration,
    const DurationConverter().toJson,
  ),
  'round_number': instance.roundNumber,
  'exercises': instance.exercises
      .map((e) => e.toJson((value) => toJsonP(value)))
      .toList(),
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

PlannedExerciseSnapshot<P> _$PlannedExerciseSnapshotFromJson<P>(
  Map<String, dynamic> json,
  P Function(Object? json) fromJsonP,
) => PlannedExerciseSnapshot<P>(
  sessionExerciseId: (json['session_exercise_id'] as num).toInt(),
  orderInSession: (json['order_in_session'] as num).toInt(),
  name: json['name'] as String,
  objective: fromJsonP(json['objective']),
);

Map<String, dynamic> _$PlannedExerciseSnapshotToJson<P>(
  PlannedExerciseSnapshot<P> instance,
  Object? Function(P value) toJsonP,
) => <String, dynamic>{
  'session_exercise_id': instance.sessionExerciseId,
  'order_in_session': instance.orderInSession,
  'name': instance.name,
  'objective': toJsonP(instance.objective),
};
