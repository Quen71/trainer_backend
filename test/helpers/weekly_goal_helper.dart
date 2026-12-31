import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../fixtures/test_programs.dart';
import 'records_helper.dart';
import 'service_role_helper.dart';

/// Goals and weeks for the signed-in athlete, on any day of the year.
///
/// A test never depends on the day it runs: it chooses the first weekday it
/// sends, which places today wherever it needs in the week
/// ([firstWeekdayWithTodayAt]), and places sessions on days counted from
/// today ([placement]).
class WeeklyGoalHelper {
  /// Creates a [WeeklyGoalHelper] whose today is [today], usually
  /// [parisToday].
  const WeeklyGoalHelper(this.today);

  /// The date the server is on.
  final DateTime today;

  /// The date in Paris, as the server knows it: the one it takes when the
  /// phone's is too far away.
  static Future<DateTime> parisToday() async =>
      (await WeeklyGoalService.fetchTrainingWeek(
        today: DateTime(2000),
        firstWeekday: DateTime.monday,
      )).today;

  /// The day [offset] days after [today]; before it when negative.
  DateTime day(int offset) =>
      DateTime(today.year, today.month, today.day + offset);

  /// The first weekday to send so that [today] is the day [index] of its
  /// week, from 0 (first day) to 6 (last day).
  int firstWeekdayWithTodayAt(int index) => day(-index).weekday;

  /// [session] placed on the weekday of the day [offset] days after [today].
  WeeklyGoalPlacement placement(Session session, int offset) =>
      WeeklyGoalPlacement(weekday: day(offset).weekday, sessionId: session.id);

  /// Saves [sessions] as the goal, today being the day [todayAt] of the week.
  /// [phoneDay] is the date sent, [today] by default.
  Future<TrainingWeekOverview> save(
    List<WeeklyGoalPlacement> sessions, {
    int todayAt = 3,
    DateTime? phoneDay,
  }) => WeeklyGoalService.setWeeklyGoal(
    sessions: sessions,
    today: phoneDay ?? today,
    firstWeekday: firstWeekdayWithTodayAt(todayAt),
  );

  /// Reads the week, today being its day [todayAt]. [phoneDay] is the date
  /// sent, [today] by default.
  Future<TrainingWeekOverview> read({int todayAt = 3, DateTime? phoneDay}) =>
      WeeklyGoalService.fetchTrainingWeek(
        today: phoneDay ?? today,
        firstWeekday: firstWeekdayWithTodayAt(todayAt),
      );

  /// Puts a Joker with [reason] on the days [offsets] days after [today], or
  /// removes theirs without a reason, today being the day [todayAt] of the
  /// week. [phoneDay] is the date sent, [today] by default.
  Future<TrainingWeekOverview> setJokers(
    List<int> offsets,
    JokerReason? reason, {
    int todayAt = 3,
    DateTime? phoneDay,
  }) => WeeklyGoalService.setJokers(
    days: offsets.map(day).toList(),
    reason: reason,
    today: phoneDay ?? today,
    firstWeekday: firstWeekdayWithTodayAt(todayAt),
  );

  /// Reads the page [page] of the weeks older than those of [read], today
  /// being the day [todayAt] of its week. [phoneDay] is the date sent, [today]
  /// by default.
  Future<PastTrainingWeeks> readPastWeeks({
    required int page,
    int todayAt = 3,
    DateTime? phoneDay,
  }) => WeeklyGoalService.fetchPastWeeks(
    page: page,
    today: phoneDay ?? today,
    firstWeekday: firstWeekdayWithTodayAt(todayAt),
  );

  /// Saves [sessions] as the goal on the day [on] days after [today], which
  /// must be passed ([on] is negative). Without any, the goal was emptied.
  ///
  /// [placedOn] is the day they were placed on, [on] by default: a session
  /// placed on a day already passed starts the next week, unless it was done
  /// by then. They were placed at noon, so after what [record] records that
  /// day by default. Save the oldest goal first: the last one saved prevails.
  Future<void> saveInPast(
    List<WeeklyGoalPlacement> sessions, {
    required int on,
    int? placedOn,
  }) => ServiceRoleHelper.saveGoal(
    sessions,
    savedOn: day(on),
    placedAt: day(placedOn ?? on).add(const Duration(hours: 12)),
    today: today,
  );

  /// Puts a Joker on the day [offset] days after [today], which must be passed
  /// ([offset] is negative).
  Future<void> joker(int offset, {JokerReason reason = JokerReason.work}) =>
      ServiceRoleHelper.saveJoker(day(offset), reason: reason, today: today);

  /// Matches the refusal of a direct access to a table without the right to it.
  static final Matcher isPermissionDenied = isA<PostgrestException>().having(
    (PostgrestException e) => e.code,
    'code',
    '42501',
  );

  /// Creates a program of [count] Classic sessions named `Session 1`,
  /// `Session 2`…, of one exercise each, and returns it as stored.
  ///
  /// Cleanup is left to the caller.
  static Future<Program> storedProgram(int count) =>
      ProgramsService.createFullProgram(
        TestPrograms.createProgramWithMultipleSessions(
          name: 'Program for Weekly Goal',
          sessionCount: count,
        ),
      );

  /// The sessions of a [storedProgram].
  static Future<List<ClassicSession>> storedSessions(int count) async =>
      (await storedProgram(count)).sessions.cast<ClassicSession>();

  /// Records [session] on the day [offset] days after [today] and returns its
  /// note. With [performed] false, its only set is skipped.
  ///
  /// It starts at 6:00, or at [startedAt], and lasts one hour. [minute] orders
  /// the sessions of one day.
  Future<SessionLog> record(
    ClassicSession session,
    int offset, {
    bool performed = true,
    int minute = 0,
    DateTime? startedAt,
  }) async => (await RecordsHelper.recordClassic(
    session,
    // In UTC, as the app sends it: a local time would be read as UTC.
    on: (startedAt ?? day(offset).add(Duration(hours: 6, minutes: minute)))
        .toUtc(),
    localDay: day(offset),
    places: <List<SetLog>>[
      <SetLog>[RecordsHelper.set(50, 10, skipped: !performed)],
    ],
  )).sessionLog;
}

/// Reads a [TrainingWeek] by day in tests.
extension TrainingWeekReading on TrainingWeek {
  /// The sessions of [day].
  List<TrainingWeekSession> on(DateTime day) =>
      days.singleWhere((TrainingWeekDay d) => d.day == day).sessions;

  /// The three counts of the week.
  ({int done, int target, int extra}) get counts =>
      (done: doneCount, target: targetCount, extra: extraCount);

  /// The state of each session of [day].
  List<TrainingWeekSessionState> statesOn(DateTime day) =>
      on(day).map((TrainingWeekSession s) => s.state).toList();
}
