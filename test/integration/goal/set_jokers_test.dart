import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/weekly_goal_helper.dart';
import '../test_setup.dart';

/// Putting, changing and removing Jokers, one rule per test (ADR 0007 in the
/// app repository). What a Joker changes in the verdicts is in
/// `past_weeks_test.dart`.
///
/// Today is the fourth day of its week, unless a test says otherwise: the
/// current week goes from 3 days ago to in 3 days, the last one from 10 to 4
/// days ago, the fourth last one from 31 to 25 days ago.
///
/// Uses [TestAccounts.premiumUser], and [TestAccounts.freeUser] as the other
/// athlete.
void main() {
  late SupabaseClient supabase;
  late WeeklyGoalHelper helper;

  const JokerReason vacation = JokerReason.vacation;
  const JokerReason work = JokerReason.work;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    helper = WeeklyGoalHelper(await WeeklyGoalHelper.parisToday());
  });

  tearDown(() async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  /// Every Joker the server keeps for the athlete, by day.
  Future<Map<DateTime, JokerReason>> keptJokers() async =>
      <DateTime, JokerReason>{
        for (final Map<String, dynamic> row
            in await supabase.from('jokers').select('day, reason'))
          const CalendarDayConverter().fromJson(
            row['day'] as String,
          ): JokerReason.values.singleWhere(
            (JokerReason r) => r.jsonValue == row['reason'],
          ),
      };

  group('putting a Joker', () {
    test('on several days at once excuses each of them, with the reason, and '
        'returns the week up to date', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(3);
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], -1),
        helper.placement(sessions[1], 0),
        helper.placement(sessions[2], 1),
      ], on: -3);

      final TrainingWeekOverview updated = await helper.setJokers(<int>[
        -1,
        0,
      ], vacation);

      final TrainingWeek week = updated.currentWeek;
      expect(week.days.map((TrainingWeekDay d) => d.joker), <JokerReason?>[
        null,
        null,
        vacation,
        vacation,
        null,
        null,
        null,
      ]);
      expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
        TrainingWeekSessionState.excused,
      ]);
      expect(week.counts, (done: 0, target: 1, extra: 0));
    });

    test(
      'on the last week, missed, gives the Semaines de suite back',
      () async {
        final ClassicSession session = (await WeeklyGoalHelper.storedSessions(
          1,
        )).single;
        await helper.saveInPast(<WeeklyGoalPlacement>[
          helper.placement(session, 0),
        ], on: -17);
        await helper.record(session, -14);
        expect((await helper.read()).streak, 0);

        final TrainingWeekOverview updated = await helper.setJokers(<int>[
          -7,
        ], work);

        expect(updated.pastWeeks.first.verdict, TrainingWeekVerdict.excused);
        expect(updated.streak, 1);
      },
    );

    test('returns what the reading of the week returns', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      await helper.saveInPast(<WeeklyGoalPlacement>[
        helper.placement(session, 1),
      ], on: -17);

      final TrainingWeekOverview updated = await helper.setJokers(<int>[
        -13,
        1,
      ], work);

      expect(updated.pastWeeks, hasLength(2));
      expect(updated.toJson(), (await helper.read()).toJson());
    });

    test('takes the five reasons', () async {
      for (final (int index, JokerReason reason)
          in JokerReason.values.indexed) {
        await helper.setJokers(<int>[index - 3], reason);
      }

      expect(await keptJokers(), <DateTime, JokerReason>{
        for (final (int index, JokerReason reason)
            in JokerReason.values.indexed)
          helper.day(index - 3): reason,
      });
    });

    test('needs neither a goal nor a session on that day', () async {
      final TrainingWeekOverview updated = await helper.setJokers(<int>[
        2,
      ], vacation);

      expect(updated.goal, isNull);
      expect(updated.currentWeek.days[5].joker, vacation);
    });

    test('twice on the same day in one call puts it once', () async {
      await helper.setJokers(<int>[0, 0], work);

      expect(await keptJokers(), <DateTime, JokerReason>{helper.day(0): work});
    });
  });

  test('another reason replaces that of a day that has a Joker, and leaves '
      'the other days', () async {
    await helper.setJokers(<int>[-1, 0], vacation);

    final TrainingWeekOverview updated = await helper.setJokers(<int>[
      0,
      1,
    ], work);

    expect(updated.currentWeek.days[3].joker, work);
    expect(await keptJokers(), <DateTime, JokerReason>{
      helper.day(-1): vacation,
      helper.day(0): work,
      helper.day(1): work,
    });
  });

  group('removing a Joker', () {
    test('erases it from the database, and its session is to be done '
        'again', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      await helper.save(<WeeklyGoalPlacement>[helper.placement(session, 0)]);
      await helper.setJokers(<int>[0], vacation);

      final TrainingWeekOverview updated = await helper.setJokers(<int>[
        0,
      ], null);

      expect(updated.currentWeek.days[3].joker, isNull);
      expect(
        updated.currentWeek.statesOn(helper.today),
        <TrainingWeekSessionState>[TrainingWeekSessionState.today],
      );
      expect(await keptJokers(), isEmpty);
    });

    test('leaves those of the other days; a day without one is no '
        'error', () async {
      await helper.setJokers(<int>[-7, 0, 1], vacation);

      await helper.setJokers(<int>[-1, 0, 1], null);

      expect(await keptJokers(), <DateTime, JokerReason>{
        helper.day(-7): vacation,
      });
    });
  });

  group('the weeks allowed', () {
    /// Matches the refusal of the days [offsets] days after today.
    Matcher refusesDays(List<int> offsets) => throwsA(
      isA<TrainerBackendJokerException>()
          .having(
            (TrainerBackendJokerException e) => e.code,
            'code',
            TrainerBackendJokerErrorCode.dayNotAllowed,
          )
          .having(
            (TrainerBackendJokerException e) => e.days,
            'days',
            offsets.map(helper.day),
          ),
    );

    test('go from the first day of the fourth last finished one to the last '
        'day of the current one', () async {
      await helper.setJokers(<int>[-31, 3], vacation);

      expect(await keptJokers(), <DateTime, JokerReason>{
        helper.day(-31): vacation,
        helper.day(3): vacation,
      });
    });

    test('a day before or after them is refused, told, and nothing is '
        'saved', () async {
      await expectLater(
        helper.setJokers(<int>[4, 0, -32], vacation),
        refusesDays(<int>[-32, 4]),
      );

      expect(await keptJokers(), isEmpty);
    });

    test('hold for removing too, and nothing is removed', () async {
      await helper.joker(-32);
      await helper.setJokers(<int>[0], work);

      await expectLater(
        helper.setJokers(<int>[-32, 0], null),
        refusesDays(<int>[-32]),
      );

      expect(await keptJokers(), <DateTime, JokerReason>{
        helper.day(-32): work,
        helper.day(0): work,
      });
    });

    test('follow the first weekday of the phone', () async {
      // Today is the first day of its week.
      await helper.setJokers(<int>[-28, 6], work, todayAt: 0);
      await expectLater(
        helper.setJokers(<int>[-29, 7], work, todayAt: 0),
        refusesDays(<int>[-29, 7]),
      );
    });

    test('follow the date of the phone: past midnight there, a new week has '
        'begun', () async {
      // Today is the last day of its week; the phone is on the first one of
      // the next.
      await helper.setJokers(
        <int>[-27, 7],
        work,
        todayAt: 6,
        phoneDay: helper.day(1),
      );
      await expectLater(
        helper.setJokers(
          <int>[-28, 8],
          work,
          todayAt: 6,
          phoneDay: helper.day(1),
        ),
        refusesDays(<int>[-28, 8]),
      );
    });

    test('ignore the date of a phone too far from that of the '
        'server', () async {
      await expectLater(
        helper.setJokers(<int>[60], work, phoneDay: helper.day(60)),
        refusesDays(<int>[60]),
      );
    });
  });

  group('refused as an RPC error, and nothing changes', () {
    Matcher isInvalid() => throwsA(
      isA<TrainerBackendRpcException>().having(
        (TrainerBackendRpcException e) => e.code,
        'code',
        '22023',
      ),
    );

    test('without any day', () async {
      await expectLater(helper.setJokers(<int>[], work), isInvalid());
      await expectLater(helper.setJokers(<int>[], null), isInvalid());
    });

    test('a reason the server does not know, which the package cannot '
        'send', () async {
      await helper.setJokers(<int>[0], vacation);

      await expectLater(
        supabase.rpc(
          'set_jokers',
          params: <String, dynamic>{
            'p_days': <String>[
              const CalendarDayConverter().toJson(helper.today),
            ],
            'p_reason': 'sick',
            'p_today': const CalendarDayConverter().toJson(helper.today),
            'p_first_weekday': DateTime.monday,
          },
        ),
        throwsA(
          isA<PostgrestException>().having(
            (PostgrestException e) => e.code,
            'code',
            '22023',
          ),
        ),
      );

      expect(await keptJokers(), <DateTime, JokerReason>{
        helper.day(0): vacation,
      });
    });

    test('a first weekday that is none', () async {
      await expectLater(
        WeeklyGoalService.setJokers(
          days: <DateTime>[helper.today],
          reason: work,
          today: helper.today,
          firstWeekday: 0,
        ),
        isInvalid(),
      );

      expect(await keptJokers(), isEmpty);
    });
  });

  test("another athlete's Joker on the same day is neither changed nor "
      'removed', () async {
    addTearDown(
      () => TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser),
    );
    await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
    await helper.setJokers(<int>[0], vacation);

    await TestSetup.signIn(supabase, TestAccounts.premiumUser);
    final TrainingWeekOverview updated = await helper.setJokers(<int>[0], work);
    expect(updated.currentWeek.days[3].joker, work);
    await helper.setJokers(<int>[0], null);

    await TestSetup.signIn(supabase, TestAccounts.freeUser);
    expect(await keptJokers(), <DateTime, JokerReason>{
      helper.day(0): vacation,
    });
  });
}
