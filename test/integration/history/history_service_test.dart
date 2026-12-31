import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/models/history/exercise_log.dart';
import 'package:trainer_backend/models/history/round_log.dart';
import 'package:trainer_backend/models/history/session_log.dart';
import 'package:trainer_backend/models/training/exercise.dart';
import 'package:trainer_backend/models/training/parameters/exercise_parameters.dart';
import 'package:trainer_backend/models/training/program.dart';
import 'package:trainer_backend/models/training/session.dart';
import 'package:trainer_backend/services/history.service.dart';
import 'package:trainer_backend/services/programs.service.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../fixtures/test_session_logs.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// Integration tests for [HistoryService].
///
/// Covers [HistoryService.createSessionLog] and [HistoryService.fetchUserSessionsLogs]
/// for all 4 session/log types: Classic, AMRAP, EMOM, and HIIT.
///
/// Uses [TestAccounts.premiumUser] to avoid subscription limit interference.
/// Each test creates a program via [ProgramsService] first to obtain real
/// session and exercise IDs required by the session log RPC.
///
/// IMPORTANT — concurrency:
/// A single [setUpAll] signs-in and cleans-up ONCE per file. Each test registers
/// an [addTearDown] to remove only the data it created.
/// For a fully deterministic run, prefer: flutter test test/integration/ --concurrency=1
void main() {
  late SupabaseClient supabase;

  /// Deletes the athlete's session logs, then the program: the logs would
  /// otherwise outlive the program.
  Future<void> deleteProgramWithLogs(int programId) async {
    final String? userId = supabase.auth.currentUser?.id;
    if (userId != null) {
      await supabase.from('session_logs').delete().eq('user_id', userId);
    }
    await ProgramsService.deleteProgram(programId, today: DateTime.now());
  }

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  // ---------------------------------------------------------------------------
  // createSessionLog
  // ---------------------------------------------------------------------------

  group('createSessionLog', () {
    test(
      'should create a Classic session log and return a valid response',
      () async {
        final Program program = await ProgramsService.createFullProgram(
          TestPrograms.createSimpleProgram(name: 'Program for Classic Log'),
        );
        addTearDown(() async => deleteProgramWithLogs(program.id));
        final ClassicSession session = program.sessions.first as ClassicSession;
        final Exercise exercise = session.exercises.first;

        final CreateSessionLogResponse response =
            await HistoryService.createSessionLog(
              TestSessionLogs.createClassicSessionLog(
                sessionId: session.id,
                sessionExerciseId: exercise.id,
              ),
            );

        expect(response.sessionLog.id, greaterThan(0));
        expect(response.sessionLog.sessionId, equals(session.id));
        expect(response.sessionLog, isA<ClassicSessionLog>());
      },
    );

    test('should return an updatedSessionPreview in the response', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createSimpleProgram(name: 'Program for Preview Test'),
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));
      final ClassicSession session = program.sessions.first as ClassicSession;
      final Exercise exercise = session.exercises.first;

      final CreateSessionLogResponse response =
          await HistoryService.createSessionLog(
            TestSessionLogs.createClassicSessionLog(
              sessionId: session.id,
              sessionExerciseId: exercise.id,
            ),
          );

      expect(response.updatedSessionPreview.id, equals(session.id));
    });

    test('should create an AMRAP session log', () async {
      final Program base = await ProgramsService.createFullProgram(
        Program.forCreation(
          name: 'Program for AMRAP Log',
          sessions: <Session>[
            TestPrograms.createAmrapSession(
              name: 'AMRAP Session',
              orderInProgram: 0,
            ),
          ],
        ),
      );
      addTearDown(() async => deleteProgramWithLogs(base.id));
      final AmrapSession session = base.sessions
          .whereType<AmrapSession>()
          .first;
      final Exercise exercise = session.exercises.first;

      final CreateSessionLogResponse response =
          await HistoryService.createSessionLog(
            TestSessionLogs.createAmrapSessionLog(
              sessionId: session.id,
              sessionExerciseId: exercise.id,
              roundCount: 4,
            ),
          );

      expect(response.sessionLog.id, greaterThan(0));
      expect(response.sessionLog.sessionId, equals(session.id));
      expect(response.sessionLog, isA<AmrapSessionLog>());
    });

    test('should create an EMOM session log', () async {
      final Program base = await ProgramsService.createFullProgram(
        Program.forCreation(
          name: 'Program for EMOM Log',
          sessions: <Session>[
            TestPrograms.createEmomSession(
              name: 'EMOM Session',
              orderInProgram: 0,
            ),
          ],
        ),
      );
      addTearDown(() async => deleteProgramWithLogs(base.id));
      final EmomSession session = base.sessions.whereType<EmomSession>().first;
      final Exercise exercise = session.exercises.first;

      final CreateSessionLogResponse response =
          await HistoryService.createSessionLog(
            TestSessionLogs.createEmomSessionLog(
              sessionId: session.id,
              sessionExerciseId: exercise.id,
            ),
          );

      expect(response.sessionLog.id, greaterThan(0));
      expect(response.sessionLog.sessionId, equals(session.id));
      expect(response.sessionLog, isA<EmomSessionLog>());
    });

    test('should create a HIIT session log', () async {
      final Program base = await ProgramsService.createFullProgram(
        Program.forCreation(
          name: 'Program for HIIT Log',
          sessions: <Session>[
            TestPrograms.createHiitSession(
              name: 'HIIT Session',
              orderInProgram: 0,
            ),
          ],
        ),
      );
      addTearDown(() async => deleteProgramWithLogs(base.id));
      final HiitSession session = base.sessions.whereType<HiitSession>().first;
      final Exercise exercise = session.exercises.first;

      final CreateSessionLogResponse response =
          await HistoryService.createSessionLog(
            TestSessionLogs.createHiitSessionLog(
              sessionId: session.id,
              sessionExerciseId: exercise.id,
            ),
          );

      expect(response.sessionLog.id, greaterThan(0));
      expect(response.sessionLog.sessionId, equals(session.id));
      expect(response.sessionLog, isA<HiitSessionLog>());
    });

    test('should increment log count after creation', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createSimpleProgram(name: 'Program for Count Test'),
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));
      final ClassicSession session = program.sessions.first as ClassicSession;
      final Exercise exercise = session.exercises.first;

      await HistoryService.createSessionLog(
        TestSessionLogs.createClassicSessionLog(
          sessionId: session.id,
          sessionExerciseId: exercise.id,
        ),
      );
      await HistoryService.createSessionLog(
        TestSessionLogs.createClassicSessionLog(
          sessionId: session.id,
          sessionExerciseId: exercise.id,
        ),
      );

      // Filter by sessionId to be resilient against logs from concurrent test files.
      final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(
        page: 0,
      );
      final List<SessionLog> ours = logs
          .where((SessionLog l) => l.sessionId == session.id)
          .toList();
      expect(ours.length, equals(2));
    });
  });

  // ---------------------------------------------------------------------------
  // fetchUserSessionsLogs
  // ---------------------------------------------------------------------------

  group('fetchUserSessionsLogs', () {
    test('should return empty list when no logs exist', () async {
      final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(
        page: 0,
      );
      expect(logs, isEmpty);
    });

    test('should return created logs on page 0', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createSimpleProgram(name: 'Program for Fetch Test'),
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));
      final ClassicSession session = program.sessions.first as ClassicSession;
      final Exercise exercise = session.exercises.first;

      await HistoryService.createSessionLog(
        TestSessionLogs.createClassicSessionLog(
          sessionId: session.id,
          sessionExerciseId: exercise.id,
        ),
      );

      final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(
        page: 0,
      );

      // Filter by sessionId to be resilient against logs from concurrent test files.
      final List<SessionLog> ours = logs
          .where((SessionLog l) => l.sessionId == session.id)
          .toList();
      expect(ours.length, equals(1));
      expect(ours.first.id, greaterThan(0));
      expect(ours.first, isA<ClassicSessionLog>());
    });

    test('should correctly deserialize all 4 log types', () async {
      // Arrange: Create a mixed-type program and one log per session type
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createMixedTypeProgram(
          name: 'Program for Multi-Type Fetch',
        ),
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));

      final ClassicSession classic = program.sessions
          .whereType<ClassicSession>()
          .first;
      final AmrapSession amrap = program.sessions
          .whereType<AmrapSession>()
          .first;
      final EmomSession emom = program.sessions.whereType<EmomSession>().first;
      final HiitSession hiit = program.sessions.whereType<HiitSession>().first;

      await HistoryService.createSessionLog(
        TestSessionLogs.createClassicSessionLog(
          sessionId: classic.id,
          sessionExerciseId: classic.exercises.first.id,
        ),
      );
      await HistoryService.createSessionLog(
        TestSessionLogs.createAmrapSessionLog(
          sessionId: amrap.id,
          sessionExerciseId: amrap.exercises.first.id,
        ),
      );
      await HistoryService.createSessionLog(
        TestSessionLogs.createEmomSessionLog(
          sessionId: emom.id,
          sessionExerciseId: emom.exercises.first.id,
        ),
      );
      await HistoryService.createSessionLog(
        TestSessionLogs.createHiitSessionLog(
          sessionId: hiit.id,
          sessionExerciseId: hiit.exercises.first.id,
        ),
      );

      // Act: Fetch all logs and filter to those from this test's program
      final List<SessionLog> all = await HistoryService.fetchUserSessionsLogs(
        page: 0,
      );
      final Set<int> ourSessionIds = <int>{
        classic.id,
        amrap.id,
        emom.id,
        hiit.id,
      };
      final List<SessionLog> ours = all
          .where((SessionLog l) => ourSessionIds.contains(l.sessionId))
          .toList();

      // Assert: All 4 types are present and deserialized correctly
      expect(ours.length, equals(4));
      expect(ours.whereType<ClassicSessionLog>().length, equals(1));
      expect(ours.whereType<AmrapSessionLog>().length, equals(1));
      expect(ours.whereType<EmomSessionLog>().length, equals(1));
      expect(ours.whereType<HiitSessionLog>().length, equals(1));
    });

    test('should return empty list for out-of-bounds page', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createSimpleProgram(name: 'Program for Pagination Test'),
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));
      final ClassicSession session = program.sessions.first as ClassicSession;
      final Exercise exercise = session.exercises.first;

      await HistoryService.createSessionLog(
        TestSessionLogs.createClassicSessionLog(
          sessionId: session.id,
          sessionExerciseId: exercise.id,
        ),
      );

      final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(
        page: 1,
      );
      expect(logs, isEmpty);
    });

    test('should respect pageSize parameter', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createSimpleProgram(name: 'Program for PageSize Test'),
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));
      final ClassicSession session = program.sessions.first as ClassicSession;
      final Exercise exercise = session.exercises.first;

      for (int i = 0; i < 4; i++) {
        await HistoryService.createSessionLog(
          TestSessionLogs.createClassicSessionLog(
            sessionId: session.id,
            sessionExerciseId: exercise.id,
          ),
        );
      }

      final List<SessionLog> page0 = await HistoryService.fetchUserSessionsLogs(
        page: 0,
        pageSize: 2,
      );
      final List<SessionLog> page1 = await HistoryService.fetchUserSessionsLogs(
        page: 1,
        pageSize: 2,
      );

      expect(page0.length, equals(2));
      expect(page1.length, greaterThanOrEqualTo(2));
      final List<SessionLog> allFetched = <SessionLog>[...page0, ...page1];
      final List<SessionLog> ours = allFetched
          .where((SessionLog l) => l.sessionId == session.id)
          .toList();
      expect(ours.length, equals(4));
    });
  });

  // ---------------------------------------------------------------------------
  // Skipped elements
  // ---------------------------------------------------------------------------

  group('skipped elements', () {
    final DateTime startedAt = DateTime.now().subtract(
      const Duration(hours: 1),
    );
    final DateTime endedAt = DateTime.now();

    /// A performed set, then a set skipped with the athlete's last target.
    List<SetLog> performedThenSkipped() => const <SetLog>[
      SetLog(
        number: 1,
        weight: 50,
        reps: 10,
        restDuration: Duration(minutes: 1),
      ),
      SetLog(
        number: 2,
        weight: 55,
        reps: 8,
        restDuration: Duration(seconds: 90),
        isSkipped: true,
      ),
    ];

    /// Creates a program holding [session] alone, and returns it as stored.
    Future<T> storedSession<T extends Session>(Session session) async {
      final Program program = await SessionLogHelper.createProgramWith(
        session,
        programName: 'Program for Skipped',
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));
      return program.sessions.single as T;
    }

    /// The planned exercise [plannedId] among the next session's [exercises].
    T nextExercise<T extends Exercise>(
      List<Exercise> exercises,
      int plannedId,
    ) => exercises.firstWhere((Exercise e) => e.id == plannedId) as T;

    Future<(ClassicSession, CreateSessionLogResponse)> recordClassic() async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createSimpleProgram(name: 'Program for Skipped Set'),
      );
      addTearDown(() async => deleteProgramWithLogs(program.id));
      final ClassicSession session = program.sessions.first as ClassicSession;

      final CreateSessionLogResponse response =
          await HistoryService.createSessionLog(
            ClassicSessionLog.forCreation(
              sessionId: session.id,
              name: 'Skipped Set Log',
              startedAt: startedAt,
              endedAt: endedAt,
              localDay: startedAt,
              rounds: <RoundLog<ClassicExerciseLog>>[
                RoundLog<ClassicExerciseLog>.forCreation(
                  roundNumber: 1,
                  exercises: <ClassicExerciseLog>[
                    ClassicExerciseLog.forCreation(
                      sessionExerciseId: session.exercises.first.id,
                      orderInRoundLog: 0,
                      sets: performedThenSkipped(),
                    ),
                  ],
                ),
              ],
            ),
          );
      return (session, response);
    }

    void expectPerformedThenSkipped(SessionLog log) {
      final List<SetLog> sets =
          ((log as ClassicSessionLog).rounds.single.exercises.single).sets;
      expect(
        sets.map((SetLog s) => (s.number, s.reps, s.weight, s.isSkipped)),
        <(int, int, double, bool)>[(1, 10, 50, false), (2, 8, 55, true)],
      );
    }

    test('a skipped set is kept with its target, and the note and the list of notes read it back', () async {
      final (ClassicSession session, CreateSessionLogResponse response) =
          await recordClassic();

      expectPerformedThenSkipped(response.sessionLog);

      final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(
        page: 0,
      );
      expectPerformedThenSkipped(
        logs.singleWhere((SessionLog l) => l.sessionId == session.id),
      );
    });

    test('the next session takes over the target of a skipped set', () async {
      final (ClassicSession session, CreateSessionLogResponse response) =
          await recordClassic();

      final ClassicExercise next = nextExercise<ClassicExercise>(
        (response.updatedSessionPreview as ClassicSession).exercises,
        session.exercises.first.id,
      );
      expect(
        next.objectiveParameters!.sets.map(
          (ClassicExerciseSet s) => (s.orderInExercise, s.repsNumber, s.weight),
        ),
        <(int, int, double)>[(1, 10, 50), (2, 8, 55)],
      );
    });

    test(
      'the next session takes over the target of a skipped AMRAP exercise',
      () async {
        final AmrapSession session = await storedSession<AmrapSession>(
          TestPrograms.createAmrapSession(name: 'AMRAP', orderInProgram: 0),
        );
        final int plannedId = session.exercises.first.id;

        final CreateSessionLogResponse response =
            await HistoryService.createSessionLog(
              AmrapSessionLog.forCreation(
                sessionId: session.id,
                name: 'Skipped AMRAP Log',
                startedAt: startedAt,
                endedAt: endedAt,
                localDay: startedAt,
                rounds: <RoundLog<AmrapExerciseLog>>[
                  RoundLog<AmrapExerciseLog>.forCreation(
                    roundNumber: 1,
                    exercises: <AmrapExerciseLog>[
                      AmrapExerciseLog(
                        id: 0,
                        sessionExerciseId: plannedId,
                        exerciseName: '',
                        orderInRoundLog: 0,
                        repsNumber: 12,
                        weight: 22.5,
                        isSkipped: true,
                      ),
                    ],
                  ),
                ],
              ),
            );

        final AmrapExerciseLog kept = (response.sessionLog as AmrapSessionLog)
            .rounds
            .single
            .exercises
            .single;
        expect(
          (kept.repsNumber, kept.weight, kept.isSkipped),
          (12, 22.5, true),
        );
        final AmrapExerciseParameters next = nextExercise<AmrapExercise>(
          (response.updatedSessionPreview as AmrapSession).exercises,
          plannedId,
        ).objectiveParameters!;
        expect((next.repsNumber, next.weight), (12, 22.5));
      },
    );

    test(
      'the next session takes over the target of a skipped EMOM exercise',
      () async {
        final EmomSession session = await storedSession<EmomSession>(
          TestPrograms.createEmomSession(name: 'EMOM', orderInProgram: 0),
        );
        final int plannedId = session.exercises.first.id;

        final CreateSessionLogResponse response =
            await HistoryService.createSessionLog(
              EmomSessionLog.forCreation(
                sessionId: session.id,
                name: 'Skipped EMOM Log',
                startedAt: startedAt,
                endedAt: endedAt,
                localDay: startedAt,
                rounds: <RoundLog<EmomExerciseLog>>[
                  RoundLog<EmomExerciseLog>.forCreation(
                    roundNumber: 1,
                    exercises: <EmomExerciseLog>[
                      EmomExerciseLog(
                        id: 0,
                        sessionExerciseId: plannedId,
                        exerciseName: '',
                        orderInRoundLog: 0,
                        duration: const Duration(seconds: 45),
                        repsNumber: 9,
                        weight: 17.5,
                        isSkipped: true,
                      ),
                    ],
                  ),
                ],
              ),
            );

        final EmomExerciseLog kept = (response.sessionLog as EmomSessionLog)
            .rounds
            .single
            .exercises
            .single;
        expect(
          (kept.duration, kept.repsNumber, kept.weight, kept.isSkipped),
          (const Duration(seconds: 45), 9, 17.5, true),
        );
        final EmomExerciseParameters next = nextExercise<EmomExercise>(
          (response.updatedSessionPreview as EmomSession).exercises,
          plannedId,
        ).objectiveParameters!;
        expect(
          (next.duration, next.repsNumber, next.weight),
          (const Duration(seconds: 45), 9, 17.5),
        );
      },
    );

    test(
      'the next session takes over the target of a skipped HIIT effort',
      () async {
        final HiitSession session = await storedSession<HiitSession>(
          TestPrograms.createHiitSession(name: 'HIIT', orderInProgram: 0),
        );
        final int plannedId = session.exercises.first.id;

        final CreateSessionLogResponse response =
            await HistoryService.createSessionLog(
              HiitSessionLog.forCreation(
                sessionId: session.id,
                name: 'Skipped HIIT Log',
                startedAt: startedAt,
                endedAt: endedAt,
                localDay: startedAt,
                rounds: <RoundLog<HiitExerciseLog>>[
                  RoundLog<HiitExerciseLog>.forCreation(
                    roundNumber: 1,
                    exercises: <HiitExerciseLog>[
                      HiitExerciseLog(
                        id: 0,
                        sessionExerciseId: plannedId,
                        exerciseName: '',
                        orderInRoundLog: 0,
                        effortDuration: const Duration(seconds: 35),
                        restDuration: const Duration(seconds: 25),
                        weight: 8,
                        isSkipped: true,
                      ),
                    ],
                  ),
                ],
              ),
            );

        final HiitExerciseLog kept = (response.sessionLog as HiitSessionLog)
            .rounds
            .single
            .exercises
            .single;
        expect(
          (kept.effortDuration, kept.restDuration, kept.weight, kept.isSkipped),
          (const Duration(seconds: 35), const Duration(seconds: 25), 8.0, true),
        );
        final HiitExerciseParameters next = nextExercise<HiitExercise>(
          (response.updatedSessionPreview as HiitSession).exercises,
          plannedId,
        ).objectiveParameters!;
        expect(
          (next.effortDuration, next.restDuration, next.weight),
          (const Duration(seconds: 35), const Duration(seconds: 25), 8.0),
        );
      },
    );
  });
}
