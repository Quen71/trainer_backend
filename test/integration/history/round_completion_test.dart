import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_session_logs.dart';
import '../../helpers/session_log_helper.dart';
import '../test_setup.dart';

/// Each recorded round says whether it was completed: only the last round of
/// an AMRAP, EMOM or HIIT session can be unfinished. Rounds sent without it
/// read as completed.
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

  List<bool> completions(SessionLog log) => (log as AmrapSessionLog).rounds
      .map((RoundLog<AmrapExerciseLog> r) => r.isCompleted)
      .toList();

  test('an unfinished last round is kept and read back as such, in the detail and the list', () async {
    final AmrapSession session = await SessionLogHelper.storedAmrapSession();

    final CreateSessionLogResponse response =
        await HistoryService.createSessionLog(
          TestSessionLogs.createAmrapSessionLog(
            sessionId: session.id,
            sessionExerciseId: session.exercises.first.id,
            lastRoundCompleted: false,
          ),
        );

    expect(completions(response.sessionLog), <bool>[true, true, false]);
    expect(
      completions(await SessionLogHelper.listed(response.sessionLog.id)),
      <bool>[true, true, false],
    );
  });

  test('a round sent without is_completed reads as completed', () async {
    final AmrapSession session = await SessionLogHelper.storedAmrapSession();
    final Map<String, dynamic> sent = TestSessionLogs.createAmrapSessionLog(
      sessionId: session.id,
      sessionExerciseId: session.exercises.first.id,
      roundCount: 1,
    ).toJson();
    for (final dynamic round in sent['rounds'] as List<dynamic>) {
      (round as Map<String, dynamic>).remove('is_completed');
    }

    final CreateSessionLogResponse response =
        await SessionLogHelper.recordAsSent(sent);

    expect(
      completions(await SessionLogHelper.listed(response.sessionLog.id)),
      <bool>[true],
    );
  });
}
