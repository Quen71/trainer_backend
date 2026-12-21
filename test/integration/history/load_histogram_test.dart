import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../helpers/records_helper.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// The Histogramme des charges of each exercise in a note's content
/// (ADR 0005), as `createSessionLog` returns it: one entry per session where
/// the exercise was performed in the note's format, from the first to the
/// most recent, later sessions included.
///
/// A note is recorded after sessions dated later than it to see them in its
/// histogram.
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
    String programName = 'Program for Histograms',
    String sessionName = 'Classic Session',
  }) => SessionLogHelper.storedSession<ClassicSession>(
    TestPrograms.createClassicSession(name: sessionName, orderInProgram: 0),
    programName: programName,
  );

  /// The content of the note's exercise named `Exercise 1`.
  ExerciseRecords exerciseOf(CreateSessionLogResponse response) => response
      .records!
      .exercises
      .singleWhere((ExerciseRecords e) => e.exerciseName == 'Exercise 1');

  /// The histogram of the note's exercise named `Exercise 1`.
  LoadHistogram histogramOf(CreateSessionLogResponse response) =>
      exerciseOf(response).histogram;

  /// Records `Exercise 1` of one Classic session on each day of [others]
  /// (days ago → its sets), then [note] [noteDaysAgo] days ago, and returns
  /// the note's response: the days of [others] after it are later sessions.
  Future<CreateSessionLogResponse> recordAround(
    Map<int, List<(double, int)>> others, {
    required int noteDaysAgo,
    required List<(double, int)> note,
  }) async {
    final ClassicSession session = await storedClassic();
    for (final MapEntry<int, List<(double, int)>> day in others.entries) {
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(day.key),
        places: <List<SetLog>>[RecordsHelper.sets(day.value)],
      );
    }
    return RecordsHelper.recordClassic(
      session,
      on: RecordsHelper.daysAgo(noteDaysAgo),
      places: <List<SetLog>>[RecordsHelper.sets(note)],
    );
  }

  /// The stars of the histogram of the note's `Exercise 1`, oldest first.
  List<LoadHistogramStar?> starsOf(CreateSessionLogResponse response) =>
      histogramOf(response).sessions
          .map((LoadHistogramSession s) => s.star)
          .toList();

  Future<HiitSession> storedHiit() =>
      SessionLogHelper.storedSession<HiitSession>(
        TestPrograms.createHiitSession(name: 'HIIT Session', orderInProgram: 0),
      );

  group('sessions', () {
    test('one entry per session where the exercise was performed, from the first to the most recent, later sessions included, with its date, its session name, its sets, its max weight and its volume', () async {
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(3),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(80, 5), (80, 4)]),
        ],
      );
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(1),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(90, 3)]),
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(2),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(82.5, 5), (85, 2)]),
            ],
          );

      final List<LoadHistogramSession> sessions = histogramOf(response)
          .sessions;
      expect(sessions, hasLength(3));
      expect(sessions[1].startedAt, response.sessionLog.startedAt);
      expect(sessions[0].startedAt.isBefore(sessions[1].startedAt), isTrue);
      expect(sessions[2].startedAt.isAfter(sessions[1].startedAt), isTrue);
      expect(sessions[1].sessionLogId, response.sessionLog.id);
      expect(
        sessions.map((LoadHistogramSession s) => s.sessionName),
        everyElement('Classic Session'),
      );
      expect(sessions.map((LoadHistogramSession s) => s.value), <double>[
        80,
        85,
        90,
      ]);
      expect(sessions.map((LoadHistogramSession s) => s.volume), <double>[
        720,
        582.5,
        270,
      ]);
      expect(
        sessions[1].elements.map(
          (HistogramElement e) =>
              (e.weight, e.reps, e.roundNumber, e.setNumber),
        ),
        <(double, int?, int, int?)>[(82.5, 5, 1, 1), (85, 2, 1, 2)],
      );
    });

    test('another program session holding the exercise has its entry, with its own name, and is not the same session', () async {
      final ClassicSession other = await storedClassic(
        programName: 'Other Program',
        sessionName: 'Other Session',
      );
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        other,
        on: RecordsHelper.daysAgo(3),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(80, 5)]),
        ],
      );
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(80, 5)]),
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 5)]),
            ],
          );

      final List<LoadHistogramSession> sessions = histogramOf(response)
          .sessions;
      expect(sessions.map((LoadHistogramSession s) => s.sessionName), <String>[
        'Other Session',
        'Classic Session',
        'Classic Session',
      ]);
      expect(sessions.map((LoadHistogramSession s) => s.isSameSession), <bool>[
        false,
        true,
        true,
      ]);
    });

    test('a session where nothing remains of the exercise gives no entry, and skipped sets are never in it', () async {
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(3),
        places: <List<SetLog>>[
          <SetLog>[RecordsHelper.set(100, 5, skipped: true)],
        ],
      );
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          <SetLog>[
            RecordsHelper.set(80, 5),
            RecordsHelper.set(100, 5, number: 2, skipped: true),
          ],
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(82.5, 5)]),
            ],
          );

      final List<LoadHistogramSession> sessions = histogramOf(response)
          .sessions;
      expect(sessions.map((LoadHistogramSession s) => s.value), <double>[
        80,
        82.5,
      ]);
      expect(sessions.first.volume, 400);
      expect(
        sessions.first.elements.map((HistogramElement e) => e.setNumber),
        <int?>[1],
      );
    });

    test('a session in another format is not in the histogram', () async {
      final EmomSession emom =
          await SessionLogHelper.storedSession<EmomSession>(
            TestPrograms.createEmomSession(
              name: 'EMOM Session',
              orderInProgram: 0,
            ),
          );
      await RecordsHelper.recordRounds(
        emom,
        on: RecordsHelper.daysAgo(2),
        weights: <double?>[100],
      );
      final ClassicSession session = await storedClassic();

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 5)]),
            ],
          );

      expect(
        histogramOf(response).sessions.single.sessionLogId,
        response.sessionLog.id,
      );
    });

    test('the same exercise at two places is one entry holding the sets of both, each with its place', () async {
      final ClassicSession planned = TestPrograms.createClassicSession(
        name: 'Classic Session',
        orderInProgram: 0,
        exerciseCount: 2,
      );
      final ClassicSession session =
          await SessionLogHelper.storedSession<ClassicSession>(
            planned.copyWith(
              exercises: <ClassicExercise>[
                planned.exercises[0],
                planned.exercises[1].copyWith(name: 'Exercise 1'),
              ],
            ),
          );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 5)]),
              RecordsHelper.sets(<(double, int)>[(60, 10), (65, 8)]),
            ],
          );

      final LoadHistogramSession entry = histogramOf(response).sessions.single;
      expect(
        entry.elements.map(
          (HistogramElement e) =>
              (e.weight, e.reps, e.orderInRoundLog, e.setNumber),
        ),
        <(double, int?, int, int?)>[
          (80, 5, 0, 1),
          (60, 10, 1, 1),
          (65, 8, 1, 2),
        ],
      );
      expect(entry.value, 80);
      expect(entry.volume, 1520);
    });

    test(
      'in AMRAP and EMOM, each pass or interval with its round, and the volume',
      () async {
        for (final Session session in <Session>[
          await SessionLogHelper.storedAmrapSession(),
          await SessionLogHelper.storedSession<EmomSession>(
            TestPrograms.createEmomSession(
              name: 'EMOM Session',
              orderInProgram: 0,
            ),
          ),
        ]) {
          final CreateSessionLogResponse response =
              await RecordsHelper.recordRounds(
                session,
                on: RecordsHelper.daysAgo(1),
                weights: <double?>[20, null, 25],
                reps: <int>[15, 10, 12],
              );

          final LoadHistogramSession entry = histogramOf(response)
              .sessions
              .single;
          expect(
            entry.elements.map(
              (HistogramElement e) =>
                  (e.weight, e.reps, e.roundNumber, e.setNumber),
            ),
            <(double, int?, int, int?)>[(20, 15, 1, null), (25, 12, 3, null)],
            reason: session.runtimeType.toString(),
          );
          expect(entry.value, 25);
          expect(entry.volume, 600);
        }
      },
    );

    test('in HIIT, each effort with its weight, and no volume', () async {
      final HiitSession session = await storedHiit();

      final CreateSessionLogResponse response =
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(1),
            weights: <double?>[10, null, 12],
          );

      final LoadHistogram histogram = histogramOf(response);
      expect(histogram.unit, LoadHistogramUnit.weight);
      final LoadHistogramSession entry = histogram.sessions.single;
      expect(
        entry.elements.map(
          (HistogramElement e) => (e.weight, e.reps, e.roundNumber),
        ),
        <(double, int?, int)>[(10, null, 1), (12, null, 3)],
      );
      expect(entry.value, 12);
      expect(entry.volume, isNull);
    });
  });

  group('stars', () {
    test('a session whose max weight record still holds has a full star, one beaten since an empty star, the others none', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          4: <(double, int)>[(80, 5)],
          3: <(double, int)>[(85, 5)],
          1: <(double, int)>[(90, 3)],
        },
        noteDaysAgo: 2,
        note: <(double, int)>[(82.5, 5)],
      );

      expect(starsOf(response), <LoadHistogramStar?>[
        null,
        LoadHistogramStar.empty,
        null,
        LoadHistogramStar.full,
      ]);
    });

    test(
      'a later session as heavy does not beat a max weight record',
      () async {
        final CreateSessionLogResponse response = await recordAround(
          <int, List<(double, int)>>{
            3: <(double, int)>[(80, 5)],
            1: <(double, int)>[(85, 3)],
          },
          noteDaysAgo: 2,
          note: <(double, int)>[(85, 5)],
        );

        expect(starsOf(response), <LoadHistogramStar?>[
          null,
          LoadHistogramStar.full,
          null,
        ]);
      },
    );

    test('a repetitions record at a weight has a star, beaten by more repetitions at that weight or as many at a heavier one', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          4: <(double, int)>[(80, 5)],
          3: <(double, int)>[(80, 6)],
          1: <(double, int)>[(85, 7)],
        },
        noteDaysAgo: 2,
        note: <(double, int)>[(80, 7)],
      );

      expect(starsOf(response), <LoadHistogramStar?>[
        null,
        LoadHistogramStar.empty,
        LoadHistogramStar.empty,
        LoadHistogramStar.full,
      ]);
    });

    test('a repetitions record at a weight still holds after fewer repetitions at a heavier weight', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          3: <(double, int)>[(80, 5)],
          1: <(double, int)>[(85, 3)],
        },
        noteDaysAgo: 2,
        note: <(double, int)>[(80, 8)],
      );

      expect(starsOf(response), <LoadHistogramStar?>[
        null,
        LoadHistogramStar.full,
        LoadHistogramStar.full,
      ]);
    });

    test('a record equalled gives no star', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          4: <(double, int)>[(80, 5)],
          3: <(double, int)>[(85, 5)],
          2: <(double, int)>[(80, 5)],
        },
        noteDaysAgo: 1,
        note: <(double, int)>[(85, 5)],
      );
      expect(
        exerciseOf(response).records.single.kind,
        ExerciseRecordKind.equalled,
      );

      expect(starsOf(response), <LoadHistogramStar?>[
        null,
        LoadHistogramStar.full,
        null,
        null,
      ]);
    });

    test('in HIIT, a max weight record has a star', () async {
      final HiitSession session = await storedHiit();
      await RecordsHelper.recordRounds(
        session,
        on: RecordsHelper.daysAgo(2),
        weights: <double?>[10],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(1),
            weights: <double?>[12],
          );

      expect(starsOf(response), <LoadHistogramStar?>[
        null,
        LoadHistogramStar.full,
      ]);
    });
  });

  group('body weight', () {
    test('only ever at body weight, the bars are the most repetitions in one set, and the volume their total', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          2: <(double, int)>[(0, 10), (0, 12)],
        },
        noteDaysAgo: 1,
        note: <(double, int)>[(0, 15), (0, 8)],
      );

      final LoadHistogram histogram = histogramOf(response);
      expect(histogram.unit, LoadHistogramUnit.reps);
      expect(
        histogram.sessions.map((LoadHistogramSession s) => s.value),
        <double>[12, 15],
      );
      expect(
        histogram.sessions.map((LoadHistogramSession s) => s.volume),
        <double>[22, 23],
      );
      expect(histogram.currentRecord!.value, 15);
      expect(starsOf(response), <LoadHistogramStar?>[
        null,
        LoadHistogramStar.full,
      ]);
    });

    test('loaded once, even later, the weight over the whole history, with bars at 0 kg', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          3: <(double, int)>[(0, 10)],
          1: <(double, int)>[(10, 8)],
        },
        noteDaysAgo: 2,
        note: <(double, int)>[(0, 12)],
      );

      final LoadHistogram histogram = histogramOf(response);
      expect(histogram.unit, LoadHistogramUnit.weight);
      expect(
        histogram.sessions.map((LoadHistogramSession s) => s.value),
        <double>[0, 0, 10],
      );
      expect(
        histogram.sessions.map((LoadHistogramSession s) => s.volume),
        <double>[0, 0, 80],
      );
      expect(histogram.currentRecord!.value, 10);
    });
  });

  group('current record', () {
    test('the best element of the whole history, later sessions included: the heaviest, then the most repetitions', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          3: <(double, int)>[(80, 5)],
          1: <(double, int)>[(90, 2), (90, 4), (85, 10)],
        },
        noteDaysAgo: 2,
        note: <(double, int)>[(85, 3)],
      );

      final HistogramRecord record = histogramOf(response).currentRecord!;
      expect((record.value, record.weight, record.reps), (90.0, 90.0, 4));
    });
  });

  group('sheet', () {
    test('the first time, no sheet', () async {
      final ClassicSession session = await storedClassic();

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 5)]),
            ],
          );

      expect(exerciseOf(response).hasSheet, isFalse);
    });

    test(
      'never performed, every set skipped, an empty histogram and no sheet',
      () async {
        final ClassicSession session = await storedClassic();

        final CreateSessionLogResponse response =
            await RecordsHelper.recordClassic(
              session,
              on: RecordsHelper.daysAgo(1),
              places: <List<SetLog>>[
                <SetLog>[RecordsHelper.set(80, 5, skipped: true)],
              ],
            );

        final ExerciseRecords exercise = exerciseOf(response);
        expect(exercise.histogram.sessions, isEmpty);
        expect(exercise.histogram.currentRecord, isNull);
        expect(exercise.hasSheet, isFalse);
      },
    );

    test('performed in an earlier session, a sheet', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          2: <(double, int)>[(80, 5)],
        },
        noteDaysAgo: 1,
        note: <(double, int)>[(80, 5)],
      );

      expect(exerciseOf(response).hasSheet, isTrue);
    });

    test('the first time, even with later sessions, no sheet', () async {
      final CreateSessionLogResponse response = await recordAround(
        <int, List<(double, int)>>{
          1: <(double, int)>[(80, 5)],
        },
        noteDaysAgo: 2,
        note: <(double, int)>[(80, 5)],
      );

      expect(exerciseOf(response).hasSheet, isFalse);
    });

    test('in HIIT never loaded, no sheet; loaded once, a sheet', () async {
      final HiitSession session = await storedHiit();
      await RecordsHelper.recordRounds(
        session,
        on: RecordsHelper.daysAgo(3),
        weights: <double?>[0],
      );
      final CreateSessionLogResponse unloaded =
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(2),
            weights: <double?>[0],
          );
      expect(exerciseOf(unloaded).hasSheet, isFalse);

      final CreateSessionLogResponse loaded = await RecordsHelper.recordRounds(
        session,
        on: RecordsHelper.daysAgo(1),
        weights: <double?>[0, 5],
      );
      expect(exerciseOf(loaded).hasSheet, isTrue);
    });
  });
}
