import 'package:trainer_backend/clients/trainer.api.dart';
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../fixtures/test_programs.dart';
import '../fixtures/test_session_logs.dart';

/// Creates the data a recorded session needs for the signed-in athlete.
class SessionLogHelper {
  SessionLogHelper._();

  /// Creates a one-session program and records a Classic session log on it.
  ///
  /// Returns the created log. Cleanup is left to the caller, usually
  /// `CleanupHelper.cleanupUserData` for the same athlete.
  static Future<SessionLog> createRecordedSession({
    String programName = 'Program for Session Measures',
  }) async {
    final Program program = await ProgramsService.createFullProgram(
      TestPrograms.createSimpleProgram(name: programName),
    );
    final ClassicSession session = program.sessions.first as ClassicSession;
    final CreateSessionLogResponse response =
        await HistoryService.createSessionLog(
          TestSessionLogs.createClassicSessionLog(
            sessionId: session.id,
            sessionExerciseId: session.exercises.first.id,
          ),
        );
    return response.sessionLog;
  }

  /// Creates a program holding [session] alone for the signed-in athlete.
  ///
  /// Returns the program as stored. Cleanup is left to the caller.
  static Future<Program> createProgramWith(
    Session session, {
    String programName = 'Program for Session Logs',
  }) => ProgramsService.createFullProgram(
    Program.forCreation(name: programName, sessions: <Session>[session]),
  );

  /// Creates a program holding [session] alone for the signed-in athlete, and
  /// returns the session as stored, with its IDs.
  ///
  /// Cleanup is left to the caller.
  static Future<T> storedSession<T extends Session>(
    Session session, {
    String programName = 'Program for Session Logs',
  }) async =>
      (await createProgramWith(
            session,
            programName: programName,
          )).sessions.single
          as T;

  /// Creates a program holding one AMRAP session named `AMRAP Session` for
  /// the signed-in athlete, and returns the session as stored.
  ///
  /// Cleanup is left to the caller.
  static Future<AmrapSession> storedAmrapSession() =>
      storedSession<AmrapSession>(
        TestPrograms.createAmrapSession(
          name: 'AMRAP Session',
          orderInProgram: 0,
        ),
      );

  /// Records [sessionLogData] through the `create_session_log` RPC exactly as
  /// given, without going through the [SessionLog] model, and reads the
  /// response.
  ///
  /// For what the app's models cannot send: a key left out, or a value
  /// written by another version of the app.
  static Future<CreateSessionLogResponse> recordAsSent(
    Map<String, dynamic> sessionLogData,
  ) async {
    final dynamic data = await TrainerAPI.client.rpc<dynamic>(
      'create_session_log',
      params: <String, dynamic>{'session_log_data': sessionLogData},
    );
    return CreateSessionLogResponse.fromJson(data as Map<String, dynamic>);
  }

  /// Returns the signed-in athlete's log [sessionLogId] as the Notes list
  /// (paginated history) serves it.
  static Future<SessionLog> listed(int sessionLogId) async {
    final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(
      page: 0,
      pageSize: 50,
    );
    return logs.singleWhere((SessionLog l) => l.id == sessionLogId);
  }

  /// Returns whether the signed-in athlete's log [sessionLogId] is kept as
  /// having made a record; `null` when it is not known.
  ///
  /// Read from the table: no call of the package returns it, which only the
  /// server uses, to find the last record without computing every session.
  static Future<bool?> hasRecordOf(int sessionLogId) async {
    final Map<String, dynamic> row = await TrainerAPI.client
        .from('session_logs')
        .select('has_record')
        .eq('id', sessionLogId)
        .single();
    return row['has_record'] as bool?;
  }

  /// Returns the two session IDs the signed-in athlete's log [sessionLogId]
  /// holds: the live link, emptied when the session is deleted, and the copy
  /// taken at recording, which stays.
  ///
  /// Read from the table: no call of the package returns the copy, which only
  /// the server uses, to judge past weeks (ADR 0007 in the app repository).
  static Future<({int? live, int? atRecording})> sessionIdsOf(
    int sessionLogId,
  ) async {
    final Map<String, dynamic> row = await TrainerAPI.client
        .from('session_logs')
        .select('session_id, session_id_at_recording')
        .eq('id', sessionLogId)
        .single();
    return (
      live: row['session_id'] as int?,
      atRecording: row['session_id_at_recording'] as int?,
    );
  }
}
