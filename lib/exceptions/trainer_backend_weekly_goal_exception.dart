import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/exceptions/trainer_backend_exception.dart';

/// Error codes for an Objectif de la semaine the server refuses to save.
enum TrainerBackendWeeklyGoalErrorCode {
  /// Some of the sessions sent do not exist for the signed-in athlete
  /// (deleted, or another athlete's: the same error, so their existence is
  /// not revealed). [TrainerBackendWeeklyGoalException.sessionIds] tells
  /// which.
  sessionNotFound,
}

/// An exception raised when the server refuses to save an Objectif de la
/// semaine. Nothing is saved.
///
/// The Supabase RPC raises errors whose message starts with
/// `WEEKLY_GOAL_SESSION_NOT_FOUND`; this class exposes them as a stable
/// [code].
///
/// Use [TrainerBackendWeeklyGoalException.isWeeklyGoalError] to detect
/// whether a [PostgrestException] should be wrapped by this type.
final class TrainerBackendWeeklyGoalException extends TrainerBackendException {
  const TrainerBackendWeeklyGoalException({
    required this.code,
    required this.operation,
    required super.message,
    this.sessionIds = const <int>[],
    super.cause,
  });

  /// Wraps a [PostgrestException] for which [isWeeklyGoalError] is true.
  factory TrainerBackendWeeklyGoalException.fromPostgrestException({
    required String operation,
    required PostgrestException exception,
  }) => TrainerBackendWeeklyGoalException(
    code: TrainerBackendWeeklyGoalErrorCode.sessionNotFound,
    operation: operation,
    message: exception.message,
    sessionIds: _sessionIdsIn(exception.details),
    cause: exception,
  );

  /// Returns `true` when [exception] refuses an Objectif de la semaine and
  /// should be wrapped in [TrainerBackendWeeklyGoalException] rather than
  /// [TrainerBackendRpcException].
  static bool isWeeklyGoalError(PostgrestException exception) =>
      exception.message.startsWith(_sessionNotFoundPrefix);

  static const String _sessionNotFoundPrefix = 'WEEKLY_GOAL_SESSION_NOT_FOUND';

  /// The IDs the server gives in the details of the error, as a JSON array;
  /// none when they cannot be read: the refusal itself must still be told.
  static List<int> _sessionIdsIn(Object? details) {
    try {
      final Object? ids = details is String ? jsonDecode(details) : details;
      return ids is List<dynamic> ? ids.whereType<int>().toList() : <int>[];
    } on FormatException {
      return <int>[];
    }
  }

  /// The normalized reason the goal was refused.
  final TrainerBackendWeeklyGoalErrorCode code;

  /// The name of the service method that triggered the failure.
  final String operation;

  /// The sessions refused, for [TrainerBackendWeeklyGoalErrorCode.sessionNotFound].
  final List<int> sessionIds;
}
