import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/weekly_goal_helper.dart';
import '../test_setup.dart';

/// The current training week as the server judges it, one rule per test
/// (ADR 0005 and 0007 in the app repository).
///
/// Uses [TestAccounts.premiumUser], [TestAccounts.freeUser] as the other
/// athlete.
void main() {
  late SupabaseClient supabase;
  late WeeklyGoalHelper helper;

  const TrainingWeekSessionState done = TrainingWeekSessionState.done;
  const TrainingWeekSessionState doneAnotherDay =
      TrainingWeekSessionState.doneAnotherDay;
  const TrainingWeekSessionState toCatchUp = TrainingWeekSessionState.toCatchUp;
  const TrainingWeekSessionState upcoming = TrainingWeekSessionState.upcoming;
  const TrainingWeekSessionState startsNextWeek =
      TrainingWeekSessionState.startsNextWeek;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    helper = WeeklyGoalHelper(await WeeklyGoalHelper.parisToday());
  });

  tearDown(() async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  Future<ClassicSession> storedSession() async =>
      (await WeeklyGoalHelper.storedSessions(1)).single;

  group('days of the week', () {
    test('seven days from each of the seven first weekdays, today among '
        'them', () async {
      for (int first = DateTime.monday; first <= DateTime.sunday; first++) {
        final List<DateTime> days = <DateTime>[
          for (final TrainingWeekDay day
              in (await WeeklyGoalService.fetchTrainingWeek(
                today: helper.today,
                firstWeekday: first,
              )).currentWeek.days)
            day.day,
        ];

        expect(days.first.weekday, first);
        expect(days, contains(helper.today));
        expect(days, <DateTime>[
          for (int i = 0; i < 7; i++)
            DateTime(days.first.year, days.first.month, days.first.day + i),
        ]);
      }
    });

    test('a first weekday other than 1 to 7 is refused', () async {
      for (final int first in <int>[0, 8]) {
        await expectLater(
          WeeklyGoalService.fetchTrainingWeek(
            today: helper.today,
            firstWeekday: first,
          ),
          throwsA(isA<TrainerBackendRpcException>()),
        );
      }
    });

    test("the phone's date is today when it is one day away from the date in "
        'Paris', () async {
      for (final int offset in <int>[-1, 1]) {
        expect(
          (await helper.read(phoneDay: helper.day(offset))).today,
          helper.day(offset),
        );
      }
    });

    test("the phone's date is ignored when it is further: the date in Paris is "
        'used', () async {
      for (final int offset in <int>[-2, 2]) {
        expect(
          (await helper.read(phoneDay: helper.day(offset))).today,
          helper.today,
        );
      }
    });

    test('a goal saved with a date too far takes the date in Paris', () async {
      final ClassicSession session = await storedSession();

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[helper.placement(session, 0)],
        phoneDay: helper.day(400),
      );

      expect(saved.goal!.sessions.single.placedOn, helper.today);
    });
  });

  group('state of a placed session', () {
    test('today, upcoming, or to catch up once its day has passed; a day '
        'without a session is a rest day', () async {
      final ClassicSession session = await storedSession();
      final List<WeeklyGoalPlacement> goal = <WeeklyGoalPlacement>[
        helper.placement(session, -1),
        helper.placement(session, 0),
        helper.placement(session, 1),
      ];
      // Placed the day before, so that yesterday's was not already passed.
      await helper.save(goal, phoneDay: helper.day(-1));

      final TrainingWeek week = (await helper.save(goal)).currentWeek;

      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        toCatchUp,
      ]);
      expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
        TrainingWeekSessionState.today,
      ]);
      expect(week.statesOn(helper.day(1)), <TrainingWeekSessionState>[
        upcoming,
      ]);
      expect(week.days.where((TrainingWeekDay d) => d.isRestDay), hasLength(4));
      final TrainingWeekSession missed = week.on(helper.day(-1)).single;
      expect(missed.plannedDay, helper.day(-1));
      expect(missed.doneDay, isNull);
      expect(missed.sessionLogId, isNull);
      expect(week.doneCount, 0);
      expect(week.targetCount, 3);
      expect(week.verdict, TrainingWeekVerdict.inProgress);
    });

    test('done once this session is recorded on its day, with its '
        'note', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
        helper.placement(session, 1),
      ]);

      final SessionLog note = await helper.record(session, 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      final TrainingWeekSession placed = week.on(helper.today).single;
      expect(placed.state, done);
      expect(placed.sessionId, session.id);
      expect(placed.sessionLogId, note.id);
      expect(placed.plannedDay, helper.today);
      expect(placed.doneDay, helper.today);
      expect(week.doneCount, 1);
      expect(week.targetCount, 2);
    });

    test('not done by a session without any performed element', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, 0)]);

      await helper.record(session, 0, performed: false);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
        TrainingWeekSessionState.today,
      ]);
      expect(week.doneCount, 0);
    });

    test('not done by another session of the same day', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
      ]);

      await helper.record(sessions[1], 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      final TrainingWeekSession placed = week.on(helper.today).first;
      expect(placed.sessionId, sessions[0].id);
      expect(placed.state, TrainingWeekSessionState.today);
      expect(week.doneCount, 0);
    });

    test('placed twice on one day, the session done once ticks only one of '
        'them', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
        helper.placement(session, 0),
      ]);

      await helper.record(session, 0);

      TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
        done,
        TrainingWeekSessionState.today,
      ]);
      expect(week.doneCount, 1);

      await helper.record(session, 0, minute: 90);

      week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
        done,
        done,
      ]);
      expect(week.doneCount, 2);
    });
  });

  group('done on another day', () {
    test('early: shown on the day it was done, its planned day tells '
        'it', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, 2)]);

      final SessionLog note = await helper.record(session, 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      final TrainingWeekSession shown = week.on(helper.today).single;
      expect(shown.state, done);
      expect(shown.plannedDay, helper.day(2));
      expect(shown.doneDay, helper.today);
      expect(shown.sessionLogId, note.id);
      final TrainingWeekSession planned = week.on(helper.day(2)).single;
      expect(planned.state, doneAnotherDay);
      expect(planned.sessionId, session.id);
      expect(planned.plannedDay, helper.day(2));
      expect(planned.doneDay, helper.today);
      expect(planned.sessionLogId, note.id);
      expect(week.doneCount, 1);
      expect(week.targetCount, 1);
    });

    test('caught up: shown on the day it was done, its planned day is no '
        'longer to catch up', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
      ], phoneDay: helper.day(-1));

      await helper.record(session, 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.on(helper.today).single.state, done);
      expect(week.on(helper.today).single.plannedDay, helper.day(-1));
      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        doneAnotherDay,
      ]);
      expect(week.doneCount, 1);
    });

    test('only within its week: done the day before the week starts, it is '
        'still to do', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, 0)]);

      await helper.record(session, -1);

      final TrainingWeek week = (await helper.read(todayAt: 0)).currentWeek;
      expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
        TrainingWeekSessionState.today,
      ]);
      expect(week.doneCount, 0);
      expect(week.extraCount, 0);
    });

    test('comes after the sessions placed on the day it was done', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 2),
        helper.placement(sessions[1], 0),
      ]);

      await helper.record(sessions[0], 0);

      expect(
        (await helper.read()).currentWeek
            .on(helper.today)
            .map((TrainingWeekSession s) => s.sessionId),
        <int>[sessions[1].id, sessions[0].id],
      );
    });
  });

  group('a session placed several times, done once, ticks', () {
    test('that of the day rather than the one missed', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
        helper.placement(session, 0),
      ], phoneDay: helper.day(-1));

      await helper.record(session, 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        toCatchUp,
      ]);
      expect(week.on(helper.today).single.plannedDay, helper.today);
      expect(week.doneCount, 1);
    });

    test('the oldest missed rather than the latest', () async {
      final ClassicSession session = await storedSession();
      final DateTime tomorrow = helper.day(1);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
        helper.placement(session, -1),
      ], phoneDay: helper.day(-1));

      await helper.record(session, 1);

      final TrainingWeek week = (await helper.read(phoneDay: tomorrow))
          .currentWeek;
      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        doneAnotherDay,
      ]);
      expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
        toCatchUp,
      ]);
      expect(week.on(tomorrow).single.plannedDay, helper.day(-1));
    });

    test('the one missed rather than the next to come', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
        helper.placement(session, 1),
      ], phoneDay: helper.day(-1));

      await helper.record(session, 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        doneAnotherDay,
      ]);
      expect(week.statesOn(helper.day(1)), <TrainingWeekSessionState>[
        upcoming,
      ]);
    });

    test('the next to come rather than a later one', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 2),
        helper.placement(session, 1),
      ]);

      await helper.record(session, 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.day(1)), <TrainingWeekSessionState>[
        doneAnotherDay,
      ]);
      expect(week.statesOn(helper.day(2)), <TrainingWeekSessionState>[
        upcoming,
      ]);
    });
  });

  test('a session done early then again on its day ticks the next one to '
      'come: what the first ticked stays', () async {
    final ClassicSession session = await storedSession();
    await helper.save(<WeeklyGoalPlacement>[
      helper.placement(session, 0),
      helper.placement(session, 2),
    ], phoneDay: helper.day(-1));
    await helper.record(session, -1);

    await helper.record(session, 0);

    final TrainingWeek week = (await helper.read()).currentWeek;
    expect(week.on(helper.day(-1)).single.plannedDay, helper.today);
    expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
      doneAnotherDay,
      done,
    ]);
    expect(week.on(helper.today).last.plannedDay, helper.day(2));
    expect(week.doneCount, 2);
  });

  group('extra session', () {
    test('a session that is not placed counts apart, on the day it was '
        'done', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 1),
      ]);

      await helper.record(sessions[1], 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.on(helper.today).single.state, done);
      expect(week.on(helper.today).single.plannedDay, isNull);
      expect(week.extraCount, 1);
      expect(week.doneCount, 0);
      expect(week.targetCount, 1);
    });

    test('a placed session done once more than planned', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, 0)]);

      await helper.record(session, 0);
      await helper.record(session, 0, minute: 90);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.today), <TrainingWeekSessionState>[
        done,
        done,
      ]);
      expect(week.extraCount, 1);
      expect(week.doneCount, 1);
      expect(week.targetCount, 1);
    });

    test('a session without any performed element is none', () async {
      final ClassicSession session = await storedSession();

      await helper.record(session, 0, performed: false);

      expect((await helper.read()).currentWeek.extraCount, 0);
    });

    test('a session done, then removed from the goal, becomes one: 2 of 3 '
        'turns into 1 of 2 and 1 extra', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(3);
      final List<WeeklyGoalPlacement> goal = <WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 0),
        helper.placement(sessions[2], 1),
      ];
      await helper.save(goal);
      await helper.record(sessions[0], 0);
      await helper.record(sessions[1], 0, minute: 90);
      final TrainingWeek before = (await helper.read()).currentWeek;
      expect(
        (before.doneCount, before.targetCount, before.extraCount),
        (2, 3, 0),
      );

      final TrainingWeek week = (await helper.save(goal.sublist(1)))
          .currentWeek;

      expect((week.doneCount, week.targetCount, week.extraCount), (1, 2, 1));
      expect(week.on(helper.today).last.sessionId, sessions[0].id);
      expect(week.on(helper.today).last.plannedDay, isNull);
    });
  });

  group('week whose goal is met', () {
    test('with several sessions on one day, only once all are done', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(4);
      await helper.save(<WeeklyGoalPlacement>[
        for (final ClassicSession session in sessions)
          helper.placement(session, 0),
      ]);

      for (final (int i, ClassicSession session) in sessions.indexed) {
        await helper.record(session, 0, minute: i * 90);
        final TrainingWeek week = (await helper.read()).currentWeek;

        expect(week.counts, (done: i + 1, target: 4, extra: 0));
        expect(
          week.verdict,
          i == 3 ? TrainingWeekVerdict.met : TrainingWeekVerdict.inProgress,
        );
      }
    });

    test('as soon as every placed session is done, on its day or not, before '
        'the week ends', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 2),
      ]);

      await helper.record(sessions[0], 0);
      expect(
        (await helper.read()).currentWeek.verdict,
        TrainingWeekVerdict.inProgress,
      );
      await helper.record(sessions[1], 0, minute: 90);

      expect(
        (await helper.read()).currentWeek.verdict,
        TrainingWeekVerdict.met,
      );
    });

    test('never thanks to an extra session', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
      ]);

      await helper.record(sessions[1], 0);

      expect(
        (await helper.read()).currentWeek.verdict,
        TrainingWeekVerdict.inProgress,
      );
    });
  });

  group('a session placed on a day already passed', () {
    test('starts the next week: neither to catch up nor to be '
        'done', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], -1),
        helper.placement(sessions[1], 1),
      ])).currentWeek;

      final TrainingWeekSession placed = week.on(helper.day(-1)).single;
      expect(placed.state, startsNextWeek);
      expect(placed.plannedDay, helper.day(-1));
      expect(placed.sessionId, sessions[0].id);
      expect(week.targetCount, 1);
      expect(week.verdict, TrainingWeekVerdict.inProgress);
      expect(week.startsNextWeek, isFalse);
    });

    test('is to be done the next week', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, -1)]);

      // Today is the last day of the week: tomorrow starts the next one.
      final TrainingWeek week = (await helper.read(
        todayAt: 6,
        phoneDay: helper.day(1),
      )).currentWeek;

      expect(week.days.first.day, helper.day(1));
      expect(week.statesOn(helper.day(6)), <TrainingWeekSessionState>[
        upcoming,
      ]);
      expect(week.targetCount, 1);
    });

    test('counts this week when it was already done on that day', () async {
      final ClassicSession session = await storedSession();
      await helper.record(session, -1);

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
      ])).currentWeek;

      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[done]);
      expect(week.doneCount, 1);
      expect(week.targetCount, 1);
      expect(week.extraCount, 0);
    });

    test('counts this week when it was already done on another '
        'day', () async {
      final ClassicSession session = await storedSession();
      await helper.record(session, -1);

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -2),
      ])).currentWeek;

      expect(week.on(helper.day(-1)).single.plannedDay, helper.day(-2));
      expect(week.statesOn(helper.day(-2)), <TrainingWeekSessionState>[
        doneAnotherDay,
      ]);
      expect(week.doneCount, 1);
      expect(week.targetCount, 1);
    });

    test('done on the day it was placed, but after, still starts the next '
        'week: the session done ticks the next one to come', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -3),
        helper.placement(session, -1),
        helper.placement(session, 1),
      ]);

      await helper.record(session, 0, startedAt: DateTime.now());

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.on(helper.today).single.plannedDay, helper.day(1));
      for (final int offset in <int>[-3, -1]) {
        expect(week.statesOn(helper.day(offset)), <TrainingWeekSessionState>[
          startsNextWeek,
        ]);
      }
      expect(week.counts, (done: 1, target: 1, extra: 0));
      expect(week.verdict, TrainingWeekVerdict.met);
    });

    test('alone in the goal and done on the day it was placed, but after: the '
        'whole goal starts the next week, with an extra session', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, -1)]);

      await helper.record(session, 0, startedAt: DateTime.now());

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.on(helper.today).single.plannedDay, isNull);
      expect(week.counts, (done: 0, target: 0, extra: 1));
      expect(week.verdict, TrainingWeekVerdict.noGoal);
      expect(week.startsNextWeek, isTrue);
    });

    test('counts this week when it was already done earlier the same '
        'day', () async {
      final ClassicSession session = await storedSession();
      await helper.record(session, 0);

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
      ])).currentWeek;

      expect(week.on(helper.today).single.plannedDay, helper.day(-1));
      expect(week.counts, (done: 1, target: 1, extra: 0));
      expect(week.verdict, TrainingWeekVerdict.met);
    });

    test('counts this week when it was already done, even recorded '
        'after', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, -1)]);

      await helper.record(
        session,
        0,
        startedAt: DateTime.now().subtract(const Duration(hours: 2)),
      );

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.on(helper.today).single.plannedDay, helper.day(-1));
      expect(week.counts, (done: 1, target: 1, extra: 0));
    });

    test('counts this week when it was already recorded, even by a phone '
        'whose clock is ahead', () async {
      final ClassicSession session = await storedSession();
      await helper.record(
        session,
        0,
        startedAt: DateTime.now().add(const Duration(hours: 1)),
      );

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
      ])).currentWeek;

      expect(week.counts, (done: 1, target: 1, extra: 0));
    });

    test('done after it was placed, still starts the next week once the goal '
        'is saved again', () async {
      final ClassicSession session = await storedSession();
      final WeeklyGoalPlacement placed = helper.placement(session, -1);
      await helper.save(<WeeklyGoalPlacement>[placed]);
      await helper.record(session, 0, startedAt: DateTime.now());

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        placed,
        helper.placement(await storedSession(), 1),
      ])).currentWeek;

      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        startsNextWeek,
      ]);
      expect(week.counts, (done: 0, target: 1, extra: 1));
    });

    test('done on a later day than its placement, still starts the next week: '
        'it is an extra session', () async {
      final ClassicSession session = await storedSession();
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, -2),
      ], on: -1);

      await helper.record(session, 0);

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.statesOn(helper.day(-2)), <TrainingWeekSessionState>[
        startsNextWeek,
      ]);
      expect(week.on(helper.today).single.plannedDay, isNull);
      expect(week.extraCount, 1);
      expect(week.targetCount, 0);
    });

    test('is ticked after the same session really missed, which would '
        'otherwise be to catch up again', () async {
      final ClassicSession session = await storedSession();
      final DateTime tomorrow = helper.day(1);
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, 0)]);
      await helper.record(session, 1);

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -1),
        helper.placement(session, 0),
      ], phoneDay: tomorrow)).currentWeek;

      expect(week.on(tomorrow).single.plannedDay, helper.today);
      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        startsNextWeek,
      ]);
      expect(week.verdict, TrainingWeekVerdict.met);
    });

    test('is ticked before the same session to come', () async {
      final ClassicSession session = await storedSession();
      await helper.record(session, -1);

      final TrainingWeek week = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, -2),
        helper.placement(session, 1),
      ])).currentWeek;

      expect(week.on(helper.day(-1)).single.plannedDay, helper.day(-2));
      expect(week.statesOn(helper.day(1)), <TrainingWeekSessionState>[
        upcoming,
      ]);
      expect(week.doneCount, 1);
      expect(week.targetCount, 2);
    });

    test('when all of them are, the week tells it and is not '
        'judged', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          helper.placement(sessions[0], -2),
          helper.placement(sessions[1], -1),
        ],
      );

      expect(saved.goal!.sessions, hasLength(2));
      expect(saved.currentWeek.startsNextWeek, isTrue);
      expect(saved.currentWeek.verdict, TrainingWeekVerdict.noGoal);
      expect(saved.currentWeek.doneCount, 0);
      expect(saved.currentWeek.targetCount, 0);
    });
  });

  group('name of a session', () {
    test('done, it keeps that of the day on both its days; not done, it takes '
        'the current one', () async {
      final ClassicSession session = await storedSession();
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 1),
        helper.placement(session, 2),
      ]);
      await helper.record(session, 0);

      await SessionsService.updateFullSession(
        session.copyWith(name: 'Push renamed'),
      );

      final TrainingWeek week = (await helper.read()).currentWeek;
      expect(week.on(helper.today).single.sessionName, 'Session 1');
      expect(week.on(helper.day(1)).single.sessionName, 'Session 1');
      expect(week.on(helper.day(2)).single.sessionName, 'Push renamed');
    });

    test('done then deleted, it keeps that of the day and its note, without '
        'its ID', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ]);
      final SessionLog note = await helper.record(sessions[0], 0);

      await ProgramsService.deleteSession(sessions[0].id, today: helper.today);

      final TrainingWeekSession shown = (await helper.read()).currentWeek
          .on(helper.today)
          .single;
      expect(shown.state, done);
      expect(shown.sessionName, 'Session 1');
      expect(shown.sessionLogId, note.id);
      expect(shown.sessionId, isNull);
      expect(shown.programId, isNull);
    });
  });

  group('without a goal', () {
    test('the week comes with the sessions done, not judged', () async {
      final ClassicSession session = await storedSession();
      final SessionLog note = await helper.record(session, -1);
      await helper.record(session, 0, performed: false);

      final TrainingWeekOverview read = await helper.read();

      expect(read.goal, isNull);
      expect(read.currentWeek.verdict, TrainingWeekVerdict.noGoal);
      expect(read.currentWeek.doneCount, 0);
      expect(read.currentWeek.targetCount, 0);
      expect(read.currentWeek.extraCount, 1);
      final TrainingWeekSession session0 = read.currentWeek
          .on(helper.day(-1))
          .single;
      expect(session0.state, done);
      expect(session0.sessionId, session.id);
      expect(session0.sessionName, 'Session 1');
      expect(session0.sessionLogId, note.id);
      expect(session0.plannedDay, isNull);
      expect(session0.doneDay, helper.day(-1));
      expect(
        read.currentWeek.days.where((TrainingWeekDay d) => d.isRestDay),
        hasLength(6),
      );
    });

    test('sessions of the weeks around are left out', () async {
      final ClassicSession session = await storedSession();
      await helper.record(session, -4);
      await helper.record(session, -3);

      final TrainingWeek week = (await helper.read()).currentWeek;

      expect(week.days.first.day, helper.day(-3));
      expect(week.days.expand((TrainingWeekDay d) => d.sessions), hasLength(1));
    });

    test('whether the athlete has a program', () async {
      expect((await helper.read()).hasProgram, isFalse);

      await storedSession();

      expect((await helper.read()).hasProgram, isTrue);
    });
  });

  test("another athlete's goal, sessions and programs are never "
      'returned', () async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
    addTearDown(
      () => TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser),
    );
    final ClassicSession foreign = await storedSession();
    await helper.save(<WeeklyGoalPlacement>[helper.placement(foreign, 0)]);
    await helper.record(foreign, 0);
    await TestSetup.signIn(supabase, TestAccounts.premiumUser);

    final TrainingWeekOverview read = await helper.read();

    expect(read.goal, isNull);
    expect(read.hasProgram, isFalse);
    expect(
      read.currentWeek.days.every((TrainingWeekDay d) => d.isRestDay),
      isTrue,
    );
  });
}
