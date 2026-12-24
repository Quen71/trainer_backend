// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_log.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$ClassicSessionLogCWProxy {
  ClassicSessionLog id(int id);

  ClassicSessionLog sessionId(int? sessionId);

  ClassicSessionLog name(String name);

  ClassicSessionLog programName(String programName);

  ClassicSessionLog startedAt(DateTime startedAt);

  ClassicSessionLog endedAt(DateTime endedAt);

  ClassicSessionLog localDay(DateTime? localDay);

  ClassicSessionLog rounds(List<RoundLog<ClassicExerciseLog>> rounds);

  ClassicSessionLog measures(SessionMeasures? measures);

  ClassicSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<ClassicExerciseParameters>? plannedSessionSnapshot,
  );

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `ClassicSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// ClassicSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  ClassicSessionLog call({
    int id,
    int? sessionId,
    String name,
    String programName,
    DateTime startedAt,
    DateTime endedAt,
    DateTime? localDay,
    List<RoundLog<ClassicExerciseLog>> rounds,
    SessionMeasures? measures,
    PlannedSessionSnapshot<ClassicExerciseParameters>? plannedSessionSnapshot,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfClassicSessionLog.copyWith(...)` or call `instanceOfClassicSessionLog.copyWith.fieldName(value)` for a single field.
class _$ClassicSessionLogCWProxyImpl implements _$ClassicSessionLogCWProxy {
  const _$ClassicSessionLogCWProxyImpl(this._value);

  final ClassicSessionLog _value;

  @override
  ClassicSessionLog id(int id) => call(id: id);

  @override
  ClassicSessionLog sessionId(int? sessionId) => call(sessionId: sessionId);

  @override
  ClassicSessionLog name(String name) => call(name: name);

  @override
  ClassicSessionLog programName(String programName) =>
      call(programName: programName);

  @override
  ClassicSessionLog startedAt(DateTime startedAt) => call(startedAt: startedAt);

  @override
  ClassicSessionLog endedAt(DateTime endedAt) => call(endedAt: endedAt);

  @override
  ClassicSessionLog localDay(DateTime? localDay) => call(localDay: localDay);

  @override
  ClassicSessionLog rounds(List<RoundLog<ClassicExerciseLog>> rounds) =>
      call(rounds: rounds);

  @override
  ClassicSessionLog measures(SessionMeasures? measures) =>
      call(measures: measures);

