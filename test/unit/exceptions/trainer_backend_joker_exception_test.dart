import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/trainer_backend.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

void main() {
  Future<Object?> errorFrom(String message, {Object? details}) async {
    try {
      await RpcGuard.run<void>(
        operation: 'setJokers',
        body: () async => throw PostgrestException(
          message: message,
          code: '22023',
          details: details,
        ),
      );
    } catch (error) {
      return error;
    }
    return null;
  }

  group('RpcGuard and Joker refusals', () {
    test('maps days out of the weeks allowed to dayNotAllowed, with these '
        'days', () async {
      expect(
        await errorFrom(
          'JOKER_DAY_NOT_ALLOWED: day not allowed',
          details: '["2026-11-22", "2027-01-04"]',
        ),
        isA<TrainerBackendJokerException>()
            .having(
              (TrainerBackendJokerException e) => e.code,
              'code',
              TrainerBackendJokerErrorCode.dayNotAllowed,
            )
            .having(
              (TrainerBackendJokerException e) => e.days,
              'days',
              <DateTime>[DateTime(2026, 11, 22), DateTime(2027, 1, 4)],
            )
            .having(
              (TrainerBackendJokerException e) => e.operation,
              'operation',
              'setJokers',
            ),
      );
    });

    test('the refusal is still told when its days cannot be read', () async {
      for (final Object? details in <Object?>[null, 'Not Found', '["soon"]']) {
        expect(
          await errorFrom(
            'JOKER_DAY_NOT_ALLOWED: day not allowed',
            details: details,
          ),
          isA<TrainerBackendJokerException>().having(
            (TrainerBackendJokerException e) => e.days,
            'days',
            isEmpty,
          ),
          reason: 'details: $details',
        );
      }
    });

    test('an empty list of days stays an RPC error', () async {
      expect(
        await errorFrom('Jokers need at least one day'),
        isA<TrainerBackendRpcException>(),
      );
    });
  });
}
