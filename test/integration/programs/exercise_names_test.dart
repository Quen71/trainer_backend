import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:trainer_backend/trainer_backend.dart';

import '../../fixtures/test_accounts.dart';
import '../../fixtures/test_programs.dart';
import '../test_setup.dart';

/// A name gives one exercise per athlete, whatever its case or stray spaces;
/// accents count. The spelling shown is the last one typed, in every session.
///
/// Uses [TestAccounts.premiumUser] to avoid subscription limit interference.
void main() {
  late SupabaseClient supabase;

  setUpAll(() async {
    supabase = await TestSetup.initializeSupabase();
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  tearDown(() async {
    await TestSetup.signInAndCleanup(supabase, TestAccounts.premiumUser);
  });

  Program programOf(List<String> exerciseNames) {
    final Program base = TestPrograms.createSimpleProgram(
      name: 'Program For Exercise Names',
      exerciseCount: exerciseNames.length,
    );
    final ClassicSession session = base.sessions.single as ClassicSession;
    return base.copyWith(
      sessions: <Session>[
        session.copyWith(
          exercises: <ClassicExercise>[
            for (int i = 0; i < exerciseNames.length; i++)
              session.exercises[i].copyWith(name: exerciseNames[i]),
          ],
        ),
      ],
    );
  }

  test('names differing only by case or spaces give one exercise, spelled as last typed', () async {
    final Program program = await ProgramsService.createFullProgram(
      programOf(<String>[
        'Goblet Squats',
        'GOBLET SQUATS',
        '  goblet   squats ',
      ]),
    );

    final List<ClassicExercise> exercises =
        (program.sessions.single as ClassicSession).exercises;
    expect(
      exercises.map((ClassicExercise e) => e.exerciseId).toSet(),
      hasLength(1),
    );
    expect(exercises.map((ClassicExercise e) => e.name).toSet(), <String>{
      'goblet squats',
    });
  });

  test(
    'a new name, or the same name with other accents, gives another exercise',
    () async {
      final Program program = await ProgramsService.createFullProgram(
        programOf(<String>[
          'Développé couché',
          'Developpe couche',
          'Développé incliné',
        ]),
      );

      final List<ClassicExercise> exercises =
          (program.sessions.single as ClassicSession).exercises;
      expect(
        exercises.map((ClassicExercise e) => e.exerciseId).toSet(),
        hasLength(3),
      );
    },
  );

  test('a new spelling typed in one session shows in every session', () async {
    final Program first = await ProgramsService.createFullProgram(
      programOf(<String>['Hip Thrust']),
    );
    final ClassicSession firstSession = first.sessions.single as ClassicSession;
    final Program second = await ProgramsService.addSessionToProgram(
      programId: first.id,
      session:
          TestPrograms.createClassicSession(
            name: 'Session 2',
            orderInProgram: 1,
          ).copyWith(
            exercises: <ClassicExercise>[
              TestPrograms.createClassicSession(
                name: 'Session 2',
                orderInProgram: 1,
              ).exercises.single.copyWith(name: 'hip thrust'),
            ],
          ),
    );

    await SessionsService.updateFullSession(
      firstSession.copyWith(
        exercises: <ClassicExercise>[
          firstSession.exercises.single.copyWith(name: 'HIP THRUST'),
        ],
      ),
    );

    final Program reloaded = (await ProgramsService.fetchUserPrograms(
      page: 0,
      pageSize: 50,
    )).singleWhere((Program p) => p.id == second.id);
    final Iterable<ClassicExercise> exercises = reloaded.sessions.expand(
      (Session s) => (s as ClassicSession).exercises,
    );
    expect(
      exercises.map((ClassicExercise e) => e.exerciseId).toSet(),
      hasLength(1),
    );
    expect(exercises.map((ClassicExercise e) => e.name).toSet(), <String>{
      'HIP THRUST',
    });
  });
}
