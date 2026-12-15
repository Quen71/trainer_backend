// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_measures.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$SessionMeasuresCWProxy {
  SessionMeasures activeKcal(int? activeKcal);

  SessionMeasures totalKcal(int? totalKcal);

  SessionMeasures avgHeartRate(int? avgHeartRate);

  SessionMeasures maxHeartRate(int? maxHeartRate);

  SessionMeasures heartRateCurve(List<int?>? heartRateCurve);

  SessionMeasures healthWorkoutUuid(String? healthWorkoutUuid);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `SessionMeasures(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// SessionMeasures(...).copyWith(id: 12, name: "My name")
  /// ```
  SessionMeasures call({
    int? activeKcal,
    int? totalKcal,
    int? avgHeartRate,
    int? maxHeartRate,
    List<int?>? heartRateCurve,
    String? healthWorkoutUuid,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfSessionMeasures.copyWith(...)` or call `instanceOfSessionMeasures.copyWith.fieldName(value)` for a single field.
class _$SessionMeasuresCWProxyImpl implements _$SessionMeasuresCWProxy {
  const _$SessionMeasuresCWProxyImpl(this._value);

  final SessionMeasures _value;

  @override
  SessionMeasures activeKcal(int? activeKcal) => call(activeKcal: activeKcal);

  @override
  SessionMeasures totalKcal(int? totalKcal) => call(totalKcal: totalKcal);

  @override
  SessionMeasures avgHeartRate(int? avgHeartRate) =>
      call(avgHeartRate: avgHeartRate);

  @override
  SessionMeasures maxHeartRate(int? maxHeartRate) =>
      call(maxHeartRate: maxHeartRate);

  @override
  SessionMeasures heartRateCurve(List<int?>? heartRateCurve) =>
      call(heartRateCurve: heartRateCurve);

  @override
  SessionMeasures healthWorkoutUuid(String? healthWorkoutUuid) =>
      call(healthWorkoutUuid: healthWorkoutUuid);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `SessionMeasures(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// SessionMeasures(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  SessionMeasures call({
    Object? activeKcal = const $CopyWithPlaceholder(),
    Object? totalKcal = const $CopyWithPlaceholder(),
    Object? avgHeartRate = const $CopyWithPlaceholder(),
    Object? maxHeartRate = const $CopyWithPlaceholder(),
    Object? heartRateCurve = const $CopyWithPlaceholder(),
    Object? healthWorkoutUuid = const $CopyWithPlaceholder(),
  }) {
    return SessionMeasures(
      activeKcal: activeKcal == const $CopyWithPlaceholder()
          ? _value.activeKcal
          // ignore: cast_nullable_to_non_nullable
          : activeKcal as int?,
      totalKcal: totalKcal == const $CopyWithPlaceholder()
          ? _value.totalKcal
          // ignore: cast_nullable_to_non_nullable
          : totalKcal as int?,
      avgHeartRate: avgHeartRate == const $CopyWithPlaceholder()
          ? _value.avgHeartRate
          // ignore: cast_nullable_to_non_nullable
          : avgHeartRate as int?,
      maxHeartRate: maxHeartRate == const $CopyWithPlaceholder()
          ? _value.maxHeartRate
          // ignore: cast_nullable_to_non_nullable
          : maxHeartRate as int?,
      heartRateCurve: heartRateCurve == const $CopyWithPlaceholder()
          ? _value.heartRateCurve
          // ignore: cast_nullable_to_non_nullable
          : heartRateCurve as List<int?>?,
      healthWorkoutUuid: healthWorkoutUuid == const $CopyWithPlaceholder()
          ? _value.healthWorkoutUuid
          // ignore: cast_nullable_to_non_nullable
          : healthWorkoutUuid as String?,
    );
  }
}

extension $SessionMeasuresCopyWith on SessionMeasures {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfSessionMeasures.copyWith(...)` or `instanceOfSessionMeasures.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$SessionMeasuresCWProxy get copyWith => _$SessionMeasuresCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SessionMeasures _$SessionMeasuresFromJson(Map<String, dynamic> json) =>
    SessionMeasures(
      activeKcal: (json['active_kcal'] as num?)?.toInt(),
      totalKcal: (json['total_kcal'] as num?)?.toInt(),
      avgHeartRate: (json['avg_heart_rate'] as num?)?.toInt(),
      maxHeartRate: (json['max_heart_rate'] as num?)?.toInt(),
      heartRateCurve: (json['heart_rate_curve'] as List<dynamic>?)
          ?.map((e) => (e as num?)?.toInt())
          .toList(),
      healthWorkoutUuid: json['health_workout_uuid'] as String?,
    );

Map<String, dynamic> _$SessionMeasuresToJson(SessionMeasures instance) =>
    <String, dynamic>{
      'active_kcal': instance.activeKcal,
      'total_kcal': instance.totalKcal,
      'avg_heart_rate': instance.avgHeartRate,
      'max_heart_rate': instance.maxHeartRate,
      'heart_rate_curve': instance.heartRateCurve,
      'health_workout_uuid': instance.healthWorkoutUuid,
    };
