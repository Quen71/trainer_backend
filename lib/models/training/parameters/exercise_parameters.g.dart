// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'exercise_parameters.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$ClassicExerciseSetCWProxy {
  ClassicExerciseSet orderInExercise(int orderInExercise);

  ClassicExerciseSet repsNumber(int repsNumber);

  ClassicExerciseSet weight(double weight);

  ClassicExerciseSet restDuration(Duration restDuration);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `ClassicExerciseSet(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// ClassicExerciseSet(...).copyWith(id: 12, name: "My name")
  /// ```
  ClassicExerciseSet call({
    int orderInExercise,
    int repsNumber,
    double weight,
    Duration restDuration,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfClassicExerciseSet.copyWith(...)` or call `instanceOfClassicExerciseSet.copyWith.fieldName(value)` for a single field.
class _$ClassicExerciseSetCWProxyImpl implements _$ClassicExerciseSetCWProxy {
  const _$ClassicExerciseSetCWProxyImpl(this._value);

  final ClassicExerciseSet _value;

  @override
  ClassicExerciseSet orderInExercise(int orderInExercise) =>
      call(orderInExercise: orderInExercise);

  @override
  ClassicExerciseSet repsNumber(int repsNumber) => call(repsNumber: repsNumber);

  @override
  ClassicExerciseSet weight(double weight) => call(weight: weight);

  @override
  ClassicExerciseSet restDuration(Duration restDuration) =>
      call(restDuration: restDuration);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `ClassicExerciseSet(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// ClassicExerciseSet(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  ClassicExerciseSet call({
    Object? orderInExercise = const $CopyWithPlaceholder(),
    Object? repsNumber = const $CopyWithPlaceholder(),
    Object? weight = const $CopyWithPlaceholder(),
    Object? restDuration = const $CopyWithPlaceholder(),
  }) {
    return ClassicExerciseSet(
      orderInExercise:
          orderInExercise == const $CopyWithPlaceholder() ||
              orderInExercise == null
          ? _value.orderInExercise
          // ignore: cast_nullable_to_non_nullable
          : orderInExercise as int,
      repsNumber:
          repsNumber == const $CopyWithPlaceholder() || repsNumber == null
          ? _value.repsNumber
          // ignore: cast_nullable_to_non_nullable
          : repsNumber as int,
      weight: weight == const $CopyWithPlaceholder() || weight == null
          ? _value.weight
          // ignore: cast_nullable_to_non_nullable
          : weight as double,
      restDuration:
          restDuration == const $CopyWithPlaceholder() || restDuration == null
          ? _value.restDuration
          // ignore: cast_nullable_to_non_nullable
          : restDuration as Duration,
    );
  }
}

extension $ClassicExerciseSetCopyWith on ClassicExerciseSet {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfClassicExerciseSet.copyWith(...)` or `instanceOfClassicExerciseSet.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ClassicExerciseSetCWProxy get copyWith =>
      _$ClassicExerciseSetCWProxyImpl(this);
}

abstract class _$ClassicExerciseParametersCWProxy {
  ClassicExerciseParameters sets(List<ClassicExerciseSet> sets);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `ClassicExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// ClassicExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  ClassicExerciseParameters call({List<ClassicExerciseSet> sets});
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfClassicExerciseParameters.copyWith(...)` or call `instanceOfClassicExerciseParameters.copyWith.fieldName(value)` for a single field.
class _$ClassicExerciseParametersCWProxyImpl
    implements _$ClassicExerciseParametersCWProxy {
  const _$ClassicExerciseParametersCWProxyImpl(this._value);

  final ClassicExerciseParameters _value;

  @override
  ClassicExerciseParameters sets(List<ClassicExerciseSet> sets) =>
      call(sets: sets);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `ClassicExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// ClassicExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  ClassicExerciseParameters call({
    Object? sets = const $CopyWithPlaceholder(),
  }) {
    return ClassicExerciseParameters(
      sets: sets == const $CopyWithPlaceholder() || sets == null
          ? _value.sets
          // ignore: cast_nullable_to_non_nullable
          : sets as List<ClassicExerciseSet>,
    );
  }
}

extension $ClassicExerciseParametersCopyWith on ClassicExerciseParameters {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfClassicExerciseParameters.copyWith(...)` or `instanceOfClassicExerciseParameters.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ClassicExerciseParametersCWProxy get copyWith =>
      _$ClassicExerciseParametersCWProxyImpl(this);
}

abstract class _$AmrapExerciseParametersCWProxy {
  AmrapExerciseParameters repsNumber(int repsNumber);

  AmrapExerciseParameters weight(double weight);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `AmrapExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// AmrapExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  AmrapExerciseParameters call({int repsNumber, double weight});
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfAmrapExerciseParameters.copyWith(...)` or call `instanceOfAmrapExerciseParameters.copyWith.fieldName(value)` for a single field.
class _$AmrapExerciseParametersCWProxyImpl
    implements _$AmrapExerciseParametersCWProxy {
  const _$AmrapExerciseParametersCWProxyImpl(this._value);

  final AmrapExerciseParameters _value;

  @override
  AmrapExerciseParameters repsNumber(int repsNumber) =>
      call(repsNumber: repsNumber);

  @override
  AmrapExerciseParameters weight(double weight) => call(weight: weight);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `AmrapExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// AmrapExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  AmrapExerciseParameters call({
    Object? repsNumber = const $CopyWithPlaceholder(),
    Object? weight = const $CopyWithPlaceholder(),
  }) {
    return AmrapExerciseParameters(
      repsNumber:
          repsNumber == const $CopyWithPlaceholder() || repsNumber == null
          ? _value.repsNumber
          // ignore: cast_nullable_to_non_nullable
          : repsNumber as int,
      weight: weight == const $CopyWithPlaceholder() || weight == null
          ? _value.weight
          // ignore: cast_nullable_to_non_nullable
          : weight as double,
    );
  }
}

