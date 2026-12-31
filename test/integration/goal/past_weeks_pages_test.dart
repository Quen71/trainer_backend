import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/weekly_goal_helper.dart';
import '../test_setup.dart';

/// The finished weeks older than the last four, read by pages.
///
/// Today is the fourth day of its week: the week N weeks ago goes from
/// 7 x N + 3 to 7 x N - 3 days ago, and the same weekday as today is 7 x N
/// days ago. The last four finished weeks come with the current one, so the
/// first page goes from 5 to 14 weeks ago, the second one from 15 to 24.
///
/// Uses [TestAccounts.premiumUser], and [TestAccounts.freeUser] for the limits
/// of the offer and as the other athlete.
void main() {
  late SupabaseClient supabase;
  late WeeklyGoalHelper helper;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    helper = WeeklyGoalHelper(await WeeklyGoalHelper.parisToday());
  });

  tearDown(() async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  /// Saves, on the first day of the week [weeks] weeks ago, a goal of one
  /// session placed on the weekday of today, and returns this session.
  Future<ClassicSession> savedGoalSince(int weeks) async {
    final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
        .single;
    await helper.saveInPast(<WeeklyGoalPlacement>[
      helper.placement(session, 0),
    ], on: -3 - 7 * weeks);
    return session;
  }

  /// Signs in as [TestAccounts.freeUser], whose data is erased at the end of
  /// the test, even a failed one.
  Future<void> signInAsFree() async {
    addTearDown(
      () => TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser),
    );
    await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
  }

  List<DateTime> firstDaysOf(List<TrainingWeek> weeks) =>
      weeks.map((TrainingWeek w) => w.days.first.day).toList();

  test('come ten per page, the most recent first, just after the last four, '
      'down to the week of the first goal', () async {
    await savedGoalSince(17);

    final TrainingWeekOverview overview = await helper.read();
    final PastTrainingWeeks first = await helper.readPastWeeks(page: 0);
    final PastTrainingWeeks second = await helper.readPastWeeks(page: 1);

    expect(first.weeks, hasLength(10));
    expect(second.weeks, hasLength(3));
    expect(
      firstDaysOf(<TrainingWeek>[
        ...overview.pastWeeks,
        ...first.weeks,
        ...second.weeks,
      ]),
      <DateTime>[
        for (int weeks = 1; weeks <= 17; weeks++) helper.day(-3 - 7 * weeks),
      ],
    );
    expect(first.isLastPage, isFalse);
    expect(second.isLastPage, isTrue);
  });

  test('end with a full page when no week is left before it: the next one is '
      'empty', () async {
    await savedGoalSince(14);

    final PastTrainingWeeks first = await helper.readPastWeeks(page: 0);
    final PastTrainingWeeks second = await helper.readPastWeeks(page: 1);

    expect(first.weeks, hasLength(10));
    expect(first.isLastPage, isTrue);
    expect(second.weeks, isEmpty);
    expect(second.isLastPage, isTrue);
  });

  test('are none when the first goal is not older than the last four '
      'weeks', () async {
    await savedGoalSince(4);

    final PastTrainingWeeks read = await helper.readPastWeeks(page: 0);

    expect(read.weeks, isEmpty);
    expect(read.isLastPage, isTrue);
  });

  test('are none before a first goal, whatever was done', () async {
    final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
        .single;
    await helper.record(session, -7 * 6);

    final PastTrainingWeeks read = await helper.readPastWeeks(page: 0);

    expect(read.weeks, isEmpty);
    expect(read.isLastPage, isTrue);
  });

  test('carry the whole length of their Semaines de suite, even over two '
      'pages', () async {
    final ClassicSession session = await savedGoalSince(17);
    // Met from 13 to 16 weeks ago, missed before and after.
    for (int weeks = 13; weeks <= 16; weeks++) {
      await helper.record(session, -7 * weeks);
    }

    final PastTrainingWeeks first = await helper.readPastWeeks(page: 0);
    final PastTrainingWeeks second = await helper.readPastWeeks(page: 1);

    expect(first.weeks.map((TrainingWeek w) => w.streakLength), <int>[
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      4,
      4,
    ]);
    expect(second.weeks.map((TrainingWeek w) => w.streakLength), <int>[
      4,
      4,
      0,
    ]);
  });

  test('without a goal, hold the sessions done in them', () async {
    final ClassicSession session = await savedGoalSince(7);
    await helper.saveInPast(<WeeklyGoalPlacement>[], on: -3 - 7 * 6);
    final SessionLog note = await helper.record(session, -7 * 6);

    final PastTrainingWeeks read = await helper.readPastWeeks(page: 0);

    expect(read.weeks, hasLength(3));
    final TrainingWeek week = read.weeks[1];
    expect(week.verdict, TrainingWeekVerdict.noGoal);
    expect(week.counts, (done: 0, target: 0, extra: 1));
    final TrainingWeekSession done = week.on(helper.day(-7 * 6)).single;
    expect(done.state, TrainingWeekSessionState.done);
    expect(done.sessionName, session.name);
    expect(done.sessionLogId, note.id);
  });

  test('beyond the history of the offer, keep the tick and the day of a '
      'session done, without its name nor its note', () async {
    await signInAsFree();
    final ClassicSession session = await savedGoalSince(6);
    await helper.record(session, -7 * 6 + 1);

    final TrainingWeek week = (await helper.readPastWeeks(page: 0)).weeks.last;

    expect(week.verdict, TrainingWeekVerdict.met);
    expect(week.streakLength, 1);
    final TrainingWeekSession done = week.on(helper.day(-7 * 6 + 1)).single;
    expect(done.state, TrainingWeekSessionState.done);
    expect(done.doneDay, helper.day(-7 * 6 + 1));
    expect(done.isHidden, isTrue);
    expect(done.sessionName, isNull);
    expect(done.programName, isNull);
    expect(done.sessionId, isNull);
    expect(done.sessionLogId, isNull);
  });

  test("are never another athlete's", () async {
    await savedGoalSince(6);
    await signInAsFree();

    final PastTrainingWeeks read = await helper.readPastWeeks(page: 0);

    expect(read.weeks, isEmpty);
    expect(read.isLastPage, isTrue);
  });

  test('are read on the date in Paris when that of the phone is too far '
      'away', () async {
    await savedGoalSince(5);

    final PastTrainingWeeks read = await helper.readPastWeeks(
      page: 0,
      phoneDay: DateTime(2000),
    );

    expect(firstDaysOf(read.weeks), <DateTime>[helper.day(-3 - 7 * 5)]);
  });

  test('are refused for a negative page', () async {
    await expectLater(
      helper.readPastWeeks(page: -1),
      throwsA(
        isA<TrainerBackendRpcException>().having(
          (TrainerBackendRpcException e) => e.code,
          'code',
          '22023',
        ),
      ),
    );
  });
}
