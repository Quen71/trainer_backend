import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/training/converters/duration_converter.dart';

part 'planned_session_snapshot.g.dart';

/// The planned session as it stood when the athlete started it, kept with the
/// recorded session (« photo de la séance prévue »).
///
/// The app takes it at the start of the session and sends it with the
/// recorded session; the server keeps it as sent, once per session, and never
/// copies it from the program. It is what the starting objectives and the
/// AMRAP duration are judged against later, even if the program has changed
/// since.
///
/// [P] is the objective of one planned exercise in the session's format:
/// [ClassicExerciseParameters], [AmrapExerciseParameters],
/// [EmomExerciseParameters] or [HiitExerciseParameters].
@JsonSerializable(
  fieldRename: FieldRename.snake,
  explicitToJson: true,
  genericArgumentFactories: true,
)
class PlannedSessionSnapshot<P> {
  /// Creates a [PlannedSessionSnapshot] of the [currentVersion].
  const PlannedSessionSnapshot({
    required this.exercises,
    this.duration,
    this.roundNumber,
    this.version = PlannedSessionSnapshot.currentVersion,
  });

  /// Creates a [PlannedSessionSnapshot] from a JSON object.
  ///
  /// Prefer [tryFromJson], which ignores a snapshot this package cannot read.
  factory PlannedSessionSnapshot.fromJson(
    Map<String, dynamic> json,
    P Function(Object? json) fromJsonP,
  ) => _$PlannedSessionSnapshotFromJson(json, fromJsonP);

  /// Reads a snapshot, or `null` when there is none, when its [version] is
  /// not the [currentVersion], or when its content cannot be read: a session
  /// log reads normally without it.
  static PlannedSessionSnapshot<P>? tryFromJson<P>(
    Object? json,
    P Function(Map<String, dynamic> json) objectiveFromJson,
  ) {
    if (json is! Map<String, dynamic> || json['version'] != currentVersion) {
      return null;
    }
    try {
      return PlannedSessionSnapshot<P>.fromJson(
        json,
        (Object? objective) =>
            objectiveFromJson(objective! as Map<String, dynamic>),
      );
    } on Object {
      // Malformed content, whatever the failure: the snapshot is only a
      // reference, the session log must still read.
      return null;
    }
  }

  /// The version of the snapshot's content written by this package.
  static const int currentVersion = 1;

  /// The version of the snapshot's content.
  final int version;

  /// The planned duration of an AMRAP session; `null` in the other formats.
  @DurationConverter()
  final Duration? duration;

  /// The planned number of rounds of an EMOM or HIIT session; `null` in the
  /// other formats.
  final int? roundNumber;

  /// The planned exercises, in their order in the session.
  final List<PlannedExerciseSnapshot<P>> exercises;

  /// Converts this [PlannedSessionSnapshot] to a JSON object.
  Map<String, dynamic> toJson(Object? Function(P value) toJsonP) =>
      _$PlannedSessionSnapshotToJson(this, toJsonP);
}

/// One planned exercise of a [PlannedSessionSnapshot]: its place in the
/// session, its name and its objective when the session started.
@JsonSerializable(
  fieldRename: FieldRename.snake,
  explicitToJson: true,
  genericArgumentFactories: true,
)
class PlannedExerciseSnapshot<P> {
  /// Creates a [PlannedExerciseSnapshot].
  const PlannedExerciseSnapshot({
    required this.sessionExerciseId,
    required this.orderInSession,
    required this.name,
    required this.objective,
  });

  /// Creates a [PlannedExerciseSnapshot] from a JSON object.
  factory PlannedExerciseSnapshot.fromJson(
    Map<String, dynamic> json,
    P Function(Object? json) fromJsonP,
  ) => _$PlannedExerciseSnapshotFromJson(json, fromJsonP);

  /// The ID of the planned exercise: its place in the session.
  ///
  /// The exercise logs recorded from it carry the same
  /// `sessionExerciseId`.
  final int sessionExerciseId;

  /// The order of the planned exercise in the session.
  final int orderInSession;

  /// The name of the exercise when the session started.
  final String name;

  /// The objective of the exercise when the session started: sets,
  /// repetitions, weights and durations, in the session's format.
  final P objective;

  /// Converts this [PlannedExerciseSnapshot] to a JSON object.
  Map<String, dynamic> toJson(Object? Function(P value) toJsonP) =>
      _$PlannedExerciseSnapshotToJson(this, toJsonP);
}