  @override
  ClassicSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<ClassicExerciseParameters>? plannedSessionSnapshot,
  ) => call(plannedSessionSnapshot: plannedSessionSnapshot);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `ClassicSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// ClassicSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  ClassicSessionLog call({
    Object? id = const $CopyWithPlaceholder(),
    Object? sessionId = const $CopyWithPlaceholder(),
    Object? name = const $CopyWithPlaceholder(),
    Object? programName = const $CopyWithPlaceholder(),
    Object? startedAt = const $CopyWithPlaceholder(),
    Object? endedAt = const $CopyWithPlaceholder(),
    Object? localDay = const $CopyWithPlaceholder(),
    Object? rounds = const $CopyWithPlaceholder(),
    Object? measures = const $CopyWithPlaceholder(),
    Object? plannedSessionSnapshot = const $CopyWithPlaceholder(),
  }) {
    return ClassicSessionLog(
      id: id == const $CopyWithPlaceholder() || id == null
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as int,
      sessionId: sessionId == const $CopyWithPlaceholder()
          ? _value.sessionId
          // ignore: cast_nullable_to_non_nullable
          : sessionId as int?,
      name: name == const $CopyWithPlaceholder() || name == null
          ? _value.name
          // ignore: cast_nullable_to_non_nullable
          : name as String,
      programName:
          programName == const $CopyWithPlaceholder() || programName == null
          ? _value.programName
          // ignore: cast_nullable_to_non_nullable
          : programName as String,
      startedAt: startedAt == const $CopyWithPlaceholder() || startedAt == null
          ? _value.startedAt
          // ignore: cast_nullable_to_non_nullable
          : startedAt as DateTime,
      endedAt: endedAt == const $CopyWithPlaceholder() || endedAt == null
          ? _value.endedAt
          // ignore: cast_nullable_to_non_nullable
          : endedAt as DateTime,
      localDay: localDay == const $CopyWithPlaceholder()
          ? _value.localDay
          // ignore: cast_nullable_to_non_nullable
          : localDay as DateTime?,
      rounds: rounds == const $CopyWithPlaceholder() || rounds == null
          ? _value.rounds
          // ignore: cast_nullable_to_non_nullable
          : rounds as List<RoundLog<ClassicExerciseLog>>,
      measures: measures == const $CopyWithPlaceholder()
          ? _value.measures
          // ignore: cast_nullable_to_non_nullable
          : measures as SessionMeasures?,
      plannedSessionSnapshot:
          plannedSessionSnapshot == const $CopyWithPlaceholder()
          ? _value.plannedSessionSnapshot
          // ignore: cast_nullable_to_non_nullable
          : plannedSessionSnapshot
                as PlannedSessionSnapshot<ClassicExerciseParameters>?,
    );
  }
}

extension $ClassicSessionLogCopyWith on ClassicSessionLog {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfClassicSessionLog.copyWith(...)` or `instanceOfClassicSessionLog.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ClassicSessionLogCWProxy get copyWith =>
      _$ClassicSessionLogCWProxyImpl(this);
}

abstract class _$AmrapSessionLogCWProxy {
  AmrapSessionLog id(int id);

  AmrapSessionLog sessionId(int? sessionId);

  AmrapSessionLog name(String name);

  AmrapSessionLog programName(String programName);

  AmrapSessionLog startedAt(DateTime startedAt);

  AmrapSessionLog endedAt(DateTime endedAt);

  AmrapSessionLog localDay(DateTime? localDay);

  AmrapSessionLog rounds(List<RoundLog<AmrapExerciseLog>> rounds);

  AmrapSessionLog measures(SessionMeasures? measures);

  AmrapSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<AmrapExerciseParameters>? plannedSessionSnapshot,
  );

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `AmrapSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// AmrapSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  AmrapSessionLog call({
    int id,
    int? sessionId,
    String name,
    String programName,
    DateTime startedAt,
    DateTime endedAt,
    DateTime? localDay,
    List<RoundLog<AmrapExerciseLog>> rounds,
    SessionMeasures? measures,
    PlannedSessionSnapshot<AmrapExerciseParameters>? plannedSessionSnapshot,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfAmrapSessionLog.copyWith(...)` or call `instanceOfAmrapSessionLog.copyWith.fieldName(value)` for a single field.
class _$AmrapSessionLogCWProxyImpl implements _$AmrapSessionLogCWProxy {
  const _$AmrapSessionLogCWProxyImpl(this._value);

  final AmrapSessionLog _value;

  @override
  AmrapSessionLog id(int id) => call(id: id);

  @override
  AmrapSessionLog sessionId(int? sessionId) => call(sessionId: sessionId);

  @override
  AmrapSessionLog name(String name) => call(name: name);

  @override
  AmrapSessionLog programName(String programName) =>
      call(programName: programName);

  @override
  AmrapSessionLog startedAt(DateTime startedAt) => call(startedAt: startedAt);

  @override
  AmrapSessionLog endedAt(DateTime endedAt) => call(endedAt: endedAt);

  @override
  AmrapSessionLog localDay(DateTime? localDay) => call(localDay: localDay);

  @override
  AmrapSessionLog rounds(List<RoundLog<AmrapExerciseLog>> rounds) =>
      call(rounds: rounds);

  @override
  AmrapSessionLog measures(SessionMeasures? measures) =>
      call(measures: measures);

  @override
  AmrapSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<AmrapExerciseParameters>? plannedSessionSnapshot,
  ) => call(plannedSessionSnapshot: plannedSessionSnapshot);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `AmrapSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// AmrapSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  AmrapSessionLog call({
    Object? id = const $CopyWithPlaceholder(),
    Object? sessionId = const $CopyWithPlaceholder(),
    Object? name = const $CopyWithPlaceholder(),
    Object? programName = const $CopyWithPlaceholder(),
    Object? startedAt = const $CopyWithPlaceholder(),
    Object? endedAt = const $CopyWithPlaceholder(),
    Object? localDay = const $CopyWithPlaceholder(),
    Object? rounds = const $CopyWithPlaceholder(),
    Object? measures = const $CopyWithPlaceholder(),
    Object? plannedSessionSnapshot = const $CopyWithPlaceholder(),
  }) {
    return AmrapSessionLog(
      id: id == const $CopyWithPlaceholder() || id == null
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as int,
      sessionId: sessionId == const $CopyWithPlaceholder()
          ? _value.sessionId
          // ignore: cast_nullable_to_non_nullable
          : sessionId as int?,
      name: name == const $CopyWithPlaceholder() || name == null
          ? _value.name
          // ignore: cast_nullable_to_non_nullable
          : name as String,
      programName:
          programName == const $CopyWithPlaceholder() || programName == null
          ? _value.programName
          // ignore: cast_nullable_to_non_nullable
          : programName as String,
      startedAt: startedAt == const $CopyWithPlaceholder() || startedAt == null
          ? _value.startedAt
          // ignore: cast_nullable_to_non_nullable
          : startedAt as DateTime,
      endedAt: endedAt == const $CopyWithPlaceholder() || endedAt == null
          ? _value.endedAt
          // ignore: cast_nullable_to_non_nullable
          : endedAt as DateTime,
      localDay: localDay == const $CopyWithPlaceholder()
          ? _value.localDay
          // ignore: cast_nullable_to_non_nullable
          : localDay as DateTime?,
      rounds: rounds == const $CopyWithPlaceholder() || rounds == null
          ? _value.rounds
          // ignore: cast_nullable_to_non_nullable
          : rounds as List<RoundLog<AmrapExerciseLog>>,
      measures: measures == const $CopyWithPlaceholder()
          ? _value.measures
          // ignore: cast_nullable_to_non_nullable
          : measures as SessionMeasures?,
      plannedSessionSnapshot:
          plannedSessionSnapshot == const $CopyWithPlaceholder()
          ? _value.plannedSessionSnapshot
          // ignore: cast_nullable_to_non_nullable
          : plannedSessionSnapshot
                as PlannedSessionSnapshot<AmrapExerciseParameters>?,
    );
  }
}

