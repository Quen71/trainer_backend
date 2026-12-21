import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/models/history/session_log_records.dart';

void main() {
  Map<String, dynamic> record(String kind) => <String, dynamic>{
    'kind': kind,
    'value': 82.5,
    'previous': 80,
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
}
