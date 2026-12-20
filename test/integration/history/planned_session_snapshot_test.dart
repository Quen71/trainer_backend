import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../fixtures/test_session_logs.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// A recorded session keeps the snapshot of its planned session that the app
/// sent: kept as sent, never copied from the program. A session without one,
/// with one of an unknown version, or with one that cannot be read, records
/// and reads normally.
///
/// Uses [TestAccounts.premiumUser] to avoid subscription limit interference.
void main() {
  late SupabaseClient supabase;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  tearDown(() async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  AmrapSessionLog amrapLog(AmrapSession session) =>
      TestSessionLogs.createAmrapSessionLog(
        sessionId: session.id,
        sessionExerciseId: session.exercises.first.id,
      );

  test('the snapshot sent is kept as sent, and read back in the response and the list', () async {
    final AmrapSession session = await SessionLogHelper.storedAmrapSession();
    // Differs from the program (20 min, its own objective): only what the
    // app sent can come back.
    final PlannedSessionSnapshot<AmrapExerciseParameters> sent =
        PlannedSessionSnapshot<AmrapExerciseParameters>(
          duration: const Duration(minutes: 12),
          exercises: <PlannedExerciseSnapshot<AmrapExerciseParameters>>[
            PlannedExerciseSnapshot<AmrapExerciseParameters>(
              sessionExerciseId: session.exercises.first.id,
              orderInSession: 0,
              name: 'Thrusters',
              objective: const AmrapExerciseParameters(
                repsNumber: 9,
                weight: 42.5,
              ),
            ),
          ],
        );

    final CreateSessionLogResponse response =
        await HistoryService.createSessionLog(
          amrapLog(session).copyWith(plannedSessionSnapshot: sent),
        );

    for (final SessionLog log in <SessionLog>[
      response.sessionLog,
      await SessionLogHelper.listed(response.sessionLog.id),
    ]) {
      final PlannedSessionSnapshot<AmrapExerciseParameters> kept =
          (log as AmrapSessionLog).plannedSessionSnapshot!;
      expect(kept.version, 1);
      expect(kept.duration, const Duration(minutes: 12));
      expect(kept.roundNumber, isNull);
      final PlannedExerciseSnapshot<AmrapExerciseParameters> exercise =
          kept.exercises.single;
      expect(exercise.sessionExerciseId, session.exercises.first.id);
      expect(exercise.orderInSession, 0);
      expect(exercise.name, 'Thrusters');
      expect(exercise.objective.repsNumber, 9);
      expect(exercise.objective.weight, 42.5);
      expect(log.rounds, hasLength(3));
    }
  });

  test('an EMOM snapshot keeps its round number, read back in the response and the list', () async {
    final EmomSession session =
        await SessionLogHelper.storedSession<EmomSession>(
          TestPrograms.createEmomSession(
            name: 'EMOM Session',
            orderInProgram: 0,
          ),
        );
    final int plannedId = session.exercises.first.id;
    // Differs from the program (10 rounds): only what the app sent can come
    // back.
    final PlannedSessionSnapshot<EmomExerciseParameters> sent =
        PlannedSessionSnapshot<EmomExerciseParameters>(
          roundNumber: 6,
          exercises: <PlannedExerciseSnapshot<EmomExerciseParameters>>[
            PlannedExerciseSnapshot<EmomExerciseParameters>(
              sessionExerciseId: plannedId,
              orderInSession: 0,
              name: 'Burpees',
              objective: const EmomExerciseParameters(
                duration: Duration(seconds: 45),
                repsNumber: 11,
                weight: 0,
              ),
            ),
          ],
        );

    final CreateSessionLogResponse response =
        await HistoryService.createSessionLog(
          TestSessionLogs.createEmomSessionLog(
            sessionId: session.id,
            sessionExerciseId: plannedId,
            roundCount: 6,
          ).copyWith(plannedSessionSnapshot: sent),
        );

    for (final SessionLog log in <SessionLog>[
      response.sessionLog,
      await SessionLogHelper.listed(response.sessionLog.id),
    ]) {
      final PlannedSessionSnapshot<EmomExerciseParameters> kept =
          (log as EmomSessionLog).plannedSessionSnapshot!;
      expect(kept.roundNumber, 6);
      expect(kept.duration, isNull);
      final PlannedExerciseSnapshot<EmomExerciseParameters> exercise =
          kept.exercises.single;
      expect(exercise.sessionExerciseId, plannedId);
      expect(exercise.name, 'Burpees');
      expect(exercise.objective.duration, const Duration(seconds: 45));
      expect(exercise.objective.repsNumber, 11);
      expect(exercise.objective.weight, 0.0);
    }
  });

  test('a HIIT snapshot keeps its round number, read back in the response and the list', () async {
    final HiitSession session =
        await SessionLogHelper.storedSession<HiitSession>(
          TestPrograms.createHiitSession(
            name: 'HIIT Session',
            orderInProgram: 0,
          ),
        );
    final int plannedId = session.exercises.first.id;
    // Differs from the program (8 rounds): only what the app sent can come
    // back.
    final PlannedSessionSnapshot<HiitExerciseParameters> sent =
        PlannedSessionSnapshot<HiitExerciseParameters>(
          roundNumber: 5,
          exercises: <PlannedExerciseSnapshot<HiitExerciseParameters>>[
            PlannedExerciseSnapshot<HiitExerciseParameters>(
              sessionExerciseId: plannedId,
              orderInSession: 0,
              name: 'Kettlebell swings',
              objective: const HiitExerciseParameters(
                effortDuration: Duration(seconds: 25),
                restDuration: Duration(seconds: 5),
                weight: 16,
              ),
            ),
          ],
        );

    final CreateSessionLogResponse response =
        await HistoryService.createSessionLog(
          TestSessionLogs.createHiitSessionLog(
            sessionId: session.id,
            sessionExerciseId: plannedId,
            roundCount: 5,
          ).copyWith(plannedSessionSnapshot: sent),
        );

    for (final SessionLog log in <SessionLog>[
      response.sessionLog,
      await SessionLogHelper.listed(response.sessionLog.id),
    ]) {
      final PlannedSessionSnapshot<HiitExerciseParameters> kept =
          (log as HiitSessionLog).plannedSessionSnapshot!;
      expect(kept.roundNumber, 5);
      expect(kept.duration, isNull);
      final PlannedExerciseSnapshot<HiitExerciseParameters> exercise =
          kept.exercises.single;
      expect(exercise.sessionExerciseId, plannedId);
      expect(exercise.name, 'Kettlebell swings');
      expect(exercise.objective.effortDuration, const Duration(seconds: 25));
      expect(exercise.objective.restDuration, const Duration(seconds: 5));
      expect(exercise.objective.weight, 16.0);
    }
  });

  test(
    'a session sent without a snapshot records and reads without one',
    () async {
      final AmrapSession session = await SessionLogHelper.storedAmrapSession();

      final CreateSessionLogResponse response =
          await HistoryService.createSessionLog(amrapLog(session));

      final SessionLog listed = await SessionLogHelper.listed(
        response.sessionLog.id,
      );
      expect(response.sessionLog.plannedSessionSnapshot, isNull);
      expect(listed.plannedSessionSnapshot, isNull);
      expect((listed as AmrapSessionLog).rounds, hasLength(3));
    },
  );

  test('a snapshot of an unknown version records, and the session reads normally without it', () async {
    final AmrapSession session = await SessionLogHelper.storedAmrapSession();
    final Map<String, dynamic> sent = amrapLog(session).toJson()
      ..['planned_session_snapshot'] = <String, dynamic>{
        'version': 2,
        'blocks': <Object>[
          <String, dynamic>{'kind': 'not understood here'},
        ],
      };

    final CreateSessionLogResponse response =
        await SessionLogHelper.recordAsSent(sent);

    final SessionLog listed = await SessionLogHelper.listed(
      response.sessionLog.id,
    );
    expect(response.sessionLog.plannedSessionSnapshot, isNull);
    expect(listed.plannedSessionSnapshot, isNull);
    expect(listed.name, 'AMRAP Session');
    expect((listed as AmrapSessionLog).rounds, hasLength(3));
  });

  test('a version 1 snapshot that cannot be read records, and the session and the list read normally without it', () async {
    final AmrapSession session = await SessionLogHelper.storedAmrapSession();
    final Map<String, dynamic> sent = amrapLog(session).toJson()
      ..['planned_session_snapshot'] = <String, dynamic>{
        'version': 1,
        'duration': 'twelve minutes',
        'exercises': <Object>[
          <String, dynamic>{'name': 'Thrusters'},
        ],
      };

    final CreateSessionLogResponse response =
        await SessionLogHelper.recordAsSent(sent);

    final SessionLog listed = await SessionLogHelper.listed(
      response.sessionLog.id,
    );
    expect(response.sessionLog.plannedSessionSnapshot, isNull);
    expect(listed.plannedSessionSnapshot, isNull);
    expect(listed.name, 'AMRAP Session');
    expect((listed as AmrapSessionLog).rounds, hasLength(3));
  });
}