extension $AmrapSessionLogCopyWith on AmrapSessionLog {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfAmrapSessionLog.copyWith(...)` or `instanceOfAmrapSessionLog.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$AmrapSessionLogCWProxy get copyWith => _$AmrapSessionLogCWProxyImpl(this);
}

abstract class _$EmomSessionLogCWProxy {
  EmomSessionLog id(int id);

  EmomSessionLog sessionId(int? sessionId);

  EmomSessionLog name(String name);

  EmomSessionLog programName(String programName);

  EmomSessionLog startedAt(DateTime startedAt);

  EmomSessionLog endedAt(DateTime endedAt);

  EmomSessionLog localDay(DateTime? localDay);

  EmomSessionLog rounds(List<RoundLog<EmomExerciseLog>> rounds);

  EmomSessionLog measures(SessionMeasures? measures);

  EmomSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<EmomExerciseParameters>? plannedSessionSnapshot,
  );

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `EmomSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// EmomSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  EmomSessionLog call({
    int id,
    int? sessionId,
    String name,
    String programName,
    DateTime startedAt,
    DateTime endedAt,
    DateTime? localDay,
    List<RoundLog<EmomExerciseLog>> rounds,
    SessionMeasures? measures,
    PlannedSessionSnapshot<EmomExerciseParameters>? plannedSessionSnapshot,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfEmomSessionLog.copyWith(...)` or call `instanceOfEmomSessionLog.copyWith.fieldName(value)` for a single field.
class _$EmomSessionLogCWProxyImpl implements _$EmomSessionLogCWProxy {
  const _$EmomSessionLogCWProxyImpl(this._value);

  final EmomSessionLog _value;

  @override
  EmomSessionLog id(int id) => call(id: id);

  @override
  EmomSessionLog sessionId(int? sessionId) => call(sessionId: sessionId);

