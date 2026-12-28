import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/trainer_backend.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

void main() {
  Future<Object?> errorFrom(String message) async {
    try {
      await RpcGuard.run<void>(
        operation: 'fetchProgram',
        body: () async =>
            throw PostgrestException(message: message, code: 'P0002'),
      );
    } catch (error) {
      return error;
    }
    return null;
  }

  group('RpcGuard and program refusals', () {
    test('maps a missing or foreign program to programNotFound', () async {
      expect(
        await errorFrom('PROGRAM_NOT_FOUND: program not found'),
        isA<TrainerBackendProgramException>()
            .having(
              (TrainerBackendProgramException e) => e.code,
              'code',
              TrainerBackendProgramErrorCode.programNotFound,
            )
            .having(
              (TrainerBackendProgramException e) => e.operation,
              'operation',
              'fetchProgram',
            ),
      );
    });

    test('the refusal to change a program stays an RPC error', () async {
      expect(
        await errorFrom('Program not found or access denied'),
        isA<TrainerBackendRpcException>(),
      );
    });
  });
}
