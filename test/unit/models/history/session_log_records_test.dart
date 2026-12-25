import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/models/history/session_log_records.dart';

void main() {
  /// The histogram of an exercise never performed before, for the tests
  /// about the other parts of an exercise's content.
  const Map<String, dynamic> noHistogram = <String, dynamic>{
    'histogram': <String, dynamic>{
      'unit': 'weight',
      'current_record': null,
      'sessions': <dynamic>[],
    },
    'has_sheet': false,
  };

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
            ...noHistogram,
            ...noHistogram,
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
      ...noHistogram,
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
      ...noHistogram,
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
            ...noHistogram,
            ...noHistogram,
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
    expect(score.record!.kind, AmrapScoreRecordKind.maxScore);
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

  Map<String, dynamic> histogramSession(String? star) => <String, dynamic>{
    'session_log_id': 41,
    'started_at': '2026-12-20T09:30:00+00:00',
    'session_name': 'Push day',
    'is_same_session': false,
    'value': 12,
    'volume': 23,
    'star': star,
    'elements': <dynamic>[
      <String, dynamic>{
        'weight': 0,
        'reps': 12,
        'round_number': 1,
        'order_in_round_log': 0,
        'set_number': 1,
      },
      <String, dynamic>{
        'weight': 0,
        'reps': 11,
        'round_number': 1,
        'order_in_round_log': 0,
        'set_number': 2,
      },
    ],
  };

  test(
    'the histogram is read with its unit, its current record and its sessions',
    () {
      final ExerciseRecords exercise = ExerciseRecords.fromJson(
        <String, dynamic>{
          'exercise_id': 7,
          'exercise_name': 'Pull-ups',
          'records': <dynamic>[],
          'histogram': <String, dynamic>{
            'unit': 'reps',
            'current_record': <String, dynamic>{
              'value': 15,
              'weight': 0,
              'reps': 15,
            },
            'sessions': <dynamic>[histogramSession('full')],
          },
          'has_sheet': true,
        },
      );

      expect(exercise.hasSheet, isTrue);
      final LoadHistogram histogram = exercise.histogram;
      expect(histogram.unit, LoadHistogramUnit.reps);
      expect(histogram.currentRecord!.value, 15);
      final LoadHistogramSession session = histogram.sessions.single;
      expect(session.sessionLogId, 41);
      expect(session.startedAt, DateTime.utc(2026, 12, 20, 9, 30));
      expect(session.sessionName, 'Push day');
      expect(session.isSameSession, isFalse);
      expect(session.value, 12);
      expect(session.volume, 23);
      expect(session.star, LoadHistogramStar.full);
      expect(
        session.elements.map(
          (HistogramElement e) => (e.reps, e.orderInRoundLog, e.setNumber),
        ),
        <(int?, int, int?)>[(12, 0, 1), (11, 0, 2)],
      );
    },
  );

  test('no star, or a star the package does not know, reads as none', () {
    expect(LoadHistogramSession.fromJson(histogramSession(null)).star, isNull);
    expect(
      LoadHistogramSession.fromJson(histogramSession('a_later_star')).star,
      isNull,
    );
  });
  test('a verdict still true has nothing beating it since', () {
    expect(ExerciseRecord.fromJson(record('max_weight')).beatenSince, isNull);
  });

  test('a verdict « de l\'époque » is read with the current record, its date and the gap', () {
    final ExerciseRecord outdated = ExerciseRecord.fromJson(<String, dynamic>{
      ...record('max_weight'),
      'beaten_since': <String, dynamic>{
        'current': <String, dynamic>{'weight': 95, 'reps': 2},
        'session_log_id': 42,
        'started_at': '2026-12-01T08:00:00Z',
        'gap': <String, dynamic>{'weight': 12.5, 'reps': -1},
      },
    });

    final BeatenSince beaten = outdated.beatenSince!;
    expect(beaten.current.weight, 95);
    expect(beaten.current.reps, 2);
    expect(beaten.sessionLogId, 42);
    expect(beaten.startedAt, DateTime.utc(2026, 12, 1, 8));
    expect(beaten.gap.weight, 12.5);
    expect(beaten.gap.reps, -1);
  });

  test('an AMRAP score « de l\'époque » is read with the current score, its date and the gap', () {
    final AmrapScore score = AmrapScore.fromJson(<String, dynamic>{
      'rounds': 3,
      'reps': 0,
      'record': <String, dynamic>{
        'kind': 'max_score',
        'previous': <String, dynamic>{'rounds': 2, 'reps': 0},
        'beaten_since': <String, dynamic>{
          'current': <String, dynamic>{'rounds': 4, 'reps': 5},
          'session_log_id': 43,
          'started_at': '2026-12-02T08:00:00Z',
          'gap': <String, dynamic>{'rounds': 1, 'reps': 5},
        },
      },
      'since_last_time': null,
    });

    final AmrapScoreBeatenSince beaten = score.record!.beatenSince!;
    expect(beaten.current.rounds, 4);
    expect(beaten.current.reps, 5);
    expect(beaten.sessionLogId, 43);
    expect(beaten.gap.rounds, 1);
  });

  group('the day kept with a session', () {
    /// A session started on Sunday 13 at 23:50 in Paris with a 15-minute
    /// pause: its started_at falls on Monday 14 there, its day is Sunday 13.
    const String startedAt = '2026-12-13T23:05:00Z';
    final DateTime day = DateTime(2026, 12, 13);

    Map<String, dynamic> beatenSince(
      Map<String, dynamic> performance,
      Map<String, dynamic> localDay,
    ) => <String, dynamic>{
      'current': performance,
      'session_log_id': 42,
      'started_at': startedAt,
      ...localDay,
      'gap': performance,
    };

    /// Each date of a session in the records content, read then written, with
    /// [localDay] as the server gives it.
    Map<String, (DateTime?, Object?)> daysRead(Map<String, dynamic> localDay) {
      final LoadHistogramSession bar = LoadHistogramSession.fromJson(
        <String, dynamic>{
          ...histogramSession(null),
          'started_at': startedAt,
          ...localDay,
        },
      );
      final BeatenSince record = BeatenSince.fromJson(
        beatenSince(<String, dynamic>{'weight': 95, 'reps': 2}, localDay),
      );
      final AmrapScoreBeatenSince score = AmrapScoreBeatenSince.fromJson(
        beatenSince(<String, dynamic>{'rounds': 4, 'reps': 5}, localDay),
      );
      return <String, (DateTime?, Object?)>{
        'histogram': (bar.localDay, bar.toJson()['local_day']),
        'record': (record.localDay, record.toJson()['local_day']),
        'score': (score.localDay, score.toJson()['local_day']),
      };
    }

    test('is read as a date alone, apart from the day of started_at', () {
      expect(
        daysRead(<String, dynamic>{'local_day': '2026-12-13'}),
        <String, (DateTime?, Object?)>{
          'histogram': (day, '2026-12-13'),
          'record': (day, '2026-12-13'),
          'score': (day, '2026-12-13'),
        },
      );
    });

    test('left out by a server that does not give it yet, reads as none', () {
      expect(daysRead(<String, dynamic>{}), <String, (DateTime?, Object?)>{
        'histogram': (null, null),
        'record': (null, null),
        'score': (null, null),
      });
    });
  });
}
