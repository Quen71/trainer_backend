import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/history/exercise_log.dart';
import 'package:trainer_backend/models/history/round_log.dart';
import 'package:trainer_backend/models/history/session_log.dart';
import 'package:trainer_backend/models/training/enums/session_style.dart';
import 'package:trainer_backend/models/training/exercise.dart';
import 'package:trainer_backend/models/training/parameters/exercise_parameters.dart';
import 'package:trainer_backend/models/training/program.dart';
import 'package:trainer_backend/models/training/session.dart';
import 'package:trainer_backend/services/history.service.dart';
import 'package:trainer_backend/services/programs.service.dart';

import '../fixtures/store_screenshot_programs.dart';
import '../fixtures/test_accounts.dart';
import '../integration/test_setup.dart';

/// Wipes the premium account, then seeds store-screenshot data.
///
/// Uses [TestAccounts.premiumUser] from `unit-test.env`
/// (typically `test-premium@trainer.app`).
///
/// Deletes every program, session log and custom exercise on that account,
/// including pagination seeds, then creates the catalog in
/// [StoreScreenshotPrograms]: realistic programs of every session type and
/// style, plus twenty history logs (four pages of five).
///
/// Run from the `trainer_backend` package root:
///
/// ```bash
/// fvm flutter test test/tools/seed_store_screenshots_test.dart
/// ```
///
/// Running the integration suite afterwards wipes this account again.
///
/// Default page size of [HistoryService.fetchUserSessionsLogs].
const int _kHistoryPageSize = 5;
const Duration _kPause = Duration(milliseconds: 200);

void main() {
  test(
    'seed premium account with store-screenshot programs and history',
    () async {
      _assertCatalogIsConsistent();

      final SupabaseClient supabase = await TestSetup.initializeSupabase();
      final TestAccount account = TestAccounts.premiumUser;
      expect(
        account.email,
        isNotEmpty,
        reason: 'Set TEST_PREMIUM_EMAIL in unit-test.env',
      );

      debugPrint('Signing in as ${account.email} and wiping existing data…');
      await _signIn(supabase, account);
      await _wipeAccount(supabase);

      expect(await _countPrograms(), 0);

      final List<Program> created = await _createPrograms();
      await _markFavorites(created);
      final int logCount = await _createHistory(created);

      final List<Program> programs = await _fetchAllPrograms();
      final List<SessionLog> firstPage =
          await HistoryService.fetchUserSessionsLogs(page: 0);
      final List<SessionLog> lastFullPage =
          await HistoryService.fetchUserSessionsLogs(page: 3);
      final List<SessionLog> afterLastPage =
          await HistoryService.fetchUserSessionsLogs(page: 4);

      debugPrint(
        'Done. ${programs.length} program(s), $logCount history log(s). '
        'Re-login in the app. First history row: '
        '${firstPage.first.programName} — ${firstPage.first.name}.',
      );

      expect(programs, hasLength(StoreScreenshotPrograms.catalog().length));
      expect(programs.first.name, StoreScreenshotPrograms.strength);
      expect(programs.first.sessions, hasLength(6));
      expect(
        programs.where((Program program) => program.isFavorite),
        hasLength(StoreScreenshotPrograms.favoriteNames.length),
      );
      expect(logCount, StoreScreenshotPrograms.history.length);
      expect(firstPage, hasLength(_kHistoryPageSize));
      expect(firstPage.first.name, StoreScreenshotPrograms.pushA);
      expect(firstPage.first.programName, StoreScreenshotPrograms.strength);
      expect(lastFullPage, hasLength(_kHistoryPageSize));
      expect(afterLastPage, isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 20)),
  );
}

