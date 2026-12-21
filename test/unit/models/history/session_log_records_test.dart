import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/models/history/session_log_records.dart';

void main() {
  Map<String, dynamic> record(String kind) => <String, dynamic>{
    'kind': kind,
    'value': 82.5,
    'previous': 80,
    'weight': 82.5,
    'reps': 3,
    'is_main': true,
    'position': <String, dynamic>{
      'round_number': 1,
      'order_in_round_log': 0,
      'set_number': 2,
    },
  };

  test('a max weight record is read with its values and its set', () {
    final SessionLogRecords records = SessionLogRecords.fromJson(
      <String, dynamic>{
        'exercises': <dynamic>[
          <String, dynamic>{
            'exercise_id': 7,
            'exercise_name': 'Bench press',
            'records': <dynamic>[record('max_weight')],
          },
        ],
      },
    );

    final ExerciseRecord maxWeight = records.exercises.single.records.single;
    expect(maxWeight.kind, ExerciseRecordKind.maxWeight);
    expect(maxWeight.value, 82.5);
    expect(maxWeight.previous, 80);
    expect(maxWeight.position.setNumber, 2);
  });

  test('a repetitions record is read with its weight and whether it is the main record', () {
    final ExerciseRecord reps = ExerciseRecord.fromJson(<String, dynamic>{
      ...record('max_reps_at_weight'),
      'value': 10,
      'previous': 8,
      'weight': 60,
      'reps': 10,
      'is_main': false,
    });

    expect(reps.kind, ExerciseRecordKind.maxRepsAtWeight);
    expect(reps.value, 10);
    expect(reps.previous, 8);
    expect(reps.weight, 60);
    expect(reps.reps, 10);
    expect(reps.isMain, isFalse);
  });

  test('a record equalled is read without a previous value', () {
    final ExerciseRecord equalled = ExerciseRecord.fromJson(<String, dynamic>{
      ...record('equalled'),
      'value': 20,
      'previous': null,
      'weight': 20,
      'reps': null,
      'is_main': false,
    });

    expect(equalled.kind, ExerciseRecordKind.equalled);
    expect(equalled.previous, isNull);
    expect(equalled.reps, isNull);
  });

  test('a record of a kind the package does not know is left out', () {
    final ExerciseRecords exercise = ExerciseRecords.fromJson(<String, dynamic>{
      'exercise_id': 7,
      'exercise_name': 'Bench press',
      'records': <dynamic>[record('a_later_rule'), record('max_weight')],
    });

    expect(
      exercise.records.map((ExerciseRecord r) => r.kind),
      <ExerciseRecordKind>[ExerciseRecordKind.maxWeight],
    );
  });

  Map<String, dynamic> sinceLastTime(String verdict) => <String, dynamic>{
    'verdict': verdict,
    'previous': <String, dynamic>{'weight': 80, 'reps': 8},
    'current': <String, dynamic>{'weight': 82.5, 'reps': null},
    'position': <String, dynamic>{
      'round_number': 2,
      'order_in_round_log': 0,
      'set_number': null,
    },
  };

  test('the comparison since the last time is read with both performances and its element', () {
    final ExerciseRecords exercise = ExerciseRecords.fromJson(<String, dynamic>{
      'exercise_id': 7,
      'exercise_name': 'Bench press',
      'records': <dynamic>[],
      'since_last_time': sinceLastTime('heavier_fewer_reps'),
    });

    final SinceLastTime since = exercise.sinceLastTime!;
    expect(since.verdict, SinceLastTimeVerdict.heavierWithFewerReps);
    expect(since.previous.weight, 80);
    expect(since.previous.reps, 8);
    expect(since.current.weight, 82.5);
    expect(since.current.reps, isNull);
    expect(since.position.roundNumber, 2);
  });

  test(
    'no last time, or a verdict the package does not know, reads as none',
    () {
      ExerciseRecords read(Map<String, dynamic>? since) =>
          ExerciseRecords.fromJson(<String, dynamic>{
            'exercise_id': 7,
            'exercise_name': 'Bench press',
            'records': <dynamic>[],
            'since_last_time': since,
          });

      expect(read(null).sinceLastTime, isNull);
      expect(read(sinceLastTime('a_later_verdict')).sinceLastTime, isNull);
    },
  );

  test('an AMRAP score is read with its record and its comparison since the most recent time', () {
    final SessionLogRecords records = SessionLogRecords.fromJson(
      <String, dynamic>{
        'exercises': <dynamic>[],
        'amrap_score': <String, dynamic>{
          'rounds': 5,
          'reps': 12,
          'record': <String, dynamic>{
            'kind': 'max_score',
            'previous': <String, dynamic>{'rounds': 5, 'reps': 3},
          },
          'since_last_time': <String, dynamic>{
            'verdict': 'progress',
            'previous': <String, dynamic>{'rounds': 4, 'reps': 10},
          },
        },
      },
    );

    final AmrapScore score = records.amrapScore!;
    expect(score.rounds, 5);
    expect(score.reps, 12);
    expect(score.record!.kind, AmrapScoreRecordKind.record);
    expect(score.record!.previous!.reps, 3);
    expect(score.sinceLastTime!.verdict, AmrapScoreVerdict.progress);
    expect(score.sinceLastTime!.previous.rounds, 4);
  });

  test('outside AMRAP, there is no score', () {
    final SessionLogRecords records = SessionLogRecords.fromJson(
      <String, dynamic>{'exercises': <dynamic>[], 'amrap_score': null},
    );

    expect(records.amrapScore, isNull);
  });

  test(
    'an AMRAP score record or verdict the package does not know reads as none',
    () {
      final AmrapScore score = AmrapScore.fromJson(<String, dynamic>{
        'rounds': 3,
        'reps': 0,
        'record': <String, dynamic>{'kind': 'a_later_kind', 'previous': null},
        'since_last_time': <String, dynamic>{
          'verdict': 'a_later_verdict',
          'previous': <String, dynamic>{'rounds': 2, 'reps': 0},
        },
      });

      expect(score.record, isNull);
      expect(score.sinceLastTime, isNull);
    },
  );
}
