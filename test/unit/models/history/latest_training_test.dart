import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/trainer_backend.dart';

void main() {
  /// An answer of the server whose record is of [kind], with [values].
  Map<String, dynamic> answer(String kind, Map<String, dynamic> values) =>
      <String, dynamic>{
        'session': <String, dynamic>{
          'session_log_id': 12,
          'session_name': 'Legs',
          'local_day': '2026-12-24',
          'duration': 2850000000,
        },
        'is_session_hidden': false,
        'record': <String, dynamic>{
          'kind': kind,
          ...values,
          'session_log_id': 11,
          'session_name': 'Push',
          'local_day': '2026-12-22',
        },
      };

  test('the record of an exercise and the AMRAP score are read, and written '
      'back as they were', () {
    final Map<String, dynamic> exercise = answer(
      'max_weight',
      <String, dynamic>{
        'exercise_id': 3,
        'exercise_name': 'Développé couché',
        'value': 82.5,
        'weight': 82.5,
        'reps': 3,
      },
    );
    final Map<String, dynamic> amrap = answer('max_score', <String, dynamic>{
      'score': <String, dynamic>{'rounds': 5, 'reps': 12},
    });

    final LatestTraining training = LatestTraining.fromJson(exercise);
    expect(
      training.session!.duration,
      const Duration(minutes: 47, seconds: 30),
    );
    expect(training.session!.localDay, DateTime(2026, 12, 24));
    expect(training.record, isA<LatestExerciseRecord>());
    expect(training.toJson(), exercise);

    expect(LatestTraining.fromJson(amrap).record, isA<LatestAmrapRecord>());
    expect(LatestTraining.fromJson(amrap).toJson(), amrap);
  });

  test('a record of a kind this package does not know is left out, and the '
      'session still reads', () {
    final LatestTraining training = LatestTraining.fromJson(
      answer('max_volume', <String, dynamic>{'value': 4200}),
    );

    expect(training.record, isNull);
    expect(training.session!.sessionName, 'Legs');
  });
}
