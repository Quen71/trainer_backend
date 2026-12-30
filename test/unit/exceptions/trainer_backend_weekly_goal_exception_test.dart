import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/trainer_backend.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

void main() {
  Future<Object?> errorFrom(String message, {Object? details}) async {
    try {
      await RpcGuard.run<void>(
        operation: 'setWeeklyGoal',
        body: () async => throw PostgrestException(
          message: message,
          code: 'P0002',
          details: details,
        ),
      );
    } catch (error) {
      return error;
    }
    return null;
  }

  group('RpcGuard and Objectif de la semaine refusals', () {
    test('maps sessions missing or foreign to sessionNotFound, with their '
        'IDs', () async {
      expect(
        await errorFrom(
          'WEEKLY_GOAL_SESSION_NOT_FOUND: session not found',
          details: '[12, 15]',
        ),
        isA<TrainerBackendWeeklyGoalException>()
            .having(
              (TrainerBackendWeeklyGoalException e) => e.code,
              'code',
              TrainerBackendWeeklyGoalErrorCode.sessionNotFound,
            )
            .having(
              (TrainerBackendWeeklyGoalException e) => e.sessionIds,
              'sessionIds',
              <int>[12, 15],
            )
            .having(
              (TrainerBackendWeeklyGoalException e) => e.operation,
              'operation',
              'setWeeklyGoal',
            ),
      );
    });

    test(
      'the refusal is still told when its sessions cannot be read',
      () async {
        expect(
          await errorFrom(
            'WEEKLY_GOAL_SESSION_NOT_FOUND: session not found',
            details: 'Not Found',
          ),
          isA<TrainerBackendWeeklyGoalException>().having(
            (TrainerBackendWeeklyGoalException e) => e.sessionIds,
            'sessionIds',
            isEmpty,
          ),
        );
      },
    );

    test('an empty goal stays an RPC error', () async {
      expect(
        await errorFrom('A weekly goal must hold at least one session'),
        isA<TrainerBackendRpcException>(),
      );
    });
  });
}
