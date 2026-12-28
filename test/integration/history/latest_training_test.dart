import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../fixtures/test_session_logs.dart';
import '../../helpers/records_helper.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// The last session and the last record (« Dernièrement » on the You
/// screen), read in one call within the limits of the athlete's offer.
///
/// Uses [TestAccounts.premiumUser], whose history has no limit, and
/// [TestAccounts.freeUser] for the limits: 7 days of history.
void main() {
  late SupabaseClient supabase;

  /// The date in Paris, as the server knows it: the day it gives to a session
  /// sent without one.
  late DateTime parisToday;

  Future<ClassicSession> storedClassic({int exerciseCount = 1}) =>
      SessionLogHelper.storedSession<ClassicSession>(
        TestPrograms.createClassicSession(
          name: 'Classic Session',
          orderInProgram: 0,
          exerciseCount: exerciseCount,
        ),
      );

  /// The day [days] days before [parisToday]; after it when negative.
  DateTime day(int days) =>
      DateTime(parisToday.year, parisToday.month, parisToday.day - days);

  /// Records [session] done [daysAgo] days ago, with [places][i] as the
  /// `(weight, reps)` sets of its i-th exercise, and returns its note.
  Future<SessionLog> recordClassic(
    ClassicSession session, {
    required int daysAgo,
    required List<List<(double, int)>> places,
  }) async => (await RecordsHelper.recordClassic(
    session,
    on: RecordsHelper.daysAgo(daysAgo),
    localDay: day(daysAgo),
    places: places.map(RecordsHelper.sets).toList(),
  )).sessionLog;

  Future<LatestTraining> latest() =>
      HistoryService.fetchLatestTraining(today: parisToday);

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    final ClassicSession session = await storedClassic();
    final CreateSessionLogResponse recorded =
        await SessionLogHelper.recordAsSent(
          TestSessionLogs.createClassicSessionLog(
              sessionId: session.id,
              sessionExerciseId: session.exercises.first.id,
            ).copyWith(startedAt: DateTime.now().toUtc()).toJson()
            ..remove('local_day'),
        );
    parisToday = recorded.sessionLog.localDay!;
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  group('last session', () {
    tearDown(() async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    });

    test('its name, its local day, its duration and its note', () async {
      final ClassicSession session = await storedClassic();
      final DateTime startedAt = DateTime.now().toUtc().subtract(
        const Duration(days: 2),
      );
      // The local day is not the day of started_at: a pause moved the start.
      final SessionLog recorded = (await HistoryService.createSessionLog(
        TestSessionLogs.createClassicSessionLog(
          sessionId: session.id,
          sessionExerciseId: session.exercises.first.id,
        ).copyWith(
          startedAt: startedAt,
          endedAt: startedAt.add(const Duration(minutes: 47, seconds: 30)),
          localDay: day(3),
        ),
      )).sessionLog;

      final LatestTraining training = await latest();

      expect(training.isSessionHidden, isFalse);
      expect(training.session!.sessionLogId, recorded.id);
      expect(training.session!.sessionName, 'Classic Session');
      expect(training.session!.localDay, day(3));
      expect(
        training.session!.duration,
        const Duration(minutes: 47, seconds: 30),
      );
    });

    test(
      'the last one done, even when an older one was recorded after it',
      () async {
        final ClassicSession session = await storedClassic();
        final SessionLog last = await recordClassic(
          session,
          daysAgo: 1,
          places: <List<(double, int)>>[
            <(double, int)>[(80, 5)],
          ],
        );
        await recordClassic(
          session,
          daysAgo: 2,
          places: <List<(double, int)>>[
            <(double, int)>[(80, 5)],
          ],
        );

        expect((await latest()).session!.sessionLogId, last.id);
      },
    );

    test('a session without any performed element is ignored', () async {
      final ClassicSession session = await storedClassic();
      final SessionLog performed = await recordClassic(
        session,
        daysAgo: 2,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 5)],
        ],
      );
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(1),
        localDay: day(1),
        places: <List<SetLog>>[
          <SetLog>[RecordsHelper.set(80, 5, skipped: true)],
        ],
      );

      expect((await latest()).session!.sessionLogId, performed.id);
    });

    test('an athlete without a session gets an empty answer', () async {
      final LatestTraining training = await latest();

      expect(training.session, isNull);
      expect(training.isSessionHidden, isFalse);
      expect(training.record, isNull);
    });

    test("another athlete's sessions are never returned", () async {
      final ClassicSession session = await storedClassic();
      await recordClassic(
        session,
        daysAgo: 1,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 5)],
        ],
      );
      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);

      final LatestTraining training = await latest();

      expect(training.session, isNull);
      expect(training.isSessionHidden, isFalse);
    });
  });

  group('last record', () {
    tearDown(() async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    });

    test('of the last session that made one, with its exercise, its value, its '
        'day and its note', () async {
      final ClassicSession session = await storedClassic();
      final List<SessionLog> notes = <SessionLog>[
        for (final (int daysAgo, double weight) in <(int, double)>[
          (4, 80),
          (3, 85),
          (2, 90),
          (1, 70),
        ])
          await recordClassic(
            session,
            daysAgo: daysAgo,
            places: <List<(double, int)>>[
              <(double, int)>[(weight, 5)],
            ],
          ),
      ];

      final LatestTraining training = await latest();

      expect(training.session!.sessionLogId, notes[3].id);
      final LatestExerciseRecord record =
          training.record! as LatestExerciseRecord;
      expect(record.sessionLogId, notes[2].id);
      expect(record.sessionName, 'Classic Session');
      expect(record.localDay, day(2));
      expect(record.kind, ExerciseRecordKind.maxWeight);
      expect(record.exerciseId, greaterThan(0));
      expect(record.exerciseName, 'Exercise 1');
      expect(record.value, 90);
      expect(record.weight, 90);
      expect(record.reps, 5);
    });

    test('an athlete without a record gets none', () async {
      final ClassicSession session = await storedClassic();
      // The first time is never a record.
      final SessionLog only = await recordClassic(
        session,
        daysAgo: 1,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 5)],
        ],
      );

      final LatestTraining training = await latest();

      expect(training.session!.sessionLogId, only.id);
      expect(training.record, isNull);
    });

    test('a record equalled does not count', () async {
      final ClassicSession session = await storedClassic();
      SessionLog? recordNote;
      for (final (int daysAgo, double weight) in <(int, double)>[
        (4, 80),
        (3, 90),
        (2, 70),
        (1, 90),
      ]) {
        final SessionLog note = await recordClassic(
          session,
          daysAgo: daysAgo,
          places: <List<(double, int)>>[
            <(double, int)>[(weight, 5)],
          ],
        );
        if (daysAgo == 3) recordNote = note;
      }

      expect((await latest()).record!.sessionLogId, recordNote!.id);
    });

    test('a max weight comes before repetitions at a weight, whatever the '
        'order of the exercises', () async {
      final ClassicSession session = await storedClassic(exerciseCount: 2);
      await recordClassic(
        session,
        daysAgo: 2,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 5)],
          <(double, int)>[(40, 5)],
        ],
      );
      await recordClassic(
        session,
        daysAgo: 1,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 8)],
          <(double, int)>[(45, 5)],
        ],
      );

      final LatestExerciseRecord record =
          (await latest()).record! as LatestExerciseRecord;

      expect(record.kind, ExerciseRecordKind.maxWeight);
      expect(record.exerciseName, 'Exercise 2');
      expect(record.value, 45);
    });

    test('without a max weight, the most repetitions at a weight', () async {
      final ClassicSession session = await storedClassic();
      await recordClassic(
        session,
        daysAgo: 2,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 5)],
        ],
      );
      await recordClassic(
        session,
        daysAgo: 1,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 8)],
        ],
      );

      final LatestExerciseRecord record =
          (await latest()).record! as LatestExerciseRecord;

      expect(record.kind, ExerciseRecordKind.maxRepsAtWeight);
      expect(record.value, 8);
      expect(record.weight, 80);
      expect(record.reps, 8);
    });

    test('between two of a kind, the first exercise of the session', () async {
      final ClassicSession session = await storedClassic(exerciseCount: 2);
      await recordClassic(
        session,
        daysAgo: 2,
        places: <List<(double, int)>>[
          <(double, int)>[(40, 5)],
          <(double, int)>[(80, 5)],
        ],
      );
      await recordClassic(
        session,
        daysAgo: 1,
        places: <List<(double, int)>>[
          <(double, int)>[(45, 5)],
          <(double, int)>[(100, 5)],
        ],
      );

      final LatestExerciseRecord record =
          (await latest()).record! as LatestExerciseRecord;

      expect(record.exerciseName, 'Exercise 1');
      expect(record.value, 45);
    });

    test('the AMRAP score comes before the record of an exercise', () async {
      final AmrapSession session = await SessionLogHelper.storedAmrapSession();
      await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(2),
        localDay: day(2),
        rounds: <List<int?>>[
          <int?>[15],
        ],
      );
      // More rounds, and more repetitions at 20 kg than ever.
      final CreateSessionLogResponse recorded = await RecordsHelper.recordAmrap(
        session,
        on: RecordsHelper.daysAgo(1),
        localDay: day(1),
        rounds: <List<int?>>[
          <int?>[18],
          <int?>[15],
          <int?>[6],
        ],
        lastRoundUnfinished: true,
      );
      expect(
        recorded.records!.exercises.single.records.single.kind,
        ExerciseRecordKind.maxRepsAtWeight,
      );

      final LatestAmrapRecord record =
          (await latest()).record! as LatestAmrapRecord;

      expect(record.sessionLogId, recorded.sessionLog.id);
      expect(record.sessionName, 'AMRAP Session');
      expect(record.localDay, day(1));
      expect(record.score.rounds, 2);
      expect(record.score.reps, 6);
    });

    test('an AMRAP score equalled does not count', () async {
      final AmrapSession session = await SessionLogHelper.storedAmrapSession();
      int? recordNoteId;
      for (final (int daysAgo, int rounds) in <(int, int)>[
        (4, 2),
        (3, 4),
        (2, 3),
        (1, 4),
      ]) {
        final CreateSessionLogResponse recorded =
            await RecordsHelper.recordAmrap(
              session,
              on: RecordsHelper.daysAgo(daysAgo),
              localDay: day(daysAgo),
              rounds: List<List<int?>>.filled(rounds, <int?>[15]),
            );
        if (daysAgo == 3) recordNoteId = recorded.sessionLog.id;
      }

      expect((await latest()).record!.sessionLogId, recordNoteId);
    });
  });

  group('last record kept', () {
    tearDown(() async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    });

    /// Records `Exercise 1` × 5 at [weight].
    Future<SessionLog> lift(
      ClassicSession session, {
      required int daysAgo,
      required double weight,
    }) => recordClassic(
      session,
      daysAgo: daysAgo,
      places: <List<(double, int)>>[
        <(double, int)>[(weight, 5)],
      ],
    );

    test('is known from the recording on, before any read', () async {
      final ClassicSession session = await storedClassic();
      final SessionLog first = await lift(session, daysAgo: 2, weight: 80);
      final SessionLog second = await lift(session, daysAgo: 1, weight: 85);

      expect(await SessionLogHelper.hasRecordOf(first.id), isFalse);
      expect(await SessionLogHelper.hasRecordOf(second.id), isTrue);
    });

    test('follows a session recorded later but done before', () async {
      final ClassicSession session = await storedClassic();
      final SessionLog last = await lift(session, daysAgo: 1, weight: 80);
      expect((await latest()).record, isNull, reason: 'the first time');

      await lift(session, daysAgo: 2, weight: 75);

      expect((await latest()).record!.sessionLogId, last.id);
    });

    test('follows the deletion of an earlier note', () async {
      final ClassicSession session = await storedClassic();
      await lift(session, daysAgo: 3, weight: 80);
      final SessionLog best = await lift(session, daysAgo: 2, weight: 100);
      final SessionLog last = await lift(session, daysAgo: 1, weight: 90);
      expect((await latest()).record!.sessionLogId, best.id);

      await supabase.from('session_logs').delete().eq('id', best.id);

      expect((await latest()).record!.sessionLogId, last.id);
    });

    test('is lost with the program session an AMRAP score was compared '
        'in', () async {
      final Program program = await SessionLogHelper.createProgramWith(
        TestPrograms.createAmrapSession(
          name: 'AMRAP Session',
          orderInProgram: 0,
        ),
      );
      final AmrapSession session = program.sessions.single as AmrapSession;
      SessionLog? last;
      for (final (int daysAgo, int rounds) in <(int, int)>[(2, 2), (1, 3)]) {
        last = (await RecordsHelper.recordAmrap(
          session,
          on: RecordsHelper.daysAgo(daysAgo),
          localDay: day(daysAgo),
          rounds: List<List<int?>>.filled(rounds, <int?>[15]),
        )).sessionLog;
      }
      expect((await latest()).record, isA<LatestAmrapRecord>());

      await ProgramsService.deleteProgram(program.id);

      final LatestTraining training = await latest();
      expect(training.session!.sessionLogId, last!.id);
      expect(training.record, isNull);
    });
  });

  group('limits of the offer', () {
    setUp(() async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
    });

    tearDown(() async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
    });

    /// Records `Classic Session` two days before [daysAgo], then on
    /// [daysAgo] with a max weight record, and returns this last note.
    Future<SessionLog> recordMadeOn(int daysAgo) async {
      final ClassicSession session = await storedClassic();
      await recordClassic(
        session,
        daysAgo: daysAgo + 2,
        places: <List<(double, int)>>[
          <(double, int)>[(80, 5)],
        ],
      );
      return recordClassic(
        session,
        daysAgo: daysAgo,
        places: <List<(double, int)>>[
          <(double, int)>[(85, 5)],
        ],
      );
    }

    test('in Free, the 7th day is still visible', () async {
      final SessionLog note = await recordMadeOn(7);

      final LatestTraining training = await latest();

      expect(training.isSessionHidden, isFalse);
      expect(training.session!.sessionLogId, note.id);
      expect(training.record!.sessionLogId, note.id);
    });

    test('in Free, the 8th day says only that there is a session', () async {
      await recordMadeOn(8);

      final LatestTraining training = await latest();

      expect(training.isSessionHidden, isTrue);
      expect(training.session, isNull);
      expect(training.record, isNull);
    });

    test('in Free, a record older than 7 days is not returned beside a visible '
        'session', () async {
      final ClassicSession session = await storedClassic();
      for (final (int daysAgo, double weight) in <(int, double)>[
        (10, 80),
        (8, 85),
        (1, 70),
      ]) {
        await recordClassic(
          session,
          daysAgo: daysAgo,
          places: <List<(double, int)>>[
            <(double, int)>[(weight, 5)],
          ],
        );
      }

      final LatestTraining training = await latest();

      expect(training.session!.localDay, day(1));
      expect(training.record, isNull);
    });

    test('in Premium, an old session and its record are visible', () async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
      addTearDown(
        () => TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser),
      );
      final SessionLog note = await recordMadeOn(400);

      final LatestTraining training = await latest();

      expect(training.isSessionHidden, isFalse);
      expect(training.session!.sessionLogId, note.id);
      expect(training.record!.sessionLogId, note.id);
    });

    test("the phone's date is used when it is one day away from the date in "
        'Paris', () async {
      await recordMadeOn(7);
      expect(
        (await HistoryService.fetchLatestTraining(today: day(-1)))
            .isSessionHidden,
        isTrue,
        reason: 'the day after: 8 days ago',
      );

      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
      await recordMadeOn(8);
      expect(
        (await HistoryService.fetchLatestTraining(today: day(1)))
            .isSessionHidden,
        isFalse,
        reason: 'the day before: 7 days ago',
      );
    });

    test("the phone's date is ignored when it is further: the date in Paris is "
        'used', () async {
      await recordMadeOn(7);
      expect(
        (await HistoryService.fetchLatestTraining(today: day(-2)))
            .isSessionHidden,
        isFalse,
        reason: 'two days after',
      );

      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
      await recordMadeOn(8);
      expect(
        (await HistoryService.fetchLatestTraining(today: day(2)))
            .isSessionHidden,
        isTrue,
        reason: 'two days before',
      );
    });
  });
}
