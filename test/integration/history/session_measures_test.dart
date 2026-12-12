import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/cleanup_helper.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// Integration tests for session measures on recorded sessions:
/// [HistoryService.setSessionLogMeasures], and the measures returned with each
/// log by [HistoryService.fetchUserSessionsLogs] and
/// [AuthService.getProfileWithInitialData].
///
/// Uses [TestAccounts.premiumUser], whose measures consent is granted in
/// [setUpAll]; [TestAccounts.freeUser] plays the other athlete.
void main() {
  late SupabaseClient supabase;

  const SessionMeasures watchMeasures = SessionMeasures(
    activeKcal: 312,
    totalKcal: 405,
    avgHeartRate: 128,
    maxHeartRate: 171,
    heartRateCurve: <int?>[96, 104, null, 131, 171],
    healthWorkoutUuid: '6f1c2a5e-0b7d-4c43-9a2e-3d9a1f0c8b11',
  );

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
    await ProfileService.grantSessionMeasuresConsent(policyVersion: 'test');
  });

  tearDown(() async {
    await CleanupHelper.cleanupUserData(
      supabase,
      supabase.auth.currentUser!.id,
    );
  });

  test('writes every measure and returns them with the log', () async {
    final SessionLog log = await SessionLogHelper.createRecordedSession();

    final SessionLog updated = await HistoryService.setSessionLogMeasures(
      sessionLogId: log.id,
      measures: watchMeasures,
    );

    expect(updated.id, log.id);
    expect(updated.measures?.toJson(), watchMeasures.toJson());

    final SessionLog fromList = await SessionLogHelper.listed(log.id);
    expect(fromList.measures?.toJson(), watchMeasures.toJson());
  });

  test('keeps partial measures, the missing ones read as null', () async {
    final SessionLog log = await SessionLogHelper.createRecordedSession();

    await HistoryService.setSessionLogMeasures(
      sessionLogId: log.id,
      measures: const SessionMeasures(activeKcal: 87),
    );

    final SessionMeasures? measures = (await SessionLogHelper.listed(
      log.id,
    )).measures;
    expect(measures?.activeKcal, 87);
    expect(measures?.totalKcal, isNull);
    expect(measures?.avgHeartRate, isNull);
    expect(measures?.maxHeartRate, isNull);
    expect(measures?.heartRateCurve, isNull);
    expect(measures?.healthWorkoutUuid, isNull);
  });

  test(
    'keeps the first measures once written, later writes change nothing',
    () async {
      final SessionLog log = await SessionLogHelper.createRecordedSession();
      await HistoryService.setSessionLogMeasures(
        sessionLogId: log.id,
        measures: watchMeasures,
      );

      final SessionLog afterSecondWrite =
          await HistoryService.setSessionLogMeasures(
            sessionLogId: log.id,
            measures: const SessionMeasures(activeKcal: 87),
          );

      expect(afterSecondWrite.measures?.toJson(), watchMeasures.toJson());
      expect(
        (await SessionLogHelper.listed(log.id)).measures?.toJson(),
        watchMeasures.toJson(),
      );
    },
  );

  test('returns null measures for a log without any', () async {
    final SessionLog log = await SessionLogHelper.createRecordedSession();

    expect(log.measures, isNull);
    expect((await SessionLogHelper.listed(log.id)).measures, isNull);
  });

  test('returns the measures with the profile\'s recent logs', () async {
    final SessionLog log = await SessionLogHelper.createRecordedSession();
    await HistoryService.setSessionLogMeasures(
      sessionLogId: log.id,
      measures: watchMeasures,
    );

    final Profile profile = await AuthService.getProfileWithInitialData(
      limit: 5,
    );

    final SessionLog fromProfile = profile.sessionLogs.singleWhere(
      (SessionLog l) => l.id == log.id,
    );
    expect(fromProfile.measures?.toJson(), watchMeasures.toJson());
  });

  test('refuses to write on another athlete\'s log', () async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
    final SessionLog othersLog = await SessionLogHelper.createRecordedSession();
    addTearDown(() async {
      await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
      await TestSetup.signIn(supabase, TestAccounts.premiumUser);
    });
    await TestSetup.signIn(supabase, TestAccounts.premiumUser);

    await expectLater(
      HistoryService.setSessionLogMeasures(
        sessionLogId: othersLog.id,
        measures: watchMeasures,
      ),
      throwsA(
        isA<TrainerBackendSessionMeasuresException>().having(
          (TrainerBackendSessionMeasuresException e) => e.code,
          'code',
          TrainerBackendSessionMeasuresErrorCode.sessionLogNotFound,
        ),
      ),
    );
  });

  test('refuses to write without a granted consent', () async {
    final SessionLog log = await SessionLogHelper.createRecordedSession();
    await ProfileService.refuseSessionMeasuresConsent(policyVersion: 'test');
    addTearDown(
      () => ProfileService.grantSessionMeasuresConsent(policyVersion: 'test'),
    );

    await expectLater(
      HistoryService.setSessionLogMeasures(
        sessionLogId: log.id,
        measures: watchMeasures,
      ),
      throwsA(
        isA<TrainerBackendSessionMeasuresException>().having(
          (TrainerBackendSessionMeasuresException e) => e.code,
          'code',
          TrainerBackendSessionMeasuresErrorCode.consentRequired,
        ),
      ),
    );
    expect((await SessionLogHelper.listed(log.id)).measures, isNull);
  });

  test('refuses a direct table write without a granted consent', () async {
    final SessionLog log = await SessionLogHelper.createRecordedSession();
    await ProfileService.refuseSessionMeasuresConsent(policyVersion: 'test');
    addTearDown(
      () => ProfileService.grantSessionMeasuresConsent(policyVersion: 'test'),
    );

    await expectLater(
      supabase
          .from('session_logs')
          .update(<String, dynamic>{'active_kcal': 50})
          .eq('id', log.id),
      throwsA(isA<PostgrestException>()),
    );
  });
}
