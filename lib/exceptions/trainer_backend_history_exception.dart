import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/exceptions/trainer_backend_exception.dart';

/// Error codes for reads of the athlete's history the server refuses.
enum TrainerBackendHistoryErrorCode {
  /// No such note for the signed-in athlete (missing, or another athlete's:
  /// the same error, so its existence is not revealed).
  sessionLogNotFound,
}

/// An exception raised when the server refuses to read a note of the
/// athlete's history.
///
/// The Supabase RPC raises errors whose message starts with
/// `HISTORY_SESSION_LOG_NOT_FOUND`; this class exposes them as a stable
/// [code].
///
/// Use [TrainerBackendHistoryException.isHistoryError] to detect whether a
/// [PostgrestException] should be wrapped by this type.
final class TrainerBackendHistoryException extends TrainerBackendException {
  const TrainerBackendHistoryException({
    required this.code,
    required this.operation,
    required super.message,
    super.cause,
  });

  /// Wraps a [PostgrestException] for which [isHistoryError] is true.
  factory TrainerBackendHistoryException.fromPostgrestException({
    required String operation,
    required PostgrestException exception,
  }) => TrainerBackendHistoryException(
    code: TrainerBackendHistoryErrorCode.sessionLogNotFound,
    operation: operation,
    message: exception.message,
    cause: exception,
  );

  /// Returns `true` when [exception] is a history refusal and should be
  /// wrapped in [TrainerBackendHistoryException] rather than
  /// [TrainerBackendRpcException].
  static bool isHistoryError(PostgrestException exception) =>
      exception.message.startsWith(_sessionLogNotFoundPrefix);

  static const String _sessionLogNotFoundPrefix =
      'HISTORY_SESSION_LOG_NOT_FOUND';

  /// The normalized reason the read was refused.
  final TrainerBackendHistoryErrorCode code;

  /// The name of the service method that triggered the failure.
  final String operation;
}
