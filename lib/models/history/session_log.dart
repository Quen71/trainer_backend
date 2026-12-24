import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';
import 'package:trainer_backend/models/history/exercise_log.dart';
import 'package:trainer_backend/models/history/planned_session_snapshot.dart';
import 'package:trainer_backend/models/history/round_log.dart';
import 'package:trainer_backend/models/history/session_measures.dart';
import 'package:trainer_backend/models/training/enums/session_type.dart';
import 'package:trainer_backend/models/training/parameters/exercise_parameters.dart';

part 'session_log.g.dart';

/// A sealed class representing a log of a completed training session.
///
/// This class serves as a base for different types of session logs,
/// distinguished by the [SessionType]. It uses a factory constructor
/// to deserialize the correct subclass from JSON based on the `type` field.
@JsonSerializable(
  fieldRename: FieldRename.snake,
  createFactory: false,
  createToJson: false,
)
sealed class SessionLog {
  /// Creates an instance of [SessionLog].
  const SessionLog({
    required this.id,
    required this.sessionId,
    required this.name,
    required this.programName,
    required this.startedAt,
    required this.endedAt,
    this.localDay,
    this.measures,
  });

  /// A factory for creating a [SessionLog] instance from a JSON object.
  ///
  /// It determines the concrete type of the session log
  /// (e.g., [ClassicSessionLog], [AmrapSessionLog]) based on the `type`
  /// field in the JSON and delegates the deserialization to the
  /// corresponding subclass.
  factory SessionLog.fromJson(Map<String, dynamic> json) {
    final String type = json['type'] as String;
    switch (SessionType.fromJson(type)) {
      case SessionType.classic:
        return ClassicSessionLog.fromJson(json);
      case SessionType.amrap:
        return AmrapSessionLog.fromJson(json);
      case SessionType.emom:
        return EmomSessionLog.fromJson(json);
      case SessionType.hiit:
        return HiitSessionLog.fromJson(json);
    }
  }

  /// The unique identifier for the session log.
  final int id;

  /// The ID of the planned [Session] this log was recorded from.
  ///
  /// `null` once that session, or its program, is deleted: the log outlives
  /// it.
  final int? sessionId;

  /// The name of the session on the day it was recorded.
  final String name;

  /// The name of the program on the day the session was recorded.
  final String programName;

  /// The timestamp when the session started.
  final DateTime startedAt;

  /// The timestamp when the session ended. Can be null if in progress.
  final DateTime endedAt;

  /// The local day of the session: the date on the athlete's phone when the
  /// session really started, pauses included (ADR 0006 in the app
  /// repository). Only its year, month and day count; it is read back at
  /// midnight.
  ///
  /// It can differ from the day of [startedAt], which is the end minus the
  /// active time. The server keeps it as sent and never derives it again.
  ///
  /// `null` only in a log built without it: the server then keeps the day of
  /// [startedAt] in Paris, and always returns one.
  @CalendarDayConverter()
  final DateTime? localDay;

  /// The session measures kept with this session, completed after the fact.
  ///
  /// `null` when the session has no measure.
  final SessionMeasures? measures;

  /// The planned session as it stood when the athlete started it, sent by the
  /// app with the recorded session.
  ///
  /// `null` when the session was recorded without one, or when its snapshot
  /// is of a version this package cannot read.
  PlannedSessionSnapshot<Object>? get plannedSessionSnapshot;

  /// Converts this [SessionLog] to a JSON object.
  ///
  /// This method must be implemented by all subclasses.
  Map<String, dynamic> toJson();
}

