import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/weekly_goal_helper.dart';
import '../test_setup.dart';

/// The Prochaine séance as the server chooses it, one rule per test.
///
/// Today is the fourth day of its week, unless a test says otherwise: the
/// current week goes from 3 days ago to in 3 days.
///
/// Uses [TestAccounts.premiumUser], [TestAccounts.freeUser] as the other
/// athlete.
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

  /// [session] proposed on the day [offset] days after today.
  (DateTime, int) on(int offset, Session session) =>
      (helper.day(offset), session.id);

  List<(DateTime, int)> nextOf(TrainingWeekOverview overview) =>
      <(DateTime, int)>[
        for (final NextSession next in overview.nextSessions)
          (next.day, next.sessionId),
      ];

  group('today', () {
    test('its session as long as it is not done, with its day, its name and '
        'its program', () async {
      final Program program = await WeeklyGoalHelper.storedProgram(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(program.sessions[1], 2),
        helper.placement(program.sessions[0], 0),
      ]);

      final NextSession next = (await helper.read()).nextSessions.single;

      expect(next.day, helper.today);
      expect(next.sessionId, program.sessions[0].id);
      expect(next.sessionName, 'Session 1');
      expect(next.programId, program.id);
      expect(next.programName, 'Program for Weekly Goal');
    });

    test('its two sessions, in the order they were placed', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          helper.placement(sessions[1], 0),
          helper.placement(sessions[0], 0),
        ],
      );

      expect(nextOf(saved), <(DateTime, int)>[
        on(0, sessions[1]),
        on(0, sessions[0]),
      ]);
    });

    test('all those left when it has more than two, in the order they were '
        'placed', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(4);
      await helper.save(<WeeklyGoalPlacement>[
        for (final int i in <int>[2, 0, 3, 1]) helper.placement(sessions[i], 0),
      ]);

      await helper.record(sessions[0], 0);

      expect(nextOf(await helper.read()), <(DateTime, int)>[
        for (final int i in <int>[2, 3, 1]) on(0, sessions[i]),
      ]);
    });

    test('the one left once the other is done', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 0),
      ]);

      await helper.record(sessions[0], 0);

      expect(nextOf(await helper.read()), <(DateTime, int)>[
        on(0, sessions[1]),
      ]);
    });
  });

  group('the days after', () {
    test("once today's session is done, which today still shows", () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 2),
      ]);

      await helper.record(sessions[0], 0);

      final TrainingWeekOverview read = await helper.read();
      expect(nextOf(read), <(DateTime, int)>[on(2, sessions[1])]);
      expect(read.currentWeek.statesOn(read.today), <TrainingWeekSessionState>[
        TrainingWeekSessionState.done,
      ]);
    });

    test('on a rest day, the nearest', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 3),
        helper.placement(sessions[1], 1),
      ]);

      final TrainingWeekOverview read = await helper.read();

      expect(nextOf(read), <(DateTime, int)>[on(1, sessions[1])]);
      expect(
        read.currentWeek.days
            .singleWhere((TrainingWeekDay d) => d.day == read.today)
            .isRestDay,
        isTrue,
      );
    });

    test('of two sessions on the same day, the first placed alone', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[1], 1),
        helper.placement(sessions[0], 1),
      ]);

      expect(nextOf(await helper.read()), <(DateTime, int)>[
        on(1, sessions[1]),
      ]);
    });

    test('the same session when it is placed again', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
        helper.placement(session, 2),
      ]);

      await helper.record(session, 0);

      expect(nextOf(await helper.read()), <(DateTime, int)>[on(2, session)]);
    });

    test('the first of the next week, once nothing is left in this '
        'one', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ]);
      await helper.record(sessions[0], 0);

      // Today is the last day of its week: tomorrow is in the next one.
      expect(nextOf(await helper.read(todayAt: 6)), <(DateTime, int)>[
        on(1, sessions[1]),
      ]);
    });
  });

  group('never proposed', () {
    test('a missed session: it comes back the next week', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      final WeeklyGoalPlacement missed = helper.placement(sessions[0], -1);
      // Placed the day before, so that yesterday's was not already passed.
      await helper.save(<WeeklyGoalPlacement>[
        missed,
        helper.placement(sessions[1], 2),
      ], phoneDay: helper.day(-1));

      expect(nextOf(await helper.read()), <(DateTime, int)>[
        on(2, sessions[1]),
      ]);
      expect(
        nextOf(await helper.save(<WeeklyGoalPlacement>[missed])),
        <(DateTime, int)>[on(6, sessions[0])],
      );
    });

    test('a session already done early', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 1),
        helper.placement(sessions[1], 2),
      ]);

      await helper.record(sessions[0], 0);

      expect(nextOf(await helper.read()), <(DateTime, int)>[
        on(2, sessions[1]),
      ]);
    });

    test("a session excused by the Joker of its day, today's "
        'included', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      // The phone is still on yesterday, the last day a Joker can be written
      // for.
      final DateTime yesterday = helper.day(-1);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], -1),
        helper.placement(sessions[1], 1),
      ], phoneDay: yesterday);
      expect(nextOf(await helper.read(phoneDay: yesterday)), <(DateTime, int)>[
        on(-1, sessions[0]),
      ]);

      await helper.joker(-1);

      expect(nextOf(await helper.read(phoneDay: yesterday)), <(DateTime, int)>[
        on(1, sessions[1]),
      ]);
    });

    test('this week, a session placed on a day already passed', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[helper.placement(session, -1)],
      );

      expect(nextOf(saved), <(DateTime, int)>[on(6, session)]);
    });

    test('a deleted session', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ]);

      await ProgramsService.deleteSession(sessions[0].id, today: helper.today);

      expect(nextOf(await helper.read()), <(DateTime, int)>[
        on(1, sessions[1]),
      ]);
    });

    test("another athlete's session", () async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
      addTearDown(
        () => TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser),
      );
      final ClassicSession foreign = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      await helper.save(<WeeklyGoalPlacement>[helper.placement(foreign, 1)]);
      await TestSetup.signIn(supabase, TestAccounts.premiumUser);
      final ClassicSession own = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      await helper.save(<WeeklyGoalPlacement>[helper.placement(own, 2)]);

      expect(nextOf(await helper.read()), <(DateTime, int)>[on(2, own)]);
    });
  });

  test('comes under its current name', () async {
    final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
        .single;
    await helper.save(<WeeklyGoalPlacement>[helper.placement(session, 1)]);

    await SessionsService.updateFullSession(
      session.copyWith(name: 'Push renamed'),
    );

    expect(
      (await helper.read()).nextSessions.single.sessionName,
      'Push renamed',
    );
  });

  test('there is none without a goal', () async {
    final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
        .single;
    await helper.record(session, 0);

    expect((await helper.read()).nextSessions, isEmpty);
  });
}
