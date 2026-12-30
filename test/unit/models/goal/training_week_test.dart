import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/trainer_backend.dart';

void main() {
  /// An answer of the server whose first day holds a session in [state], and
  /// whose week has [verdict] and [startsNextWeek].
  Map<String, dynamic> answer({
    String state = 'done',
    String verdict = 'in_progress',
    bool startsNextWeek = false,
    String? joker,
  }) => <String, dynamic>{
    'today': '2026-12-29',
    'goal': <String, dynamic>{
      'sessions': <Map<String, dynamic>>[
        <String, dynamic>{
          'weekday': 1,
          'session_id': 12,
          'session_name': 'Push',
          'program_id': 3,
          'program_name': 'PPL',
          'placed_on': '2026-12-24',
        },
      ],
    },
    'current_week': <String, dynamic>{
      'days': <Map<String, dynamic>>[
        <String, dynamic>{
          'day': '2026-12-28',
          'joker': joker,
          'sessions': <Map<String, dynamic>>[
            <String, dynamic>{
              'session_id': 12,
              'session_name': 'Push',
              'program_id': 3,
              'program_name': 'PPL',
              'state': state,
              'planned_day': '2026-12-28',
              'done_day': '2026-12-28',
              'session_log_id': 40,
              'is_hidden': false,
            },
          ],
        },
        <String, dynamic>{
          'day': '2026-12-29',
          'joker': null,
          'sessions': <Map<String, dynamic>>[],
        },
      ],
      'done_count': 1,
      'target_count': 1,
      'extra_count': 2,
      'verdict': verdict,
      'starts_next_week': startsNextWeek,
      'streak_length': 4,
    },
    'past_weeks': <Map<String, dynamic>>[
      <String, dynamic>{
        'days': <Map<String, dynamic>>[],
        'done_count': 0,
        'target_count': 2,
        'extra_count': 0,
        'verdict': 'missed',
        'starts_next_week': false,
        'streak_length': 0,
      },
    ],
    'streak': 4,
    'next_sessions': <Map<String, dynamic>>[
      <String, dynamic>{
        'day': '2027-01-04',
        'session_id': 12,
        'session_name': 'Push',
        'program_id': 3,
        'program_name': 'PPL',
      },
    ],
    'has_program': true,
  };

  test('the goal and the week are read, and written back as they were', () {
    final TrainingWeekOverview overview = TrainingWeekOverview.fromJson(
      answer(),
    );

    expect(overview.today, DateTime(2026, 12, 29));
    expect(overview.goal!.sessions.single.weekday, DateTime.monday);
    expect(overview.goal!.sessions.single.placedOn, DateTime(2026, 12, 24));
    final TrainingWeekSession session =
        overview.currentWeek.days.first.sessions.single;
    expect(session.state, TrainingWeekSessionState.done);
    expect(session.doneDay, DateTime(2026, 12, 28));
    expect(overview.currentWeek.extraCount, 2);
    expect(overview.currentWeek.verdict, TrainingWeekVerdict.inProgress);
    expect(overview.currentWeek.streakLength, 4);
    expect(overview.pastWeeks.single.verdict, TrainingWeekVerdict.missed);
    expect(overview.pastWeeks.single.streakLength, 0);
    expect(overview.streak, 4);
    final NextSession next = overview.nextSessions.single;
    expect(next.day, DateTime(2027, 1, 4));
    expect(next.sessionId, 12);
    expect(next.sessionName, 'Push');
    expect(next.programId, 3);
    expect(next.programName, 'PPL');
    expect(overview.toJson(), answer());
  });

  test('each reason of a Joker is read, one this package does not know as '
      'another reason', () {
    JokerReason? read(String? reason) =>
        TrainingWeekOverview.fromJson(answer(joker: reason))
            .currentWeek
            .days
            .first
            .joker;

    expect(read(null), isNull);
    expect(read('vacation'), JokerReason.vacation);
    expect(read('work'), JokerReason.work);
    expect(read('family'), JokerReason.family);
    expect(read('rest'), JokerReason.rest);
    expect(read('other'), JokerReason.other);
    expect(read('moving_house'), JokerReason.other);
  });

  test('a session hidden by the offer keeps its state and its days', () {
    final Map<String, dynamic> json = answer();
    final Map<String, dynamic> session =
        // ignore: avoid_dynamic_calls
        json['current_week']['days'][0]['sessions'][0] as Map<String, dynamic>;
    expect(TrainingWeekSession.fromJson(session).isHidden, isFalse);
    for (final String key in <String>[
      'session_id',
      'session_name',
      'program_id',
      'program_name',
      'session_log_id',
    ]) {
      session[key] = null;
    }
    session['is_hidden'] = true;

    final TrainingWeekSession hidden = TrainingWeekOverview.fromJson(json)
        .currentWeek
        .days
        .first
        .sessions
        .single;

    expect(hidden.isHidden, isTrue);
    expect(hidden.state, TrainingWeekSessionState.done);
    expect(hidden.doneDay, DateTime(2026, 12, 28));
  });

  test('a day without a session is a rest day', () {
    final List<TrainingWeekDay> days = TrainingWeekOverview.fromJson(answer())
        .currentWeek
        .days;

    expect(days.first.isRestDay, isFalse);
    expect(days.last.isRestDay, isTrue);
  });

  test('without a goal, the week still reads', () {
    final TrainingWeekOverview overview = TrainingWeekOverview.fromJson(
      answer(verdict: 'no_goal')
        ..['goal'] = null
        ..['streak'] = null
        ..['next_sessions'] = <Map<String, dynamic>>[],
    );

    expect(overview.goal, isNull);
    expect(overview.streak, isNull);
    expect(overview.nextSessions, isEmpty);
    expect(overview.currentWeek.verdict, TrainingWeekVerdict.noGoal);
  });

  test('the week tells when its whole goal starts the next one, as the server '
      'says it', () {
    TrainingWeek week({required bool startsNextWeek}) =>
        TrainingWeekOverview.fromJson(
          answer(
            state: 'starts_next_week',
            verdict: 'no_goal',
            startsNextWeek: startsNextWeek,
          ),
        ).currentWeek;

    expect(week(startsNextWeek: true).startsNextWeek, isTrue);
    expect(week(startsNextWeek: false).startsNextWeek, isFalse);
  });

  test('a state or a verdict this package does not know is left out, and the '
      'rest still reads', () {
    final TrainingWeek week = TrainingWeekOverview.fromJson(
      answer(state: 'frozen', verdict: 'golden'),
    ).currentWeek;

    expect(week.days.first.sessions, isEmpty);
    expect(week.verdict, isNull);
    expect(week.targetCount, 1);
  });

  test('a session to place is sent with its weekday and its ID alone', () {
    expect(
      const WeeklyGoalPlacement(
        weekday: DateTime.sunday,
        sessionId: 12,
      ).toJson(),
      <String, dynamic>{'weekday': 7, 'session_id': 12},
    );
  });
}
