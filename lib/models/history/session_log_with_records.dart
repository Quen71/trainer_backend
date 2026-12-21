import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/history/session_log.dart';
import 'package:trainer_backend/models/history/session_log_records.dart';

part 'session_log_with_records.g.dart';

/// A note as its detail reads it each time it opens: the [SessionLog] and
/// its records content, computed by the server at the date of the session,
/// each verdict still true or « de l'époque » (ADR 0005 in the app
/// repository).
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class SessionLogWithRecords {
  /// Creates a [SessionLogWithRecords].
  const SessionLogWithRecords({
    required this.sessionLog,
    required this.records,
  });

  /// Creates a [SessionLogWithRecords] from a JSON object.
  factory SessionLogWithRecords.fromJson(Map<String, dynamic> json) =>
      _$SessionLogWithRecordsFromJson(json);

  /// The note, as the Notes list reads it: each exercise with its exercise
  /// ID, each element with its starting objective.
  final SessionLog sessionLog;

  /// The records content of [sessionLog].
  final SessionLogRecords records;

  /// Converts this [SessionLogWithRecords] to a JSON object.
  Map<String, dynamic> toJson() => _$SessionLogWithRecordsToJson(this);
}