extension $AmrapExerciseParametersCopyWith on AmrapExerciseParameters {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfAmrapExerciseParameters.copyWith(...)` or `instanceOfAmrapExerciseParameters.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$AmrapExerciseParametersCWProxy get copyWith =>
      _$AmrapExerciseParametersCWProxyImpl(this);
}

abstract class _$EmomExerciseParametersCWProxy {
  EmomExerciseParameters duration(Duration duration);

  EmomExerciseParameters repsNumber(int repsNumber);

  EmomExerciseParameters weight(double weight);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `EmomExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// EmomExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  EmomExerciseParameters call({
    Duration duration,
    int repsNumber,
    double weight,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfEmomExerciseParameters.copyWith(...)` or call `instanceOfEmomExerciseParameters.copyWith.fieldName(value)` for a single field.
class _$EmomExerciseParametersCWProxyImpl
    implements _$EmomExerciseParametersCWProxy {
  const _$EmomExerciseParametersCWProxyImpl(this._value);

  final EmomExerciseParameters _value;

  @override
  EmomExerciseParameters duration(Duration duration) =>
      call(duration: duration);

  @override
  EmomExerciseParameters repsNumber(int repsNumber) =>
      call(repsNumber: repsNumber);

  @override
  EmomExerciseParameters weight(double weight) => call(weight: weight);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `EmomExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// EmomExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  EmomExerciseParameters call({
    Object? duration = const $CopyWithPlaceholder(),
    Object? repsNumber = const $CopyWithPlaceholder(),
    Object? weight = const $CopyWithPlaceholder(),
  }) {
    return EmomExerciseParameters(
      duration: duration == const $CopyWithPlaceholder() || duration == null
          ? _value.duration
          // ignore: cast_nullable_to_non_nullable
          : duration as Duration,
      repsNumber:
          repsNumber == const $CopyWithPlaceholder() || repsNumber == null
          ? _value.repsNumber
          // ignore: cast_nullable_to_non_nullable
          : repsNumber as int,
      weight: weight == const $CopyWithPlaceholder() || weight == null
          ? _value.weight
          // ignore: cast_nullable_to_non_nullable
          : weight as double,
    );
  }
}

extension $EmomExerciseParametersCopyWith on EmomExerciseParameters {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfEmomExerciseParameters.copyWith(...)` or `instanceOfEmomExerciseParameters.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$EmomExerciseParametersCWProxy get copyWith =>
      _$EmomExerciseParametersCWProxyImpl(this);
}

abstract class _$HiitExerciseParametersCWProxy {
  HiitExerciseParameters effortDuration(Duration effortDuration);

  HiitExerciseParameters restDuration(Duration restDuration);

  HiitExerciseParameters weight(double weight);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `HiitExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// HiitExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  HiitExerciseParameters call({
    Duration effortDuration,
    Duration restDuration,
    double weight,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfHiitExerciseParameters.copyWith(...)` or call `instanceOfHiitExerciseParameters.copyWith.fieldName(value)` for a single field.
class _$HiitExerciseParametersCWProxyImpl
    implements _$HiitExerciseParametersCWProxy {
  const _$HiitExerciseParametersCWProxyImpl(this._value);

  final HiitExerciseParameters _value;

  @override
  HiitExerciseParameters effortDuration(Duration effortDuration) =>
      call(effortDuration: effortDuration);

  @override
  HiitExerciseParameters restDuration(Duration restDuration) =>
      call(restDuration: restDuration);

  @override
  HiitExerciseParameters weight(double weight) => call(weight: weight);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `HiitExerciseParameters(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// HiitExerciseParameters(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  HiitExerciseParameters call({
    Object? effortDuration = const $CopyWithPlaceholder(),
    Object? restDuration = const $CopyWithPlaceholder(),
    Object? weight = const $CopyWithPlaceholder(),
  }) {
    return HiitExerciseParameters(
      effortDuration:
          effortDuration == const $CopyWithPlaceholder() ||
              effortDuration == null
          ? _value.effortDuration
          // ignore: cast_nullable_to_non_nullable
          : effortDuration as Duration,
      restDuration:
          restDuration == const $CopyWithPlaceholder() || restDuration == null
          ? _value.restDuration
          // ignore: cast_nullable_to_non_nullable
          : restDuration as Duration,
      weight: weight == const $CopyWithPlaceholder() || weight == null
          ? _value.weight
          // ignore: cast_nullable_to_non_nullable
          : weight as double,
    );
  }
}

