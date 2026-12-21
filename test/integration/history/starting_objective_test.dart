import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../helpers/records_helper.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// The read of a note (`get_session_log_by_id`: the note returned by
/// `createSessionLog` and each note of the Notes list) carries the `exercise_id` of each exercise and, on
/// each element, its starting objective (« objectif de départ ») from the
/// planned session snapshot and whether it is missed (ADR 0005).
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

  /// The note of [response], as returned by `createSessionLog`, then as read
  /// again in the Notes list: both go through `get_session_log_by_id`, which
  /// is not an RPC of its own.
  Future<List<SessionLog>> bothReads(CreateSessionLogResponse response) async =>
      <SessionLog>[
        response.sessionLog,
        await SessionLogHelper.listed(response.sessionLog.id),
      ];

  /// The snapshot of [session] with [places][i] as the `(weight, reps)` sets
  /// planned at its i-th planned exercise, numbered from 1 like
  /// [RecordsHelper.sets].
  PlannedSessionSnapshot<ClassicExerciseParameters> classicSnapshot(
    ClassicSession session,
    List<List<(double, int)>> places,
  ) => PlannedSessionSnapshot<ClassicExerciseParameters>(
    exercises: <PlannedExerciseSnapshot<ClassicExerciseParameters>>[
      for (int i = 0; i < places.length; i++)
        PlannedExerciseSnapshot<ClassicExerciseParameters>(
          sessionExerciseId: session.exercises[i].id,
          orderInSession: i,
          name: session.exercises[i].name,
          objective: ClassicExerciseParameters(
            sets: <ClassicExerciseSet>[
              for (int s = 0; s < places[i].length; s++)
                ClassicExerciseSet(
                  orderInExercise: s + 1,
                  repsNumber: places[i][s].$2,
                  weight: places[i][s].$1,
                  restDuration: const Duration(minutes: 1),
                ),
            ],
          ),
        ),
    ],
  );

  Future<ClassicSession> storedClassic({int exerciseCount = 1}) =>
      SessionLogHelper.storedSession<ClassicSession>(
        TestPrograms.createClassicSession(
          name: 'Classic Session',
          orderInProgram: 0,
          exerciseCount: exerciseCount,
        ),
      );

  /// A Classic session holding `Exercise 1` at two places.
  Future<ClassicSession> storedClassicTwice() {
    final ClassicSession planned = TestPrograms.createClassicSession(
      name: 'Classic Session',
      orderInProgram: 0,
      exerciseCount: 2,
    );
    return SessionLogHelper.storedSession<ClassicSession>(
      planned.copyWith(
        exercises: <ClassicExercise>[
          planned.exercises[0],
          planned.exercises[1].copyWith(name: 'Exercise 1'),
        ],
      ),
    );
  }

  List<SetLog> setsOf(SessionLog log, {int place = 0}) =>
      (log as ClassicSessionLog).rounds.single.exercises[place].sets;

  group('Classic sets', () {
    test('a lower weight, or the same weight with fewer reps, misses the objective; a heavier weight never does', () async {
      final ClassicSession session = await storedClassic();

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[
                (85, 6),
                (80, 6),
                (75, 10),
                (80, 8),
              ]),
            ],
            snapshot: classicSnapshot(session, <List<(double, int)>>[
              <(double, int)>[(80, 8), (80, 8), (80, 8), (80, 8)],
            ]),
          );

      for (final SessionLog log in await bothReads(response)) {
        final List<SetLog> sets = setsOf(log);
        expect(sets.map((SetLog s) => s.startingObjectiveMissed), <bool>[
          false,
          true,
          true,
          false,
        ]);
        for (final SetLog set in sets) {
          expect(set.startingObjective!.weight, 80);
          expect(set.startingObjective!.reps, 8);
        }
      }
    });

    test('each place is judged against its own objective, even for the same exercise, and carries its exercise ID', () async {
      final ClassicSession session = await storedClassicTwice();

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(70, 8)]),
              RecordsHelper.sets(<(double, int)>[(70, 8)]),
            ],
            snapshot: classicSnapshot(session, <List<(double, int)>>[
              <(double, int)>[(80, 8)],
              <(double, int)>[(60, 12)],
            ]),
          );

      final int exerciseId = response.records.exercises.single.exerciseId;
      for (final SessionLog log in await bothReads(response)) {
        final List<ClassicExerciseLog> places =
            (log as ClassicSessionLog).rounds.single.exercises;
        expect(places.map((ClassicExerciseLog e) => e.exerciseId), <int>[
          exerciseId,
          exerciseId,
        ]);
        expect(places[0].sets.single.startingObjectiveMissed, isTrue);
        expect(places[0].sets.single.startingObjective!.weight, 80);
        expect(places[1].sets.single.startingObjectiveMissed, isFalse);
        expect(places[1].sets.single.startingObjective!.weight, 60);
        expect(places[1].sets.single.startingObjective!.reps, 12);
      }
    });

    test('a skipped set never misses its objective, and keeps it', () async {
      final ClassicSession session = await storedClassic();

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              <SetLog>[
                RecordsHelper.set(80, 8),
                RecordsHelper.set(60, 0, number: 2, skipped: true),
              ],
            ],
            snapshot: classicSnapshot(session, <List<(double, int)>>[
              <(double, int)>[(80, 8), (80, 8)],
            ]),
          );

      for (final SessionLog log in await bothReads(response)) {
        final SetLog skipped = setsOf(log)[1];
        expect(skipped.startingObjectiveMissed, isFalse);
        expect(skipped.startingObjective!.weight, 80);
        expect(skipped.startingObjective!.reps, 8);
      }
    });

    test('once the program is deleted, each place is still judged against its own objective', () async {
      final Program program = await SessionLogHelper.createProgramWith(
        TestPrograms.createClassicSession(
          name: 'Classic Session',
          orderInProgram: 0,
          exerciseCount: 2,
        ),
      );
      final ClassicSession session = program.sessions.single as ClassicSession;
      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(70, 8)]),
              RecordsHelper.sets(<(double, int)>[(70, 8)]),
            ],
            snapshot: classicSnapshot(session, <List<(double, int)>>[
              <(double, int)>[(80, 8)],
              <(double, int)>[(60, 12)],
            ]),
          );

      await ProgramsService.deleteProgram(program.id);

      final List<ClassicExerciseLog> places = (await SessionLogHelper.listed(
        response.sessionLog.id,
      ) as ClassicSessionLog).rounds.single.exercises;
      expect(places.map((ClassicExerciseLog e) => e.sessionExerciseId), <int?>[
        null,
        null,
      ]);
      expect(places[0].sets.single.startingObjective!.weight, 80);
      expect(places[0].sets.single.startingObjectiveMissed, isTrue);
      expect(places[1].sets.single.startingObjective!.weight, 60);
      expect(places[1].sets.single.startingObjectiveMissed, isFalse);
    });

    test(
      'without a snapshot: no objective and no verdict, but the exercise ID',
      () async {
        final ClassicSession session = await storedClassic();

        final CreateSessionLogResponse response =
            await RecordsHelper.recordClassic(
              session,
              on: RecordsHelper.daysAgo(1),
              places: <List<SetLog>>[
                RecordsHelper.sets(<(double, int)>[(40, 2)]),
              ],
            );

        for (final SessionLog log in await bothReads(response)) {
          final ClassicExerciseLog exercise =
              (log as ClassicSessionLog).rounds.single.exercises.single;
          expect(
            exercise.exerciseId,
            response.records.exercises.single.exerciseId,
          );
          expect(exercise.sets.single.startingObjective, isNull);
          expect(exercise.sets.single.startingObjectiveMissed, isNull);
        }
      },
    );

    test(
      'with a snapshot of an unknown version: no objective and no verdict',
      () async {
        final ClassicSession session = await storedClassic();
        final ClassicSessionLog log = ClassicSessionLog.forCreation(
          sessionId: session.id,
          name: session.name,
          startedAt: RecordsHelper.daysAgo(1),
          endedAt: RecordsHelper.daysAgo(1).add(const Duration(hours: 1)),
          rounds: <RoundLog<ClassicExerciseLog>>[
            RoundLog<ClassicExerciseLog>.forCreation(
              roundNumber: 1,
              exercises: <ClassicExerciseLog>[
                ClassicExerciseLog.forCreation(
                  sessionExerciseId: session.exercises.single.id,
                  orderInRoundLog: 0,
                  sets: RecordsHelper.sets(<(double, int)>[(40, 2)]),
                ),
              ],
            ),
          ],
        );
        // A snapshot this server would judge against, but for its version.
        final Map<String, dynamic> snapshot = classicSnapshot(
          session,
          <List<(double, int)>>[
            <(double, int)>[(80, 8)],
          ],
        ).toJson((ClassicExerciseParameters p) => p.toJson())..['version'] = 2;

        final CreateSessionLogResponse response =
            await SessionLogHelper.recordAsSent(
              log.toJson()..['planned_session_snapshot'] = snapshot,
            );

        for (final SessionLog read in await bothReads(response)) {
          final SetLog set = setsOf(read).single;
          expect(set.startingObjective, isNull);
          expect(set.startingObjectiveMissed, isNull);
        }
      },
    );
  });

  /// One round-based session per format, its snapshot holding [weight] and
  /// [reps] (none in HIIT) as the objective of its only planned exercise.
  PlannedSessionSnapshot<Object> roundsSnapshot(
    Session session, {
    required double weight,
    int? reps,
  }) {
    PlannedExerciseSnapshot<P> planned<P>(int sessionExerciseId, P objective) =>
        PlannedExerciseSnapshot<P>(
          sessionExerciseId: sessionExerciseId,
          orderInSession: 0,
          name: 'Exercise 1',
          objective: objective,
        );
    return switch (session) {
      AmrapSession() => PlannedSessionSnapshot<AmrapExerciseParameters>(
        duration: const Duration(minutes: 20),
        exercises: <PlannedExerciseSnapshot<AmrapExerciseParameters>>[
          planned(
            session.exercises.first.id,
            AmrapExerciseParameters(repsNumber: reps!, weight: weight),
          ),
        ],
      ),
      EmomSession() => PlannedSessionSnapshot<EmomExerciseParameters>(
        roundNumber: 4,
        exercises: <PlannedExerciseSnapshot<EmomExerciseParameters>>[
          planned(
            session.exercises.first.id,
            EmomExerciseParameters(
              duration: const Duration(seconds: 40),
              repsNumber: reps!,
              weight: weight,
            ),
          ),
        ],
      ),
      HiitSession() => PlannedSessionSnapshot<HiitExerciseParameters>(
        roundNumber: 4,
        exercises: <PlannedExerciseSnapshot<HiitExerciseParameters>>[
          planned(
            session.exercises.first.id,
            HiitExerciseParameters(
              effortDuration: const Duration(seconds: 30),
              restDuration: const Duration(seconds: 15),
              weight: weight,
            ),
          ),
        ],
      ),
      _ => throw ArgumentError('Not a round-based session: $session'),
    };
  }

  /// The starting objective and verdict of each round's element of [log].
  List<(StartingObjective?, bool?)> verdictsOf(SessionLog log) => switch (log) {
    AmrapSessionLog(:final List<RoundLog<AmrapExerciseLog>> rounds) =>
      <(StartingObjective?, bool?)>[
        for (final RoundLog<AmrapExerciseLog> r in rounds)
          (
            r.exercises.single.startingObjective,
            r.exercises.single.startingObjectiveMissed,
          ),
      ],
    EmomSessionLog(:final List<RoundLog<EmomExerciseLog>> rounds) =>
      <(StartingObjective?, bool?)>[
        for (final RoundLog<EmomExerciseLog> r in rounds)
          (
            r.exercises.single.startingObjective,
            r.exercises.single.startingObjectiveMissed,
          ),
      ],
    HiitSessionLog(:final List<RoundLog<HiitExerciseLog>> rounds) =>
      <(StartingObjective?, bool?)>[
        for (final RoundLog<HiitExerciseLog> r in rounds)
          (
            r.exercises.single.startingObjective,
            r.exercises.single.startingObjectiveMissed,
          ),
      ],
    ClassicSessionLog() => throw ArgumentError('Not round-based: $log'),
  };

  group('rounds', () {
    for (final (String format, Future<Session> Function() stored)
        in <(String, Future<Session> Function())>[
          ('AMRAP', SessionLogHelper.storedAmrapSession),
          (
            'EMOM',
            () => SessionLogHelper.storedSession<EmomSession>(
              TestPrograms.createEmomSession(
                name: 'EMOM Session',
                orderInProgram: 0,
              ),
            ),
          ),
        ]) {
      test(
        '$format: each round is judged against the objective, a skipped one never misses it',
        () async {
          final Session session = await stored();

          final CreateSessionLogResponse response =
              await RecordsHelper.recordRounds(
                session,
                on: RecordsHelper.daysAgo(1),
                weights: <double?>[20, 20, 25, 15, null],
                reps: <int>[12, 10, 8, 14, 12],
                snapshot: roundsSnapshot(session, weight: 20, reps: 12),
              );

          for (final SessionLog log in await bothReads(response)) {
            final List<(StartingObjective?, bool?)> verdicts = verdictsOf(log);
            expect(
              verdicts.map(((StartingObjective?, bool?) v) => v.$2),
              <bool>[false, true, false, true, false],
            );
            for (final (StartingObjective? objective, _) in verdicts) {
              expect(objective!.weight, 20);
              expect(objective.reps, 12);
            }
          }
        },
      );
    }

    test(
      'HIIT: only a lower weight misses the objective, which has no reps',
      () async {
        final HiitSession session =
            await SessionLogHelper.storedSession<HiitSession>(
              TestPrograms.createHiitSession(
                name: 'HIIT Session',
                orderInProgram: 0,
              ),
            );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordRounds(
              session,
              on: RecordsHelper.daysAgo(1),
              weights: <double?>[10, 8, 12, null],
              snapshot: roundsSnapshot(session, weight: 10),
            );

        for (final SessionLog log in await bothReads(response)) {
          final List<(StartingObjective?, bool?)> verdicts = verdictsOf(log);
          expect(verdicts.map(((StartingObjective?, bool?) v) => v.$2), <bool>[
            false,
            true,
            false,
            false,
          ]);
          for (final (StartingObjective? objective, _) in verdicts) {
            expect(objective!.weight, 10);
            expect(objective.reps, isNull);
          }
        }
      },
    );
  });
}
