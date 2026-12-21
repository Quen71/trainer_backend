import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../helpers/records_helper.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// The read of a note with its content (ADR 0005), as the detail of a note
/// asks for it each time it opens: the content computed at the date of the
/// session, each verdict still true or « de l'époque » once beaten by a
/// later session.
///
/// A note is recorded first, then the later sessions, then the note is read.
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

  Future<ClassicSession> storedClassic({
    String programName = 'Program for Notes',
  }) => SessionLogHelper.storedSession<ClassicSession>(
    TestPrograms.createClassicSession(
      name: 'Classic Session',
      orderInProgram: 0,
    ),
    programName: programName,
  );

  /// Records `Exercise 1` of [session] [daysAgo] days ago with [sets].
  Future<CreateSessionLogResponse> recordOn(
    ClassicSession session,
    int daysAgo,
    List<(double, int)> sets,
  ) => RecordsHelper.recordClassic(
    session,
    on: RecordsHelper.daysAgo(daysAgo),
    places: <List<SetLog>>[RecordsHelper.sets(sets)],
  );

  /// The content of the note's exercise named `Exercise 1`.
  ExerciseRecords exerciseOf(SessionLogWithRecords note) => note
      .records
      .exercises
      .singleWhere((ExerciseRecords e) => e.exerciseName == 'Exercise 1');

  /// The star of the note itself in the histogram of its `Exercise 1`.
  LoadHistogramStar? starOfNote(SessionLogWithRecords note) => exerciseOf(note)
      .histogram
      .sessions
      .singleWhere(
        (LoadHistogramSession s) => s.sessionLogId == note.sessionLog.id,
      )
      .star;

  /// Reads the note of [recorded] with its content.
  Future<SessionLogWithRecords> read(CreateSessionLogResponse recorded) =>
      HistoryService.fetchSessionLogWithRecords(recorded.sessionLog.id);

  group('read', () {
    test('reads a note of the signed-in athlete as the Notes list reads it, starting objectives included, with its content, in one call', () async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 3, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(2),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(85, 5), (80, 6)]),
            ],
            snapshot: RecordsHelper.classicSnapshot(
              session,
              <List<(double, int)>>[
                <(double, int)>[(80, 8), (80, 8)],
              ],
            ),
          );

      final SessionLogWithRecords note =
          await HistoryService.fetchSessionLogWithRecords(
            recorded.sessionLog.id,
          );

      expect(
        jsonEncode(note.sessionLog),
        jsonEncode(await SessionLogHelper.listed(recorded.sessionLog.id)),
      );
      final List<SetLog> sets = (note.sessionLog as ClassicSessionLog)
          .rounds
          .single
          .exercises
          .single
          .sets;
      expect(sets.map((SetLog s) => s.startingObjectiveMissed), <bool>[
        false,
        true,
      ]);
      expect(sets.first.startingObjective!.weight, 80);
      expect(jsonEncode(note.records), jsonEncode(recorded.records));
      expect(
        exerciseOf(note).records.map((ExerciseRecord r) => r.kind),
        <ExerciseRecordKind>[
          ExerciseRecordKind.maxWeight,
          ExerciseRecordKind.maxRepsAtWeight,
        ],
      );
    });
    test('another athlete\'s note gives the same error as a note that does not exist', () async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
      final SessionLog othersLog =
          await SessionLogHelper.createRecordedSession();
      addTearDown(() async {
        await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
        await TestSetup.signIn(supabase, TestAccounts.premiumUser);
      });
      await TestSetup.signIn(supabase, TestAccounts.premiumUser);

      Future<TrainerBackendHistoryException> errorReading(int id) async {
        try {
          await HistoryService.fetchSessionLogWithRecords(id);
        } on TrainerBackendHistoryException catch (e) {
          return e;
        }
        fail('reading note $id did not fail with a history error');
      }

      final TrainerBackendHistoryException others = await errorReading(
        othersLog.id,
      );
      final TrainerBackendHistoryException missing = await errorReading(-1);
      expect(others.code, TrainerBackendHistoryErrorCode.sessionLogNotFound);
      final PostgrestException othersCause =
          others.cause! as PostgrestException;
      final PostgrestException missingCause =
          missing.cause! as PostgrestException;
      expect(
        (others.code, others.message, othersCause.code, othersCause.details),
        (
          missing.code,
          missing.message,
          missingCause.code,
          missingCause.details,
        ),
      );
    });

    test('the records content is only read with its note: on its own, the app cannot call it', () async {
      final SessionLog log = await SessionLogHelper.createRecordedSession();

      await expectLater(
        supabase.rpc<dynamic>(
          'get_session_log_records',
          params: <String, dynamic>{'p_session_log_id': log.id},
        ),
        throwsA(
          isA<PostgrestException>().having(
            (PostgrestException e) => e.code,
            'code',
            '42501',
          ),
        ),
      );
    });
  });
  group('records', () {
    test('a max weight record no later session beats is still true, even after the same weight with more repetitions', () async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 4, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        3,
        <(double, int)>[(85, 5)],
      );
      await recordOn(session, 2, <(double, int)>[(85, 8)]);

      final SessionLogWithRecords note =
          await HistoryService.fetchSessionLogWithRecords(
            recorded.sessionLog.id,
          );

      final ExerciseRecord record = exerciseOf(note).records.single;
      expect(record.kind, ExerciseRecordKind.maxWeight);
      expect(record.beatenSince, isNull);
      expect(starOfNote(note), LoadHistogramStar.full);
    });

    test('a max weight record beaten by a later session, in any program, is « de l\'époque », with the current record, its date and the gap', () async {
      final ClassicSession session = await storedClassic();
      final ClassicSession another = await storedClassic(
        programName: 'Another Program',
      );
      await recordOn(session, 5, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        4,
        <(double, int)>[(85, 5)],
      );
      await recordOn(another, 3, <(double, int)>[(90, 3)]);
      final CreateSessionLogResponse current = await recordOn(
        another,
        2,
        <(double, int)>[(92.5, 2)],
      );
      await recordOn(session, 1, <(double, int)>[(92.5, 2)]);

      final SessionLogWithRecords note =
          await HistoryService.fetchSessionLogWithRecords(
            recorded.sessionLog.id,
          );

      final BeatenSince? beaten = exerciseOf(note).records.single.beatenSince;
      expect(beaten, isNotNull);
      expect(beaten!.current.weight, 92.5);
      expect(beaten.current.reps, 2);
      expect(beaten.sessionLogId, current.sessionLog.id);
      expect(beaten.startedAt, current.sessionLog.startedAt);
      expect(beaten.gap.weight, 7.5);
      expect(beaten.gap.reps, -3);
      expect(starOfNote(note), LoadHistogramStar.empty);
    });
    test('a repetitions record is « de l\'époque » once a later session does as many repetitions or more at its weight or a heavier one, with more of either; the current record is the best of them', () async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 4, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        3,
        <(double, int)>[(80, 8)],
      );
      final CreateSessionLogResponse current = await recordOn(
        session,
        2,
        <(double, int)>[(82.5, 8), (85, 6)],
      );

      final SessionLogWithRecords note = await read(recorded);

      final ExerciseRecord record = exerciseOf(note).records.single;
      expect(record.kind, ExerciseRecordKind.maxRepsAtWeight);
      expect(record.beatenSince!.current.weight, 82.5);
      expect(record.beatenSince!.current.reps, 8);
      expect(record.beatenSince!.sessionLogId, current.sessionLog.id);
      expect(record.beatenSince!.gap.weight, 2.5);
      expect(record.beatenSince!.gap.reps, 0);
      expect(starOfNote(note), LoadHistogramStar.empty);
    });

    test('a repetitions record stays true after a heavier weight with fewer repetitions', () async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 4, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        3,
        <(double, int)>[(80, 8)],
      );
      await recordOn(session, 2, <(double, int)>[(85, 7)]);

      final SessionLogWithRecords note = await read(recorded);

      expect(exerciseOf(note).records.single.beatenSince, isNull);
      expect(starOfNote(note), LoadHistogramStar.full);
    });

    test('a repetitions record at the same weight with more repetitions since is « de l\'époque », with the repetitions gained', () async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 4, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        3,
        <(double, int)>[(80, 8)],
      );
      await recordOn(session, 2, <(double, int)>[(80, 9)]);

      final SessionLogWithRecords note = await read(recorded);

      final BeatenSince beaten = exerciseOf(note).records.single.beatenSince!;
      expect(beaten.current.weight, 80);
      expect(beaten.current.reps, 9);
      expect(beaten.gap.weight, 0);
      expect(beaten.gap.reps, 1);
    });

    test('a record equalled is « de l\'époque » once a later session does better, as heavy with more repetitions', () async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 5, <(double, int)>[(85, 5)]);
      await recordOn(session, 4, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        3,
        <(double, int)>[(85, 5)],
      );
      await recordOn(session, 2, <(double, int)>[(85, 6)]);

      final SessionLogWithRecords note = await read(recorded);

      final ExerciseRecord record = exerciseOf(note).records.single;
      expect(record.kind, ExerciseRecordKind.equalled);
      expect(record.beatenSince!.current.weight, 85);
      expect(record.beatenSince!.current.reps, 6);
      expect(record.beatenSince!.gap.reps, 1);
    });

    test(
      'a record equalled stays true after the same performance again',
      () async {
        final ClassicSession session = await storedClassic();
        await recordOn(session, 5, <(double, int)>[(85, 5)]);
        await recordOn(session, 4, <(double, int)>[(80, 5)]);
        final CreateSessionLogResponse recorded = await recordOn(
          session,
          3,
          <(double, int)>[(85, 5)],
        );
        await recordOn(session, 2, <(double, int)>[(85, 5)]);

        final SessionLogWithRecords note = await read(recorded);

        final ExerciseRecord record = exerciseOf(note).records.single;
        expect(record.kind, ExerciseRecordKind.equalled);
        expect(record.beatenSince, isNull);
      },
    );
  });
  group('since last time', () {
    /// The last time 80 x 5, then the note 82.5 x 5 (a progress), then
    /// [later] (program session → its sets), oldest first; returns the
    /// note's response.
    Future<CreateSessionLogResponse> progressThen(
      List<(ClassicSession, List<(double, int)>)> Function(
        ClassicSession session,
      )
      later,
    ) async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 5, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        4,
        <(double, int)>[(82.5, 5)],
      );
      final List<(ClassicSession, List<(double, int)>)> sessions = later(
        session,
      );
      for (int i = 0; i < sessions.length; i++) {
        await recordOn(sessions[i].$1, 3 - i, sessions[i].$2);
      }
      return recorded;
    }

    test('the progress since the last time is « de l\'époque » once the same program session is redone with a better performance, with the best of them, its date and the gap', () async {
      final ClassicSession session = await storedClassic();
      await recordOn(session, 5, <(double, int)>[(80, 5)]);
      final CreateSessionLogResponse recorded = await recordOn(
        session,
        4,
        <(double, int)>[(82.5, 5)],
      );
      await recordOn(session, 3, <(double, int)>[(82.5, 6)]);
      final CreateSessionLogResponse current = await recordOn(
        session,
        2,
        <(double, int)>[(85, 5)],
      );
      await recordOn(session, 1, <(double, int)>[(85, 5)]);

      final SessionLogWithRecords note = await read(recorded);

      final SinceLastTime sinceLastTime = exerciseOf(note).sinceLastTime!;
      expect(sinceLastTime.verdict, SinceLastTimeVerdict.progress);
      final BeatenSince beaten = sinceLastTime.beatenSince!;
      expect(beaten.current.weight, 85);
      expect(beaten.current.reps, 5);
      expect(beaten.sessionLogId, current.sessionLog.id);
      expect(beaten.startedAt, current.sessionLog.startedAt);
      expect(beaten.gap.weight, 2.5);
      expect(beaten.gap.reps, 0);
    });

    test(
      'the last time stays true when another program session does better',
      () async {
        final ClassicSession another = await storedClassic(
          programName: 'Another Program',
        );
        final CreateSessionLogResponse recorded = await progressThen(
          (ClassicSession session) => <(ClassicSession, List<(double, int)>)>[
            (another, <(double, int)>[(90, 5)]),
          ],
        );

        final SessionLogWithRecords note = await read(recorded);

        expect(exerciseOf(note).sinceLastTime!.beatenSince, isNull);
      },
    );

    test('the last time stays true when the same program session is redone heavier with fewer repetitions, or worse', () async {
      final CreateSessionLogResponse recorded = await progressThen(
        (ClassicSession session) => <(ClassicSession, List<(double, int)>)>[
          (session, <(double, int)>[(85, 4)]),
          (session, <(double, int)>[(82.5, 4)]),
        ],
      );

      final SessionLogWithRecords note = await read(recorded);

      expect(exerciseOf(note).sinceLastTime!.beatenSince, isNull);
    });
  });
  group('AMRAP score', () {
    Future<AmrapSession> storedAmrap() =>
        SessionLogHelper.storedSession<AmrapSession>(
          TestPrograms.createAmrapSession(
            name: 'AMRAP Session',
            orderInProgram: 0,
            exerciseCount: 2,
          ),
          programName: 'Program for Notes',
        );

    /// Records [session] [daysAgo] days ago scoring [rounds] completed
    /// rounds of both exercises × 15, then [reps] repetitions of `Exercise 1`
    /// in an unfinished round, with a snapshot of [duration].
    Future<CreateSessionLogResponse> scoreOn(
      AmrapSession session,
      int daysAgo,
      int rounds, {
      int reps = 0,
      Duration duration = RecordsHelper.amrapDuration,
    }) => RecordsHelper.recordAmrap(
      session,
      on: RecordsHelper.daysAgo(daysAgo),
      rounds: <List<int?>>[
        for (int i = 0; i < rounds; i++) <int?>[15, 15],
        if (reps > 0) <int?>[reps],
      ],
      lastRoundUnfinished: reps > 0,
      duration: duration,
    );

    test('the score\'s record and its progress are « de l\'époque » once a later time of the session at equal duration scores more, with the best of them, its date and the gap', () async {
      final AmrapSession session = await storedAmrap();
      await scoreOn(session, 5, 2);
      final CreateSessionLogResponse recorded = await scoreOn(session, 4, 3);
      await scoreOn(session, 3, 3, reps: 5);
      final CreateSessionLogResponse current = await scoreOn(session, 2, 4);
      await scoreOn(session, 1, 3, reps: 10);

      final AmrapScore score = (await read(recorded)).records.amrapScore!;

      expect(score.record!.kind, AmrapScoreRecordKind.maxScore);
      expect(score.sinceLastTime!.verdict, AmrapScoreVerdict.progress);
      for (final AmrapScoreBeatenSince? beaten in <AmrapScoreBeatenSince?>[
        score.record!.beatenSince,
        score.sinceLastTime!.beatenSince,
      ]) {
        expect(beaten!.current.rounds, 4);
        expect(beaten.current.reps, 0);
        expect(beaten.sessionLogId, current.sessionLog.id);
        expect(beaten.startedAt, current.sessionLog.startedAt);
        expect(beaten.gap.rounds, 1);
        expect(beaten.gap.reps, 0);
      }
    });

    test('the score\'s verdicts stay true after the same score again, or a better one at another duration', () async {
      final AmrapSession session = await storedAmrap();
      await scoreOn(session, 5, 2);
      final CreateSessionLogResponse recorded = await scoreOn(session, 4, 3);
      await scoreOn(session, 3, 5, duration: const Duration(minutes: 30));
      await scoreOn(session, 2, 3);

      final AmrapScore score = (await read(recorded)).records.amrapScore!;

      expect(score.record!.beatenSince, isNull);
      expect(score.sinceLastTime!.beatenSince, isNull);
    });
  });
}
