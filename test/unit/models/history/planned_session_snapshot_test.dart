import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/trainer_backend.dart';

Map<String, dynamic> _amrapLogJson({Object? snapshot}) =>
    _logJson(type: 'AMRAP', name: 'Murph', snapshot: snapshot);

/// A session log as the server returns it.
Map<String, dynamic> _logJson({
  required String type,
  required String name,
  Object? snapshot,
}) => <String, dynamic>{
  'id': 1,
  'session_id': 2,
  'name': name,
  'program_name': 'Hero WODs',
  'started_at': '2026-12-20T10:00:00.000Z',
  'ended_at': '2026-12-20T10:20:00.000Z',
  'local_day': '2026-12-20',
  'type': type,
  'measures': null,
  'rounds': <Object>[],
  'planned_session_snapshot': snapshot,
};

/// The snapshot of [log] as the app sends it.
Object? _sentSnapshot(SessionLog log) =>
    (jsonDecode(jsonEncode(log.toJson()))
        as Map<String, dynamic>)['planned_session_snapshot'];

void main() {
  group('the planned session snapshot of a recorded session', () {
    test('is sent with the session, version 1, exercises in order with their objectives', () {
      final ClassicSessionLog log = ClassicSessionLog.forCreation(
        sessionId: 2,
        name: 'Push',
        startedAt: DateTime.utc(2026, 12, 20, 10),
        endedAt: DateTime.utc(2026, 12, 20, 11),
        localDay: DateTime(2026, 12, 20),
        rounds: <RoundLog<ClassicExerciseLog>>[],
        plannedSessionSnapshot:
            const PlannedSessionSnapshot<ClassicExerciseParameters>(
              exercises: <PlannedExerciseSnapshot<ClassicExerciseParameters>>[
                PlannedExerciseSnapshot<ClassicExerciseParameters>(
                  sessionExerciseId: 31,
                  orderInSession: 0,
                  name: 'Bench press',
                  objective: ClassicExerciseParameters(
                    sets: <ClassicExerciseSet>[
                      ClassicExerciseSet(
                        orderInExercise: 1,
                        repsNumber: 8,
                        weight: 80,
                        restDuration: Duration(seconds: 90),
                      ),
                    ],
                  ),
                ),
                PlannedExerciseSnapshot<ClassicExerciseParameters>(
                  sessionExerciseId: 32,
                  orderInSession: 1,
                  name: 'Dips',
                  objective: ClassicExerciseParameters(
                    sets: <ClassicExerciseSet>[
                      ClassicExerciseSet(
                        orderInExercise: 1,
                        repsNumber: 12,
                        weight: 0,
                        restDuration: Duration(seconds: 60),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      );

      final Map<String, dynamic> sent =
          jsonDecode(jsonEncode(log.toJson())) as Map<String, dynamic>;

      expect(sent['planned_session_snapshot'], <String, dynamic>{
        'version': 1,
        'duration': null,
        'round_number': null,
        'exercises': <Object>[
          <String, dynamic>{
            'session_exercise_id': 31,
            'order_in_session': 0,
            'name': 'Bench press',
            'objective': <String, dynamic>{
              'sets': <Object>[
                <String, dynamic>{
                  'order_in_exercise': 1,
                  'reps_number': 8,
                  'weight': 80.0,
                  'rest_duration': 90000000,
                },
              ],
            },
          },
          <String, dynamic>{
            'session_exercise_id': 32,
            'order_in_session': 1,
            'name': 'Dips',
            'objective': <String, dynamic>{
              'sets': <Object>[
                <String, dynamic>{
                  'order_in_exercise': 1,
                  'reps_number': 12,
                  'weight': 0.0,
                  'rest_duration': 60000000,
                },
              ],
            },
          },
        ],
      });
    });

    test('a session sent without a snapshot sends none', () {
      final HiitSessionLog log = HiitSessionLog.forCreation(
        sessionId: 2,
        name: 'Tabata',
        startedAt: DateTime.utc(2026, 12, 20, 10),
        endedAt: DateTime.utc(2026, 12, 20, 11),
        localDay: DateTime(2026, 12, 20),
        rounds: <RoundLog<HiitExerciseLog>>[],
      );

      expect(log.toJson()['planned_session_snapshot'], isNull);
    });

    test('an AMRAP snapshot reads back its duration and objectives', () {
      final SessionLog log = SessionLog.fromJson(
        _amrapLogJson(
          snapshot: <String, dynamic>{
            'version': 1,
            'duration': 720000000,
            'round_number': null,
            'exercises': <Object>[
              <String, dynamic>{
                'session_exercise_id': 7,
                'order_in_session': 0,
                'name': 'Thrusters',
                'objective': <String, dynamic>{
                  'reps_number': 10,
                  'weight': 40.0,
                },
              },
            ],
          },
        ),
      );

      final PlannedSessionSnapshot<AmrapExerciseParameters> snapshot =
          (log as AmrapSessionLog).plannedSessionSnapshot!;
      expect(snapshot.duration, const Duration(minutes: 12));
      expect(snapshot.exercises.single.sessionExerciseId, 7);
      expect(snapshot.exercises.single.name, 'Thrusters');
      expect(snapshot.exercises.single.objective.repsNumber, 10);
      expect(snapshot.exercises.single.objective.weight, 40.0);
      expect(log.plannedSessionSnapshot, same(snapshot));
    });

    test(
      'an EMOM snapshot is sent with its round number and reads it back',
      () {
        final EmomSessionLog log = EmomSessionLog.forCreation(
          sessionId: 2,
          name: 'EMOM 10',
          startedAt: DateTime.utc(2026, 12, 20, 10),
          endedAt: DateTime.utc(2026, 12, 20, 10, 10),
          localDay: DateTime(2026, 12, 20),
          rounds: <RoundLog<EmomExerciseLog>>[],
          plannedSessionSnapshot:
              const PlannedSessionSnapshot<EmomExerciseParameters>(
                roundNumber: 10,
                exercises: <PlannedExerciseSnapshot<EmomExerciseParameters>>[
                  PlannedExerciseSnapshot<EmomExerciseParameters>(
                    sessionExerciseId: 41,
                    orderInSession: 0,
                    name: 'Burpees',
                    objective: EmomExerciseParameters(
                      duration: Duration(seconds: 40),
                      repsNumber: 12,
                      weight: 0,
                    ),
                  ),
                ],
              ),
        );

        final Object? sent = _sentSnapshot(log);
        expect(sent, <String, dynamic>{
          'version': 1,
          'duration': null,
          'round_number': 10,
          'exercises': <Object>[
            <String, dynamic>{
              'session_exercise_id': 41,
              'order_in_session': 0,
              'name': 'Burpees',
              'objective': <String, dynamic>{
                'duration': 40000000,
                'reps_number': 12,
                'weight': 0.0,
              },
            },
          ],
        });

        final PlannedSessionSnapshot<EmomExerciseParameters> read =
            (SessionLog.fromJson(
              _logJson(type: 'EMOM', name: 'EMOM 10', snapshot: sent),
            ) as EmomSessionLog).plannedSessionSnapshot!;
        expect(read.roundNumber, 10);
        expect(read.duration, isNull);
        final PlannedExerciseSnapshot<EmomExerciseParameters> exercise =
            read.exercises.single;
        expect(exercise.sessionExerciseId, 41);
        expect(exercise.name, 'Burpees');
        expect(exercise.objective.duration, const Duration(seconds: 40));
        expect(exercise.objective.repsNumber, 12);
        expect(exercise.objective.weight, 0.0);
      },
    );

    test('a HIIT snapshot is sent with its round number and reads it back', () {
      final HiitSessionLog log = HiitSessionLog.forCreation(
        sessionId: 2,
        name: 'Tabata',
        startedAt: DateTime.utc(2026, 12, 20, 10),
        endedAt: DateTime.utc(2026, 12, 20, 10, 4),
        localDay: DateTime(2026, 12, 20),
        rounds: <RoundLog<HiitExerciseLog>>[],
        plannedSessionSnapshot:
            const PlannedSessionSnapshot<HiitExerciseParameters>(
              roundNumber: 8,
              exercises: <PlannedExerciseSnapshot<HiitExerciseParameters>>[
                PlannedExerciseSnapshot<HiitExerciseParameters>(
                  sessionExerciseId: 51,
                  orderInSession: 0,
                  name: 'Kettlebell swings',
                  objective: HiitExerciseParameters(
                    effortDuration: Duration(seconds: 20),
                    restDuration: Duration(seconds: 10),
                    weight: 16,
                  ),
                ),
              ],
            ),
      );

      final Object? sent = _sentSnapshot(log);
      expect(sent, <String, dynamic>{
        'version': 1,
        'duration': null,
        'round_number': 8,
        'exercises': <Object>[
          <String, dynamic>{
            'session_exercise_id': 51,
            'order_in_session': 0,
            'name': 'Kettlebell swings',
            'objective': <String, dynamic>{
              'effort_duration': 20000000,
              'rest_duration': 10000000,
              'weight': 16.0,
            },
          },
        ],
      });

      final PlannedSessionSnapshot<HiitExerciseParameters> read =
          (SessionLog.fromJson(
            _logJson(type: 'HIIT', name: 'Tabata', snapshot: sent),
          ) as HiitSessionLog).plannedSessionSnapshot!;
      expect(read.roundNumber, 8);
      expect(read.duration, isNull);
      final PlannedExerciseSnapshot<HiitExerciseParameters> exercise =
          read.exercises.single;
      expect(exercise.sessionExerciseId, 51);
      expect(exercise.name, 'Kettlebell swings');
      expect(exercise.objective.effortDuration, const Duration(seconds: 20));
      expect(exercise.objective.restDuration, const Duration(seconds: 10));
      expect(exercise.objective.weight, 16.0);
    });

    test(
      'a snapshot of an unknown version is ignored and the log reads normally',
      () {
        final SessionLog log = SessionLog.fromJson(
          _amrapLogJson(
            snapshot: <String, dynamic>{
              'version': 2,
              'blocks': <Object>['not', 'understood'],
            },
          ),
        );

        expect(log.plannedSessionSnapshot, isNull);
        expect(log.name, 'Murph');
      },
    );

    for (final (String what, Map<String, dynamic> snapshot)
        in <(String, Map<String, dynamic>)>[
          (
            'exercises that are not a list',
            <String, dynamic>{'version': 1, 'exercises': 'Thrusters'},
          ),
          (
            'an exercise without its objective',
            <String, dynamic>{
              'version': 1,
              'duration': 720000000,
              'exercises': <Object>[
                <String, dynamic>{
                  'session_exercise_id': 7,
                  'order_in_session': 0,
                  'name': 'Thrusters',
                },
              ],
            },
          ),
          (
            'a duration that is not a number',
            <String, dynamic>{
              'version': 1,
              'duration': 'twelve minutes',
              'exercises': <Object>[],
            },
          ),
        ]) {
      test(
        'a version 1 snapshot with $what is ignored and the log reads normally',
        () {
          final SessionLog log = SessionLog.fromJson(
            _amrapLogJson(snapshot: snapshot),
          );

          expect(log.plannedSessionSnapshot, isNull);
          expect(log.name, 'Murph');
        },
      );
    }

    test('a log without a snapshot reads with none', () {
      final SessionLog log = SessionLog.fromJson(
        _amrapLogJson()..remove('planned_session_snapshot'),
      );

      expect(log.plannedSessionSnapshot, isNull);
    });
  });
}
