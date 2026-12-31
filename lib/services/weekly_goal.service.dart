import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/clients/trainer.api.dart';
import 'package:trainer_backend/exceptions/exceptions.export.dart';
import 'package:trainer_backend/models/goal/past_training_weeks.dart';
import 'package:trainer_backend/models/goal/training_week.dart';
import 'package:trainer_backend/models/goal/weekly_goal.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

/// A service class for the athlete's Objectif de la semaine, their Jokers and
/// the training weeks judged on them.
///
/// The server judges the weeks (ADR 0005 and 0007 in the app repository): no
/// rule is written here.
///
/// In every method, `today` is the date on the athlete's phone, of which only
/// the year, month and day are sent: the server uses it when it is at most
/// one day away from its own date, in Paris, which it takes otherwise.
/// `firstWeekday` is the first day of the week on the phone, from
/// [DateTime.monday] to [DateTime.sunday]; all seven are accepted.
///
/// All methods normalize Supabase errors into [TrainerBackendException]
/// subclasses via [RpcGuard].
class WeeklyGoalService {
  /// The constructor is private to prevent instantiation of the class.
  const WeeklyGoalService._();

  /// A private getter for the Supabase client instance.
  static SupabaseClient get _client => TrainerAPI.client;

  /// Reads the Objectif de la semaine of the signed-in athlete, their current
  /// week, their last four finished weeks, their Semaines de suite and their
  /// Prochaine séance.
  ///
  /// The Jokers are taken into account in every week. A session done beyond
  /// the history the offer of the athlete gives access to comes without its
  /// name nor its note ([TrainingWeekSession.isHidden]), but still counts.
  ///
  /// Without an Objectif de la semaine, the week comes with the sessions done
  /// in it and is not judged ([TrainingWeekVerdict.noGoal]): it is no error.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<TrainingWeekOverview> fetchTrainingWeek({
    required DateTime today,
    required int firstWeekday,
  }) => RpcGuard.run(
    operation: 'fetchTrainingWeek',
    body: () async {
      final dynamic data = await _client.rpc(
        'get_training_week',
        params: <String, dynamic>{
          'p_today': const CalendarDayConverter().toJson(today),
          'p_first_weekday': firstWeekday,
        },
      );
      return TrainingWeekOverview.fromJson(data as Map<String, dynamic>);
    },
  );

  /// Reads the finished weeks older than those of [fetchTrainingWeek], ten per
  /// page, down to the week of the first Objectif de la semaine.
  ///
  /// - [page]: The page to read, from 0: the first one starts just before the
  ///   last week of [TrainingWeekOverview.pastWeeks].
  ///
  /// The weeks are judged and limited by the offer of the athlete as in
  /// [fetchTrainingWeek]. Beyond the last page, and without any older week,
  /// the page is empty: it is no error.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails, for a
  /// negative [page] included.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<PastTrainingWeeks> fetchPastWeeks({
    required int page,
    required DateTime today,
    required int firstWeekday,
  }) => RpcGuard.run(
    operation: 'fetchPastWeeks',
    body: () async {
      final dynamic data = await _client.rpc(
        'get_past_weeks',
        params: <String, dynamic>{
          'p_page_number': page,
          'p_today': const CalendarDayConverter().toJson(today),
          'p_first_weekday': firstWeekday,
        },
      );
      return PastTrainingWeeks.fromJson(data as Map<String, dynamic>);
    },
  );

  /// Saves the whole Objectif de la semaine of the signed-in athlete, all or
  /// nothing.
  ///
  /// - [sessions]: Every session of the goal, one or two per weekday. The
  ///   same session may be placed several times. Two sessions of one weekday
  ///   are sent in the order they were placed.
  ///
  /// Returns the week as [fetchTrainingWeek] reads it, up to date.
  ///
  /// Throws a [TrainerBackendWeeklyGoalException] with
  /// [TrainerBackendWeeklyGoalErrorCode.sessionNotFound] when some of the
  /// sessions do not exist or belong to another athlete; its
  /// [TrainerBackendWeeklyGoalException.sessionIds] tells which.
  /// Throws a [TrainerBackendRpcException] if the RPC call fails otherwise,
  /// for an empty goal or more than two sessions on a weekday included.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<TrainingWeekOverview> setWeeklyGoal({
    required List<WeeklyGoalPlacement> sessions,
    required DateTime today,
    required int firstWeekday,
  }) => RpcGuard.run(
    operation: 'setWeeklyGoal',
    body: () async {
      final dynamic data = await _client.rpc(
        'set_weekly_goal',
        params: <String, dynamic>{
          'p_sessions': <Map<String, dynamic>>[
            for (final WeeklyGoalPlacement session in sessions)
              session.toJson(),
          ],
          'p_today': const CalendarDayConverter().toJson(today),
          'p_first_weekday': firstWeekday,
        },
      );
      return TrainingWeekOverview.fromJson(data as Map<String, dynamic>);
    },
  );

  /// Puts a Joker on every day of [days], changes its reason, or removes it,
  /// all or nothing.
  ///
  /// - [days]: The days to excuse, in the current week, those to come
  ///   included, or in the last four finished ones; at least one, in any
  ///   order. Only the year, month and day are sent.
  /// - [reason]: Why they are excused; it replaces that of a day that already
  ///   has a Joker. `null` removes the Jokers of [days], which the server then
  ///   deletes for good; a day without one is left as it is.
  ///
  /// Returns the week as [fetchTrainingWeek] reads it, up to date, the last
  /// four finished weeks and the Semaines de suite included.
  ///
  /// Throws a [TrainerBackendJokerException] with
  /// [TrainerBackendJokerErrorCode.dayNotAllowed] when some of the days are in
  /// no week allowed; its [TrainerBackendJokerException.days] tells which.
  /// Throws a [TrainerBackendRpcException] if the RPC call fails otherwise,
  /// for an empty list of days included.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<TrainingWeekOverview> setJokers({
    required List<DateTime> days,
    required JokerReason? reason,
    required DateTime today,
    required int firstWeekday,
  }) => RpcGuard.run(
    operation: 'setJokers',
    body: () async {
      final dynamic data = await _client.rpc(
        'set_jokers',
        params: <String, dynamic>{
          'p_days': days.map(const CalendarDayConverter().toJson).toList(),
          'p_reason': reason?.jsonValue,
          'p_today': const CalendarDayConverter().toJson(today),
          'p_first_weekday': firstWeekday,
        },
      );
      return TrainingWeekOverview.fromJson(data as Map<String, dynamic>);
    },
  );
}