/// A log for a 'Classic' style training session.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class ClassicSessionLog extends SessionLog {
  /// Creates an instance of [ClassicSessionLog].
  const ClassicSessionLog({
    required super.id,
    required super.sessionId,
    required super.name,
    required super.programName,
    required super.startedAt,
    required super.endedAt,
    super.localDay,
    required this.rounds,
    super.measures,
    this.plannedSessionSnapshot,
  });

  /// A factory for creating a [ClassicSessionLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0 as it will be assigned by the database.
  factory ClassicSessionLog.forCreation({
    required int sessionId,
    required String name,
    required DateTime startedAt,
    required DateTime endedAt,
    DateTime? localDay,
    required List<RoundLog<ClassicExerciseLog>> rounds,
    PlannedSessionSnapshot<ClassicExerciseParameters>? plannedSessionSnapshot,
  }) => ClassicSessionLog(
    id: 0,
    sessionId: sessionId,
    name: name,
    programName: '',
    startedAt: startedAt,
    endedAt: endedAt,
    localDay: localDay,
    rounds: rounds,
    plannedSessionSnapshot: plannedSessionSnapshot,
  );

  /// Creates a [ClassicSessionLog] from a JSON object.
  factory ClassicSessionLog.fromJson(Map<String, dynamic> json) =>
      _$ClassicSessionLogFromJson(json);

  /// A list of rounds performed during the classic session.
  ///
  /// Although classic sessions are typically set-based, they are modeled
  /// here as a single round for consistency.
  final List<RoundLog<ClassicExerciseLog>> rounds;

  @override
  @JsonKey(fromJson: _classicSnapshotFromJson)
  final PlannedSessionSnapshot<ClassicExerciseParameters>?
  plannedSessionSnapshot;

  @override
  Map<String, dynamic> toJson() => _$ClassicSessionLogToJson(this);
}

/// A log for an 'AMRAP' (As Many Rounds As Possible) style session.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class AmrapSessionLog extends SessionLog {
  /// Creates an instance of [AmrapSessionLog].
  const AmrapSessionLog({
    required super.id,
    required super.sessionId,
    required super.name,
    required super.programName,
    required super.startedAt,
    required super.endedAt,
    super.localDay,
    required this.rounds,
    super.measures,
    this.plannedSessionSnapshot,
  });

  /// A factory for creating an [AmrapSessionLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0 as it will be assigned by the database.
  factory AmrapSessionLog.forCreation({
    required int sessionId,
    required String name,
    required DateTime startedAt,
    required DateTime endedAt,
    DateTime? localDay,
    required List<RoundLog<AmrapExerciseLog>> rounds,
    PlannedSessionSnapshot<AmrapExerciseParameters>? plannedSessionSnapshot,
  }) => AmrapSessionLog(
    id: 0,
    sessionId: sessionId,
    name: name,
    programName: '',
    startedAt: startedAt,
    endedAt: endedAt,
    localDay: localDay,
    rounds: rounds,
    plannedSessionSnapshot: plannedSessionSnapshot,
  );

  /// Creates an [AmrapSessionLog] from a JSON object.
  factory AmrapSessionLog.fromJson(Map<String, dynamic> json) =>
      _$AmrapSessionLogFromJson(json);

  /// The list of rounds completed during the AMRAP session.
  final List<RoundLog<AmrapExerciseLog>> rounds;

  @override
  @JsonKey(fromJson: _amrapSnapshotFromJson)
  final PlannedSessionSnapshot<AmrapExerciseParameters>? plannedSessionSnapshot;

  @override
  Map<String, dynamic> toJson() => _$AmrapSessionLogToJson(this);
}

