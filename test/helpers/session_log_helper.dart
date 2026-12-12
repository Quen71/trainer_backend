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

  /// Returns the signed-in athlete's log [sessionLogId] as the Notes list
  /// (paginated history) serves it.
  static Future<SessionLog> listed(int sessionLogId) async {
    final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(
      page: 0,
      pageSize: 50,
    );
    return logs.singleWhere((SessionLog l) => l.id == sessionLogId);
  }
}
