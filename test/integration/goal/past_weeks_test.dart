import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/weekly_goal_helper.dart';
import '../test_setup.dart';

/// The finished weeks, the Jokers and the Semaines de suite as the server
/// judges them, one rule per test (ADR 0005 and 0007 in the app repository).
///
/// Today is the fourth day of its week, unless a test says otherwise: the
/// current week goes from 3 days ago to in 3 days, the last one from 10 to 4
/// days ago, the one before from 17 to 11 days ago. The same weekday as today,
/// N weeks ago, is 7 x N days ago.
///
/// Uses [TestAccounts.premiumUser], and [TestAccounts.freeUser] for the limits
/// of the offer and as the other athlete.
void main() {
  late SupabaseClient supabase;
  late WeeklyGoalHelper helper;

  const TrainingWeekSessionState done = TrainingWeekSessionState.done;
  const TrainingWeekSessionState doneAnotherDay =
      TrainingWeekSessionState.doneAnotherDay;
  const TrainingWeekSessionState notDone = TrainingWeekSessionState.notDone;
  const TrainingWeekSessionState excused = TrainingWeekSessionState.excused;
  const TrainingWeekSessionState startsNextWeek =
      TrainingWeekSessionState.startsNextWeek;

  const TrainingWeekVerdict met = TrainingWeekVerdict.met;
  const TrainingWeekVerdict missed = TrainingWeekVerdict.missed;
  const TrainingWeekVerdict noGoal = TrainingWeekVerdict.noGoal;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    helper = WeeklyGoalHelper(await WeeklyGoalHelper.parisToday());
  });

  tearDown(() async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  /// Signs in as [TestAccounts.freeUser], whose data is erased at the end of
  /// the test, even a failed one.
  Future<void> signInAsFree() async {
    addTearDown(
      () => TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser),
    );
    await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
  }

  Future<ClassicSession> storedSession() async =>
      (await WeeklyGoalHelper.storedSessions(1)).single;

  /// Saves, on the first day of the week [weeks] weeks ago, a goal of one
  /// session placed on the weekday of today, and returns this session.
  Future<ClassicSession> savedGoalSince(int weeks) async {
    final ClassicSession session = await storedSession();
    await helper.saveInPast(<WeeklyGoalPlacement>[
      helper.placement(session, 0),
    ], on: -3 - 7 * weeks);
    return session;
  }

  List<TrainingWeekVerdict?> verdictsOf(TrainingWeekOverview overview) =>
      overview.pastWeeks.map((TrainingWeek w) => w.verdict).toList();

  List<int> streakLengthsOf(TrainingWeekOverview overview) =>
      overview.pastWeeks.map((TrainingWeek w) => w.streakLength).toList();

  group('the last finished weeks', () {
    test('are four, the most recent first, just before the current '
        'one', () async {
      await savedGoalSince(6);

      final TrainingWeekOverview read = await helper.read();

      expect(
        read.pastWeeks.map((TrainingWeek w) => w.days.first.day),
        <DateTime>[
          for (final int offset in <int>[-10, -17, -24, -31])
            helper.day(offset),
        ],
      );
      expect(read.pastWeeks.first.days, hasLength(7));
      expect(read.currentWeek.days.first.day, helper.day(-3));
    });

    test('start with the week of the first goal', () async {
      await savedGoalSince(2);

      expect((await helper.read()).pastWeeks, hasLength(2));
    });

    test('are none before a first goal', () async {
      final ClassicSession session = await storedSession();
      await helper.record(session, -7);

      expect((await helper.read()).pastWeeks, isEmpty);
    });

    test('come with the goal just saved too', () async {
      final ClassicSession session = await savedGoalSince(1);
      await helper.record(session, -7);

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[helper.placement(session, 1)],
      );

      expect(verdictsOf(saved), <TrainingWeekVerdict>[met]);
      expect(saved.streak, 1);
    });
  });

  group('verdict of a finished week', () {
    test('met when every placed session is done, on its day or not', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ], on: -10);
      await helper.record(sessions[0], -7);
      await helper.record(sessions[1], -4);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.verdict, met);
      expect(week.counts, (done: 2, target: 2, extra: 0));
      expect(week.statesOn(helper.day(-7)), <TrainingWeekSessionState>[done]);
      expect(week.statesOn(helper.day(-6)), <TrainingWeekSessionState>[
        doneAnotherDay,
      ]);
      expect(week.statesOn(helper.day(-4)), <TrainingWeekSessionState>[done]);
    });

    test('missed when one is not done: it is no longer to catch up, even with '
        'an extra session', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ], on: -10);
      await helper.record(sessions[0], -7);
      await helper.record(sessions[0], -5);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.verdict, missed);
      expect(week.counts, (done: 1, target: 2, extra: 1));
      final TrainingWeekSession missedOne = week.on(helper.day(-6)).single;
      expect(missedOne.state, notDone);
      expect(missedOne.sessionId, sessions[1].id);
      expect(missedOne.plannedDay, helper.day(-6));
      expect(missedOne.doneDay, isNull);
    });

    test('only once its last day has passed on the phone', () async {
      final ClassicSession session = await storedSession();
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
      ], on: -6);

      final TrainingWeekOverview lastDay = await helper.read(todayAt: 6);
      final TrainingWeekOverview nextDay = await helper.read(
        todayAt: 6,
        phoneDay: helper.day(1),
      );

      expect(lastDay.currentWeek.verdict, TrainingWeekVerdict.inProgress);
      expect(lastDay.pastWeeks, isEmpty);
      expect(verdictsOf(nextDay), <TrainingWeekVerdict>[missed]);
    });

    test('no goal when the first goal only starts the next week: neither '
        'judged nor an interruption', () async {
      final ClassicSession session = await storedSession();
      // Saved on the last day of its week, for a day already passed.
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
      ], on: -11);
      await helper.record(session, -7);

      final TrainingWeekOverview read = await helper.read();

      expect(verdictsOf(read), <TrainingWeekVerdict>[met, noGoal]);
      expect(
        read.pastWeeks.last.statesOn(helper.day(-14)),
        <TrainingWeekSessionState>[startsNextWeek],
      );
      expect(read.pastWeeks.map((TrainingWeek w) => w.startsNextWeek), <bool>[
        false,
        true,
      ]);
      expect(read.streak, 1);
    });

    test('a session placed on a day already passed counts when it was done by '
        'then, even earlier the same day; done later that day, it is an extra '
        'session', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 0),
      ], on: -5);
      await helper.record(sessions[0], -5);
      await helper.record(
        sessions[1],
        -5,
        startedAt: helper.day(-5).add(const Duration(hours: 18)),
      );

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.statesOn(helper.day(-7)), <TrainingWeekSessionState>[
        doneAnotherDay,
        startsNextWeek,
      ]);
      expect(week.counts, (done: 1, target: 1, extra: 1));
      expect(week.verdict, met);
      expect(week.startsNextWeek, isFalse);
    });

    test('no goal once it was emptied, with the sessions done', () async {
      final ClassicSession session = await savedGoalSince(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[], on: -10);
      await helper.record(session, -7);

      final TrainingWeek week = (await helper.read()).pastWeeks.first;

      expect(week.verdict, noGoal);
      expect(week.counts, (done: 0, target: 0, extra: 1));
      expect(week.on(helper.day(-7)).single.sessionId, session.id);
    });

    test('follows the first weekday on the phone, which cuts the past weeks '
        'too', () async {
      final ClassicSession session = await storedSession();
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
      ], on: -10);
      await helper.record(session, -5);

      // From 10 to 4 days ago: placed 8 days ago, caught up 5 days ago.
      final TrainingWeekOverview fourthDay = await helper.read();
      // From 13 to 7 days ago, then from 6 days ago: done early this week.
      final TrainingWeekOverview lastDay = await helper.read(todayAt: 6);

      expect(verdictsOf(fourthDay), <TrainingWeekVerdict>[met]);
      expect(verdictsOf(lastDay), <TrainingWeekVerdict>[missed]);
      expect(lastDay.currentWeek.verdict, met);
    });
  });

  group('a finished week is judged on the last goal saved by its end', () {
    test('a change holds for its whole week and the next ones, never for those '
        'before', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      final List<WeeklyGoalPlacement> two = <WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 3),
      ];
      await helper.saveInPast(two.sublist(0, 1), on: -24);
      // On the last day of the week two weeks ago.
      await helper.saveInPast(two, on: -11);
      await helper.record(sessions[0], -21);
      await helper.record(sessions[0], -14);

      final TrainingWeekOverview read = await helper.read();

      expect(read.pastWeeks.map((TrainingWeek w) => w.targetCount), <int>[
        2,
        2,
        1,
      ]);
      expect(verdictsOf(read), <TrainingWeekVerdict>[missed, missed, met]);
    });

    test('today, a new goal leaves it as it was', () async {
      final ClassicSession session = await savedGoalSince(1);
      final ClassicSession other = await storedSession();
      await helper.record(session, -7);
      final TrainingWeekOverview before = await helper.read();

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          helper.placement(other, 0),
          helper.placement(other, 1),
        ],
      );

      expect(saved.pastWeeks.single.toJson(), before.pastWeeks.single.toJson());
    });
  });

  group('a Joker', () {
    test('excuses the sessions of its day: each one not done lowers the '
        'target', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(3);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
        helper.placement(sessions[2], 1),
      ], on: -10);
      await helper.record(sessions[0], -7);
      await helper.joker(-6);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.verdict, met);
      expect(week.counts, (done: 1, target: 1, extra: 0));
      expect(week.statesOn(helper.day(-6)), <TrainingWeekSessionState>[
        excused,
        excused,
      ]);
    });

    test('is on its day alone, with its reason', () async {
      await savedGoalSince(1);
      for (final (int index, JokerReason reason)
          in JokerReason.values.indexed) {
        await helper.joker(-10 + index, reason: reason);
      }

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.days.map((TrainingWeekDay d) => d.joker), <JokerReason?>[
        ...JokerReason.values,
        null,
        null,
      ]);
    });

    test('leaves a session done all the same counted, on its day or '
        'not', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 0),
      ], on: -10);
      await helper.joker(-7);
      await helper.record(sessions[0], -7);
      await helper.record(sessions[1], -5);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.counts, (done: 2, target: 2, extra: 0));
      expect(week.statesOn(helper.day(-7)), <TrainingWeekSessionState>[
        done,
        doneAnotherDay,
      ]);
    });

    test('on every placed session, none done: the week is excused, even with '
        'an extra session', () async {
      final ClassicSession session = await savedGoalSince(1);
      final ClassicSession extra = await storedSession();
      await helper.joker(-7);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;
      expect(week.verdict, TrainingWeekVerdict.excused);
      expect(week.counts, (done: 0, target: 0, extra: 0));
      expect(week.on(helper.day(-7)).single.sessionId, session.id);

      await helper.record(extra, -5);

      final TrainingWeek withExtra = (await helper.read()).pastWeeks.single;
      expect(withExtra.verdict, TrainingWeekVerdict.excused);
      expect(withExtra.counts, (done: 0, target: 0, extra: 1));
    });

    test('on every placed session, one done: the week is met', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ], on: -10);
      await helper.joker(-7);
      await helper.joker(-6);
      await helper.record(sessions[0], -5);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.verdict, met);
      expect(week.counts, (done: 1, target: 1, extra: 0));
    });

    test('does not excuse the sessions of the other days: one not done, the '
        'week is missed', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ], on: -10);
      await helper.joker(-7);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.verdict, missed);
      expect(week.counts, (done: 0, target: 1, extra: 0));
    });

    test('stays on its day when the session moves to another one, and no '
        'longer excuses it', () async {
      final ClassicSession session = await savedGoalSince(1);
      await helper.joker(-7);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, 3),
      ], on: -5);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.verdict, missed);
      expect(week.statesOn(helper.day(-4)), <TrainingWeekSessionState>[
        notDone,
      ]);
      expect(week.on(helper.day(-7)), isEmpty);
      expect(
        week.days.singleWhere((TrainingWeekDay d) => d.joker != null).day,
        helper.day(-7),
      );
    });

    test('in the current week, its session is excused, not to catch '
        'up', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], -1),
        helper.placement(sessions[1], 1),
      ], on: -3);
      await helper.joker(-1);

      final TrainingWeek week = (await helper.read()).currentWeek;

      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        excused,
      ]);
      expect(week.counts, (done: 0, target: 1, extra: 0));
      expect(week.verdict, TrainingWeekVerdict.inProgress);
    });

    test('excuses the current week before it ends', () async {
      final ClassicSession session = await storedSession();
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
      ], on: -3);
      await helper.joker(-1);

      expect(
        (await helper.read()).currentWeek.verdict,
        TrainingWeekVerdict.excused,
      );
    });

    test('on a session placed several times: done on another day, it ticks '
        'first the one missed without a Joker', () async {
      final ClassicSession session = await storedSession();
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, -2),
        helper.placement(session, 0),
      ], on: -10);
      await helper.joker(-9);
      await helper.record(session, -5);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.on(helper.day(-5)).single.plannedDay, helper.day(-7));
      expect(week.statesOn(helper.day(-9)), <TrainingWeekSessionState>[
        excused,
      ]);
      expect(week.verdict, met);
    });

    test('leaves a session that starts the next week as it is', () async {
      final ClassicSession session = await storedSession();
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
      ], on: -4);
      await helper.joker(-7);

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.statesOn(helper.day(-7)), <TrainingWeekSessionState>[
        startsNextWeek,
      ]);
      expect(week.verdict, noGoal);
    });

    test("never comes from another athlete's", () async {
      await savedGoalSince(1);
      await signInAsFree();
      await helper.joker(-7);

      await TestSetup.signIn(supabase, TestAccounts.premiumUser);
      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      expect(week.verdict, missed);
      expect(
        week.days.map((TrainingWeekDay d) => d.joker),
        everyElement(isNull),
      );
    });
  });

  test('a Joker cannot be deleted directly, even by its athlete', () async {
    await helper.joker(-7);

    await expectLater(
      supabase
          .from('jokers')
          .delete()
          .eq('user_id', supabase.auth.currentUser!.id),
      throwsA(WeeklyGoalHelper.isPermissionDenied),
    );

    expect(await supabase.from('jokers').select('day'), hasLength(1));
  });

  group('Semaines de suite', () {
    test('are the weeks met in a row, over the whole history', () async {
      final ClassicSession session = await savedGoalSince(6);
      for (int weeks = 1; weeks <= 6; weeks++) {
        await helper.record(session, -7 * weeks);
      }

      final TrainingWeekOverview read = await helper.read();

      expect(read.streak, 6);
      expect(streakLengthsOf(read), <int>[6, 6, 6, 6]);
    });

    test('take the current week as soon as it is met, which never interrupts '
        'them before', () async {
      final ClassicSession session = await savedGoalSince(1);
      await helper.record(session, -7);
      final TrainingWeekOverview before = await helper.read();
      expect(before.currentWeek.verdict, TrainingWeekVerdict.inProgress);
      expect(before.streak, 1);
      expect(before.currentWeek.streakLength, 1);

      await helper.record(session, 0);

      final TrainingWeekOverview after = await helper.read();
      expect(after.streak, 2);
      expect(streakLengthsOf(after), <int>[2]);
    });

    test('are interrupted by a missed week: each week carries the length of '
        'its own run', () async {
      final ClassicSession session = await savedGoalSince(4);
      for (final int offset in <int>[-28, -21, -7]) {
        await helper.record(session, offset);
      }

      final TrainingWeekOverview read = await helper.read();

      expect(verdictsOf(read), <TrainingWeekVerdict>[met, missed, met, met]);
      expect(streakLengthsOf(read), <int>[1, 0, 2, 2]);
      expect(read.streak, 1);
    });

    test('are 0 after a missed week', () async {
      final ClassicSession session = await savedGoalSince(2);
      await helper.record(session, -14);

      expect((await helper.read()).streak, 0);
    });

    test('are neither interrupted nor lengthened by an excused week', () async {
      final ClassicSession session = await savedGoalSince(3);
      await helper.record(session, -21);
      await helper.joker(-14);
      await helper.record(session, -7);

      final TrainingWeekOverview read = await helper.read();

      expect(verdictsOf(read), <TrainingWeekVerdict>[
        met,
        TrainingWeekVerdict.excused,
        met,
      ]);
      expect(streakLengthsOf(read), <int>[2, 2, 2]);
      expect(read.streak, 2);
    });

    test('are neither interrupted nor lengthened by weeks without a '
        'goal', () async {
      final ClassicSession session = await savedGoalSince(4);
      await helper.record(session, -28);
      await helper.saveInPast(<WeeklyGoalPlacement>[], on: -24);
      await helper.record(session, -21);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
      ], on: -10);
      await helper.record(session, -7);

      final TrainingWeekOverview read = await helper.read();

      expect(verdictsOf(read), <TrainingWeekVerdict>[met, noGoal, noGoal, met]);
      expect(streakLengthsOf(read), <int>[2, 2, 2, 2]);
      expect(read.streak, 2);
    });

    test('are none without a goal', () async {
      expect((await helper.read()).streak, isNull);

      final ClassicSession session = await savedGoalSince(2);
      await helper.record(session, -14);
      await helper.saveInPast(<WeeklyGoalPlacement>[], on: -10);

      final TrainingWeekOverview emptied = await helper.read();
      expect(emptied.goal, isNull);
      expect(emptied.streak, isNull);
      expect(streakLengthsOf(emptied), <int>[1, 1]);
    });
  });

  group('a session done beyond the history of the offer', () {
    /// A goal of two sessions since last week, both done: the first 8 days
    /// ago, for the day after, and the second 7 days ago.
    Future<List<ClassicSession>> doneAroundTheLimit() async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 0),
      ], on: -10);
      await helper.record(sessions[0], -8);
      await helper.record(sessions[1], -7);
      return sessions;
    }

    test('keeps its tick and its days, without its name nor its note; done 7 '
        'days ago, it still shows', () async {
      await signInAsFree();
      final List<ClassicSession> sessions = await doneAroundTheLimit();

      final TrainingWeek week = (await helper.read()).pastWeeks.single;

      final TrainingWeekSession hidden = week.on(helper.day(-8)).single;
      final [TrainingWeekSession planned, TrainingWeekSession shown] = week.on(
        helper.day(-7),
      );
      expect(hidden.state, done);
      expect(planned.state, doneAnotherDay);
      for (final TrainingWeekSession s in <TrainingWeekSession>[
        hidden,
        planned,
      ]) {
        expect(s.isHidden, isTrue);
        expect(s.plannedDay, helper.day(-7));
        expect(s.doneDay, helper.day(-8));
        expect(s.sessionId, isNull);
        expect(s.programId, isNull);
        expect(s.programName, isNull);
        expect(s.sessionLogId, isNull);
      }
      expect(shown.isHidden, isFalse);
      expect(shown.sessionName, sessions[1].name);
      expect(shown.sessionLogId, isNotNull);
    });

    test('still counts in its week and in the Semaines de suite', () async {
      await signInAsFree();
      final ClassicSession session = await savedGoalSince(5);
      for (int weeks = 1; weeks <= 5; weeks++) {
        await helper.record(session, -7 * weeks);
      }

      final TrainingWeekOverview read = await helper.read();

      expect(read.streak, 5);
      expect(read.pastWeeks.last.counts, (done: 1, target: 1, extra: 0));
      expect(read.pastWeeks.last.on(helper.day(-28)).single.isHidden, isTrue);
    });

    test('is hidden, one not done is not: it keeps its name', () async {
      await signInAsFree();
      final ClassicSession session = await savedGoalSince(3);

      final TrainingWeekSession placed = (await helper.read()).pastWeeks.last
          .on(helper.day(-21))
          .single;

      expect(placed.state, notDone);
      expect(placed.isHidden, isFalse);
      expect(placed.sessionName, session.name);
      expect(placed.sessionId, session.id);
    });

    test('does not exist in an offer without a limit', () async {
      final ClassicSession session = await savedGoalSince(4);
      final SessionLog note = await helper.record(session, -28);

      final TrainingWeekSession shown = (await helper.read()).pastWeeks.last
          .on(helper.day(-28))
          .single;

      expect(shown.isHidden, isFalse);
      expect(shown.sessionName, session.name);
      expect(shown.sessionLogId, note.id);
    });
  });
}