/// A log for an 'EMOM' (Every Minute On the Minute) style session.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class EmomSessionLog extends SessionLog {
  /// Creates an instance of [EmomSessionLog].
  const EmomSessionLog({
    required super.id,
    required super.sessionId,
    required super.name,
    required super.programName,
    required super.startedAt,
    required super.endedAt,
    super.localDay,
    required this.rounds,
    super.measures,
    this.plannedSessionSnapshot,
  });

  /// A factory for creating an [EmomSessionLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0 as it will be assigned by the database.
  factory EmomSessionLog.forCreation({
    required int sessionId,
    required String name,
    required DateTime startedAt,
    required DateTime endedAt,
    DateTime? localDay,
    required List<RoundLog<EmomExerciseLog>> rounds,
    PlannedSessionSnapshot<EmomExerciseParameters>? plannedSessionSnapshot,
  }) => EmomSessionLog(
    id: 0,
    sessionId: sessionId,
    name: name,
    programName: '',
    startedAt: startedAt,
    endedAt: endedAt,
    localDay: localDay,
    rounds: rounds,
    plannedSessionSnapshot: plannedSessionSnapshot,
  );

  /// Creates an [EmomSessionLog] from a JSON object.
  factory EmomSessionLog.fromJson(Map<String, dynamic> json) =>
      _$EmomSessionLogFromJson(json);

  /// The list of rounds performed during the EMOM session.
  final List<RoundLog<EmomExerciseLog>> rounds;

  @override
  @JsonKey(fromJson: _emomSnapshotFromJson)
  final PlannedSessionSnapshot<EmomExerciseParameters>? plannedSessionSnapshot;

  @override
  Map<String, dynamic> toJson() => _$EmomSessionLogToJson(this);
}

/// A log for a 'HIIT' (High-Intensity Interval Training) style session.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
@CopyWith()
class HiitSessionLog extends SessionLog {
  /// Creates an instance of [HiitSessionLog].
  const HiitSessionLog({
    required super.id,
    required super.sessionId,
    required super.name,
    required super.programName,
    required super.startedAt,
    required super.endedAt,
    super.localDay,
    required this.rounds,
    super.measures,
    this.plannedSessionSnapshot,
  });

  /// A factory for creating a [HiitSessionLog] for insertion into the db.
  ///
  /// The [id] is initialized to 0 as it will be assigned by the database.
  factory HiitSessionLog.forCreation({
    required int sessionId,
    required String name,
    required DateTime startedAt,
    required DateTime endedAt,
    DateTime? localDay,
    required List<RoundLog<HiitExerciseLog>> rounds,
    PlannedSessionSnapshot<HiitExerciseParameters>? plannedSessionSnapshot,
  }) => HiitSessionLog(
    id: 0,
    sessionId: sessionId,
    name: name,
    programName: '',
    startedAt: startedAt,
    endedAt: endedAt,
    localDay: localDay,
    rounds: rounds,
    plannedSessionSnapshot: plannedSessionSnapshot,
  );

  /// Creates a [HiitSessionLog] from a JSON object.
  factory HiitSessionLog.fromJson(Map<String, dynamic> json) =>
      _$HiitSessionLogFromJson(json);

  /// The list of rounds performed during the HIIT session.
  final List<RoundLog<HiitExerciseLog>> rounds;

  @override
  @JsonKey(fromJson: _hiitSnapshotFromJson)
  final PlannedSessionSnapshot<HiitExerciseParameters>? plannedSessionSnapshot;

  @override
  Map<String, dynamic> toJson() => _$HiitSessionLogToJson(this);
}

PlannedSessionSnapshot<ClassicExerciseParameters>? _classicSnapshotFromJson(
  Object? json,
) => PlannedSessionSnapshot.tryFromJson(
  json,
  ClassicExerciseParameters.fromJson,
);

PlannedSessionSnapshot<AmrapExerciseParameters>? _amrapSnapshotFromJson(
  Object? json,
) => PlannedSessionSnapshot.tryFromJson(json, AmrapExerciseParameters.fromJson);

PlannedSessionSnapshot<EmomExerciseParameters>? _emomSnapshotFromJson(
  Object? json,
) => PlannedSessionSnapshot.tryFromJson(json, EmomExerciseParameters.fromJson);

PlannedSessionSnapshot<HiitExerciseParameters>? _hiitSnapshotFromJson(
  Object? json,
) => PlannedSessionSnapshot.tryFromJson(json, HiitExerciseParameters.fromJson);
