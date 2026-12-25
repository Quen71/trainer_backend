import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../../fixtures/test_session_logs.dart';
import '../../helpers/records_helper.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// Each recorded session keeps its local day: the date on the athlete's phone
/// when the session really started, sent by the app and never derived again
/// (ADR 0006 in the app repository).
///
/// Uses [TestAccounts.premiumUser] to avoid subscription limit interference.
void main() {
  late SupabaseClient supabase;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  tearDown(() async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  /// A 40-minute Classic session of a stored program session, starting at
  /// [startedAt], with [localDay] as sent by the phone.
  Future<ClassicSessionLog> sessionStarting(
    DateTime startedAt, {
    DateTime? localDay,
  }) async {
    final ClassicSession session =
        await SessionLogHelper.storedSession<ClassicSession>(
          TestPrograms.createSimpleProgram().sessions.first,
        );
    return TestSessionLogs.createClassicSessionLog(
      sessionId: session.id,
      sessionExerciseId: session.exercises.first.id,
    ).copyWith(
      startedAt: startedAt,
      endedAt: startedAt.add(const Duration(minutes: 40)),
      localDay: localDay,
    );
  }

  test('the day sent is kept, and every read of the note returns it', () async {
    final SessionLog recorded = (await HistoryService.createSessionLog(
      await sessionStarting(
        DateTime.utc(2026, 12, 15, 10),
        localDay: DateTime(2026, 12, 15),
      ),
    )).sessionLog;

    final DateTime day = DateTime(2026, 12, 15);
    expect(recorded.localDay, day, reason: 'response of the recording');
    expect(
      (await SessionLogHelper.listed(recorded.id)).localDay,
      day,
      reason: 'Notes list',
    );
    expect(
      (await HistoryService.fetchSessionLogWithRecords(recorded.id))
          .sessionLog
          .localDay,
      day,
      reason: 'detail',
    );
    expect(
      (await AuthService.getProfileWithInitialData(limit: 5)).sessionLogs
          .singleWhere((SessionLog l) => l.id == recorded.id)
          .localDay,
      day,
      reason: 'profile',
    );
  });

  test('the day sent is kept when it is neither the day of started_at nor that '
      'of the recording', () async {
    // Started on Sunday 13 at 23:50 in Paris with a 15-minute pause:
    // started_at, the end minus the active time, falls on Monday 14.
    final SessionLog recorded = (await HistoryService.createSessionLog(
      await sessionStarting(
        DateTime.utc(2026, 12, 13, 23, 5),
        localDay: DateTime(2026, 12, 13),
      ),
    )).sessionLog;

    expect(
      (await SessionLogHelper.listed(recorded.id)).localDay,
      DateTime(2026, 12, 13),
    );
  });

  test('a session sent without a day, as the installed app does, takes the day '
      'of its start in Paris', () async {
    // 23:30 UTC is already the next day in Paris, in winter (UTC+1); 22:30
    // UTC is too, in summer only (UTC+2).
    for (final (DateTime startedAt, DateTime parisDay)
        in <(DateTime, DateTime)>[
          (DateTime.utc(2026, 12, 14, 23, 30), DateTime(2026, 12, 15)),
          (DateTime.utc(2026, 12, 14, 22, 30), DateTime(2026, 12, 14)),
          (DateTime.utc(2026, 7, 14, 22, 30), DateTime(2026, 7, 15)),
        ]) {
      final Map<String, dynamic> sent = (await sessionStarting(
        startedAt,
      )).toJson()..remove('local_day');

      final SessionLog recorded = (await SessionLogHelper.recordAsSent(sent))
          .sessionLog;

      expect(recorded.localDay, parisDay, reason: '$startedAt');
    }
  });

  group('records content', () {
    // The session that beats the note started on Sunday 13 at 23:50 in Paris
    // with a 15-minute pause: its started_at falls on Monday 14.
    final DateTime beatenOn = DateTime.utc(2026, 12, 13, 23, 5);
    final DateTime beatenDay = DateTime(2026, 12, 13);

    test('each bar of the histogram, and what has beaten a record or a progress since, come with the day kept with their session', () async {
      final ClassicSession session =
          await SessionLogHelper.storedSession<ClassicSession>(
            TestPrograms.createClassicSession(
              name: 'Classic Session',
              orderInProgram: 0,
            ),
          );
      Future<CreateSessionLogResponse> record(
        DateTime on,
        DateTime localDay,
        double weight,
      ) => RecordsHelper.recordClassic(
        session,
        on: on,
        localDay: localDay,
        places: <List<SetLog>>[
          RecordsHelper.sets(<(double, int)>[(weight, 5)]),
        ],
      );
      await record(DateTime.utc(2026, 12, 9, 10), DateTime(2026, 12, 9), 80);
      final CreateSessionLogResponse recorded = await record(
        DateTime.utc(2026, 12, 11, 23, 5),
        DateTime(2026, 12, 11),
        85,
      );
      final CreateSessionLogResponse later = await record(
        beatenOn,
        beatenDay,
        90,
      );

      final ExerciseRecords exercise =
          (await HistoryService.fetchSessionLogWithRecords(
            recorded.sessionLog.id,
          )).records.exercises.single;

      expect(
        exercise.histogram.sessions.map((LoadHistogramSession s) => s.localDay),
        <DateTime>[DateTime(2026, 12, 9), DateTime(2026, 12, 11), beatenDay],
      );
      for (final (String verdict, BeatenSince? beaten)
          in <(String, BeatenSince?)>[
            ('record', exercise.records.single.beatenSince),
            ('since last time', exercise.sinceLastTime!.beatenSince),
          ]) {
        expect(beaten!.sessionLogId, later.sessionLog.id, reason: verdict);
        expect(beaten.localDay, beatenDay, reason: verdict);
      }
    });

    test('what has beaten an AMRAP score since comes with the day kept with its session', () async {
      final AmrapSession session = await SessionLogHelper.storedAmrapSession();
      Future<CreateSessionLogResponse> score(
        DateTime on,
        DateTime localDay,
        int rounds,
      ) => RecordsHelper.recordAmrap(
        session,
        on: on,
        localDay: localDay,
        rounds: List<List<int?>>.filled(rounds, <int?>[15]),
      );
      await score(DateTime.utc(2026, 12, 9, 10), DateTime(2026, 12, 9), 2);
      final CreateSessionLogResponse recorded = await score(
        DateTime.utc(2026, 12, 11, 10),
        DateTime(2026, 12, 11),
        3,
      );
      final CreateSessionLogResponse later = await score(
        beatenOn,
        beatenDay,
        4,
      );

      final AmrapScore amrapScore =
          (await HistoryService.fetchSessionLogWithRecords(
            recorded.sessionLog.id,
          )).records.amrapScore!;

      for (final (String verdict, AmrapScoreBeatenSince? beaten)
          in <(String, AmrapScoreBeatenSince?)>[
            ('record', amrapScore.record!.beatenSince),
            ('since last time', amrapScore.sinceLastTime!.beatenSince),
          ]) {
        expect(beaten!.sessionLogId, later.sessionLog.id, reason: verdict);
        expect(beaten.localDay, beatenDay, reason: verdict);
      }
    });
  });
}
