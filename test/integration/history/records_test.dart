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
      .records
      .exercises
      .singleWhere((ExerciseRecords e) => e.exerciseName == 'Exercise 1')
      .records;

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

        expect(recordsOf(response), isEmpty);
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

      expect(response.records.exercises, hasLength(1));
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
}
