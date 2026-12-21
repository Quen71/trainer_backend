import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/models/history/exercise_log.dart';

Map<String, dynamic> _base(String type) => <String, dynamic>{
  'type': type,
  'id': 1,
  'session_exercise_id': 2,
  'exercise_name': 'Squat',
  'order_in_round_log': 0,
};

void main() {
  group('isSkipped on round-based exercise logs', () {
    test('an older log without is_skipped reads as performed', () {
      final List<ExerciseLog> logs = <ExerciseLog>[
        ExerciseLog.fromJson(<String, dynamic>{
          ..._base('HIIT'),
          'effort_duration': 30000,
          'rest_duration': 15000,
          'weight': 10.0,
        }),
        ExerciseLog.fromJson(<String, dynamic>{
          ..._base('EMOM'),
          'duration': 60000,
          'reps_number': 10,
          'weight': 10.0,
        }),
        ExerciseLog.fromJson(<String, dynamic>{
          ..._base('AMRAP'),
          'reps_number': 10,
          'weight': 10.0,
        }),
      ];

      expect(
        logs[0],
        isA<HiitExerciseLog>().having(
          (HiitExerciseLog l) => l.isSkipped,
          'isSkipped',
          isFalse,
        ),
      );
      expect(
        logs[1],
        isA<EmomExerciseLog>().having(
          (EmomExerciseLog l) => l.isSkipped,
          'isSkipped',
          isFalse,
        ),
      );
      expect(
        logs[2],
        isA<AmrapExerciseLog>().having(
          (AmrapExerciseLog l) => l.isSkipped,
          'isSkipped',
          isFalse,
        ),
      );
    });

    test('a skipped log writes is_skipped and reads it back', () {
      const HiitExerciseLog hiit = HiitExerciseLog(
        id: 0,
        sessionExerciseId: 2,
        exerciseName: '',
        orderInRoundLog: 0,
        effortDuration: Duration.zero,
        restDuration: Duration(seconds: 15),
        weight: 0,
        isSkipped: true,
      );
      const EmomExerciseLog emom = EmomExerciseLog(
        id: 0,
        sessionExerciseId: 2,
        exerciseName: '',
        orderInRoundLog: 0,
        duration: Duration(seconds: 60),
        repsNumber: 0,
        weight: 0,
        isSkipped: true,
      );
      const AmrapExerciseLog amrap = AmrapExerciseLog(
        id: 0,
        sessionExerciseId: 2,
        exerciseName: '',
        orderInRoundLog: 0,
        repsNumber: 0,
        weight: 0,
        isSkipped: true,
      );

      expect(hiit.toJson()['is_skipped'], isTrue);
      expect(
        HiitExerciseLog.fromJson(<String, dynamic>{
          ...hiit.toJson(),
          'type': 'HIIT',
        }).isSkipped,
        isTrue,
      );
      expect(
        EmomExerciseLog.fromJson(<String, dynamic>{
          ...emom.toJson(),
          'type': 'EMOM',
        }).isSkipped,
        isTrue,
      );
      expect(
        AmrapExerciseLog.fromJson(<String, dynamic>{
          ...amrap.toJson(),
          'type': 'AMRAP',
        }).isSkipped,
        isTrue,
      );
    });
  });

  group('isSkipped on sets', () {
    test('an older set without is_skipped reads as performed', () {
      final SetLog set = SetLog.fromJson(<String, dynamic>{
        'number': 1,
        'weight': 60.0,
        'reps': 0,
        'rest_duration': 90000,
      });

      expect(set.isSkipped, isFalse);
    });

    test(
      'a skipped set writes is_skipped with its target and reads them back',
      () {
        const SetLog skipped = SetLog(
          number: 2,
          weight: 60,
          reps: 8,
          restDuration: Duration(seconds: 90),
          isSkipped: true,
        );

        final Map<String, dynamic> json = skipped.toJson();
        final SetLog read = SetLog.fromJson(json);

        expect(json['is_skipped'], isTrue);
        expect(read.isSkipped, isTrue);
        expect(read.reps, 8);
        expect(read.weight, 60);
      },
    );

    test('a classic log keeps its skipped set through JSON', () {
      final ExerciseLog log = ExerciseLog.fromJson(<String, dynamic>{
        ..._base('CLASSIC'),
        'sets': <Map<String, dynamic>>[
          <String, dynamic>{
            'number': 1,
            'weight': 60.0,
            'reps': 8,
            'rest_duration': 90000,
          },
          <String, dynamic>{
            'number': 2,
            'weight': 60.0,
            'reps': 8,
            'rest_duration': 90000,
            'is_skipped': true,
          },
        ],
      });

      expect(
        (log as ClassicExerciseLog).sets.map((SetLog s) => s.isSkipped),
        <bool>[false, true],
      );
      expect(log.toJson()['sets'][1]['is_skipped'], isTrue);
    });
  });

  group('exercise ID and starting objective, read only', () {
    test('a classic log reads its exercise ID and, on each set, the starting objective and its verdict', () {
      final ClassicExerciseLog log = ExerciseLog.fromJson(<String, dynamic>{
        ..._base('CLASSIC'),
        'exercise_id': 12,
        'sets': <Map<String, dynamic>>[
          <String, dynamic>{
            'number': 1,
            'weight': 80,
            'reps': 6,
            'rest_duration': 90000,
            'starting_objective': <String, dynamic>{'reps': 8, 'weight': 80},
            'starting_objective_missed': true,
          },
          <String, dynamic>{
            'number': 2,
            'weight': 80,
            'reps': 8,
            'rest_duration': 90000,
          },
        ],
      }) as ClassicExerciseLog;

      expect(log.exerciseId, 12);
      expect(log.sets[0].startingObjective!.reps, 8);
      expect(log.sets[0].startingObjective!.weight, 80.0);
      expect(log.sets[0].startingObjectiveMissed, isTrue);
      expect(log.sets[1].startingObjective, isNull);
      expect(log.sets[1].startingObjectiveMissed, isNull);
    });

    test('a HIIT log reads a starting objective without reps', () {
      final HiitExerciseLog log = ExerciseLog.fromJson(<String, dynamic>{
        ..._base('HIIT'),
        'exercise_id': 12,
        'effort_duration': 30000,
        'rest_duration': 15000,
        'weight': 8,
        'starting_objective': <String, dynamic>{'reps': null, 'weight': 10},
        'starting_objective_missed': true,
      }) as HiitExerciseLog;

      expect(log.exerciseId, 12);
      expect(log.startingObjective!.reps, isNull);
      expect(log.startingObjective!.weight, 10.0);
      expect(log.startingObjectiveMissed, isTrue);
    });

    test('they are never written back', () {
      final Map<String, dynamic> json = <String, dynamic>{
        ..._base('AMRAP'),
        'exercise_id': 12,
        'reps_number': 10,
        'weight': 20,
        'starting_objective': <String, dynamic>{'reps': 12, 'weight': 20},
        'starting_objective_missed': true,
      };

      final Map<String, dynamic> written = ExerciseLog.fromJson(json).toJson();

      expect(written.containsKey('exercise_id'), isFalse);
      expect(written.containsKey('starting_objective'), isFalse);
      expect(written.containsKey('starting_objective_missed'), isFalse);
    });
  });
}
