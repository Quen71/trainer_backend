import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/weekly_goal_helper.dart';
import '../test_setup.dart';

/// What the athlete deletes.
enum _Deletion {
  /// The first session of a program.
  session,

  /// The whole program.
  program;

  /// Deletes it, [from] being the program. [today] is the date on the phone.
  Future<void> run(Program from, {required DateTime today}) => switch (this) {
    session => ProgramsService.deleteSession(
      from.sessions.first.id,
      today: today,
    ),
    program => ProgramsService.deleteProgram(from.id, today: today),
  };

  /// Calls its RPC with its ID and [date] alone, for the calls the package
  /// cannot make: without the date on the phone.
  Future<void> runAsSent(
    SupabaseClient supabase,
    Program from,
    Map<String, dynamic> date,
  ) => switch (this) {
    session => supabase.rpc<dynamic>(
      'delete_session_from_program',
      params: <String, dynamic>{
        'p_session_id': from.sessions.first.id,
        ...date,
      },
    ),
    program => supabase.rpc<dynamic>(
      'delete_program',
      params: <String, dynamic>{'p_program_id': from.id, ...date},
    ),
  };
}

/// The Objectif de la semaine once one of its sessions, or the program of
/// one, is deleted: one rule per test, for each of the two deletions
/// (ADR 0007 in the app repository).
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

  /// The IDs of the sessions of the goal, in its order.
  List<int> goalOf(TrainingWeekOverview overview) => <int>[
    for (final WeeklyGoalSession s in overview.goal!.sessions) s.sessionId,
  ];

  /// Matches a refusal whose message contains [reason].
  Matcher refusalFor(String reason) => isA<TrainerBackendRpcException>().having(
    (TrainerBackendRpcException e) => e.message,
    'message',
    contains(reason),
  );

  for (final _Deletion deletion in _Deletion.values) {
    group('deleting a ${deletion.name}', () {
      // Two sessions, so that the first can be deleted alone.
      late Program deleted;
      late ClassicSession placed;
      late ClassicSession kept;

      setUp(() async {
        deleted = await WeeklyGoalHelper.storedProgram(2);
        placed = deleted.sessions.first as ClassicSession;
        kept = (await WeeklyGoalHelper.storedSessions(1)).single;
      });

      test('takes the placed session out of the goal, of the current week and '
          'of the next', () async {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
          helper.placement(kept, 1),
          helper.placement(placed, 2),
        ]);

        await deletion.run(deleted, today: helper.today);

        final TrainingWeekOverview current = await helper.read();
        expect(goalOf(current), <int>[kept.id]);
        expect(current.currentWeek.targetCount, 1);
        expect(current.currentWeek.on(helper.today), isEmpty);
        expect(current.currentWeek.on(helper.day(2)), isEmpty);
        final TrainingWeek next = (await helper.read(
          todayAt: 6,
          phoneDay: helper.day(1),
        )).currentWeek;
        expect(next.targetCount, 1);
      });

      test('leaves the other placed sessions in their order, with the day they '
          'were placed on', () async {
        final ClassicSession other = (await WeeklyGoalHelper.storedSessions(1))
            .single;
        final DateTime yesterday = helper.day(-1);
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(other, 1),
          helper.placement(placed, 0),
          helper.placement(kept, 1),
        ], phoneDay: yesterday);

        await deletion.run(deleted, today: helper.today);

        final TrainingWeekOverview read = await helper.read();
        expect(goalOf(read), <int>[other.id, kept.id]);
        expect(
          read.goal!.sessions.map((WeeklyGoalSession s) => s.placedOn),
          <DateTime>[yesterday, yesterday],
        );
        expect(
          read.currentWeek
              .on(helper.day(1))
              .map((TrainingWeekSession s) => s.sessionId),
          <int>[other.id, kept.id],
        );
      });

      test('a session left, done after it was placed on a day already passed, '
          'still starts the next week', () async {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(kept, -1),
          helper.placement(placed, 1),
        ]);
        await helper.record(kept, 0, startedAt: DateTime.now());

        await deletion.run(deleted, today: helper.today);

        final TrainingWeek week = (await helper.read()).currentWeek;
        expect(week.statesOn(helper.day(-1)), <TrainingWeekSessionState>[
          TrainingWeekSessionState.startsNextWeek,
        ]);
        expect(week.counts, (done: 0, target: 0, extra: 1));
      });

      test('already done this week, the session becomes an extra one and the '
          'target goes down', () async {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
          helper.placement(kept, 1),
        ]);
        await helper.record(placed, 0);
        expect((await helper.read()).currentWeek.doneCount, 1);

        await deletion.run(deleted, today: helper.today);

        final TrainingWeek week = (await helper.read()).currentWeek;
        expect(week.doneCount, 0);
        expect(week.targetCount, 1);
        expect(week.extraCount, 1);
        expect(week.verdict, TrainingWeekVerdict.inProgress);
        final TrainingWeekSession extra = week.on(helper.today).single;
        expect(extra.state, TrainingWeekSessionState.done);
        expect(extra.plannedDay, isNull);
        expect(extra.sessionName, placed.name);
      });

      test('the week is met when the sessions left are all done', () async {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(kept, 0),
          helper.placement(placed, 1),
        ]);
        await helper.record(kept, 0);

        await deletion.run(deleted, today: helper.today);

        final TrainingWeek week = (await helper.read()).currentWeek;
        expect(week.verdict, TrainingWeekVerdict.met);
        expect(week.doneCount, 1);
        expect(week.targetCount, 1);
      });

      test('the last placed session empties the goal, until another one is '
          'saved', () async {
        await helper.save(<WeeklyGoalPlacement>[helper.placement(placed, 0)]);

        await deletion.run(deleted, today: helper.today);

        final TrainingWeekOverview emptied = await helper.read();
        expect(emptied.goal, isNull);
        expect(emptied.currentWeek.verdict, TrainingWeekVerdict.noGoal);
        expect(emptied.currentWeek.targetCount, 0);
        expect(emptied.currentWeek.on(helper.today), isEmpty);
        final TrainingWeekOverview saved = await helper.save(
          <WeeklyGoalPlacement>[helper.placement(kept, 1)],
        );
        expect(goalOf(saved), <int>[kept.id]);
        expect(saved.currentWeek.verdict, TrainingWeekVerdict.inProgress);
      });

      test('on the first day of the week on the phone, the week that has just '
          'ended stays met, with the session and its name', () async {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
        ], todayAt: 6);
        final SessionLog note = await helper.record(placed, 0);

        await deletion.run(deleted, today: helper.day(1));

        final TrainingWeek ended = (await helper.read(todayAt: 6)).currentWeek;
        expect(ended.verdict, TrainingWeekVerdict.met);
        expect(ended.doneCount, 1);
        expect(ended.targetCount, 1);
        expect(ended.extraCount, 0);
        final TrainingWeekSession done = ended.on(helper.today).single;
        expect(done.sessionName, placed.name);
        expect(done.plannedDay, helper.today);
        expect(done.sessionLogId, note.id);
        final TrainingWeekOverview started = await helper.read(
          todayAt: 6,
          phoneDay: helper.day(1),
        );
        expect(started.goal, isNull);
        expect(started.currentWeek.verdict, TrainingWeekVerdict.noGoal);
      });

      test('on the first day of the week on the phone, the week that has just '
          'ended still counts the session not done', () async {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(kept, 0),
          helper.placement(placed, 0),
        ], todayAt: 6);
        await helper.record(kept, 0);

        await deletion.run(deleted, today: helper.day(1));

        final TrainingWeek ended = (await helper.read(todayAt: 6)).currentWeek;
        expect(ended.verdict, TrainingWeekVerdict.inProgress);
        expect(ended.doneCount, 1);
        expect(ended.targetCount, 2);
        final TrainingWeekSession notDone = ended.on(helper.today).last;
        expect(notDone.sessionName, placed.name);
        expect(notDone.sessionId, isNull);
      });

      test('a finished week it had made met stays met and in the Semaines de '
          'suite, with the session and its name', () async {
        await helper.saveInPast(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
        ], on: -17);
        await helper.record(placed, -14);
        final SessionLog note = await helper.record(placed, -7);
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
          helper.placement(kept, 1),
        ]);

        await deletion.run(deleted, today: helper.today);

        final TrainingWeekOverview read = await helper.read();
        expect(
          read.pastWeeks.map((TrainingWeek w) => w.verdict),
          <TrainingWeekVerdict>[
            TrainingWeekVerdict.met,
            TrainingWeekVerdict.met,
          ],
        );
        expect(read.streak, 2);
        final TrainingWeekSession done = read.pastWeeks.first
            .on(helper.day(-7))
            .single;
        expect(done.state, TrainingWeekSessionState.done);
        expect(done.sessionName, placed.name);
        expect(done.sessionLogId, note.id);
        expect(done.sessionId, isNull);
      });

      test('a finished week where it was not done stays missed, with its last '
          'known name', () async {
        await helper.saveInPast(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
          helper.placement(kept, 1),
        ], on: -10);
        await helper.record(kept, -6);
        await SessionsService.updateFullSession(
          placed.copyWith(name: 'Push renamed'),
        );

        await deletion.run(deleted, today: helper.today);

        final TrainingWeek week = (await helper.read()).pastWeeks.single;
        expect(week.verdict, TrainingWeekVerdict.missed);
        expect(week.counts, (done: 1, target: 2, extra: 0));
        final TrainingWeekSession notDone = week.on(helper.day(-7)).single;
        expect(notDone.state, TrainingWeekSessionState.notDone);
        expect(notDone.sessionName, 'Push renamed');
        expect(notDone.sessionId, isNull);
      });

      test('making the current week met adds it to the Semaines de '
          'suite', () async {
        await helper.saveInPast(<WeeklyGoalPlacement>[
          helper.placement(kept, 0),
        ], on: -10);
        await helper.record(kept, -7);
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(kept, 0),
          helper.placement(placed, 1),
        ]);
        await helper.record(kept, 0);
        expect((await helper.read()).streak, 1);

        await deletion.run(deleted, today: helper.today);

        expect((await helper.read()).streak, 2);
      });

      test('emptying the goal takes the current week, met, out of the Semaines '
          'de suite, and none are returned', () async {
        await helper.saveInPast(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
        ], on: -10);
        await helper.record(placed, -7);
        await helper.record(placed, 0);
        expect((await helper.read()).streak, 2);

        await deletion.run(deleted, today: helper.today);

        final TrainingWeekOverview emptied = await helper.read();
        expect(emptied.goal, isNull);
        expect(emptied.streak, isNull);
        expect(emptied.currentWeek.verdict, TrainingWeekVerdict.noGoal);
        expect(emptied.pastWeeks.single.streakLength, 1);
      });

      test('emptying the goal does not interrupt the Semaines de suite: they '
          'go on with the next goal, a week without one between', () async {
        // Today is the first day of its week: the last one ended yesterday.
        await helper.saveInPast(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
        ], on: -14);
        await helper.record(placed, -14);
        await deletion.run(deleted, today: helper.day(-1));

        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(kept, 0),
        ], todayAt: 0);
        await helper.record(kept, 0);

        final TrainingWeekOverview read = await helper.read(todayAt: 0);
        expect(
          read.pastWeeks.map((TrainingWeek w) => w.verdict),
          <TrainingWeekVerdict>[
            TrainingWeekVerdict.noGoal,
            TrainingWeekVerdict.met,
          ],
        );
        expect(read.currentWeek.verdict, TrainingWeekVerdict.met);
        expect(read.streak, 2);
      });

      for (final (String label, Map<String, dynamic> date)
          in <(String, Map<String, dynamic>)>[
            ('left out', <String, dynamic>{}),
            ('null', <String, dynamic>{'p_today': null}),
          ]) {
        test('with the date on the phone $label is refused, and nothing is '
            'written', () async {
          final TrainingWeekOverview before = await helper.save(
            <WeeklyGoalPlacement>[
              helper.placement(placed, 0),
              helper.placement(kept, 1),
            ],
          );
          final String stored = jsonEncode(
            await ProgramsService.fetchProgram(deleted.id),
          );

          await expectLater(
            deletion.runAsSent(supabase, deleted, date),
            throwsA(
              isA<PostgrestException>().having(
                (PostgrestException e) => e.message,
                'message',
                'Deleting a ${deletion.name} needs the date on the phone',
              ),
            ),
          );

          expect(
            jsonEncode(await ProgramsService.fetchProgram(deleted.id)),
            stored,
          );
          expect((await helper.read()).toJson(), before.toJson());
        });
      }

      test('with a date too far in the past, the week that has ended keeps its '
          'goal', () async {
        final DateTime yesterday = helper.day(-1);
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(kept, -1),
          helper.placement(placed, -1),
        ], phoneDay: yesterday);

        await deletion.run(deleted, today: helper.day(-400));

        // Today is the last day of its week, then the first.
        final TrainingWeek current = (await helper.read(todayAt: 6))
            .currentWeek;
        expect(current.targetCount, 1);
        expect(current.on(yesterday).single.sessionId, kept.id);
        final TrainingWeek ended = (await helper.read(
          todayAt: 0,
          phoneDay: yesterday,
        )).currentWeek;
        expect(ended.targetCount, 2);
        expect(ended.on(yesterday).last.sessionName, placed.name);
      });

      test('with a date too far, counts from the date in Paris', () async {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(placed, 0),
          helper.placement(kept, 0),
        ], todayAt: 6);

        await deletion.run(deleted, today: helper.day(400));

        expect((await helper.read(todayAt: 6)).currentWeek.targetCount, 1);
      });

      test('without a placed session, changes nothing', () async {
        await helper.save(<WeeklyGoalPlacement>[helper.placement(kept, 0)]);
        final TrainingWeekOverview before = await helper.read();

        await deletion.run(deleted, today: helper.today);

        expect((await helper.read()).toJson(), before.toJson());
      });

      test("another athlete's is refused and leaves their goal", () async {
        final TrainingWeekOverview before = await helper.save(
          <WeeklyGoalPlacement>[helper.placement(placed, 0)],
        );
        await TestSetup.signIn(supabase, TestAccounts.freeUser);

        await expectLater(
          deletion.run(deleted, today: helper.today),
          throwsA(refusalFor('not found or access denied')),
        );

        await TestSetup.signIn(supabase, TestAccounts.premiumUser);
        expect((await helper.read()).toJson(), before.toJson());
      });
    });
  }

  test('deleting a program takes all its placed sessions out of the '
      'goal', () async {
    final Program deleted = await WeeklyGoalHelper.storedProgram(2);
    final ClassicSession kept = (await WeeklyGoalHelper.storedSessions(1))
        .single;
    await helper.save(<WeeklyGoalPlacement>[
      helper.placement(deleted.sessions[0], 0),
      helper.placement(kept, 1),
      helper.placement(deleted.sessions[1], 2),
    ]);

    await ProgramsService.deleteProgram(deleted.id, today: helper.today);

    final TrainingWeekOverview read = await helper.read();
    expect(goalOf(read), <int>[kept.id]);
    expect(read.currentWeek.targetCount, 1);
  });

  test('a deletion refused, that of the last session of a program, leaves the '
      'goal', () async {
    final ClassicSession only = (await WeeklyGoalHelper.storedSessions(1))
        .single;
    final TrainingWeekOverview before = await helper.save(<WeeklyGoalPlacement>[
      helper.placement(only, 0),
    ]);

    await expectLater(
      ProgramsService.deleteSession(only.id, today: helper.today),
      throwsA(refusalFor('last session')),
    );

    expect((await helper.read()).toJson(), before.toJson());
  });
}
