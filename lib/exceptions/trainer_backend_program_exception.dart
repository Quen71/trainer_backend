import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/exceptions/trainer_backend_exception.dart';

/// Error codes for reads of a program the server refuses.
enum TrainerBackendProgramErrorCode {
  /// No such program for the signed-in athlete (missing, or another
  /// athlete's: the same error, so its existence is not revealed).
  programNotFound,
}

/// An exception raised when the server refuses to read a program by its ID.
///
/// The Supabase RPC raises errors whose message starts with
/// `PROGRAM_NOT_FOUND`; this class exposes them as a stable [code].
///
/// Use [TrainerBackendProgramException.isProgramError] to detect whether a
/// [PostgrestException] should be wrapped by this type.
final class TrainerBackendProgramException extends TrainerBackendException {
  const TrainerBackendProgramException({
    required this.code,
    required this.operation,
    required super.message,
    super.cause,
  });

  /// Wraps a [PostgrestException] for which [isProgramError] is true.
  factory TrainerBackendProgramException.fromPostgrestException({
    required String operation,
    required PostgrestException exception,
  }) => TrainerBackendProgramException(
    code: TrainerBackendProgramErrorCode.programNotFound,
    operation: operation,
    message: exception.message,
    cause: exception,
  );

  /// Returns `true` when [exception] is a program refusal and should be
  /// wrapped in [TrainerBackendProgramException] rather than
  /// [TrainerBackendRpcException].
  static bool isProgramError(PostgrestException exception) =>
      exception.message.startsWith(_programNotFoundPrefix);

  static const String _programNotFoundPrefix = 'PROGRAM_NOT_FOUND';

  /// The normalized reason the read was refused.
  final TrainerBackendProgramErrorCode code;

  /// The name of the service method that triggered the failure.
  final String operation;
}
