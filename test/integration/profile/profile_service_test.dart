import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// Integration tests for [ProfileService]: the athlete's measures consent.
///
/// Uses [TestAccounts.basicUser] so that withdrawing consent here never races
/// the history suite, which keeps the Premium account's consent granted.
void main() {
  late SupabaseClient supabase;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.basicUser);
  });

  group('session measures consent', () {
    test('records a granted answer with its date and policy version', () async {
      final DateTime before = DateTime.now().toUtc().subtract(
        const Duration(minutes: 1),
      );

      final SessionMeasuresConsent consent =
          await ProfileService.grantSessionMeasuresConsent(
            policyVersion: '2026-12-01',
          );

      expect(consent.status, SessionMeasuresConsentStatus.granted);
      expect(consent.policyVersion, '2026-12-01');
      expect(consent.answeredAt.isAfter(before), isTrue);

      final Profile profile = await AuthService.getProfileWithInitialData(
        limit: 1,
      );
      expect(
        profile.sessionMeasuresConsent?.status,
        SessionMeasuresConsentStatus.granted,
      );
      expect(profile.sessionMeasuresConsent?.policyVersion, '2026-12-01');
      expect(profile.sessionMeasuresConsent?.answeredAt, consent.answeredAt);
    });

    test('records a refused answer with its date and policy version', () async {
      final SessionMeasuresConsent consent =
          await ProfileService.refuseSessionMeasuresConsent(
            policyVersion: '2026-12-01',
          );

      expect(consent.status, SessionMeasuresConsentStatus.refused);
      expect(consent.policyVersion, '2026-12-01');

      final Profile profile = await AuthService.getProfileWithInitialData(
        limit: 1,
      );
      expect(
        profile.sessionMeasuresConsent?.status,
        SessionMeasuresConsentStatus.refused,
      );
      expect(profile.sessionMeasuresConsent?.answeredAt, consent.answeredAt);
    });

    test('keeps every answer in the consent journal, oldest first', () async {
      final SessionMeasuresConsent granted =
          await ProfileService.grantSessionMeasuresConsent(
            policyVersion: '2026-12-01',
          );
      final SessionMeasuresConsent withdrawn =
          await ProfileService.withdrawSessionMeasuresConsent(
            policyVersion: '2026-12-02',
          );

      final List<Map<String, dynamic>> journal = await supabase
          .from('session_measures_consent_events')
          .select('status, answered_at, policy_version')
          .gte('answered_at', granted.answeredAt.toIso8601String())
          .order('id', ascending: true);

      expect(
        journal
            .map(
              (Map<String, dynamic> row) =>
                  SessionMeasuresConsent.fromJson(row),
            )
            .map(
              (SessionMeasuresConsent c) =>
                  (c.status, c.answeredAt, c.policyVersion),
            )
            .toList(),
        <(SessionMeasuresConsentStatus, DateTime, String)>[
          (
            SessionMeasuresConsentStatus.granted,
            granted.answeredAt,
            '2026-12-01',
          ),
          (
            SessionMeasuresConsentStatus.refused,
            withdrawn.answeredAt,
            '2026-12-02',
          ),
        ],
      );
    });

    test(
      'withdrawing erases the account\'s measures, not another athlete\'s',
      () async {
        const SessionMeasures measures = SessionMeasures(
          activeKcal: 250,
          avgHeartRate: 120,
          heartRateCurve: <int?>[100, null, 140],
        );

        // Another athlete keeps measures of their own.
        await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
        await ProfileService.grantSessionMeasuresConsent(policyVersion: 'test');
        final SessionLog othersLog =
            await SessionLogHelper.createRecordedSession();
        await HistoryService.setSessionLogMeasures(
          sessionLogId: othersLog.id,
          measures: measures,
        );
        addTearDown(() async {
          await TestSetup.signInAndCleanup(supabase, TestAccounts.freeUser);
          await TestSetup.signInAndCleanup(supabase, TestAccounts.basicUser);
        });

        await TestSetup.signIn(supabase, TestAccounts.basicUser);
        await ProfileService.grantSessionMeasuresConsent(policyVersion: 'test');
        final SessionLog ownLog =
            await SessionLogHelper.createRecordedSession();
        await HistoryService.setSessionLogMeasures(
          sessionLogId: ownLog.id,
          measures: measures,
        );

        final SessionMeasuresConsent consent =
            await ProfileService.withdrawSessionMeasuresConsent(
              policyVersion: 'test',
            );

        expect(consent.status, SessionMeasuresConsentStatus.refused);
        expect((await SessionLogHelper.listed(ownLog.id)).measures, isNull);

        await TestSetup.signIn(supabase, TestAccounts.freeUser);
        expect(
          (await SessionLogHelper.listed(othersLog.id)).measures?.toJson(),
          measures.toJson(),
        );
      },
    );
  });
}
