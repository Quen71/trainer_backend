import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../helpers/records_helper.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// The AMRAP score of a note's content (ADR 0005), as `createSessionLog`
/// returns it: its rounds, then the repetitions of its unfinished round,
/// compared with the earlier times of the same program session at equal
/// duration.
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

  /// An AMRAP session of two planned exercises, `Exercise 1` and
  /// `Exercise 2`.
  Future<AmrapSession> storedAmrap({
    String programName = 'Program for AMRAP Scores',
  }) => SessionLogHelper.storedSession<AmrapSession>(
    TestPrograms.createAmrapSession(
      name: 'AMRAP Session',
      orderInProgram: 0,
      exerciseCount: 2,
    ),
    programName: programName,
  );

  /// The rounds of a note scoring [score]: its completed rounds of
  /// `Exercise 1` × 15 and `Exercise 2` × 15, then, with repetitions, an
  /// unfinished round where `Exercise 1` alone was reached.
  List<List<int?>> roundsScoring(AmrapScoreValue score) => <List<int?>>[
    for (int i = 0; i < score.rounds; i++) <int?>[15, 15],
    if (score.reps > 0) <int?>[score.reps],
  ];

  /// Records `AMRAP Session` once per entry of [earlier], each on its own
  /// day, oldest first, then [now] yesterday, every note with a snapshot of
  /// the same duration, and returns yesterday's score.
  Future<AmrapScore> scoreAfter(
    List<AmrapScoreValue> earlier,
    AmrapScoreValue now,
  ) async {
    final AmrapSession session = await storedAmrap();
    for (int i = 0; i < earlier.length; i++) {
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(earlier.length + 1 - i),
        rounds: roundsScoring(earlier[i]),
        lastRoundUnfinished: earlier[i].reps > 0,
      );
    }
    final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
      session,
      on: RecordsHelper.daysAgo(1),
      rounds: roundsScoring(now),
      lastRoundUnfinished: now.reps > 0,
    );
    return response.records.amrapScore!;
  }

  group('score', () {
    test('the completed rounds, then the repetitions performed in the unfinished round', () async {
      final AmrapSession session = await storedAmrap();

      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: <List<int?>>[
          <int?>[15, 10],
          <int?>[15, 10],
          <int?>[12],
        ],
        lastRoundUnfinished: true,
      );

      final AmrapScore score = response.records.amrapScore!;
      expect(score.rounds, 2);
      expect(score.reps, 12);
    });

    test('a completed round counts once one of its exercises is performed, not when all are skipped', () async {
      final AmrapSession session = await storedAmrap();

      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: <List<int?>>[
          <int?>[15, null],
          <int?>[null, null],
        ],
      );

      final AmrapScore score = response.records.amrapScore!;
      expect(score.rounds, 1);
      expect(score.reps, 0);
    });

    test(
      'a skipped exercise of the unfinished round adds no repetitions',
      () async {
        final AmrapSession session = await storedAmrap();

        final CreateSessionLogResponse response =
            await RecordsHelper.recordAmrap(
              session,
              on: RecordsHelper.daysAgo(1),
              rounds: <List<int?>>[
                <int?>[15, 10],
                <int?>[null, 8],
              ],
              lastRoundUnfinished: true,
            );

        final AmrapScore score = response.records.amrapScore!;
        expect(score.rounds, 1);
        expect(score.reps, 8);
      },
    );

    test('a note of another format has no AMRAP score', () async {
      final EmomSession session =
          await SessionLogHelper.storedSession<EmomSession>(
            TestPrograms.createEmomSession(
              name: 'EMOM Session',
              orderInProgram: 0,
            ),
          );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(1),
            weights: <double?>[20, 20],
          );

      expect(response.records.amrapScore, isNull);
    });
  });

  group('compared', () {
    test('a score beating every earlier time of the session at equal duration is a record, with the best score before', () async {
      final AmrapSession session = await storedAmrap();
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(3),
        rounds: <List<int?>>[
          <int?>[15, 15],
          <int?>[15, 15],
          <int?>[15],
        ],
        lastRoundUnfinished: true,
      );
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        rounds: <List<int?>>[
          <int?>[15, 15],
          <int?>[10],
        ],
        lastRoundUnfinished: true,
      );

      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: <List<int?>>[
          <int?>[15, 15],
          <int?>[15, 15],
          <int?>[15, 15],
        ],
      );

      final AmrapScoreRecord record = response.records.amrapScore!.record!;
      expect(record.kind, AmrapScoreRecordKind.record);
      expect(record.previous!.rounds, 2);
      expect(record.previous!.reps, 15);
    });

    test(
      'at equal rounds, more repetitions in the unfinished round is a record',
      () async {
        final AmrapScore score = await scoreAfter(<AmrapScoreValue>[
          const AmrapScoreValue(rounds: 2, reps: 5),
        ], const AmrapScoreValue(rounds: 2, reps: 10));

        expect(score.record!.kind, AmrapScoreRecordKind.record);
      },
    );

    test('more repetitions with fewer rounds is no record', () async {
      final AmrapScore score = await scoreAfter(<AmrapScoreValue>[
        const AmrapScoreValue(rounds: 3, reps: 0),
      ], const AmrapScoreValue(rounds: 2, reps: 25));

      expect(score.record, isNull);
    });

    test('the first time is never a record', () async {
      final AmrapScore score = await scoreAfter(
        <AmrapScoreValue>[],
        const AmrapScoreValue(rounds: 3, reps: 0),
      );

      expect(score.record, isNull);
    });

    test('equalling the best earlier score after a most recent time below it is a record equalled', () async {
      final AmrapScore score = await scoreAfter(<AmrapScoreValue>[
        const AmrapScoreValue(rounds: 3, reps: 4),
        const AmrapScoreValue(rounds: 2, reps: 0),
      ], const AmrapScoreValue(rounds: 3, reps: 4));

      expect(score.record!.kind, AmrapScoreRecordKind.equalled);
      expect(score.record!.previous, isNull);
    });

    test('the same score as the most recent time, at the best score, is no record equalled', () async {
      final AmrapScore score = await scoreAfter(<AmrapScoreValue>[
        const AmrapScoreValue(rounds: 2, reps: 0),
        const AmrapScoreValue(rounds: 3, reps: 4),
      ], const AmrapScoreValue(rounds: 3, reps: 4));

      expect(score.record, isNull);
    });

    test(
      'a better score than the most recent time is a progress, with its score',
      () async {
        final AmrapScore score = await scoreAfter(<AmrapScoreValue>[
          const AmrapScoreValue(rounds: 3, reps: 0),
          const AmrapScoreValue(rounds: 2, reps: 0),
        ], const AmrapScoreValue(rounds: 2, reps: 10));

        expect(score.record, isNull);
        final AmrapScoreSinceLastTime since = score.sinceLastTime!;
        expect(since.verdict, AmrapScoreVerdict.progress);
        expect(since.previous.rounds, 2);
        expect(since.previous.reps, 0);
      },
    );

    test('the same score as the most recent time is an equality', () async {
      final AmrapScore score = await scoreAfter(<AmrapScoreValue>[
        const AmrapScoreValue(rounds: 3, reps: 4),
      ], const AmrapScoreValue(rounds: 3, reps: 4));

      expect(score.sinceLastTime!.verdict, AmrapScoreVerdict.equal);
    });

    test('a lower score than the most recent time is no verdict', () async {
      final AmrapScore score = await scoreAfter(<AmrapScoreValue>[
        const AmrapScoreValue(rounds: 3, reps: 0),
      ], const AmrapScoreValue(rounds: 2, reps: 14));

      expect(score.sinceLastTime, isNull);
    });
  });

  group('times compared', () {
    /// Records [session] with 2 rounds two days ago, its snapshot of
    /// [earlierDuration], then with 3 rounds yesterday, its snapshot of
    /// [duration] (`null`: no snapshot), and returns yesterday's score.
    Future<AmrapScore> scoreAfterTwoRounds(
      AmrapSession session, {
      Duration? earlierDuration = RecordsHelper.amrapDuration,
      Duration? duration = RecordsHelper.amrapDuration,
    }) async {
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 2, reps: 0)),
        duration: earlierDuration,
      );
      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 3, reps: 0)),
        duration: duration,
      );
      return response.records.amrapScore!;
    }

    test('an earlier time of another duration is not compared', () async {
      final AmrapScore score = await scoreAfterTwoRounds(
        await storedAmrap(),
        earlierDuration: const Duration(minutes: 15),
      );

      expect(score.record, isNull);
      expect(score.sinceLastTime, isNull);
    });

    test(
      'an earlier time without a planned session snapshot is not compared',
      () async {
        final AmrapScore score = await scoreAfterTwoRounds(
          await storedAmrap(),
          earlierDuration: null,
        );

        expect(score.record, isNull);
        expect(score.sinceLastTime, isNull);
      },
    );

    test('a note without a planned session snapshot has its score, compared with nothing', () async {
      final AmrapScore score = await scoreAfterTwoRounds(
        await storedAmrap(),
        duration: null,
      );

      expect(score.rounds, 3);
      expect(score.record, isNull);
      expect(score.sinceLastTime, isNull);
    });

    test(
      'an earlier time with a snapshot of an unknown version is not compared',
      () async {
        final AmrapSession session = await storedAmrap();
        final AmrapSessionLog earlier = RecordsHelper.amrapLog(
          session,
          on: RecordsHelper.daysAgo(2),
          rounds: roundsScoring(const AmrapScoreValue(rounds: 2, reps: 0)),
        );
        // A snapshot of the same duration, but for its version.
        await SessionLogHelper.recordAsSent(
          earlier.toJson()
            ..['planned_session_snapshot'] =
                (earlier.plannedSessionSnapshot!.toJson(
                  (AmrapExerciseParameters p) => p.toJson(),
                )..['version'] = 2),
        );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordAmrap(
              session,
              on: RecordsHelper.daysAgo(1),
              rounds: roundsScoring(const AmrapScoreValue(rounds: 3, reps: 0)),
            );

        expect(response.records.amrapScore!.record, isNull);
        expect(response.records.amrapScore!.sinceLastTime, isNull);
      },
    );

    test('a note with a snapshot of an unknown version has its score, compared with nothing', () async {
      final AmrapSession session = await storedAmrap();
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 2, reps: 0)),
      );
      final AmrapSessionLog log = RecordsHelper.amrapLog(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 3, reps: 0)),
      );

      // A snapshot of the same duration, but for its version.
      final CreateSessionLogResponse response =
          await SessionLogHelper.recordAsSent(
            log.toJson()
              ..['planned_session_snapshot'] =
                  (log.plannedSessionSnapshot!.toJson(
                    (AmrapExerciseParameters p) => p.toJson(),
                  )..['version'] = 2),
          );

      final AmrapScore score = response.records.amrapScore!;
      expect(score.rounds, 3);
      expect(score.record, isNull);
      expect(score.sinceLastTime, isNull);
    });

    test('an earlier time is compared even if its exercises and repetitions have changed', () async {
      final AmrapSession session = await storedAmrap();
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        rounds: <List<int?>>[
          <int?>[15, 15],
          <int?>[15, 15],
        ],
      );

      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: <List<int?>>[
          <int?>[20],
          <int?>[20],
          <int?>[20],
        ],
      );

      final AmrapScore score = response.records.amrapScore!;
      expect(score.record!.kind, AmrapScoreRecordKind.record);
      expect(score.sinceLastTime!.verdict, AmrapScoreVerdict.progress);
    });

    test('skipped elements and missed starting objectives do not keep a time from being compared', () async {
      final AmrapSession session = await storedAmrap();
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        rounds: <List<int?>>[
          <int?>[15, null],
          <int?>[10, 15],
        ],
      );

      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: <List<int?>>[
          <int?>[15, 15],
          <int?>[null, 15],
          <int?>[12, 15],
        ],
      );

      final AmrapScoreRecord record = response.records.amrapScore!.record!;
      expect(record.kind, AmrapScoreRecordKind.record);
      expect(record.previous!.rounds, 2);
    });

    test('a time of another program session is not compared', () async {
      final AmrapSession other = await storedAmrap(
        programName: 'Another Program for AMRAP Scores',
      );
      await RecordsHelper.recordAmrap(
        other,
        on: RecordsHelper.daysAgo(2),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 2, reps: 0)),
      );

      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        await storedAmrap(),
        on: RecordsHelper.daysAgo(1),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 3, reps: 0)),
      );

      expect(response.records.amrapScore!.record, isNull);
      expect(response.records.amrapScore!.sinceLastTime, isNull);
    });

    test('a time recorded after the note is not compared', () async {
      final AmrapSession session = await storedAmrap();
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 2, reps: 0)),
      );

      final CreateSessionLogResponse response = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 3, reps: 0)),
      );

      expect(response.records.amrapScore!.record, isNull);
      expect(response.records.amrapScore!.sinceLastTime, isNull);
    });

    test('a note whose program session was deleted keeps its score, compared with nothing', () async {
      final Program program = await SessionLogHelper.createProgramWith(
        TestPrograms.createAmrapSession(
          name: 'AMRAP Session',
          orderInProgram: 0,
          exerciseCount: 2,
        ),
        programName: 'Program for AMRAP Scores',
      );
      final AmrapSession session = program.sessions.single as AmrapSession;
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 2, reps: 0)),
      );
      final CreateSessionLogResponse recorded = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        rounds: roundsScoring(const AmrapScoreValue(rounds: 3, reps: 0)),
      );
      expect(recorded.records.amrapScore!.record, isNotNull);

      await ProgramsService.deleteProgram(program.id);

      final AmrapScore score = SessionLogRecords.fromJson(
        await supabase.rpc<Map<String, dynamic>>(
          'get_session_log_records',
          params: <String, dynamic>{'p_session_log_id': recorded.sessionLog.id},
        ),
      ).amrapScore!;
      expect(score.rounds, 3);
      expect(score.record, isNull);
      expect(score.sinceLastTime, isNull);
    });
  });
}
