import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/clients/trainer.api.dart';
import 'package:trainer_backend/exceptions/exceptions.export.dart';
import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';
import 'package:trainer_backend/models/history/latest_training.dart';
import 'package:trainer_backend/models/history/session_log.dart';
import 'package:trainer_backend/models/history/session_log_with_records.dart';
import 'package:trainer_backend/models/history/session_measures.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

/// A service class for managing user training history.
///
/// This class provides methods to interact with the user's session logs,
/// allowing for the creation and retrieval of training session data.
/// It communicates with the Supabase backend via RPC (Remote Procedure Calls).
///
/// All methods normalize Supabase errors into [TrainerBackendException]
/// subclasses via [RpcGuard]. Generic Postgres failures become
/// [TrainerBackendRpcException]; network failures become
/// [TrainerBackendNetworkException]; and any remaining errors become
/// [TrainerBackendUnknownException].
class HistoryService {
  /// The constructor is private to prevent instantiation of the class.
  const HistoryService._();

  /// A private getter for the Supabase client instance.
  static SupabaseClient get _client => TrainerAPI.client;

  /// Creates a new session log in the database.
  ///
  /// - [sessionLog]: A [SessionLog] object containing the details of the
  ///   completed training session.
  ///
  /// Returns a [Future] that completes with a [CreateSessionLogResponse]
  /// containing both the created log and a preview of the updated session.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails (e.g. session
  /// not found or access denied).
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<CreateSessionLogResponse> createSessionLog(
    SessionLog sessionLog,
  ) => RpcGuard.run(
    operation: 'createSessionLog',
    body: () async {
      final dynamic data = await _client.rpc(
        'create_session_log',
        params: <String, dynamic>{'session_log_data': sessionLog.toJson()},
      );
      return CreateSessionLogResponse.fromJson(data as Map<String, dynamic>);
    },
  );

  /// Completes a recorded session log with its session measures, after the
  /// fact.
  ///
  /// The call carries the whole set of measures: a measure left `null` in
  /// [measures] is stored as `null` (an iPhone without a watch sends
  /// [SessionMeasures.activeKcal] only).
  ///
  /// Measures are frozen once written: if the log already has measures, they
  /// are kept unchanged and the log is returned as stored, so a retry or a
  /// late catch-up is harmless. A log whose measures were erased by a consent
  /// withdrawal can be written again.
  ///
  /// - [sessionLogId]: The ID of a session log of the signed-in athlete.
  /// - [measures]: The measures to keep with the log.
  ///
  /// Returns the [SessionLog] as stored, carrying its [SessionLog.measures].
  ///
  /// Throws a [TrainerBackendSessionMeasuresException] with
  /// [TrainerBackendSessionMeasuresErrorCode.consentRequired] when the
  /// athlete's measures consent is not granted, or
  /// [TrainerBackendSessionMeasuresErrorCode.sessionLogNotFound] when the log
  /// does not exist or belongs to another athlete.
  /// Throws a [TrainerBackendRpcException] if the RPC call fails otherwise.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<SessionLog> setSessionLogMeasures({
    required int sessionLogId,
    required SessionMeasures measures,
  }) => RpcGuard.run(
    operation: 'setSessionLogMeasures',
    body: () async {
      final dynamic data = await _client.rpc(
        'set_session_log_measures',
        params: <String, dynamic>{
          'p_session_log_id': sessionLogId,
          'p_active_kcal': measures.activeKcal,
          'p_total_kcal': measures.totalKcal,
          'p_avg_heart_rate': measures.avgHeartRate,
          'p_max_heart_rate': measures.maxHeartRate,
          'p_heart_rate_curve': measures.heartRateCurve,
          'p_health_workout_uuid': measures.healthWorkoutUuid,
        },
      );
      return SessionLog.fromJson(data as Map<String, dynamic>);
    },
  );

  /// Reads a note of the signed-in athlete with its records content, in one
  /// call, as the detail of a note asks for it each time it opens.
  ///
  /// The content is computed by the server at the date of the session; each
  /// verdict carries whether a later session has beaten it since
  /// (« de l'époque »). Nothing is cached: call it on each opening.
  ///
  /// - [sessionLogId]: The ID of a session log of the signed-in athlete.
  ///
  /// Returns the [SessionLogWithRecords]: the note as the Notes list reads
  /// it, and its [SessionLogWithRecords.records].
  ///
  /// Throws a [TrainerBackendHistoryException] with
  /// [TrainerBackendHistoryErrorCode.sessionLogNotFound] when the log does
  /// not exist or belongs to another athlete (the same error for both).
  /// Throws a [TrainerBackendRpcException] if the RPC call fails otherwise.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<SessionLogWithRecords> fetchSessionLogWithRecords(
    int sessionLogId,
  ) => RpcGuard.run(
    operation: 'fetchSessionLogWithRecords',
    body: () async {
      final dynamic data = await _client.rpc(
        'get_session_log_with_records',
        params: <String, dynamic>{'p_session_log_id': sessionLogId},
      );
      return SessionLogWithRecords.fromJson(data as Map<String, dynamic>);
    },
  );

  /// Reads the last session of the signed-in athlete and their last record,
  /// in one call, within the history their offer gives access to.
  ///
  /// - [today]: The date on the athlete's phone; only its year, month and day
  ///   are sent. The server uses it when it is at most one day away from its
  ///   own date, in Paris, which it takes otherwise.
  ///
  /// Returns a [LatestTraining]. An athlete without a session, or without a
  /// record, gets one without [LatestTraining.session] or
  /// [LatestTraining.record]: it is no error.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<LatestTraining> fetchLatestTraining({
    required DateTime today,
  }) => RpcGuard.run(
    operation: 'fetchLatestTraining',
    body: () async {
      final dynamic data = await _client.rpc(
        'get_latest_training',
        params: <String, dynamic>{
          'p_today': const CalendarDayConverter().toJson(today),
        },
      );
      return LatestTraining.fromJson(data as Map<String, dynamic>);
    },
  );

  /// Fetches a paginated list of session logs for the current user.
  ///
  /// - [page]: The page number to fetch.
  /// - [pageSize]: The number of items per page. Defaults to 5.
  ///
  /// Returns a [Future] that completes with a list of [SessionLog] objects.
  /// If there are no logs or the page is out of bounds, it returns an empty list.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<List<SessionLog>> fetchUserSessionsLogs({
    required int page,
    int pageSize = 5,
  }) => RpcGuard.run(
    operation: 'fetchUserSessionsLogs',
    body: () async {
      final dynamic response = await _client.rpc(
        'get_user_sessions_logs',
        params: <String, dynamic>{'page_number': page, 'page_size': pageSize},
      );

      if (response == null) return <SessionLog>[];

      return (response as List<dynamic>)
          .map((dynamic l) => SessionLog.fromJson(l as Map<String, dynamic>))
          .toList();
    },
  );
}
