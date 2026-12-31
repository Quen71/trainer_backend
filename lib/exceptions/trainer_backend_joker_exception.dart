import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/exceptions/trainer_backend_exception.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';

/// Error codes for Jokers the server refuses to save or to remove.
enum TrainerBackendJokerErrorCode {
  /// Some of the days are neither in the current week nor in the last four
  /// finished ones. [TrainerBackendJokerException.days] tells which.
  dayNotAllowed,
}

/// An exception raised when the server refuses to save or to remove Jokers.
/// Nothing is changed, on the other days sent either.
///
/// The Supabase RPC raises errors whose message starts with
/// `JOKER_DAY_NOT_ALLOWED`; this class exposes them as a stable [code].
///
/// Use [TrainerBackendJokerException.isJokerError] to detect whether a
/// [PostgrestException] should be wrapped by this type.
final class TrainerBackendJokerException extends TrainerBackendException {
  const TrainerBackendJokerException({
    required this.code,
    required this.operation,
    required super.message,
    this.days = const <DateTime>[],
    super.cause,
  });

  /// Wraps a [PostgrestException] for which [isJokerError] is true.
  factory TrainerBackendJokerException.fromPostgrestException({
    required String operation,
    required PostgrestException exception,
  }) => TrainerBackendJokerException(
    code: TrainerBackendJokerErrorCode.dayNotAllowed,
    operation: operation,
    message: exception.message,
    days: _daysIn(exception.details),
    cause: exception,
  );

  /// Returns `true` when [exception] refuses Jokers and should be wrapped in
  /// [TrainerBackendJokerException] rather than [TrainerBackendRpcException].
  static bool isJokerError(PostgrestException exception) =>
      exception.message.startsWith(_dayNotAllowedPrefix);

  static const String _dayNotAllowedPrefix = 'JOKER_DAY_NOT_ALLOWED';

  /// The days the server gives in the details of the error, as a JSON array;
  /// none when they cannot be read: the refusal itself must still be told.
  static List<DateTime> _daysIn(Object? details) {
    try {
      final Object? days = details is String ? jsonDecode(details) : details;
      return days is List<dynamic>
          ? days
                .whereType<String>()
                .map(const CalendarDayConverter().fromJson)
                .toList()
          : <DateTime>[];
    } on FormatException {
      return <DateTime>[];
    }
  }

  /// The normalized reason the Jokers were refused.
  final TrainerBackendJokerErrorCode code;

  /// The name of the service method that triggered the failure.
  final String operation;

  /// The days refused, for [TrainerBackendJokerErrorCode.dayNotAllowed].
  final List<DateTime> days;
}
