import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/trainer_backend.dart';

void main() {
  /// One log per format, recorded on [localDay].
  List<SessionLog> logsOn(DateTime? localDay) {
    final DateTime startedAt = DateTime.utc(2026, 12, 20, 23, 5);
    final DateTime endedAt = DateTime.utc(2026, 12, 20, 23, 45);
    return <SessionLog>[
      ClassicSessionLog.forCreation(
        sessionId: 2,
        name: 'Push',
        startedAt: startedAt,
        endedAt: endedAt,
        localDay: localDay,
        rounds: <RoundLog<ClassicExerciseLog>>[],
      ),
      AmrapSessionLog.forCreation(
        sessionId: 2,
        name: 'Push',
        startedAt: startedAt,
        endedAt: endedAt,
        localDay: localDay,
        rounds: <RoundLog<AmrapExerciseLog>>[],
      ),
      EmomSessionLog.forCreation(
        sessionId: 2,
        name: 'Push',
        startedAt: startedAt,
        endedAt: endedAt,
        localDay: localDay,
        rounds: <RoundLog<EmomExerciseLog>>[],
      ),
      HiitSessionLog.forCreation(
        sessionId: 2,
        name: 'Push',
        startedAt: startedAt,
        endedAt: endedAt,
        localDay: localDay,
        rounds: <RoundLog<HiitExerciseLog>>[],
      ),
    ];
  }

  group('local day on session logs', () {
    test('is sent as a date alone, whatever the time it was given with', () {
      for (final SessionLog log in logsOn(DateTime(2026, 2, 1, 23, 50))) {
        expect(log.toJson()['local_day'], '2026-02-01', reason: '$log');
      }
    });

    test('is read back as the same date, at midnight', () {
      for (final SessionLog log in logsOn(DateTime(2026, 2, 1, 23, 50))) {
        final Map<String, dynamic> json = <String, dynamic>{
          ...log.toJson(),
          'type': switch (log) {
            ClassicSessionLog() => 'CLASSIC',
            AmrapSessionLog() => 'AMRAP',
            EmomSessionLog() => 'EMOM',
            HiitSessionLog() => 'HIIT',
          },
        };

        expect(SessionLog.fromJson(json).localDay, DateTime(2026, 2));
      }
    });

    test('left out, is sent as null for the server to fill', () {
      for (final SessionLog log in logsOn(null)) {
        expect(log.toJson()['local_day'], isNull, reason: '$log');
      }
    });
  });
}
