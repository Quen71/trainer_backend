import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/trainer_backend.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

void main() {
  Future<Object?> errorFrom(String message) async {
    try {
      await RpcGuard.run<void>(
        operation: 'setSessionLogMeasures',
        body: () async =>
            throw PostgrestException(message: message, code: 'P0001'),
      );
    } catch (error) {
      return error;
    }
    return null;
  }

  group('RpcGuard and session measures refusals', () {
    test('maps a missing consent to consentRequired', () async {
      final Object? error = await errorFrom(
        'MEASURES_CONSENT_REQUIRED: session measures need a granted measures consent',
      );

      expect(
        error,
        isA<TrainerBackendSessionMeasuresException>()
            .having(
              (TrainerBackendSessionMeasuresException e) => e.code,
              'code',
              TrainerBackendSessionMeasuresErrorCode.consentRequired,
            )
            .having(
              (TrainerBackendSessionMeasuresException e) => e.operation,
              'operation',
              'setSessionLogMeasures',
            ),
      );
    });

    test('maps an unknown or foreign log to sessionLogNotFound', () async {
      final Object? error = await errorFrom(
        'SESSION_LOG_NOT_FOUND: session log 42 not found',
      );

      expect(
        error,
        isA<TrainerBackendSessionMeasuresException>().having(
          (TrainerBackendSessionMeasuresException e) => e.code,
          'code',
          TrainerBackendSessionMeasuresErrorCode.sessionLogNotFound,
        ),
      );
    });

    test('leaves other Postgres errors as RPC exceptions', () async {
      final Object? error = await errorFrom(
        'Session not found or access denied',
      );

      expect(error, isA<TrainerBackendRpcException>());
    });
  });
}
