import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../fixtures/test_session_logs.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// A recorded session keeps its own copy of what it needs to be read later,
/// and survives the deletion of its exercise, session or program
/// (`docs/adr/0004-history-frozen-at-recording-and-kept-after-deletion.md` in
/// the app repository). Only deleting the account erases the history.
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

  group('deleting a program with history', () {
    test(
      'succeeds and keeps the note with its names, format and performances',
      () async {
        final SessionLog recorded =
            await SessionLogHelper.createRecordedSession(
              programName: 'Program Deleted With History',
            );

        final List<Program> programs = await ProgramsService.fetchUserPrograms(
          page: 0,
          pageSize: 50,
        );
        await ProgramsService.deleteProgram(
          programs
              .singleWhere(
                (Program p) => p.name == 'Program Deleted With History',
              )
              .id,
          today: DateTime.now(),
        );

        final SessionLog note = await SessionLogHelper.listed(recorded.id);
        expect(note, isA<ClassicSessionLog>());
        expect(note.sessionId, isNull);
        expect(note.name, 'Session 1');
        expect(note.programName, 'Program Deleted With History');
        final ClassicExerciseLog exercise =
            (note as ClassicSessionLog).rounds.single.exercises.single;
        expect(exercise.sessionExerciseId, isNull);
        expect(exercise.exerciseName, 'Exercise 1');
        expect(exercise.sets.map((SetLog s) => s.reps), <int>[10, 10, 10]);
        expect(exercise.sets.map((SetLog s) => s.weight), <double>[50, 50, 50]);
      },
    );
  });

  group('deleting a session with history', () {
    test('succeeds and keeps the note with its names', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createProgramWithMultipleSessions(
          name: 'Program Losing A Session',
          sessionCount: 2,
        ),
      );
      final ClassicSession session = program.sessions.first as ClassicSession;
      final CreateSessionLogResponse recorded =
          await HistoryService.createSessionLog(
            TestSessionLogs.createClassicSessionLog(
              sessionId: session.id,
              sessionExerciseId: session.exercises.first.id,
            ),
          );

      await ProgramsService.deleteSession(session.id, today: DateTime.now());

      final SessionLog note = await SessionLogHelper.listed(
        recorded.sessionLog.id,
      );
      expect(note.sessionId, isNull);
      expect(note.name, session.name);
      expect(note.programName, 'Program Losing A Session');
      final ClassicExerciseLog exercise =
          (note as ClassicSessionLog).rounds.single.exercises.single;
      expect(exercise.sessionExerciseId, isNull);
      expect(exercise.exerciseName, 'Exercise 1');
    });
  });

  group('the ID of the session a note comes from', () {
    test('is copied into the note when it is recorded', () async {
      final ClassicSession session =
          await SessionLogHelper.storedSession<ClassicSession>(
            TestPrograms.createSimpleProgram().sessions.first,
          );
      final CreateSessionLogResponse recorded =
          await HistoryService.createSessionLog(
            TestSessionLogs.createClassicSessionLog(
              sessionId: session.id,
              sessionExerciseId: session.exercises.first.id,
            ),
          );

      expect(await SessionLogHelper.sessionIdsOf(recorded.sessionLog.id), (
        live: session.id,
        atRecording: session.id,
      ));
    });

    test('stays in the note when the session, then a whole program, is '
        'deleted, while the ordinary link is emptied', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createProgramWithMultipleSessions(
          name: 'Program Deleted After Its Session',
          sessionCount: 2,
        ),
      );
      final List<ClassicSession> sessions = program.sessions
          .cast<ClassicSession>();
      final List<int> notes = <int>[
        for (final ClassicSession session in sessions)
          (await HistoryService.createSessionLog(
            TestSessionLogs.createClassicSessionLog(
              sessionId: session.id,
              sessionExerciseId: session.exercises.first.id,
            ),
          )).sessionLog.id,
      ];

      await ProgramsService.deleteSession(
        sessions.first.id,
        today: DateTime.now(),
      );

      expect(await SessionLogHelper.sessionIdsOf(notes.first), (
        live: null,
        atRecording: sessions.first.id,
      ));
      expect(await SessionLogHelper.sessionIdsOf(notes.last), (
        live: sessions.last.id,
        atRecording: sessions.last.id,
      ));

      await ProgramsService.deleteProgram(program.id, today: DateTime.now());

      for (final (int i, int note) in notes.indexed) {
        expect(await SessionLogHelper.sessionIdsOf(note), (
          live: null,
          atRecording: sessions[i].id,
        ));
      }
    });
  });

  group('removing a practised exercise from its session', () {
    test('succeeds and keeps the note of that exercise', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createSimpleProgram(
          name: 'Program Losing An Exercise',
          exerciseCount: 2,
        ),
      );
      final ClassicSession session = program.sessions.first as ClassicSession;
      final ClassicExercise removed = session.exercises.first;
      final CreateSessionLogResponse recorded =
          await HistoryService.createSessionLog(
            TestSessionLogs.createClassicSessionLog(
              sessionId: session.id,
              sessionExerciseId: removed.id,
            ),
          );

      await SessionsService.updateFullSession(
        session.copyWith(
          exercises: <ClassicExercise>[
            session.exercises.last.copyWith(orderInSession: 0),
          ],
        ),
      );

      final SessionLog note = await SessionLogHelper.listed(
        recorded.sessionLog.id,
      );
      expect(note.sessionId, session.id);
      final ClassicExerciseLog exercise =
          (note as ClassicSessionLog).rounds.single.exercises.single;
      expect(exercise.sessionExerciseId, isNull);
      expect(exercise.exerciseName, removed.name);
      expect(exercise.sets, hasLength(3));
    });
  });

  group('renaming after recording', () {
    test('keeps the names of the day in the note', () async {
      final SessionLog recorded = await SessionLogHelper.createRecordedSession(
        programName: 'Program Before Rename',
      );
      final List<Program> programs = await ProgramsService.fetchUserPrograms(
        page: 0,
        pageSize: 50,
      );
      final Program program = programs.singleWhere(
        (Program p) => p.name == 'Program Before Rename',
      );
      final ClassicSession session = program.sessions.first as ClassicSession;

      await SessionsService.updateFullSession(
        session.copyWith(
          name: 'Session After Rename',
          exercises: <ClassicExercise>[
            session.exercises.single.copyWith(name: 'Bulgarian Split Squat'),
          ],
        ),
      );
      await ProgramsService.updateFullProgram(
        program.copyWith(name: 'Program After Rename'),
      );

      final SessionLog note = await SessionLogHelper.listed(recorded.id);
      expect(note.name, 'Session 1');
      expect(note.programName, 'Program Before Rename');
      expect(
        (note as ClassicSessionLog).rounds.single.exercises.single.exerciseName,
        'Exercise 1',
      );
    });
  });

  group('deleting the account with history', () {
    test('succeeds', () async {
      final int stamp = DateTime.now().millisecondsSinceEpoch;
      final String email = 'history-deletion-$stamp@trainer.test';
      const String password = 'History-deletion-1';
      await supabase.rpc<dynamic>(
        'create_test_user',
        params: <String, dynamic>{
          'p_email': email,
          'p_password': password,
          'p_username': 'del_${stamp % 1000000000000}',
        },
      );
      await TestSetup.signIn(
        supabase,
        TestAccount(email: email, password: password, userId: '', plan: null),
      );
      await SessionLogHelper.createRecordedSession(
        programName: 'Program Of A Deleted Account',
      );

      await AuthService.deleteAccount();
      await supabase.auth.signOut();

      await expectLater(
        supabase.auth.signInWithPassword(email: email, password: password),
        throwsA(isA<AuthException>()),
      );
    });
  });
}
