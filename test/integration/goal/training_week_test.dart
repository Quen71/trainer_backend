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
  const TrainingWeekSessionState toCatchUp = TrainingWeekSessionState.toCatchUp;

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
        TrainingWeekSessionState.upcoming,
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