Future<void> _signIn(SupabaseClient supabase, TestAccount account) async {
  final User? currentUser = supabase.auth.currentUser;
  if (currentUser?.email != account.email) {
    await supabase.auth.signInWithPassword(
      email: account.email,
      password: account.password,
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}

/// Deletes the account piece by piece.
///
/// A single `DELETE` of every program times out once the account holds the
/// pagination seed (thousands of sessions and exercises).
Future<void> _wipeAccount(SupabaseClient supabase) async {
  final String userId = supabase.auth.currentUser!.id;
  await _deleteSessionLogs(supabase, userId);

  while (true) {
    final List<Map<String, dynamic>> programs = await supabase
        .from('programs')
        .select('id, name')
        .eq('user_id', userId)
        .limit(1);
    if (programs.isEmpty) {
      break;
    }
    final int programId = (programs.first['id'] as num).toInt();
    final String name = programs.first['name'] as String;
    await _deleteProgramSessions(supabase, programId, name);
    await supabase.from('programs').delete().eq('id', programId);
    debugPrint('Removed program "$name".');
    await Future<void>.delayed(_kPause);
  }

  await supabase.from('exercises').delete().eq('user_id', userId);
  await supabase
      .from('subscription_limit_events')
      .delete()
      .eq('user_id', userId);
  debugPrint('Account wiped.');
}

Future<void> _deleteProgramSessions(
  SupabaseClient supabase,
  int programId,
  String programName,
) async {
  const int batchSize = 5;
  while (true) {
    final List<Map<String, dynamic>> sessions = await supabase
        .from('sessions')
        .select('id')
        .eq('program_id', programId)
        .limit(batchSize);
    if (sessions.isEmpty) {
      break;
    }
    final List<int> ids = sessions
        .map((Map<String, dynamic> row) => (row['id'] as num).toInt())
        .toList();
    await supabase.from('sessions').delete().inFilter('id', ids);
    debugPrint('Removed ${ids.length} session(s) from "$programName".');
    await Future<void>.delayed(const Duration(milliseconds: 80));
  }
}

Future<void> _deleteSessionLogs(SupabaseClient supabase, String userId) async {
  const int batchSize = 20;
  while (true) {
    final List<Map<String, dynamic>> rows = await supabase
        .from('session_logs')
        .select('id')
        .eq('user_id', userId)
        .limit(batchSize);
    if (rows.isEmpty) {
      break;
    }
    final List<int> ids = rows
        .map((Map<String, dynamic> row) => (row['id'] as num).toInt())
        .toList();
    await supabase.from('session_logs').delete().inFilter('id', ids);
    debugPrint('Removed ${ids.length} session log(s).');
    await Future<void>.delayed(_kPause);
  }
}

int _exerciseCount(Session session) {
  switch (session) {
    case final ClassicSession classic:
      return classic.exercises.length;
    case final AmrapSession amrap:
      return amrap.exercises.length;
    case final EmomSession emom:
      return emom.exercises.length;
    case final HiitSession hiit:
      return hiit.exercises.length;
  }
}

void _assertCatalogIsConsistent() {
  final List<Program> programs = StoreScreenshotPrograms.catalog();
  final Set<String> programNames = programs
      .map((Program program) => program.name)
      .toSet();
  expect(programNames, hasLength(programs.length));

  for (final Program program in programs) {
    final Set<String> sessionNames = program.sessions
        .map((Session session) => session.name)
        .toSet();
    expect(
      sessionNames,
      hasLength(program.sessions.length),
      reason: program.name,
    );
    for (final Session session in program.sessions) {
      expect(
        _exerciseCount(session),
        greaterThan(0),
        reason: '${program.name} / ${session.name}',
      );
    }
  }

  for (final StoreScreenshotWorkout workout
      in StoreScreenshotPrograms.history) {
    expect(workout.daysAgo, greaterThan(0));
    final Program program = programs.firstWhere(
      (Program candidate) => candidate.name == workout.programName,
      orElse: () => fail('Unknown program "${workout.programName}"'),
    );
    expect(
      program.sessions.map((Session session) => session.name),
      contains(workout.sessionName),
      reason: '${workout.programName} / ${workout.sessionName}',
    );
  }

  for (final String name in StoreScreenshotPrograms.favoriteNames) {
    expect(programNames, contains(name));
  }
}

Future<List<Program>> _createPrograms() async {
  final List<Program> blueprints = StoreScreenshotPrograms.catalog().reversed
      .toList();
  final List<Program> created = <Program>[];
  for (final Program blueprint in blueprints) {
    final Program program = await ProgramsService.createFullProgram(blueprint);
    created.add(program);
    debugPrint(
      'Created program ${program.id}: ${program.name} — '
      '${program.sessions.length} sessions',
    );
    await Future<void>.delayed(_kPause);
  }
  return created;
}

Future<void> _markFavorites(List<Program> programs) async {
  for (final String name in StoreScreenshotPrograms.favoriteNames) {
    final Program program = programs.firstWhere(
      (Program candidate) => candidate.name == name,
    );
    await ProgramsService.addProgramToFavorites(program.id);
    debugPrint('Favorited "${program.name}".');
    await Future<void>.delayed(_kPause);
  }
}

Future<int> _createHistory(List<Program> programs) async {
  final List<StoreScreenshotWorkout> chronological =
      List<StoreScreenshotWorkout>.of(StoreScreenshotPrograms.history)..sort(
        (StoreScreenshotWorkout a, StoreScreenshotWorkout b) =>
            b.daysAgo.compareTo(a.daysAgo),
      );

  for (final StoreScreenshotWorkout workout in chronological) {
    final Program program = programs.firstWhere(
      (Program candidate) => candidate.name == workout.programName,
    );
    final Session session = program.sessions.firstWhere(
      (Session candidate) => candidate.name == workout.sessionName,
    );
    final DateTime startedAt = _startedAt(workout);
    await HistoryService.createSessionLog(_sessionLog(session, startedAt));
    debugPrint(
      'Logged ${workout.programName} / ${workout.sessionName} '
      'on ${startedAt.toIso8601String()}.',
    );
    await Future<void>.delayed(_kPause);
  }
  return chronological.length;
}

DateTime _startedAt(StoreScreenshotWorkout workout) {
  final DateTime now = DateTime.now();
  return DateTime(
    now.year,
    now.month,
    now.day - workout.daysAgo,
    workout.hour,
    workout.minute,
  );
}

SessionLog _sessionLog(Session session, DateTime startedAt) {
  final DateTime endedAt = startedAt.add(_durationOf(session));
  switch (session) {
    case final ClassicSession classic:
      return _classicLog(classic, startedAt, endedAt);
    case final AmrapSession amrap:
      return _amrapLog(amrap, startedAt, endedAt);
    case final EmomSession emom:
      return _emomLog(emom, startedAt, endedAt);
    case final HiitSession hiit:
      return _hiitLog(hiit, startedAt, endedAt);
  }
}

Duration _durationOf(Session session) {
  switch (session) {
    case final ClassicSession classic:
      switch (classic.style) {
        case SessionStyle.stretchingMobility:
          return const Duration(minutes: 22);
        case SessionStyle.bodyweight:
          return const Duration(minutes: 38);
        case SessionStyle.weights:
          return const Duration(minutes: 62);
      }
    case final AmrapSession amrap:
      return amrap.duration;
    case final EmomSession emom:
      return Duration(minutes: emom.roundNumber);
    case final HiitSession hiit:
      final int secondsPerRound = hiit.exercises.fold<int>(
        0,
        (int total, HiitExercise exercise) =>
            total +
            exercise.templateParameters.effortDuration.inSeconds +
            exercise.templateParameters.restDuration.inSeconds,
      );
      return Duration(seconds: secondsPerRound * hiit.roundNumber);
  }
}

ClassicSessionLog _classicLog(
  ClassicSession session,
  DateTime startedAt,
  DateTime endedAt,
) => ClassicSessionLog.forCreation(
  sessionId: session.id,
  name: session.name,
  startedAt: startedAt,
  endedAt: endedAt,
  localDay: startedAt,
  rounds: <RoundLog<ClassicExerciseLog>>[
    RoundLog<ClassicExerciseLog>.forCreation(
      roundNumber: 1,
      exercises: <ClassicExerciseLog>[
        for (final ClassicExercise exercise in session.exercises)
          ClassicExerciseLog.forCreation(
            sessionExerciseId: exercise.id,
            orderInRoundLog: exercise.orderInSession,
            sets: <SetLog>[
              for (final ClassicExerciseSet set
                  in exercise.templateParameters.sets)
                SetLog(
                  number: set.orderInExercise + 1,
                  weight: set.weight,
                  reps: set.repsNumber,
                  restDuration: set.restDuration,
                ),
            ],
          ),
      ],
    ),
  ],
);

AmrapSessionLog _amrapLog(
  AmrapSession session,
  DateTime startedAt,
  DateTime endedAt,
) {
  final int rounds = _completedAmrapRounds(session);
  return AmrapSessionLog.forCreation(
    sessionId: session.id,
    name: session.name,
    startedAt: startedAt,
    endedAt: endedAt,
    localDay: startedAt,
    rounds: List<RoundLog<AmrapExerciseLog>>.generate(
      rounds,
      (int roundIndex) => RoundLog<AmrapExerciseLog>.forCreation(
        roundNumber: roundIndex + 1,
        exercises: <AmrapExerciseLog>[
          for (final AmrapExercise exercise in session.exercises)
            AmrapExerciseLog.forCreation(
              sessionExerciseId: exercise.id,
              orderInRoundLog: exercise.orderInSession,
              repsNumber: exercise.templateParameters.repsNumber,
              weight: exercise.templateParameters.weight,
            ),
        ],
      ),
    ),
  );
}

int _completedAmrapRounds(AmrapSession session) {
  final int minutes = session.duration.inMinutes;
  if (minutes >= 20) {
    return 7;
  }
  if (minutes >= 15) {
    return 6;
  }
  if (minutes >= 12) {
    return 5;
  }
  return 4;
}

EmomSessionLog _emomLog(
  EmomSession session,
  DateTime startedAt,
  DateTime endedAt,
) => EmomSessionLog.forCreation(
  sessionId: session.id,
  name: session.name,
  startedAt: startedAt,
  endedAt: endedAt,
  localDay: startedAt,
  rounds: List<RoundLog<EmomExerciseLog>>.generate(
    session.roundNumber,
    (int roundIndex) => RoundLog<EmomExerciseLog>.forCreation(
      roundNumber: roundIndex + 1,
      exercises: <EmomExerciseLog>[
        for (final EmomExercise exercise in session.exercises)
          EmomExerciseLog.forCreation(
            sessionExerciseId: exercise.id,
            orderInRoundLog: exercise.orderInSession,
            duration: exercise.templateParameters.duration,
            repsNumber: exercise.templateParameters.repsNumber,
            weight: exercise.templateParameters.weight,
          ),
      ],
    ),
  ),
);

HiitSessionLog _hiitLog(
  HiitSession session,
  DateTime startedAt,
  DateTime endedAt,
) => HiitSessionLog.forCreation(
  sessionId: session.id,
  name: session.name,
  startedAt: startedAt,
  endedAt: endedAt,
  localDay: startedAt,
  rounds: List<RoundLog<HiitExerciseLog>>.generate(
    session.roundNumber,
    (int roundIndex) => RoundLog<HiitExerciseLog>.forCreation(
      roundNumber: roundIndex + 1,
      exercises: <HiitExerciseLog>[
        for (final HiitExercise exercise in session.exercises)
          HiitExerciseLog.forCreation(
            sessionExerciseId: exercise.id,
            orderInRoundLog: exercise.orderInSession,
            effortDuration: exercise.templateParameters.effortDuration,
            restDuration: exercise.templateParameters.restDuration,
            weight: exercise.templateParameters.weight,
          ),
      ],
    ),
  ),
);

Future<List<Program>> _fetchAllPrograms() async {
  final List<Program> all = <Program>[];
  int page = 0;
  const int pageSize = 10;
  while (true) {
    final List<Program> batch = await ProgramsService.fetchUserPrograms(
      page: page,
      pageSize: pageSize,
    );
    if (batch.isEmpty) {
      break;
    }
    all.addAll(batch);
    if (batch.length < pageSize) {
      break;
    }
    page++;
  }
  return all;
}

Future<int> _countPrograms() async {
  final List<Program> programs = await _fetchAllPrograms();
  return programs.length;
}
