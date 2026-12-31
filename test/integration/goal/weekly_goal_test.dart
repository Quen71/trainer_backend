import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/weekly_goal_helper.dart';
import '../test_setup.dart';

/// Saving the Objectif de la semaine: what the server keeps of it, and what
/// it refuses (ADR 0007 in the app repository).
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

  /// The goal as `(weekday, session ID)` pairs, in its order.
  List<(int, int)> placedIn(TrainingWeekOverview overview) => <(int, int)>[
    for (final WeeklyGoalSession s in overview.goal!.sessions)
      (s.weekday, s.sessionId),
  ];

  /// Matches the refusal of [sessionIds].
  Matcher refusalOf(List<int> sessionIds) =>
      isA<TrainerBackendWeeklyGoalException>()
          .having(
            (TrainerBackendWeeklyGoalException e) => e.code,
            'code',
            TrainerBackendWeeklyGoalErrorCode.sessionNotFound,
          )
          .having(
            (TrainerBackendWeeklyGoalException e) => e.sessionIds,
            'sessionIds',
            sessionIds,
          );

  group('the goal saved', () {
    test('is returned whole with the current week, and read again the '
        'same', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          helper.placement(sessions[0], 0),
          helper.placement(sessions[1], 2),
        ],
      );

      final WeeklyGoalSession first = saved.goal!.sessions.first;
      expect(first.weekday, helper.today.weekday);
      expect(first.sessionId, sessions[0].id);
      expect(first.sessionName, 'Session 1');
      expect(first.programName, 'Program for Weekly Goal');
      expect(first.placedOn, helper.today);
      expect(saved.goal!.sessions, hasLength(2));
      expect(saved.currentWeek.targetCount, 2);
      expect((await helper.read()).toJson(), saved.toJson());
    });

    test('opens the program of each session', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[helper.placement(session, 0)],
      );

      final Program program = await ProgramsService.fetchProgram(
        saved.goal!.sessions.single.programId,
      );
      expect(program.sessions.single.id, session.id);
      expect(saved.currentWeek.on(helper.today).single.programId, program.id);
    });

    test('replaces the one saved before', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[0], 1),
      ]);

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[helper.placement(sessions[1], 2)],
      );

      expect(placedIn(saved), <(int, int)>[
        (helper.day(2).weekday, sessions[1].id),
      ]);
      expect(saved.currentWeek.targetCount, 1);
    });

    test('keeps two sessions of one day in the order they were '
        'placed', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);

      for (final List<ClassicSession> order in <List<ClassicSession>>[
        sessions,
        sessions.reversed.toList(),
      ]) {
        final TrainingWeekOverview saved = await helper.save(
          <WeeklyGoalPlacement>[
            for (final ClassicSession session in order)
              helper.placement(session, 1),
          ],
        );

        expect(
          saved.currentWeek
              .on(helper.day(1))
              .map((TrainingWeekSession s) => s.sessionId),
          order.map((ClassicSession s) => s.id),
        );
      }
    });

    test('can place the same session several times, twice on one day '
        'included', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          helper.placement(session, 0),
          helper.placement(session, 1),
          helper.placement(session, 1),
        ],
      );

      expect(saved.currentWeek.targetCount, 3);
      expect(saved.currentWeek.on(helper.day(1)), hasLength(2));
    });

    test('holds up to ten sessions on one day, the same one several times '
        'included, in the order they were placed', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(3);
      final List<ClassicSession> placed = <ClassicSession>[
        for (int i = 0; i < 10; i++) sessions[(i * 2) % 3],
      ];

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          for (final ClassicSession session in placed)
            helper.placement(session, 1),
        ],
      );

      expect(saved.currentWeek.targetCount, 10);
      expect(
        saved.currentWeek
            .on(helper.day(1))
            .map((TrainingWeekSession s) => s.sessionId),
        placed.map((ClassicSession s) => s.id),
      );
    });
  });

  group('versions', () {
    test('a week that ended before a change keeps the goal it had, whose last '
        'version of the day prevails', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(3);
      final DateTime yesterday = helper.day(-1);
      for (final ClassicSession session in <ClassicSession>[
        sessions[0],
        sessions[1],
      ]) {
        await helper.save(<WeeklyGoalPlacement>[
          helper.placement(session, -1),
        ], phoneDay: yesterday);
      }
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[2], -1),
      ]);

      // Today is the first day of the week: yesterday's has just ended.
      final TrainingWeekOverview read = await helper.read(
        todayAt: 0,
        phoneDay: yesterday,
      );

      expect(read.today, yesterday);
      expect(read.currentWeek.on(yesterday).single.sessionId, sessions[1].id);
    });

    test('a change made during a week holds for this whole week', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      final DateTime yesterday = helper.day(-1);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], -1),
      ], phoneDay: yesterday);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[1], -1),
      ]);

      final TrainingWeekOverview read = await helper.read(phoneDay: yesterday);

      expect(read.currentWeek.on(yesterday).single.sessionId, sessions[1].id);
    });

    test('a session that stays in its place keeps the day it was placed on, a '
        'new or a moved one takes the day of the change', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(3);
      final DateTime yesterday = helper.day(-1);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], 0),
        helper.placement(sessions[1], 1),
      ], phoneDay: yesterday);

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          helper.placement(sessions[2], 0),
          helper.placement(sessions[0], 0),
          helper.placement(sessions[1], 2),
        ],
      );

      expect(
        saved.goal!.sessions.map((WeeklyGoalSession s) => s.placedOn),
        <DateTime>[helper.today, yesterday, helper.today],
      );
    });

    test('the second time a session is placed on one day has its own '
        'day', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      final DateTime yesterday = helper.day(-1);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 0),
      ], phoneDay: yesterday);

      final TrainingWeekOverview saved = await helper.save(
        <WeeklyGoalPlacement>[
          helper.placement(session, 0),
          helper.placement(session, 0),
        ],
      );

      expect(
        saved.goal!.sessions.map((WeeklyGoalSession s) => s.placedOn),
        <DateTime>[yesterday, helper.today],
      );
    });
  });

  group('names', () {
    test('a session and its program renamed show their new names', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      final int programId = (await helper.save(<WeeklyGoalPlacement>[
        helper.placement(session, 1),
      ])).goal!.sessions.single.programId;

      await SessionsService.updateFullSession(
        session.copyWith(name: 'Push renamed'),
      );
      await ProgramsService.updateFullProgram(
        (await ProgramsService.fetchProgram(programId))
            .copyWith(name: 'Program renamed'),
      );

      final TrainingWeekOverview read = await helper.read();
      expect(read.goal!.sessions.single.sessionName, 'Push renamed');
      expect(read.goal!.sessions.single.programName, 'Program renamed');
      final TrainingWeekSession placed = read.currentWeek
          .on(helper.day(1))
          .single;
      expect(placed.sessionName, 'Push renamed');
      expect(placed.programName, 'Program renamed');
    });

    test('a week that has ended keeps the last known name of a session renamed '
        'then deleted, without its ID', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(2);
      final DateTime yesterday = helper.day(-1);
      await helper.save(<WeeklyGoalPlacement>[
        helper.placement(sessions[0], -1),
      ], phoneDay: yesterday);
      await SessionsService.updateFullSession(
        sessions[0].copyWith(name: 'Push renamed'),
      );

      await ProgramsService.deleteSession(sessions[0].id, today: helper.today);

      // Today is the first day of the week: yesterday's has just ended.
      final TrainingWeekSession placed = (await helper.read(
        todayAt: 0,
        phoneDay: yesterday,
      )).currentWeek.on(yesterday).single;
      expect(placed.sessionName, 'Push renamed');
      expect(placed.sessionId, isNull);
      expect(placed.programId, isNull);
    });
  });

  group('refused', () {
    test('an empty goal', () async {
      await expectLater(
        helper.save(<WeeklyGoalPlacement>[]),
        throwsA(
          isA<TrainerBackendRpcException>().having(
            (TrainerBackendRpcException e) => e.message,
            'message',
            contains('at least one session'),
          ),
        ),
      );
    });

    test('more than ten sessions on one day', () async {
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;

      await expectLater(
        helper.save(<WeeklyGoalPlacement>[
          for (int i = 0; i < 11; i++) helper.placement(session, 1),
        ]),
        throwsA(
          isA<TrainerBackendRpcException>().having(
            (TrainerBackendRpcException e) => e.message,
            'message',
            contains('at most ten sessions'),
          ),
        ),
      );
    });

    test('a deleted session, which the server names, and the goal saved before '
        'stays whole', () async {
      final List<ClassicSession> sessions =
          await WeeklyGoalHelper.storedSessions(3);
      final TrainingWeekOverview before = await helper.save(
        <WeeklyGoalPlacement>[helper.placement(sessions[0], 0)],
      );
      await ProgramsService.deleteSession(sessions[1].id, today: helper.today);

      await expectLater(
        helper.save(<WeeklyGoalPlacement>[
          helper.placement(sessions[2], 0),
          helper.placement(sessions[1], 1),
          helper.placement(sessions[1], 2),
        ]),
        throwsA(refusalOf(<int>[sessions[1].id])),
      );
      expect((await helper.read()).toJson(), before.toJson());
    });

    test("another athlete's session, as a missing one", () async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
      addTearDown(
        () => TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser),
      );
      final ClassicSession foreign = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      await TestSetup.signIn(supabase, TestAccounts.premiumUser);
      final ClassicSession own = (await WeeklyGoalHelper.storedSessions(1))
          .single;

      await expectLater(
        helper.save(<WeeklyGoalPlacement>[
          helper.placement(own, 0),
          helper.placement(foreign, 1),
        ]),
        throwsA(refusalOf(<int>[foreign.id])),
      );
    });
  });

  test('the versions of the goal cannot be deleted directly, even by their '
      'athlete: only deletions empty it', () async {
    final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
        .single;
    final TrainingWeekOverview saved = await helper.save(<WeeklyGoalPlacement>[
      helper.placement(session, 0),
    ]);

    await expectLater(
      supabase
          .from('weekly_goal_versions')
          .delete()
          .eq('user_id', supabase.auth.currentUser!.id),
      throwsA(WeeklyGoalHelper.isPermissionDenied),
    );

    expect((await helper.read()).toJson(), saved.toJson());
  });

  group('deleting the account', () {
    test('erases the goal, its versions and the Jokers', () async {
      final int stamp = DateTime.now().millisecondsSinceEpoch;
      final String email = 'weekly-goal-$stamp@trainer.test';
      const String password = 'Weekly-goal-1';
      await supabase.rpc<dynamic>(
        'create_test_user',
        params: <String, dynamic>{
          'p_email': email,
          'p_password': password,
          'p_username': 'goal_${stamp % 1000000000000}',
        },
      );
      await TestSetup.signIn(
        supabase,
        TestAccount(email: email, password: password, userId: '', plan: null),
      );
      bool isDeleted = false;
      addTearDown(() async {
        if (!isDeleted) await AuthService.deleteAccount();
      });
      final ClassicSession session = (await WeeklyGoalHelper.storedSessions(1))
          .single;
      final WeeklyGoalPlacement placement = helper.placement(session, 0);
      await helper.save(<WeeklyGoalPlacement>[placement]);
      await helper.save(<WeeklyGoalPlacement>[placement]);
      Future<int> versionCount() async =>
          (await supabase.from('weekly_goal_versions').select('id')).length;
      expect(await versionCount(), 2);
      await helper.setJokers(<int>[0, 1], JokerReason.vacation);
      Future<int> jokerCount() async =>
          (await supabase.from('jokers').select('day')).length;
      expect(await jokerCount(), 2);

      await AuthService.deleteAccount();
      isDeleted = true;

      // The access token outlives the account: its rows would still be read.
      expect(await versionCount(), 0);
      expect(await jokerCount(), 0);
      expect((await helper.read()).goal, isNull);
      await supabase.auth.signOut();
    });
  });
}