  @override
  EmomSessionLog name(String name) => call(name: name);

  @override
  EmomSessionLog programName(String programName) =>
      call(programName: programName);

  @override
  EmomSessionLog startedAt(DateTime startedAt) => call(startedAt: startedAt);

  @override
  EmomSessionLog endedAt(DateTime endedAt) => call(endedAt: endedAt);

  @override
  EmomSessionLog localDay(DateTime? localDay) => call(localDay: localDay);

  @override
  EmomSessionLog rounds(List<RoundLog<EmomExerciseLog>> rounds) =>
      call(rounds: rounds);

  @override
  EmomSessionLog measures(SessionMeasures? measures) =>
      call(measures: measures);

  @override
  EmomSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<EmomExerciseParameters>? plannedSessionSnapshot,
  ) => call(plannedSessionSnapshot: plannedSessionSnapshot);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `EmomSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// EmomSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  EmomSessionLog call({
    Object? id = const $CopyWithPlaceholder(),
    Object? sessionId = const $CopyWithPlaceholder(),
    Object? name = const $CopyWithPlaceholder(),
    Object? programName = const $CopyWithPlaceholder(),
    Object? startedAt = const $CopyWithPlaceholder(),
    Object? endedAt = const $CopyWithPlaceholder(),
    Object? localDay = const $CopyWithPlaceholder(),
    Object? rounds = const $CopyWithPlaceholder(),
    Object? measures = const $CopyWithPlaceholder(),
    Object? plannedSessionSnapshot = const $CopyWithPlaceholder(),
  }) {
    return EmomSessionLog(
      id: id == const $CopyWithPlaceholder() || id == null
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as int,
      sessionId: sessionId == const $CopyWithPlaceholder()
          ? _value.sessionId
          // ignore: cast_nullable_to_non_nullable
          : sessionId as int?,
      name: name == const $CopyWithPlaceholder() || name == null
          ? _value.name
          // ignore: cast_nullable_to_non_nullable
          : name as String,
      programName:
          programName == const $CopyWithPlaceholder() || programName == null
          ? _value.programName
          // ignore: cast_nullable_to_non_nullable
          : programName as String,
      startedAt: startedAt == const $CopyWithPlaceholder() || startedAt == null
          ? _value.startedAt
          // ignore: cast_nullable_to_non_nullable
          : startedAt as DateTime,
      endedAt: endedAt == const $CopyWithPlaceholder() || endedAt == null
          ? _value.endedAt
          // ignore: cast_nullable_to_non_nullable
          : endedAt as DateTime,
      localDay: localDay == const $CopyWithPlaceholder()
          ? _value.localDay
          // ignore: cast_nullable_to_non_nullable
          : localDay as DateTime?,
      rounds: rounds == const $CopyWithPlaceholder() || rounds == null
          ? _value.rounds
          // ignore: cast_nullable_to_non_nullable
          : rounds as List<RoundLog<EmomExerciseLog>>,
      measures: measures == const $CopyWithPlaceholder()
          ? _value.measures
          // ignore: cast_nullable_to_non_nullable
          : measures as SessionMeasures?,
      plannedSessionSnapshot:
          plannedSessionSnapshot == const $CopyWithPlaceholder()
          ? _value.plannedSessionSnapshot
          // ignore: cast_nullable_to_non_nullable
          : plannedSessionSnapshot
                as PlannedSessionSnapshot<EmomExerciseParameters>?,
    );
  }
}

extension $EmomSessionLogCopyWith on EmomSessionLog {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfEmomSessionLog.copyWith(...)` or `instanceOfEmomSessionLog.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$EmomSessionLogCWProxy get copyWith => _$EmomSessionLogCWProxyImpl(this);
}

abstract class _$HiitSessionLogCWProxy {
  HiitSessionLog id(int id);

  HiitSessionLog sessionId(int? sessionId);

  HiitSessionLog name(String name);

  HiitSessionLog programName(String programName);

  HiitSessionLog startedAt(DateTime startedAt);

  HiitSessionLog endedAt(DateTime endedAt);

  HiitSessionLog localDay(DateTime? localDay);

  HiitSessionLog rounds(List<RoundLog<HiitExerciseLog>> rounds);

  HiitSessionLog measures(SessionMeasures? measures);

  HiitSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<HiitExerciseParameters>? plannedSessionSnapshot,
  );

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `HiitSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// HiitSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  HiitSessionLog call({
    int id,
    int? sessionId,
    String name,
    String programName,
    DateTime startedAt,
    DateTime endedAt,
    DateTime? localDay,
    List<RoundLog<HiitExerciseLog>> rounds,
    SessionMeasures? measures,
    PlannedSessionSnapshot<HiitExerciseParameters>? plannedSessionSnapshot,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfHiitSessionLog.copyWith(...)` or call `instanceOfHiitSessionLog.copyWith.fieldName(value)` for a single field.
class _$HiitSessionLogCWProxyImpl implements _$HiitSessionLogCWProxy {
  const _$HiitSessionLogCWProxyImpl(this._value);

  final HiitSessionLog _value;

  @override
  HiitSessionLog id(int id) => call(id: id);

  @override
  HiitSessionLog sessionId(int? sessionId) => call(sessionId: sessionId);

  @override
  HiitSessionLog name(String name) => call(name: name);

  @override
  HiitSessionLog programName(String programName) =>
      call(programName: programName);

  @override
  HiitSessionLog startedAt(DateTime startedAt) => call(startedAt: startedAt);

  @override
  HiitSessionLog endedAt(DateTime endedAt) => call(endedAt: endedAt);

  @override
  HiitSessionLog localDay(DateTime? localDay) => call(localDay: localDay);

  @override
  HiitSessionLog rounds(List<RoundLog<HiitExerciseLog>> rounds) =>
      call(rounds: rounds);

  @override
  HiitSessionLog measures(SessionMeasures? measures) =>
      call(measures: measures);

  @override
  HiitSessionLog plannedSessionSnapshot(
    PlannedSessionSnapshot<HiitExerciseParameters>? plannedSessionSnapshot,
  ) => call(plannedSessionSnapshot: plannedSessionSnapshot);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `HiitSessionLog(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// HiitSessionLog(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  HiitSessionLog call({
    Object? id = const $CopyWithPlaceholder(),
    Object? sessionId = const $CopyWithPlaceholder(),
    Object? name = const $CopyWithPlaceholder(),
    Object? programName = const $CopyWithPlaceholder(),
    Object? startedAt = const $CopyWithPlaceholder(),
    Object? endedAt = const $CopyWithPlaceholder(),
    Object? localDay = const $CopyWithPlaceholder(),
    Object? rounds = const $CopyWithPlaceholder(),
    Object? measures = const $CopyWithPlaceholder(),
    Object? plannedSessionSnapshot = const $CopyWithPlaceholder(),
  }) {
    return HiitSessionLog(
      id: id == const $CopyWithPlaceholder() || id == null
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as int,
      sessionId: sessionId == const $CopyWithPlaceholder()
          ? _value.sessionId
          // ignore: cast_nullable_to_non_nullable
          : sessionId as int?,
      name: name == const $CopyWithPlaceholder() || name == null
          ? _value.name
          // ignore: cast_nullable_to_non_nullable
          : name as String,
      programName:
          programName == const $CopyWithPlaceholder() || programName == null
          ? _value.programName
          // ignore: cast_nullable_to_non_nullable
          : programName as String,
      startedAt: startedAt == const $CopyWithPlaceholder() || startedAt == null
          ? _value.startedAt
          // ignore: cast_nullable_to_non_nullable
          : startedAt as DateTime,
      endedAt: endedAt == const $CopyWithPlaceholder() || endedAt == null
          ? _value.endedAt
          // ignore: cast_nullable_to_non_nullable
          : endedAt as DateTime,
      localDay: localDay == const $CopyWithPlaceholder()
          ? _value.localDay
          // ignore: cast_nullable_to_non_nullable
          : localDay as DateTime?,
      rounds: rounds == const $CopyWithPlaceholder() || rounds == null
          ? _value.rounds
          // ignore: cast_nullable_to_non_nullable
          : rounds as List<RoundLog<HiitExerciseLog>>,
      measures: measures == const $CopyWithPlaceholder()
          ? _value.measures
          // ignore: cast_nullable_to_non_nullable
          : measures as SessionMeasures?,
      plannedSessionSnapshot:
          plannedSessionSnapshot == const $CopyWithPlaceholder()
          ? _value.plannedSessionSnapshot
          // ignore: cast_nullable_to_non_nullable
          : plannedSessionSnapshot
                as PlannedSessionSnapshot<HiitExerciseParameters>?,
    );
  }
}

