import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/models/history/exercise_log.dart';
import 'package:trainer_backend/models/history/round_log.dart';

ExerciseLog _exerciseFromJson(Object? json) =>
    ExerciseLog.fromJson(json! as Map<String, dynamic>);

void main() {
  group('isCompleted on round logs', () {
    test('an older round without is_completed reads as completed', () {
      final RoundLog<ExerciseLog> round = RoundLog<ExerciseLog>.fromJson(
        <String, dynamic>{'id': 1, 'round_number': 1, 'exercises': <Object>[]},
        _exerciseFromJson,
      );

      expect(round.isCompleted, isTrue);
    });

    test('a round created without isCompleted is completed', () {
      final RoundLog<AmrapExerciseLog> round =
          RoundLog<AmrapExerciseLog>.forCreation(
            roundNumber: 1,
            exercises: <AmrapExerciseLog>[],
          );

      expect(
        round.toJson((AmrapExerciseLog l) => l.toJson())['is_completed'],
        isTrue,
      );
    });

    test('an unfinished round writes is_completed false and reads it back', () {
      final RoundLog<AmrapExerciseLog> round =
          RoundLog<AmrapExerciseLog>.forCreation(
            roundNumber: 6,
            isCompleted: false,
            exercises: <AmrapExerciseLog>[],
          );

      final Map<String, dynamic> json = round.toJson(
        (AmrapExerciseLog l) => l.toJson(),
      );

      expect(json['is_completed'], isFalse);
      expect(
        RoundLog<ExerciseLog>.fromJson(json, _exerciseFromJson).isCompleted,
        isFalse,
      );
    });
  });
}
