import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/trainer_backend.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

void main() {
  Future<Object?> errorFrom(String message) async {
    try {
      await RpcGuard.run<void>(
        operation: 'fetchSessionLogWithRecords',
        body: () async =>
            throw PostgrestException(message: message, code: 'P0002'),
      );
    } catch (error) {
      return error;
    }
    return null;
  }

  group('RpcGuard and history refusals', () {
    test('maps a missing or foreign note to sessionLogNotFound', () async {
      final Object? error = await errorFrom(
        'HISTORY_SESSION_LOG_NOT_FOUND: session log not found',
      );

      expect(
        error,
        isA<TrainerBackendHistoryException>()
            .having(
              (TrainerBackendHistoryException e) => e.code,
              'code',
              TrainerBackendHistoryErrorCode.sessionLogNotFound,
            )
            .having(
              (TrainerBackendHistoryException e) => e.operation,
              'operation',
              'fetchSessionLogWithRecords',
            ),
      );
    });

    test('a session measures refusal is no history error', () async {
      final Object? error = await errorFrom(
        'SESSION_LOG_NOT_FOUND: session log 42 not found',
      );

      expect(error, isA<TrainerBackendSessionMeasuresException>());
    });
  });
}
