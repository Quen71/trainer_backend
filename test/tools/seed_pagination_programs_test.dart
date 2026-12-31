import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/models/training/program.dart';
import 'package:trainer_backend/models/training/session.dart';
import 'package:trainer_backend/services/programs.service.dart';

import '../fixtures/test_accounts.dart';
import '../fixtures/test_programs.dart';
import '../integration/test_setup.dart';

/// Seeds programs, sessions, and exercises for manual pagination / long-list
/// testing in the Trainer app.
///
/// Uses [TestAccounts.premiumUser] from `unit-test.env`
/// (typically `test-premium@trainer.app`).
///
/// Does **not** call [TestSetup.signInAndCleanup] — existing programs are kept.
/// Only programs whose name starts with [kSeedProgramNamePrefix] are deleted
/// before seeding.
///
/// Run from the `trainer_backend` package root:
///
/// ```bash
/// fvm flutter test test/tools/seed_pagination_programs_test.dart
/// ```
///
/// Optional environment overrides:
/// - `SEED_PAGINATION_PROGRAM_COUNT` (default [kDefaultSeedProgramCount])
/// - `SEED_PAGINATION_SESSIONS_PER_PROGRAM` (default [kDefaultSessionsPerProgram])
/// - `SEED_PAGINATION_EXERCISES_PER_SESSION` (default [kDefaultExercisesPerSession])
const String kSeedProgramNamePrefix = 'Pagination seed';
const int kDefaultSeedProgramCount = 25;
const int kDefaultSessionsPerProgram = 25;
const int kDefaultExercisesPerSession = 25;
const int kFetchPageSize = 10;

void main() {
  test(
    'seed premium account for programs, sessions, and exercises',
    () async {
    final SupabaseClient supabase = await TestSetup.initializeSupabase();
    final TestAccount account = TestAccounts.premiumUser;
    final int programCount = _envInt('SEED_PAGINATION_PROGRAM_COUNT') ??
        kDefaultSeedProgramCount;
    final int sessionsPerProgram =
        _envInt('SEED_PAGINATION_SESSIONS_PER_PROGRAM') ??
            kDefaultSessionsPerProgram;
    final int exercisesPerSession =
        _envInt('SEED_PAGINATION_EXERCISES_PER_SESSION') ??
            kDefaultExercisesPerSession;

    await _signInWithoutCleanup(supabase, account);

    expect(
      account.email,
      isNotEmpty,
      reason: 'Set TEST_PREMIUM_EMAIL in unit-test.env',
    );

    debugPrint(
      'Seeding for ${account.email}: '
      '$programCount program(s), '
      '$sessionsPerProgram session(s) each, '
      '$exercisesPerSession exercise(s) per session '
      '(prefix: "$kSeedProgramNamePrefix")…',
    );

    await _deleteSeedProgramsOnly();
    final Program? sampleProgram = await _createSeedPrograms(
      programCount: programCount,
      sessionsPerProgram: sessionsPerProgram,
      exercisesPerSession: exercisesPerSession,
    );

    final int totalAfterSeed = await _countAllUserPrograms();
    debugPrint(
      'Done. User now has $totalAfterSeed program(s) in Supabase '
      '(includes non-seed programs).',
    );
    if (sampleProgram != null) {
      final ClassicSession firstSession =
          sampleProgram.sessions.whereType<ClassicSession>().first;
      debugPrint(
        'Sample: program "${sampleProgram.name}" (id ${sampleProgram.id}) — '
        '${sampleProgram.sessions.length} sessions, '
        '${firstSession.exercises.length} exercises on "${firstSession.name}".',
      );
      debugPrint(
        'In the app: re-login, open that program for session list scroll, '
        'then open a session for exercise list scroll.',
      );
    }

    expect(totalAfterSeed, greaterThanOrEqualTo(programCount));
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

int? _envInt(String key) {
  final String raw = Platform.environment[key] ?? '';
  if (raw.isEmpty) {
    return null;
  }
  return int.tryParse(raw);
}

Future<void> _signInWithoutCleanup(
  SupabaseClient supabase,
  TestAccount account,
) async {
  final User? currentUser = supabase.auth.currentUser;
  if (currentUser?.email != account.email) {
    await supabase.auth.signInWithPassword(
      email: account.email,
      password: account.password,
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}

Future<List<Program>> _fetchAllUserPrograms() async {
  final List<Program> all = <Program>[];
  int page = 0;
  while (true) {
    final List<Program> batch = await ProgramsService.fetchUserPrograms(
      page: page,
      pageSize: kFetchPageSize,
    );
    if (batch.isEmpty) {
      break;
    }
    all.addAll(batch);
    if (batch.length < kFetchPageSize) {
      break;
    }
    page++;
  }
  return all;
}

Future<int> _countAllUserPrograms() async {
  final List<Program> all = await _fetchAllUserPrograms();
  return all.length;
}

Future<void> _deleteSeedProgramsOnly() async {
  final List<Program> all = await _fetchAllUserPrograms();
  final List<Program> seedPrograms = all
      .where((Program p) => p.name.startsWith(kSeedProgramNamePrefix))
      .toList();

  for (final Program program in seedPrograms) {
    await ProgramsService.deleteProgram(program.id, today: DateTime.now());
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  if (seedPrograms.isNotEmpty) {
    debugPrint('Removed ${seedPrograms.length} previous seed program(s).');
  }
}

Future<Program?> _createSeedPrograms({
  required int programCount,
  required int sessionsPerProgram,
  required int exercisesPerSession,
}) async {
  Program? firstCreated;
  for (int i = 1; i <= programCount; i++) {
    final String indexLabel = i.toString().padLeft(2, '0');
    final Program created = await ProgramsService.createFullProgram(
      TestPrograms.createProgramWithMultipleSessions(
        name: '$kSeedProgramNamePrefix $indexLabel',
        sessionCount: sessionsPerProgram,
        exercisesPerSession: exercisesPerSession,
      ),
    );
    firstCreated ??= created;
    debugPrint(
      'Created program ${created.id}: ${created.name} — '
      '${created.sessions.length} sessions',
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  return firstCreated;
}
