import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/trainer_backend.dart';

void main() {
  /// An answer of the server whose first day holds a session in [state], and
  /// whose week has [verdict].
  Map<String, dynamic> answer({
    String state = 'done',
    String verdict = 'in_progress',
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
            },
          ],
        },
        <String, dynamic>{
          'day': '2026-12-29',
          'sessions': <Map<String, dynamic>>[],
        },
      ],
      'done_count': 1,
      'target_count': 1,
      'extra_count': 2,
      'verdict': verdict,
    },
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
    expect(overview.toJson(), answer());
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
      answer(verdict: 'no_goal')..['goal'] = null,
    );

    expect(overview.goal, isNull);
    expect(overview.currentWeek.verdict, TrainingWeekVerdict.noGoal);
  });

  test('the week tells when its whole goal starts the next one', () {
    TrainingWeek week({required String state, required String verdict}) =>
        TrainingWeekOverview.fromJson(answer(state: state, verdict: verdict))
            .currentWeek;

    expect(
      week(state: 'starts_next_week', verdict: 'no_goal').startsNextWeek,
      isTrue,
    );
    expect(
      week(state: 'starts_next_week', verdict: 'in_progress').startsNextWeek,
      isFalse,
    );
    expect(week(state: 'done', verdict: 'no_goal').startsNextWeek, isFalse);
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
