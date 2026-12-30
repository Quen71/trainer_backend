import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/clients/trainer.api.dart';
import 'package:trainer_backend/trainer_backend.dart';

import '../fixtures/test_accounts.dart';

/// Does what no call of the app can: writes goals and Jokers dated in the past,
/// and erases them after a test.
///
/// It is the only place that reads the key `TEST_SERVICE_ROLE_KEY` of the test
/// project, which bypasses every rule of access. It only touches the goals and
/// Jokers of the test account signed in, and only writes them before today:
/// everything else goes through the services of the package.
class ServiceRoleHelper {
  ServiceRoleHelper._();

  static const String _keyName = 'TEST_SERVICE_ROLE_KEY';

  static final SupabaseClient _admin = SupabaseClient(
    _env('TEST_BASE_URL'),
    _env(_keyName),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );

  /// Reads [name] from `unit-test.env`; its value never appears in an error.
  static String _env(String name) {
    final String value = dotenv.env[name] ?? Platform.environment[name] ?? '';
    if (value.isEmpty) {
      throw StateError(
        'Missing $name in unit-test.env: the tests on the weekly goal need it '
        'to write goals and Jokers dated in the past, and to erase them. See '
        '"Environment variables" in test/README.md.',
      );
    }
    return value;
  }

  /// The test account signed in, the only one this class touches.
  static String get _userId {
    final User? user = TrainerAPI.client.auth.currentUser;
    final Set<String> testEmails = <String>{
      TestAccounts.freeUser.email,
      TestAccounts.basicUser.email,
      TestAccounts.premiumUser.email,
    };
    if (user == null || !testEmails.contains(user.email)) {
      throw StateError('The service key only serves the test accounts.');
    }
    return user.id;
  }

  static String _pastDay(DateTime day, DateTime today) {
    if (!day.isBefore(today)) {
      throw ArgumentError.value(
        day,
        'day',
        'The service key only writes in the past: use WeeklyGoalService',
      );
    }
    return const CalendarDayConverter().toJson(day);
  }

  /// Saves [sessions], in this order, as a version of the goal dated
  /// [savedOn], every session placed at [placedAt], a moment of a passed day.
  /// Without any session, the goal was emptied.
  static Future<void> saveGoal(
    List<WeeklyGoalPlacement> sessions, {
    required DateTime savedOn,
    required DateTime placedAt,
    required DateTime today,
  }) async {
    final String userId = _userId;
    final String savedOnDay = _pastDay(savedOn, today);
    final String placedOnDay = _pastDay(placedAt, today);
    // Read as the athlete, who only sees their own.
    final Map<int, Map<String, dynamic>> names = <int, Map<String, dynamic>>{
      for (final Map<String, dynamic> row
          in await TrainerAPI.client
              .from('sessions')
              .select('id, name, programs(name)')
              .inFilter('id', <int>[
                for (final WeeklyGoalPlacement s in sessions) s.sessionId,
              ]))
        row['id'] as int: row,
    };
    final Map<String, dynamic> version = await _admin
        .from('weekly_goal_versions')
        .insert(<String, dynamic>{'user_id': userId, 'saved_on': savedOnDay})
        .select('id')
        .single();
    if (sessions.isEmpty) return;
    await _admin.from('weekly_goal_sessions').insert(<Map<String, dynamic>>[
      for (final (int index, WeeklyGoalPlacement s) in sessions.indexed)
        <String, dynamic>{
          'version_id': version['id'],
          'position': index + 1,
          'weekday': s.weekday,
          'session_id': s.sessionId,
          'session_name': names[s.sessionId]!['name'],
          'program_name':
              (names[s.sessionId]!['programs'] as Map<String, dynamic>)['name'],
          'placed_on': placedOnDay,
          'placed_at': placedAt.toUtc().toIso8601String(),
        },
    ]);
  }

  /// Puts a Joker with [reason] on [day].
  static Future<void> saveJoker(
    DateTime day, {
    required JokerReason reason,
    required DateTime today,
  }) => _admin.from('jokers').insert(<String, dynamic>{
    'user_id': _userId,
    'day': _pastDay(day, today),
    'reason': reason.jsonValue,
  });

  /// Erases every version of the goal and every Joker of the athlete.
  ///
  /// Reads them as the athlete first: without any, the key is not needed, so
  /// the tests that save no goal run without it.
  static Future<void> eraseGoalsAndJokers() async {
    for (final String table in <String>['weekly_goal_versions', 'jokers']) {
      final List<Map<String, dynamic>> rows = await TrainerAPI.client
          .from(table)
          .select('user_id')
          .limit(1);
      if (rows.isEmpty) continue;
      await _admin.from(table).delete().eq('user_id', _userId);
    }
  }
}