extension $HiitExerciseParametersCopyWith on HiitExerciseParameters {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfHiitExerciseParameters.copyWith(...)` or `instanceOfHiitExerciseParameters.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$HiitExerciseParametersCWProxy get copyWith =>
      _$HiitExerciseParametersCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ClassicExerciseSet _$ClassicExerciseSetFromJson(Map<String, dynamic> json) =>
    ClassicExerciseSet(
      orderInExercise: (json['order_in_exercise'] as num).toInt(),
      repsNumber: (json['reps_number'] as num).toInt(),
      weight: (json['weight'] as num).toDouble(),
      restDuration: const DurationConverter().fromJson(
        (json['rest_duration'] as num).toInt(),
      ),
    );

Map<String, dynamic> _$ClassicExerciseSetToJson(ClassicExerciseSet instance) =>
    <String, dynamic>{
      'order_in_exercise': instance.orderInExercise,
      'reps_number': instance.repsNumber,
      'weight': instance.weight,
      'rest_duration': const DurationConverter().toJson(instance.restDuration),
    };

ClassicExerciseParameters _$ClassicExerciseParametersFromJson(
  Map<String, dynamic> json,
) => ClassicExerciseParameters(
  sets: (json['sets'] as List<dynamic>)
      .map((e) => ClassicExerciseSet.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$ClassicExerciseParametersToJson(
  ClassicExerciseParameters instance,
) => <String, dynamic>{'sets': instance.sets};

AmrapExerciseParameters _$AmrapExerciseParametersFromJson(
  Map<String, dynamic> json,
) => AmrapExerciseParameters(
  repsNumber: (json['reps_number'] as num).toInt(),
  weight: (json['weight'] as num).toDouble(),
);

Map<String, dynamic> _$AmrapExerciseParametersToJson(
  AmrapExerciseParameters instance,
) => <String, dynamic>{
  'reps_number': instance.repsNumber,
  'weight': instance.weight,
};

EmomExerciseParameters _$EmomExerciseParametersFromJson(
  Map<String, dynamic> json,
) => EmomExerciseParameters(
  duration: const DurationConverter().fromJson(
    (json['duration'] as num).toInt(),
  ),
  repsNumber: (json['reps_number'] as num).toInt(),
  weight: (json['weight'] as num).toDouble(),
);

Map<String, dynamic> _$EmomExerciseParametersToJson(
  EmomExerciseParameters instance,
) => <String, dynamic>{
  'duration': const DurationConverter().toJson(instance.duration),
  'reps_number': instance.repsNumber,
  'weight': instance.weight,
};

HiitExerciseParameters _$HiitExerciseParametersFromJson(
  Map<String, dynamic> json,
) => HiitExerciseParameters(
  effortDuration: const DurationConverter().fromJson(
    (json['effort_duration'] as num).toInt(),
  ),
  restDuration: const DurationConverter().fromJson(
    (json['rest_duration'] as num).toInt(),
  ),
  weight: (json['weight'] as num).toDouble(),
);

Map<String, dynamic> _$HiitExerciseParametersToJson(
  HiitExerciseParameters instance,
) => <String, dynamic>{
  'effort_duration': const DurationConverter().toJson(instance.effortDuration),
  'rest_duration': const DurationConverter().toJson(instance.restDuration),
  'weight': instance.weight,
};