extension $HiitSessionLogCopyWith on HiitSessionLog {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfHiitSessionLog.copyWith(...)` or `instanceOfHiitSessionLog.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$HiitSessionLogCWProxy get copyWith => _$HiitSessionLogCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ClassicSessionLog _$ClassicSessionLogFromJson(Map<String, dynamic> json) =>
    ClassicSessionLog(
      id: (json['id'] as num).toInt(),
      sessionId: (json['session_id'] as num?)?.toInt(),
      name: json['name'] as String,
      programName: json['program_name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: DateTime.parse(json['ended_at'] as String),
      localDay: _$JsonConverterFromJson<String, DateTime>(
        json['local_day'],
        const CalendarDayConverter().fromJson,
      ),
      rounds: (json['rounds'] as List<dynamic>)
          .map(
            (e) => RoundLog<ClassicExerciseLog>.fromJson(
              e as Map<String, dynamic>,
              (value) =>
                  ClassicExerciseLog.fromJson(value as Map<String, dynamic>),
            ),
          )
          .toList(),
      measures: json['measures'] == null
          ? null
          : SessionMeasures.fromJson(json['measures'] as Map<String, dynamic>),
      plannedSessionSnapshot: _classicSnapshotFromJson(
        json['planned_session_snapshot'],
      ),
    );

Map<String, dynamic> _$ClassicSessionLogToJson(ClassicSessionLog instance) =>
    <String, dynamic>{
      'id': instance.id,
      'session_id': instance.sessionId,
      'name': instance.name,
      'program_name': instance.programName,
      'started_at': instance.startedAt.toIso8601String(),
      'ended_at': instance.endedAt.toIso8601String(),
      'local_day': _$JsonConverterToJson<String, DateTime>(
        instance.localDay,
        const CalendarDayConverter().toJson,
      ),
      'measures': instance.measures?.toJson(),
      'rounds': instance.rounds
          .map((e) => e.toJson((value) => value.toJson()))
          .toList(),
      'planned_session_snapshot': instance.plannedSessionSnapshot?.toJson(
        (value) => value.toJson(),
      ),
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

AmrapSessionLog _$AmrapSessionLogFromJson(Map<String, dynamic> json) =>
    AmrapSessionLog(
      id: (json['id'] as num).toInt(),
      sessionId: (json['session_id'] as num?)?.toInt(),
      name: json['name'] as String,
      programName: json['program_name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: DateTime.parse(json['ended_at'] as String),
      localDay: _$JsonConverterFromJson<String, DateTime>(
        json['local_day'],
        const CalendarDayConverter().fromJson,
      ),
      rounds: (json['rounds'] as List<dynamic>)
          .map(
            (e) => RoundLog<AmrapExerciseLog>.fromJson(
              e as Map<String, dynamic>,
              (value) =>
                  AmrapExerciseLog.fromJson(value as Map<String, dynamic>),
            ),
          )
          .toList(),
      measures: json['measures'] == null
          ? null
          : SessionMeasures.fromJson(json['measures'] as Map<String, dynamic>),
      plannedSessionSnapshot: _amrapSnapshotFromJson(
        json['planned_session_snapshot'],
      ),
    );

Map<String, dynamic> _$AmrapSessionLogToJson(AmrapSessionLog instance) =>
    <String, dynamic>{
      'id': instance.id,
      'session_id': instance.sessionId,
      'name': instance.name,
      'program_name': instance.programName,
      'started_at': instance.startedAt.toIso8601String(),
      'ended_at': instance.endedAt.toIso8601String(),
      'local_day': _$JsonConverterToJson<String, DateTime>(
        instance.localDay,
        const CalendarDayConverter().toJson,
      ),
      'measures': instance.measures?.toJson(),
      'rounds': instance.rounds
          .map((e) => e.toJson((value) => value.toJson()))
          .toList(),
      'planned_session_snapshot': instance.plannedSessionSnapshot?.toJson(
        (value) => value.toJson(),
      ),
    };

EmomSessionLog _$EmomSessionLogFromJson(Map<String, dynamic> json) =>
    EmomSessionLog(
      id: (json['id'] as num).toInt(),
      sessionId: (json['session_id'] as num?)?.toInt(),
      name: json['name'] as String,
      programName: json['program_name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: DateTime.parse(json['ended_at'] as String),
      localDay: _$JsonConverterFromJson<String, DateTime>(
        json['local_day'],
        const CalendarDayConverter().fromJson,
      ),
      rounds: (json['rounds'] as List<dynamic>)
          .map(
            (e) => RoundLog<EmomExerciseLog>.fromJson(
              e as Map<String, dynamic>,
              (value) =>
                  EmomExerciseLog.fromJson(value as Map<String, dynamic>),
            ),
          )
          .toList(),
      measures: json['measures'] == null
          ? null
          : SessionMeasures.fromJson(json['measures'] as Map<String, dynamic>),
      plannedSessionSnapshot: _emomSnapshotFromJson(
        json['planned_session_snapshot'],
      ),
    );

Map<String, dynamic> _$EmomSessionLogToJson(EmomSessionLog instance) =>
    <String, dynamic>{
      'id': instance.id,
      'session_id': instance.sessionId,
      'name': instance.name,
      'program_name': instance.programName,
      'started_at': instance.startedAt.toIso8601String(),
      'ended_at': instance.endedAt.toIso8601String(),
      'local_day': _$JsonConverterToJson<String, DateTime>(
        instance.localDay,
        const CalendarDayConverter().toJson,
      ),
      'measures': instance.measures?.toJson(),
      'rounds': instance.rounds
          .map((e) => e.toJson((value) => value.toJson()))
          .toList(),
      'planned_session_snapshot': instance.plannedSessionSnapshot?.toJson(
        (value) => value.toJson(),
      ),
    };

HiitSessionLog _$HiitSessionLogFromJson(Map<String, dynamic> json) =>
    HiitSessionLog(
      id: (json['id'] as num).toInt(),
      sessionId: (json['session_id'] as num?)?.toInt(),
      name: json['name'] as String,
      programName: json['program_name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: DateTime.parse(json['ended_at'] as String),
      localDay: _$JsonConverterFromJson<String, DateTime>(
        json['local_day'],
        const CalendarDayConverter().fromJson,
      ),
      rounds: (json['rounds'] as List<dynamic>)
          .map(
            (e) => RoundLog<HiitExerciseLog>.fromJson(
              e as Map<String, dynamic>,
              (value) =>
                  HiitExerciseLog.fromJson(value as Map<String, dynamic>),
            ),
          )
          .toList(),
      measures: json['measures'] == null
          ? null
          : SessionMeasures.fromJson(json['measures'] as Map<String, dynamic>),
      plannedSessionSnapshot: _hiitSnapshotFromJson(
        json['planned_session_snapshot'],
      ),
    );

Map<String, dynamic> _$HiitSessionLogToJson(HiitSessionLog instance) =>
    <String, dynamic>{
      'id': instance.id,
      'session_id': instance.sessionId,
      'name': instance.name,
      'program_name': instance.programName,
      'started_at': instance.startedAt.toIso8601String(),
      'ended_at': instance.endedAt.toIso8601String(),
      'local_day': _$JsonConverterToJson<String, DateTime>(
        instance.localDay,
        const CalendarDayConverter().toJson,
      ),
      'measures': instance.measures?.toJson(),
      'rounds': instance.rounds
          .map((e) => e.toJson((value) => value.toJson()))
          .toList(),
      'planned_session_snapshot': instance.plannedSessionSnapshot?.toJson(
        (value) => value.toJson(),
      ),
    };
