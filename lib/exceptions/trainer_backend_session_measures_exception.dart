import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/exceptions/trainer_backend_exception.dart';

/// Error codes for session measures writes the server refuses.
enum TrainerBackendSessionMeasuresErrorCode {
  /// The athlete's measures consent is not granted: no measure may be kept.
  consentRequired,

  /// No such session log for the signed-in athlete (missing, or another
  /// athlete's).
  sessionLogNotFound,
}

/// An exception raised when the server refuses to write session measures.
///
/// The Supabase RPC raises errors whose message starts with
/// `MEASURES_CONSENT_REQUIRED` or `SESSION_LOG_NOT_FOUND`; this class exposes
/// them as a stable [code].
///
/// Use [TrainerBackendSessionMeasuresException.isSessionMeasuresError] to
/// detect whether a [PostgrestException] should be wrapped by this type.
final class TrainerBackendSessionMeasuresException
    extends TrainerBackendException {
  const TrainerBackendSessionMeasuresException({
    required this.code,
    required this.operation,
    required super.message,
    super.cause,
  });

  /// Wraps a [PostgrestException] for which [isSessionMeasuresError] is true.
  factory TrainerBackendSessionMeasuresException.fromPostgrestException({
    required String operation,
    required PostgrestException exception,
  }) => TrainerBackendSessionMeasuresException(
    code: exception.message.startsWith(_consentRequiredPrefix)
        ? TrainerBackendSessionMeasuresErrorCode.consentRequired
        : TrainerBackendSessionMeasuresErrorCode.sessionLogNotFound,
    operation: operation,
    message: exception.message,
    cause: exception,
  );

  /// Returns `true` when [exception] is a session measures refusal and should
  /// be wrapped in [TrainerBackendSessionMeasuresException] rather than
  /// [TrainerBackendRpcException].
  static bool isSessionMeasuresError(PostgrestException exception) =>
      exception.message.startsWith(_consentRequiredPrefix) ||
      exception.message.startsWith(_sessionLogNotFoundPrefix);

  static const String _consentRequiredPrefix = 'MEASURES_CONSENT_REQUIRED';
  static const String _sessionLogNotFoundPrefix = 'SESSION_LOG_NOT_FOUND';

  /// The normalized reason the write was refused.
  final TrainerBackendSessionMeasuresErrorCode code;

  /// The name of the service method that triggered the failure.
  final String operation;
}
