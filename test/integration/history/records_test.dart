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

/// The records of a note's content (ADR 0005), as `createSessionLog` returns
/// them: computed by the backend for each exercise of the recorded session,
/// against the athlete's sessions recorded before it.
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
    String programName = 'Program for Records',
    int exerciseCount = 1,
  }) => SessionLogHelper.storedSession<ClassicSession>(
    TestPrograms.createClassicSession(
      name: 'Classic Session',
      orderInProgram: 0,
      exerciseCount: exerciseCount,
    ),
    programName: programName,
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

  /// The records of the note's exercise named `Exercise 1`.
  List<ExerciseRecord> recordsOf(CreateSessionLogResponse response) => response
      .records!
      .exercises
      .singleWhere((ExerciseRecords e) => e.exerciseName == 'Exercise 1')
      .records;

  /// The comparison since the last time of the note's exercise named
  /// `Exercise 1`.
  SinceLastTime? sinceLastTimeOf(SessionLogRecords records) => records.exercises
      .singleWhere((ExerciseRecords e) => e.exerciseName == 'Exercise 1')
      .sinceLastTime;

  /// The records of the note's exercise named `Exercise 1` of [kind].
  List<ExerciseRecord> recordsOfKind(
    CreateSessionLogResponse response,
    ExerciseRecordKind kind,
  ) => recordsOf(response).where((ExerciseRecord r) => r.kind == kind).toList();

  /// Records `Exercise 1` of one Classic session with each entry of
  /// [earlier] on its own day, oldest first, then [now] yesterday, and
  /// returns yesterday's response.
  Future<CreateSessionLogResponse> recordClassicDays(
    List<List<(double, int)>> earlier,
    List<(double, int)> now,
  ) async {
    final ClassicSession session = await storedClassic();
    for (int i = 0; i < earlier.length; i++) {
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(earlier.length + 1 - i),
        places: <List<SetLog>>[RecordsHelper.sets(earlier[i])],
      );
    }
    return RecordsHelper.recordClassic(
      session,
      on: RecordsHelper.daysAgo(1),
      places: <List<SetLog>>[RecordsHelper.sets(now)],
    );
  }

  group('max weight record', () {
    test('the heaviest set beating every earlier session is a record, with the value before and its set', () async {
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(80, 5), (80, 5)]),
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 5), (82.5, 3), (75, 8)]),
            ],
          );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.kind, ExerciseRecordKind.maxWeight);
      expect(record.value, 82.5);
      expect(record.previous, 80);
      expect(record.position.roundNumber, 1);
      expect(record.position.orderInRoundLog, 0);
      expect(record.position.setNumber, 2);
    });

    test(
      'matching the heaviest weight of an earlier session is not a record',
      () async {
        final ClassicSession session = await storedClassic();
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
                RecordsHelper.sets(<(double, int)>[(80, 8)]),
              ],
            );

        expect(recordsOfKind(response, ExerciseRecordKind.maxWeight), isEmpty);
      },
    );

    test('the first time an exercise is performed is never a record', () async {
      final ClassicSession session = await storedClassic();

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 5)]),
            ],
          );

      expect(recordsOf(response), isEmpty);
    });

    test(
      'only the sessions before the note count, even one recorded later',
      () async {
        final ClassicSession session = await storedClassic();
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(3),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(80, 5)]),
          ],
        );
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(1),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(100, 5)]),
          ],
        );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordClassic(
              session,
              on: RecordsHelper.daysAgo(2),
              places: <List<SetLog>>[
                RecordsHelper.sets(<(double, int)>[(90, 5)]),
              ],
            );

        final ExerciseRecord record = recordsOf(response).single;
        expect(record.value, 90);
        expect(record.previous, 80);
      },
    );

    test('the same exercise in another format does not count', () async {
      final ClassicSession session = await storedClassic();
      final EmomSession emom =
          await SessionLogHelper.storedSession<EmomSession>(
            TestPrograms.createEmomSession(
              name: 'EMOM Session',
              orderInProgram: 0,
            ),
          );
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(3),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(70, 5)]),
        ],
      );
      await RecordsHelper.recordRounds(
        emom,
        on: RecordsHelper.daysAgo(2),
        weights: <double?>[100],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 5)]),
            ],
          );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.value, 80);
      expect(record.previous, 70);
    });

    test('the same exercise in another program counts', () async {
      final ClassicSession other = await storedClassic(
        programName: 'Other Program for Records',
      );
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        other,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(90, 5)]),
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(85, 5)]),
            ],
          );

      expect(recordsOf(response), isEmpty);
    });

    test('a skipped set counts neither before nor in the note', () async {
      final ClassicSession session = await storedClassic();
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
              <SetLog>[
                RecordsHelper.set(90, 5),
                RecordsHelper.set(120, 5, number: 2, skipped: true),
              ],
            ],
          );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.value, 90);
      expect(record.previous, 80);
      expect(record.position.setNumber, 1);
    });

    test('an old set at 0 repetitions does not count', () async {
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(100, 0), (80, 5)]),
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(90, 5)]),
            ],
          );

      expect(recordsOf(response).single.previous, 80);
    });

    test('the same exercise at two places is judged once, at the place of its heaviest set', () async {
      final ClassicSession session = await storedClassicTwice();
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(80, 5)]),
          RecordsHelper.sets(<(double, int)>[(60, 5)]),
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(75, 5)]),
              RecordsHelper.sets(<(double, int)>[(70, 5), (85, 3)]),
            ],
          );

      expect(response.records!.exercises, hasLength(1));
      final ExerciseRecord record = recordsOf(response).single;
      expect(record.value, 85);
      expect(record.previous, 80);
      expect(record.position.orderInRoundLog, 1);
      expect(record.position.setNumber, 2);
    });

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
          (
            'HIIT',
            () => SessionLogHelper.storedSession<HiitSession>(
              TestPrograms.createHiitSession(
                name: 'HIIT Session',
                orderInProgram: 0,
              ),
            ),
          ),
        ]) {
      test(
        'in $format, the heaviest round beats every earlier session, skipped rounds left out',
        () async {
          final Session session = await stored();
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(2),
            weights: <double?>[20, 22.5, null],
          );

          final CreateSessionLogResponse response =
              await RecordsHelper.recordRounds(
                session,
                on: RecordsHelper.daysAgo(1),
                weights: <double?>[20, 25, null],
              );

          final ExerciseRecord record = recordsOf(response).single;
          expect(record.kind, ExerciseRecordKind.maxWeight);
          expect(record.value, 25);
          expect(record.previous, 22.5);
          expect(record.position.roundNumber, 2);
          expect(record.position.orderInRoundLog, 0);
          expect(record.position.setNumber, isNull);
        },
      );
    }
  });

  group('max reps at a weight', () {
    test('more repetitions at a weight already practiced is a record, with the repetitions before, its weight and its set', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(80, 5), (60, 8)],
        ],
        <(double, int)>[(80, 5), (60, 10)],
      );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.kind, ExerciseRecordKind.maxRepsAtWeight);
      expect(record.value, 10);
      expect(record.previous, 8);
      expect(record.weight, 60);
      expect(record.reps, 10);
      expect(record.position.roundNumber, 1);
      expect(record.position.orderInRoundLog, 0);
      expect(record.position.setNumber, 2);
    });
    test(
      'a weight never practiced before gives no repetitions record',
      () async {
        final CreateSessionLogResponse response = await recordClassicDays(
          <List<(double, int)>>[
            <(double, int)>[(60, 8)],
          ],
          <(double, int)>[(55, 12)],
        );

        expect(recordsOf(response), isEmpty);
      },
    );

    test('more repetitions at a weight is no record when a heavier weight was done with as many before', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(80, 10), (60, 8)],
        ],
        <(double, int)>[(60, 10)],
      );

      expect(recordsOf(response), isEmpty);
    });

    test('more repetitions at a weight is no record when a heavier weight is done with as many in the same session', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(80, 8), (60, 8)],
        ],
        <(double, int)>[(80, 10), (60, 10)],
      );

      expect(recordsOf(response).map((ExerciseRecord r) => r.weight), <double>[
        80,
      ]);
    });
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
        'in $format, more repetitions in one round at a weight already practiced is a record',
        () async {
          final Session session = await stored();
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(2),
            weights: <double?>[20],
            reps: <int>[10],
          );

          final CreateSessionLogResponse response =
              await RecordsHelper.recordRounds(
                session,
                on: RecordsHelper.daysAgo(1),
                weights: <double?>[20, 20],
                reps: <int>[10, 14],
              );

          final ExerciseRecord record = recordsOf(response).single;
          expect(record.kind, ExerciseRecordKind.maxRepsAtWeight);
          expect(record.value, 14);
          expect(record.previous, 10);
          expect(record.weight, 20);
          expect(record.position.roundNumber, 2);
          expect(record.position.setNumber, isNull);
        },
      );
    }

    test('in HIIT, there is never a repetitions record', () async {
      final HiitSession session =
          await SessionLogHelper.storedSession<HiitSession>(
            TestPrograms.createHiitSession(
              name: 'HIIT Session',
              orderInProgram: 0,
            ),
          );
      await RecordsHelper.recordRounds(
        session,
        on: RecordsHelper.daysAgo(2),
        weights: <double?>[20],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(1),
            weights: <double?>[20, 20],
          );

      expect(recordsOf(response), isEmpty);
    });
  });

  group('body weight', () {
    test(
      'the most repetitions in one set at body weight is a record',
      () async {
        final CreateSessionLogResponse response = await recordClassicDays(
          <List<(double, int)>>[
            <(double, int)>[(0, 10), (0, 8)],
          ],
          <(double, int)>[(0, 9), (0, 12)],
        );

        final ExerciseRecord record = recordsOf(response).single;
        expect(record.kind, ExerciseRecordKind.maxRepsAtWeight);
        expect(record.weight, 0);
        expect(record.value, 12);
        expect(record.previous, 10);
        expect(record.position.setNumber, 2);
      },
    );

    test('the first weight added is a max weight record', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(0, 12)],
        ],
        <(double, int)>[(5, 8)],
      );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.kind, ExerciseRecordKind.maxWeight);
      expect(record.value, 5);
      expect(record.previous, 0);
    });
  });

  group('record equalled', () {
    test('the best set equalling the record after a last time below it is a record equalled, with its weight, its repetitions and its set', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(100, 5)],
          <(double, int)>[(90, 5)],
        ],
        <(double, int)>[(95, 8), (100, 5)],
      );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.kind, ExerciseRecordKind.equalled);
      expect(record.weight, 100);
      expect(record.reps, 5);
      expect(record.previous, isNull);
      expect(record.position.setNumber, 2);
    });

    test(
      'the same performance as the last time is no record equalled',
      () async {
        final CreateSessionLogResponse response = await recordClassicDays(
          <List<(double, int)>>[
            <(double, int)>[(100, 5)],
          ],
          <(double, int)>[(100, 5)],
        );

        expect(recordsOf(response), isEmpty);
      },
    );

    test('a best set below the record is no record equalled', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(100, 5)],
          <(double, int)>[(90, 5)],
        ],
        <(double, int)>[(100, 4)],
      );

      expect(recordsOf(response), isEmpty);
    });

    test(
      'a record made in another session is equalled after a last time below it',
      () async {
        final ClassicSession other = await storedClassic(
          programName: 'Other Program for Records',
        );
        final ClassicSession session = await storedClassic();
        await RecordsHelper.recordClassic(
          other,
          on: RecordsHelper.daysAgo(3),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(100, 5)]),
          ],
        );
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(2),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(90, 5)]),
          ],
        );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordClassic(
              session,
              on: RecordsHelper.daysAgo(1),
              places: <List<SetLog>>[
                RecordsHelper.sets(<(double, int)>[(100, 5)]),
              ],
            );

        expect(recordsOf(response).single.kind, ExerciseRecordKind.equalled);
      },
    );

    test(
      'without a last time, equalling the record is no record equalled',
      () async {
        final ClassicSession other = await storedClassic(
          programName: 'Other Program for Records',
        );
        final ClassicSession session = await storedClassic();
        await RecordsHelper.recordClassic(
          other,
          on: RecordsHelper.daysAgo(2),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(100, 5)]),
          ],
        );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordClassic(
              session,
              on: RecordsHelper.daysAgo(1),
              places: <List<SetLog>>[
                RecordsHelper.sets(<(double, int)>[(100, 5)]),
              ],
            );

        expect(recordsOf(response), isEmpty);
      },
    );

    test('in HIIT, the record weight after a last time below it is a record equalled', () async {
      final HiitSession session =
          await SessionLogHelper.storedSession<HiitSession>(
            TestPrograms.createHiitSession(
              name: 'HIIT Session',
              orderInProgram: 0,
            ),
          );
      await RecordsHelper.recordRounds(
        session,
        on: RecordsHelper.daysAgo(3),
        weights: <double?>[20],
      );
      await RecordsHelper.recordRounds(
        session,
        on: RecordsHelper.daysAgo(2),
        weights: <double?>[15],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(1),
            weights: <double?>[15, 20],
          );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.kind, ExerciseRecordKind.equalled);
      expect(record.weight, 20);
      expect(record.reps, isNull);
      expect(record.position.roundNumber, 2);
    });
  });

  group('main record', () {
    test(
      'the max weight record is the main record, beside a repetitions record',
      () async {
        final CreateSessionLogResponse response = await recordClassicDays(
          <List<(double, int)>>[
            <(double, int)>[(80, 5), (60, 8)],
          ],
          <(double, int)>[(85, 5), (60, 10)],
        );

        expect(
          recordsOf(response)
              .map((ExerciseRecord r) => (r.kind, r.weight, r.isMain)),
          <(ExerciseRecordKind, double, bool)>[
            (ExerciseRecordKind.maxWeight, 85, true),
            (ExerciseRecordKind.maxRepsAtWeight, 60, false),
          ],
        );
      },
    );

    test('without a max weight record, the repetitions record at the heaviest weight is the main record', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(60, 8), (70, 6)],
        ],
        <(double, int)>[(60, 10), (70, 8)],
      );

      expect(
        recordsOf(response)
            .map((ExerciseRecord r) => (r.kind, r.weight, r.isMain)),
        <(ExerciseRecordKind, double, bool)>[
          (ExerciseRecordKind.maxRepsAtWeight, 70, true),
          (ExerciseRecordKind.maxRepsAtWeight, 60, false),
        ],
      );
    });

    test('a record equalled is never the main record', () async {
      final CreateSessionLogResponse response = await recordClassicDays(
        <List<(double, int)>>[
          <(double, int)>[(100, 5)],
          <(double, int)>[(90, 5)],
        ],
        <(double, int)>[(100, 5)],
      );

      final ExerciseRecord record = recordsOf(response).single;
      expect(record.kind, ExerciseRecordKind.equalled);
      expect(record.isMain, isFalse);
    });
  });

  group('since last time', () {
    /// Records `Exercise 1` of one Classic session with [last] two days ago
    /// and [now] yesterday, and returns the comparison of yesterday's note.
    Future<SinceLastTime?> sinceLastTimeBetween(
      List<(double, int)> last,
      List<(double, int)> now,
    ) async {
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[RecordsHelper.sets(last)],
      );
      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[RecordsHelper.sets(now)],
          );
      return sinceLastTimeOf(response.records!);
    }

    test('a heavier best set than the last time of the session is a progress, with both performances and its set', () async {
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(80, 8), (75, 8)]),
        ],
      );

      final CreateSessionLogResponse response =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(80, 8), (82.5, 8)]),
            ],
          );

      final SinceLastTime since = sinceLastTimeOf(response.records!)!;
      expect(since.verdict, SinceLastTimeVerdict.progress);
      expect(since.previous.weight, 80);
      expect(since.previous.reps, 8);
      expect(since.current.weight, 82.5);
      expect(since.current.reps, 8);
      expect(since.position.roundNumber, 1);
      expect(since.position.orderInRoundLog, 0);
      expect(since.position.setNumber, 2);
    });

    test('the same weight with more repetitions is a progress', () async {
      final SinceLastTime since = (await sinceLastTimeBetween(
        <(double, int)>[(80, 8)],
        <(double, int)>[(80, 10)],
      ))!;

      expect(since.verdict, SinceLastTimeVerdict.progress);
      expect(since.previous.reps, 8);
      expect(since.current.reps, 10);
    });

    test('the same best set is an equality', () async {
      final SinceLastTime since = (await sinceLastTimeBetween(
        <(double, int)>[(80, 8)],
        <(double, int)>[(80, 8)],
      ))!;

      expect(since.verdict, SinceLastTimeVerdict.equal);
      expect(since.previous.weight, 80);
      expect(since.current.weight, 80);
    });

    test('a lighter best set is no verdict', () async {
      expect(
        await sinceLastTimeBetween(
          <(double, int)>[(80, 8)],
          <(double, int)>[(77.5, 12)],
        ),
        isNull,
      );
    });

    test('the same weight with fewer repetitions is no verdict', () async {
      expect(
        await sinceLastTimeBetween(
          <(double, int)>[(80, 8)],
          <(double, int)>[(80, 6)],
        ),
        isNull,
      );
    });

    test('a heavier best set with fewer repetitions gives both performances, without a judgement', () async {
      final SinceLastTime since = (await sinceLastTimeBetween(
        <(double, int)>[(80, 8)],
        <(double, int)>[(82.5, 6)],
      ))!;

      expect(since.verdict, SinceLastTimeVerdict.heavierWithFewerReps);
      expect(since.previous.weight, 80);
      expect(since.previous.reps, 8);
      expect(since.current.weight, 82.5);
      expect(since.current.reps, 6);
    });

    test('the best set is the heaviest, then at equal weight the one with the most repetitions', () async {
      final SinceLastTime since = (await sinceLastTimeBetween(
        <(double, int)>[(80, 5), (80, 8), (70, 12)],
        <(double, int)>[(80, 6), (80, 8), (75, 12)],
      ))!;

      expect(since.verdict, SinceLastTimeVerdict.equal);
      expect(since.current.reps, 8);
      expect(since.position.setNumber, 2);
    });

    test(
      'the last time is the most recent earlier time of the session',
      () async {
        final ClassicSession session = await storedClassic();
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(4),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(90, 5)]),
          ],
        );
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(3),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(80, 5)]),
          ],
        );
        // Recorded before the note but dated after it.
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(1),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(100, 5)]),
          ],
        );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordClassic(
              session,
              on: RecordsHelper.daysAgo(2),
              places: <List<SetLog>>[
                RecordsHelper.sets(<(double, int)>[(85, 5)]),
              ],
            );

        final SinceLastTime since = sinceLastTimeOf(response.records!)!;
        expect(since.verdict, SinceLastTimeVerdict.progress);
        expect(since.previous.weight, 80);
      },
    );

    test(
      'an exercise skipped the last time is compared with the time before',
      () async {
        final ClassicSession session = await storedClassic();
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(3),
          places: <List<SetLog>>[
            RecordsHelper.sets(<(double, int)>[(80, 5)]),
          ],
        );
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(2),
          places: <List<SetLog>>[
            <SetLog>[RecordsHelper.set(100, 5, skipped: true)],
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

        final SinceLastTime since = sinceLastTimeOf(response.records!)!;
        expect(since.verdict, SinceLastTimeVerdict.progress);
        expect(since.previous.weight, 80);
      },
    );

    test(
      'an exercise missing the last time is compared with the time before',
      () async {
        final ClassicSession session = await storedClassic(exerciseCount: 2);
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(3),
          places: <List<SetLog>?>[
            RecordsHelper.sets(<(double, int)>[(80, 5)]),
            RecordsHelper.sets(<(double, int)>[(60, 5)]),
          ],
        );
        await RecordsHelper.recordClassic(
          session,
          on: RecordsHelper.daysAgo(2),
          places: <List<SetLog>?>[
            null,
            RecordsHelper.sets(<(double, int)>[(60, 5)]),
          ],
        );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordClassic(
              session,
              on: RecordsHelper.daysAgo(1),
              places: <List<SetLog>?>[
                RecordsHelper.sets(<(double, int)>[(82.5, 5)]),
                RecordsHelper.sets(<(double, int)>[(60, 5)]),
              ],
            );

        final SinceLastTime since = sinceLastTimeOf(response.records!)!;
        expect(since.verdict, SinceLastTimeVerdict.progress);
        expect(since.previous.weight, 80);
      },
    );

    test('the same exercise in another session is not a last time', () async {
      final ClassicSession other = await storedClassic(
        programName: 'Other Program for Records',
      );
      final ClassicSession session = await storedClassic();
      await RecordsHelper.recordClassic(
        other,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(70, 5)]),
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

      expect(sinceLastTimeOf(response.records!), isNull);
    });

    test('a note whose program session was deleted has no last time, and keeps its records', () async {
      final Program program = await SessionLogHelper.createProgramWith(
        TestPrograms.createClassicSession(
          name: 'Classic Session',
          orderInProgram: 0,
        ),
        programName: 'Program for Records',
      );
      final ClassicSession session = program.sessions.single as ClassicSession;
      await RecordsHelper.recordClassic(
        session,
        on: RecordsHelper.daysAgo(2),
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(80, 5)]),
        ],
      );
      final CreateSessionLogResponse recorded =
          await RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(1),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(85, 5)]),
            ],
          );
      expect(sinceLastTimeOf(recorded.records!), isNotNull);

      await ProgramsService.deleteProgram(program.id, today: DateTime.now());

      final SessionLogRecords records =
          (await HistoryService.fetchSessionLogWithRecords(
            recorded.sessionLog.id,
          )).records;
      expect(sinceLastTimeOf(records), isNull);
      expect(
        records.exercises.single.records.single.kind,
        ExerciseRecordKind.maxWeight,
      );
    });

    test('a note whose session, then program, was deleted reads as before with its whole records content, except what its link to the session gives', () async {
      final Program program = await ProgramsService.createFullProgram(
        TestPrograms.createProgramWithMultipleSessions(
          name: 'Program for Records',
          sessionCount: 2,
        ),
      );
      final ClassicSession session = program.sessions.first as ClassicSession;
      Future<CreateSessionLogResponse> recordOn(int daysAgo, double weight) =>
          RecordsHelper.recordClassic(
            session,
            on: RecordsHelper.daysAgo(daysAgo),
            places: <List<SetLog>>[
              RecordsHelper.sets(<(double, int)>[(weight, 5)]),
            ],
          );
      await recordOn(3, 80);
      final int noteId = (await recordOn(2, 85)).sessionLog.id;
      await recordOn(1, 90);

      Future<Map<String, dynamic>> readNote() async => jsonDecode(
        jsonEncode(await HistoryService.fetchSessionLogWithRecords(noteId)),
      ) as Map<String, dynamic>;

      // What the link gives: the IDs of the session and of its exercise, the
      // last time, and which bars of the histogram are of the same session.
      final Map<String, dynamic> expected = await readNote();
      final Map<String, dynamic> note =
          expected['session_log'] as Map<String, dynamic>;
      final Map<String, dynamic> loggedExercise =
          (((note['rounds'] as List<dynamic>).single
                          as Map<String, dynamic>)['exercises']
                      as List<dynamic>)
                  .single
              as Map<String, dynamic>;
      final Map<String, dynamic> content =
          ((expected['records'] as Map<String, dynamic>)['exercises']
                      as List<dynamic>)
                  .single
              as Map<String, dynamic>;
      final List<Map<String, dynamic>> bars =
          ((content['histogram'] as Map<String, dynamic>)['sessions']
                  as List<dynamic>)
              .cast<Map<String, dynamic>>();
      expect(note['session_id'], session.id);
      expect(content['records'], hasLength(1));
      expect(content['since_last_time'], isNotNull);
      expect(
        bars.map((Map<String, dynamic> bar) => bar['is_same_session']),
        <bool>[true, true, true],
      );
      note['session_id'] = null;
      loggedExercise['session_exercise_id'] = null;
      content['since_last_time'] = null;
      for (final Map<String, dynamic> bar in bars) {
        bar['is_same_session'] = bar['session_log_id'] == noteId;
      }

      await ProgramsService.deleteSession(session.id, today: DateTime.now());
      expect(await readNote(), expected, reason: 'session deleted');

      await ProgramsService.deleteProgram(program.id, today: DateTime.now());
      expect(await readNote(), expected, reason: 'then program deleted');
    });

    for (final (String format, Future<Session> Function() stored, int? reps)
        in <(String, Future<Session> Function(), int?)>[
          ('AMRAP', SessionLogHelper.storedAmrapSession, 15),
          (
            'EMOM',
            () => SessionLogHelper.storedSession<EmomSession>(
              TestPrograms.createEmomSession(
                name: 'EMOM Session',
                orderInProgram: 0,
              ),
            ),
            12,
          ),
          (
            'HIIT',
            () => SessionLogHelper.storedSession<HiitSession>(
              TestPrograms.createHiitSession(
                name: 'HIIT Session',
                orderInProgram: 0,
              ),
            ),
            null,
          ),
        ]) {
      test(
        'in $format, the heaviest round against the last time\'s is a progress, skipped rounds left out',
        () async {
          final Session session = await stored();
          await RecordsHelper.recordRounds(
            session,
            on: RecordsHelper.daysAgo(2),
            weights: <double?>[20, 22.5, null],
          );

          final CreateSessionLogResponse response =
              await RecordsHelper.recordRounds(
                session,
                on: RecordsHelper.daysAgo(1),
                weights: <double?>[20, 25, null],
              );

          final SinceLastTime since = sinceLastTimeOf(response.records!)!;
          expect(since.verdict, SinceLastTimeVerdict.progress);
          expect(since.previous.weight, 22.5);
          expect(since.previous.reps, reps);
          expect(since.current.weight, 25);
          expect(since.current.reps, reps);
          expect(since.position.roundNumber, 2);
          expect(since.position.orderInRoundLog, 0);
          expect(since.position.setNumber, isNull);
        },
      );
    }

    Future<HiitSession> storedHiit() =>
        SessionLogHelper.storedSession<HiitSession>(
          TestPrograms.createHiitSession(
            name: 'HIIT Session',
            orderInProgram: 0,
          ),
        );

    test('in HIIT, the same weight is an equality', () async {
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
            weights: <double?>[10],
          );

      expect(
        sinceLastTimeOf(response.records!)!.verdict,
        SinceLastTimeVerdict.equal,
      );
    });

    test(
      'in HIIT, without weight on both days, there is nothing to compare',
      () async {
        final HiitSession session = await storedHiit();
        await RecordsHelper.recordRounds(
          session,
          on: RecordsHelper.daysAgo(2),
          weights: <double?>[0],
        );

        final CreateSessionLogResponse response =
            await RecordsHelper.recordRounds(
              session,
              on: RecordsHelper.daysAgo(1),
              weights: <double?>[0],
            );

        expect(sinceLastTimeOf(response.records!), isNull);
      },
    );
  });
}
