import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

void main() {
  group('CreateSessionLogResponse', () {
    test('can be built without records content, as the app rebuilds it', () {
      final CreateSessionLogResponse response = CreateSessionLogResponse(
        sessionLog: ClassicSessionLog.forCreation(
          sessionId: 2,
          name: 'Push',
          startedAt: DateTime.utc(2026, 12, 20, 10),
          endedAt: DateTime.utc(2026, 12, 20, 11),
          localDay: DateTime(2026, 12, 20),
          rounds: <RoundLog<ClassicExerciseLog>>[],
        ),
        updatedSessionPreview: const ClassicSession(
          id: 2,
          name: 'Push',
          orderInProgram: 0,
          style: SessionStyle.weights,
          exercises: <ClassicExercise>[],
        ),
      );

      expect(response.records, isNull);
      expect(response.toJson()['records'], isNull);
    });

    test('reads a response with no records content as null records', () {
      final CreateSessionLogResponse response =
          CreateSessionLogResponse.fromJson(<String, dynamic>{
            'session_log': <String, dynamic>{
              'id': 1,
              'session_id': 2,
              'name': 'Push',
              'program_name': 'Push Pull',
              'started_at': '2026-12-20T10:00:00.000Z',
              'ended_at': '2026-12-20T11:00:00.000Z',
              'local_day': '2026-12-20',
              'type': 'CLASSIC',
              'measures': null,
              'rounds': <Object>[],
            },
            'updated_session_preview': <String, dynamic>{
              'id': 2,
              'name': 'Push',
              'order_in_program': 0,
              'type': 'CLASSIC',
              'style': 'weights',
              'exercises': <Object>[],
            },
          });

      expect(response.records, isNull);
    });
  });
}
