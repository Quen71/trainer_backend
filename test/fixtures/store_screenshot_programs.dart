import 'package:trainer_backend/models/training/enums/session_style.dart';
import 'package:trainer_backend/models/training/exercise.dart';
import 'package:trainer_backend/models/training/parameters/exercise_parameters.dart';
import 'package:trainer_backend/models/training/program.dart';
import 'package:trainer_backend/models/training/session.dart';

/// One completed workout to insert into history, dated in the past.
class StoreScreenshotWorkout {
  /// Creates a history entry pointing at a session inside [catalog].
  const StoreScreenshotWorkout({
    required this.programName,
    required this.sessionName,
    required this.daysAgo,
    required this.hour,
    required this.minute,
  });

  /// Program name, matching [StoreScreenshotPrograms.catalog].
  final String programName;

  /// Session name inside that program.
  final String sessionName;

  /// How many days before today the workout started. Always at least 1.
  final int daysAgo;

  /// Local hour of [startedAt].
  final int hour;

  /// Local minute of [startedAt].
  final int minute;
}

/// Realistic programs and history used for store screenshots.
///
/// [catalog] is ordered as the app should show them (newest first).
/// The seed test creates that list from last to first.
class StoreScreenshotPrograms {
  StoreScreenshotPrograms._();

  /// Strength split shown at the top of the program list.
  static const String strength = 'Strength — Push Pull Legs';

  /// Three full-body days.
  static const String fullBody = 'Full Body 3 Days';

  /// Equipment-free training.
  static const String bodyweight = 'Bodyweight';

  /// Morning mobility.
  static const String mobility = 'Morning Mobility';

  /// Timed circuits.
  static const String amrap = 'AMRAP Conditioning';

  /// Every-minute intervals.
  static const String emom = 'EMOM Kettlebell';

  /// Short intervals.
  static const String hiit = 'HIIT 20 Minutes';

  /// One session of each format.
  static const String week = 'Complete Week';

  static const String pushA = 'Push A';
  static const String pullA = 'Pull A';
  static const String legsA = 'Legs A';
  static const String pushB = 'Push B';
  static const String pullB = 'Pull B';
  static const String legsB = 'Legs B';

  static const String fullBodyA = 'Session A';
  static const String fullBodyB = 'Session B';
  static const String fullBodyC = 'Session C';

  static const String upperBody = 'Upper Body';
  static const String lowerBody = 'Lower Body';
  static const String core = 'Core';
  static const String homeCircuit = 'Home Circuit';

  static const String hipsAndBack = 'Hips and Back';
  static const String shouldersAndNeck = 'Shoulders and Neck';
  static const String easyLegs = 'Easy Legs';

  static const String amrap12 = 'AMRAP 12 min';
  static const String amrap15 = 'AMRAP 15 min';
  static const String amrap20 = 'AMRAP 20 min';
  static const String amrap10 = 'AMRAP 10 min';

  static const String emomLegs = 'EMOM 12 — Legs';
  static const String emomUpper = 'EMOM 10 — Upper Body';
  static const String emomStrength = 'EMOM 8 — Strength';

  static const String hiitCardio = '30/15 Cardio';
  static const String hiitFullBody = '40/20 Full Body';
  static const String tabata = 'Tabata 20/10';

  static const String weekStrength = 'Strength Day';
  static const String weekAmrap = 'AMRAP Express';
  static const String weekEmom = 'Kettlebell EMOM';
  static const String weekHiit = 'HIIT Express';
  static const String weekMobility = 'Evening Mobility';

  /// Programs marked favorite after seeding, so the list shows a few stars.
  static const List<String> favoriteNames = <String>[strength, fullBody, hiit];

  /// Programs in app order: index 0 is the first row of the list.
  static List<Program> catalog() => <Program>[
    _program(
      strength,
      'Two push days, two pull days, two leg days. '
      'Built to progress the main lifts.',
      <Session>[
        _classic(pushA, 0, SessionStyle.weights, <ClassicExercise>[
          _sets(0, 'Bench Press', sets: 5, reps: 5, kg: 80, rest: 150),
          _sets(1, 'Overhead Press', sets: 4, reps: 6, kg: 50, rest: 120),
          _sets(2, 'Weighted Dips', sets: 3, reps: 8, kg: 12, rest: 90),
          _sets(3, 'Lateral Raises', sets: 3, reps: 12, kg: 10, rest: 60),
          _sets(4, 'Triceps Pushdown', sets: 3, reps: 12, kg: 25, rest: 60),
        ]),
        _classic(pullA, 1, SessionStyle.weights, <ClassicExercise>[
          _sets(0, 'Weighted Pull-Ups', sets: 4, reps: 6, kg: 10, rest: 120),
          _sets(1, 'Barbell Row', sets: 4, reps: 8, kg: 70, rest: 120),
          _sets(2, 'Lat Pulldown', sets: 3, reps: 10, kg: 55, rest: 90),
          _sets(3, 'Face Pull', sets: 3, reps: 15, kg: 15, rest: 60),
          _sets(4, 'Biceps Curl', sets: 3, reps: 10, kg: 14, rest: 60),
        ]),
        _classic(legsA, 2, SessionStyle.weights, <ClassicExercise>[
          _sets(0, 'Squat', sets: 5, reps: 5, kg: 100, rest: 180),
          _sets(1, 'Romanian Deadlift', sets: 4, reps: 8, kg: 80, rest: 120),
          _sets(2, 'Walking Lunges', sets: 3, reps: 10, kg: 20, rest: 90),
          _sets(3, 'Leg Curl', sets: 3, reps: 12, kg: 40, rest: 75),
          _sets(4, 'Standing Calf Raise', sets: 4, reps: 12, kg: 60, rest: 60),
        ]),
        _classic(pushB, 3, SessionStyle.weights, <ClassicExercise>[
          _sets(0, 'Incline Bench Press', sets: 4, reps: 8, kg: 65, rest: 120),
          _sets(1, 'Dumbbell Bench Press', sets: 3, reps: 10, kg: 26, rest: 90),
          _sets(2, 'Cable Fly', sets: 3, reps: 12, kg: 12, rest: 60),
          _sets(3, 'Arnold Press', sets: 3, reps: 10, kg: 16, rest: 90),
          _sets(4, 'Skull Crushers', sets: 3, reps: 10, kg: 30, rest: 75),
        ]),
        _classic(pullB, 4, SessionStyle.weights, <ClassicExercise>[
          _sets(0, 'Deadlift', sets: 4, reps: 5, kg: 130, rest: 180),
          _sets(1, 'Dumbbell Row', sets: 4, reps: 8, kg: 32, rest: 90),
          _sets(2, 'Seated Cable Row', sets: 3, reps: 12, kg: 50, rest: 90),
          _sets(3, 'Rear Delt Fly', sets: 3, reps: 15, kg: 8, rest: 60),
          _sets(4, 'Hammer Curl', sets: 3, reps: 12, kg: 12, rest: 60),
        ]),
        _classic(legsB, 5, SessionStyle.weights, <ClassicExercise>[
          _sets(0, 'Front Squat', sets: 4, reps: 6, kg: 70, rest: 150),
          _sets(1, 'Hip Thrust', sets: 4, reps: 8, kg: 90, rest: 120),
          _sets(2, 'Leg Press', sets: 3, reps: 12, kg: 140, rest: 90),
          _sets(3, 'Leg Extension', sets: 3, reps: 12, kg: 45, rest: 60),
          _sets(4, 'Seated Calf Raise', sets: 3, reps: 15, kg: 35, rest: 45),
        ]),
      ],
    ),
    _program(fullBody, 'Three full-body sessions for a busy week.', <Session>[
      _classic(fullBodyA, 0, SessionStyle.weights, <ClassicExercise>[
        _sets(0, 'Squat', sets: 4, reps: 6, kg: 85, rest: 150),
        _sets(1, 'Bench Press', sets: 4, reps: 6, kg: 70, rest: 120),
        _sets(2, 'Barbell Row', sets: 4, reps: 8, kg: 60, rest: 90),
        _sets(3, 'Overhead Press', sets: 3, reps: 8, kg: 40, rest: 90),
        _sets(4, 'Leg Raise', sets: 3, reps: 12, kg: 0, rest: 60),
      ]),
      _classic(fullBodyB, 1, SessionStyle.weights, <ClassicExercise>[
        _sets(0, 'Deadlift', sets: 3, reps: 5, kg: 110, rest: 180),
        _sets(1, 'Incline Bench Press', sets: 4, reps: 8, kg: 55, rest: 120),
        _sets(2, 'Pull-Ups', sets: 4, reps: 6, kg: 0, rest: 120),
        _sets(3, 'Lunges', sets: 3, reps: 10, kg: 16, rest: 90),
        _sets(4, 'Biceps Curl', sets: 3, reps: 10, kg: 12, rest: 60),
      ]),
      _classic(fullBodyC, 2, SessionStyle.weights, <ClassicExercise>[
        _sets(0, 'Front Squat', sets: 4, reps: 8, kg: 60, rest: 120),
        _sets(1, 'Dips', sets: 3, reps: 10, kg: 0, rest: 90),
        _sets(2, 'Dumbbell Row', sets: 4, reps: 10, kg: 28, rest: 90),
        _sets(3, 'Hip Thrust', sets: 3, reps: 10, kg: 70, rest: 90),
        _sets(4, 'Lateral Raises', sets: 3, reps: 15, kg: 8, rest: 60),
      ]),
    ]),
    _program(
      bodyweight,
      'No equipment: upper body, legs, core, and a home circuit.',
      <Session>[
        _classic(upperBody, 0, SessionStyle.bodyweight, <ClassicExercise>[
          _sets(0, 'Push-Ups', sets: 4, reps: 12, kg: 0, rest: 60),
          _sets(1, 'Pull-Ups', sets: 4, reps: 6, kg: 0, rest: 90),
          _sets(2, 'Diamond Push-Ups', sets: 3, reps: 10, kg: 0, rest: 60),
          _sets(3, 'Inverted Row', sets: 3, reps: 10, kg: 0, rest: 60),
          _sets(4, 'Bench Dips', sets: 3, reps: 12, kg: 0, rest: 60),
        ]),
        _classic(lowerBody, 1, SessionStyle.bodyweight, <ClassicExercise>[
          _sets(0, 'Bodyweight Squat', sets: 4, reps: 15, kg: 0, rest: 60),
          _sets(1, 'Lunges', sets: 3, reps: 12, kg: 0, rest: 60),
          _sets(2, 'Glute Bridge', sets: 3, reps: 15, kg: 0, rest: 45),
          _sets(3, 'Jump Squat', sets: 3, reps: 10, kg: 0, rest: 60),
          _sets(4, 'Calf Raise', sets: 3, reps: 20, kg: 0, rest: 45),
        ]),
        _classic(core, 2, SessionStyle.bodyweight, <ClassicExercise>[
          _sets(0, 'Mountain Climbers', sets: 3, reps: 20, kg: 0, rest: 45),
          _sets(1, 'Dead Bug', sets: 3, reps: 10, kg: 0, rest: 45),
          _sets(2, 'Bird Dog', sets: 3, reps: 8, kg: 0, rest: 45),
          _sets(3, 'Bicycle Crunch', sets: 3, reps: 16, kg: 0, rest: 45),
          _sets(4, 'Superman', sets: 3, reps: 12, kg: 0, rest: 45),
        ]),
        _classic(homeCircuit, 3, SessionStyle.bodyweight, <ClassicExercise>[
          _sets(0, 'Burpees', sets: 3, reps: 8, kg: 0, rest: 60),
          _sets(1, 'Push-Ups', sets: 3, reps: 12, kg: 0, rest: 45),
          _sets(2, 'Bodyweight Squat', sets: 3, reps: 15, kg: 0, rest: 45),
          _sets(3, 'Mountain Climbers', sets: 3, reps: 20, kg: 0, rest: 45),
          _sets(4, 'Inverted Row', sets: 3, reps: 10, kg: 0, rest: 45),
        ]),
      ],
    ),
    _program(
      mobility,
      'Twenty minutes in the morning for the back, hips, and shoulders.',
      <Session>[
        _classic(
          hipsAndBack,
          0,
          SessionStyle.stretchingMobility,
          <ClassicExercise>[
            _sets(0, 'Cat-Cow', sets: 2, reps: 10, kg: 0, rest: 30),
            _sets(1, 'Piriformis Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(2, 'Thoracic Opener', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(3, 'Hip Flexor Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(4, 'Thoracic Rotation', sets: 2, reps: 8, kg: 0, rest: 30),
          ],
        ),
        _classic(
          shouldersAndNeck,
          1,
          SessionStyle.stretchingMobility,
          <ClassicExercise>[
            _sets(0, 'Shoulder Circles', sets: 2, reps: 12, kg: 0, rest: 30),
            _sets(1, 'Chest Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(2, 'Thread the Needle', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(3, 'Upper Trap Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(4, 'Neck Rotation', sets: 2, reps: 6, kg: 0, rest: 30),
          ],
        ),
        _classic(
          easyLegs,
          2,
          SessionStyle.stretchingMobility,
          <ClassicExercise>[
            _sets(0, 'Pigeon Pose', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(1, 'Hamstring Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(2, 'Quad Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(3, 'Wall Calf Stretch', sets: 2, reps: 10, kg: 0, rest: 30),
            _sets(4, '90/90 Breathing', sets: 2, reps: 6, kg: 0, rest: 30),
          ],
        ),
      ],
    ),
    _program(
      amrap,
      'Timed circuits, from a ten-minute finisher to twenty minutes.',
      <Session>[
        _amrap(amrap12, 0, SessionStyle.bodyweight, 12, <AmrapExercise>[
          _amrapExercise(0, 'Push-Ups', reps: 8),
          _amrapExercise(1, 'Bodyweight Squat', reps: 12),
          _amrapExercise(2, 'Inverted Row', reps: 8),
          _amrapExercise(3, 'Mountain Climbers', reps: 12),
        ]),
        _amrap(amrap15, 1, SessionStyle.weights, 15, <AmrapExercise>[
          _amrapExercise(0, 'Kettlebell Swing', reps: 15, kg: 16),
          _amrapExercise(1, 'Goblet Squat', reps: 10, kg: 16),
          _amrapExercise(2, 'Push-Ups', reps: 8),
          _amrapExercise(3, 'Dumbbell Row', reps: 8, kg: 16),
        ]),
        _amrap(amrap20, 2, SessionStyle.bodyweight, 20, <AmrapExercise>[
          _amrapExercise(0, 'Pull-Ups', reps: 5),
          _amrapExercise(1, 'Push-Ups', reps: 10),
          _amrapExercise(2, 'Bodyweight Squat', reps: 15),
        ]),
        _amrap(amrap10, 3, SessionStyle.bodyweight, 10, <AmrapExercise>[
          _amrapExercise(0, 'Burpees', reps: 6),
          _amrapExercise(1, 'Lunges', reps: 8),
          _amrapExercise(2, 'Mountain Climbers', reps: 12),
        ]),
      ],
    ),
    _program(
      emom,
      'One block of work every minute, with a kettlebell or a barbell.',
      <Session>[
        _emom(emomLegs, 0, SessionStyle.weights, 12, <EmomExercise>[
          _emomExercise(0, 'Kettlebell Swing', reps: 12, kg: 20, seconds: 40),
          _emomExercise(1, 'Goblet Squat', reps: 8, kg: 20, seconds: 40),
        ]),
        _emom(emomUpper, 1, SessionStyle.weights, 10, <EmomExercise>[
          _emomExercise(0, 'Push-Ups', reps: 8, seconds: 40),
          _emomExercise(1, 'Dumbbell Row', reps: 8, kg: 18, seconds: 40),
        ]),
        _emom(emomStrength, 2, SessionStyle.weights, 8, <EmomExercise>[
          _emomExercise(0, 'Deadlift', reps: 3, kg: 100, seconds: 45),
          _emomExercise(1, 'Bench Press', reps: 3, kg: 70, seconds: 45),
        ]),
      ],
    ),
    _program(
      hiit,
      'Short intervals to sweat without spending an hour.',
      <Session>[
        _hiit(hiitCardio, 0, SessionStyle.bodyweight, 8, <HiitExercise>[
          _hiitExercise(0, 'Burpees', effort: 30, recover: 15),
          _hiitExercise(1, 'Mountain Climbers', effort: 30, recover: 15),
          _hiitExercise(2, 'Jump Squat', effort: 30, recover: 15),
          _hiitExercise(3, 'Push-Ups', effort: 30, recover: 15),
        ]),
        _hiit(hiitFullBody, 1, SessionStyle.bodyweight, 6, <HiitExercise>[
          _hiitExercise(0, 'Jumping Jacks', effort: 40, recover: 20),
          _hiitExercise(1, 'Jumping Lunges', effort: 40, recover: 20),
          _hiitExercise(2, 'Push-Ups', effort: 40, recover: 20),
          _hiitExercise(3, 'Mountain Climbers', effort: 40, recover: 20),
        ]),
        _hiit(tabata, 2, SessionStyle.bodyweight, 8, <HiitExercise>[
          _hiitExercise(0, 'Burpees', effort: 20, recover: 10),
          _hiitExercise(1, 'High Knees', effort: 20, recover: 10),
          _hiitExercise(2, 'Push-Ups', effort: 20, recover: 10),
          _hiitExercise(3, 'Bodyweight Squat', effort: 20, recover: 10),
        ]),
      ],
    ),
    _program(
      week,
      'Strength, AMRAP, EMOM, HIIT, and mobility: one session of each.',
      <Session>[
        _classic(weekStrength, 0, SessionStyle.weights, <ClassicExercise>[
          _sets(0, 'Squat', sets: 4, reps: 5, kg: 90, rest: 150),
          _sets(1, 'Bench Press', sets: 4, reps: 5, kg: 75, rest: 120),
          _sets(2, 'Barbell Row', sets: 4, reps: 8, kg: 65, rest: 90),
        ]),
        _amrap(weekAmrap, 1, SessionStyle.bodyweight, 12, <AmrapExercise>[
          _amrapExercise(0, 'Burpees', reps: 6),
          _amrapExercise(1, 'Push-Ups', reps: 8),
          _amrapExercise(2, 'Bodyweight Squat', reps: 12),
        ]),
        _emom(weekEmom, 2, SessionStyle.weights, 10, <EmomExercise>[
          _emomExercise(0, 'Kettlebell Swing', reps: 10, kg: 16, seconds: 40),
          _emomExercise(1, 'Goblet Squat', reps: 8, kg: 16, seconds: 40),
        ]),
        _hiit(weekHiit, 3, SessionStyle.bodyweight, 8, <HiitExercise>[
          _hiitExercise(0, 'Burpees', effort: 30, recover: 15),
          _hiitExercise(1, 'Mountain Climbers', effort: 30, recover: 15),
          _hiitExercise(2, 'Jump Squat', effort: 30, recover: 15),
        ]),
        _classic(
          weekMobility,
          4,
          SessionStyle.stretchingMobility,
          <ClassicExercise>[
            _sets(0, 'Cat-Cow', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(1, 'Hip Flexor Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(2, 'Chest Stretch', sets: 2, reps: 8, kg: 0, rest: 30),
            _sets(3, '90/90 Breathing', sets: 2, reps: 6, kg: 0, rest: 30),
          ],
        ),
      ],
    ),
  ];

  /// Twenty completed sessions, most recent first.
  ///
  /// History pages hold 5 logs, so this fills four pages. The first page
  /// already mixes classic, AMRAP, mobility, HIIT and EMOM.
  /// Every entry is at least one day in the past.
  static const List<StoreScreenshotWorkout> history = <StoreScreenshotWorkout>[
    StoreScreenshotWorkout(
      programName: strength,
      sessionName: pushA,
      daysAgo: 1,
      hour: 18,
      minute: 30,
    ),
    StoreScreenshotWorkout(
      programName: amrap,
      sessionName: amrap15,
      daysAgo: 2,
      hour: 12,
      minute: 20,
    ),
    StoreScreenshotWorkout(
      programName: mobility,
      sessionName: hipsAndBack,
      daysAgo: 3,
      hour: 7,
      minute: 30,
    ),
    StoreScreenshotWorkout(
      programName: hiit,
      sessionName: hiitCardio,
      daysAgo: 4,
      hour: 18,
      minute: 10,
    ),
    StoreScreenshotWorkout(
      programName: emom,
      sessionName: emomLegs,
      daysAgo: 5,
      hour: 18,
      minute: 40,
    ),
    StoreScreenshotWorkout(
      programName: strength,
      sessionName: legsA,
      daysAgo: 7,
      hour: 18,
      minute: 25,
    ),
    StoreScreenshotWorkout(
      programName: strength,
      sessionName: pullA,
      daysAgo: 8,
      hour: 18,
      minute: 35,
    ),
    StoreScreenshotWorkout(
      programName: bodyweight,
      sessionName: upperBody,
      daysAgo: 9,
      hour: 12,
      minute: 5,
    ),
    StoreScreenshotWorkout(
      programName: fullBody,
      sessionName: fullBodyA,
      daysAgo: 10,
      hour: 18,
      minute: 15,
    ),
    StoreScreenshotWorkout(
      programName: hiit,
      sessionName: tabata,
      daysAgo: 12,
      hour: 7,
      minute: 15,
    ),
    StoreScreenshotWorkout(
      programName: strength,
      sessionName: pushB,
      daysAgo: 13,
      hour: 18,
      minute: 50,
    ),
    StoreScreenshotWorkout(
      programName: amrap,
      sessionName: amrap20,
      daysAgo: 14,
      hour: 18,
      minute: 20,
    ),
    StoreScreenshotWorkout(
      programName: week,
      sessionName: weekStrength,
      daysAgo: 16,
      hour: 18,
      minute: 30,
    ),
    StoreScreenshotWorkout(
      programName: mobility,
      sessionName: shouldersAndNeck,
      daysAgo: 17,
      hour: 7,
      minute: 35,
    ),
    StoreScreenshotWorkout(
      programName: emom,
      sessionName: emomUpper,
      daysAgo: 19,
      hour: 18,
      minute: 5,
    ),
    StoreScreenshotWorkout(
      programName: bodyweight,
      sessionName: lowerBody,
      daysAgo: 20,
      hour: 12,
      minute: 15,
    ),
    StoreScreenshotWorkout(
      programName: strength,
      sessionName: legsB,
      daysAgo: 22,
      hour: 18,
      minute: 45,
    ),
    StoreScreenshotWorkout(
      programName: hiit,
      sessionName: hiitFullBody,
      daysAgo: 24,
      hour: 18,
      minute: 0,
    ),
    StoreScreenshotWorkout(
      programName: fullBody,
      sessionName: fullBodyB,
      daysAgo: 26,
      hour: 18,
      minute: 20,
    ),
    StoreScreenshotWorkout(
      programName: bodyweight,
      sessionName: homeCircuit,
      daysAgo: 28,
      hour: 12,
      minute: 30,
    ),
  ];
}

Program _program(String name, String description, List<Session> sessions) =>
    Program.forCreation(
      name: name,
      description: description,
      sessions: sessions,
    );

ClassicSession _classic(
  String name,
  int order,
  SessionStyle style,
  List<ClassicExercise> exercises,
) => ClassicSession.forCreation(
  name: name,
  orderInProgram: order,
  style: style,
  exercises: exercises,
);

AmrapSession _amrap(
  String name,
  int order,
  SessionStyle style,
  int minutes,
  List<AmrapExercise> exercises,
) => AmrapSession.forCreation(
  name: name,
  orderInProgram: order,
  style: style,
  duration: Duration(minutes: minutes),
  exercises: exercises,
);

EmomSession _emom(
  String name,
  int order,
  SessionStyle style,
  int rounds,
  List<EmomExercise> exercises,
) => EmomSession.forCreation(
  name: name,
  orderInProgram: order,
  style: style,
  roundNumber: rounds,
  exercises: exercises,
);

HiitSession _hiit(
  String name,
  int order,
  SessionStyle style,
  int rounds,
  List<HiitExercise> exercises,
) => HiitSession.forCreation(
  name: name,
  orderInProgram: order,
  style: style,
  roundNumber: rounds,
  exercises: exercises,
);

ClassicExercise _sets(
  int order,
  String name, {
  required int sets,
  required int reps,
  required double kg,
  required int rest,
}) => ClassicExercise.forCreation(
  orderInSession: order,
  name: name,
  templateParameters: ClassicExerciseParameters(
    sets: List<ClassicExerciseSet>.generate(
      sets,
      (int index) => ClassicExerciseSet(
        orderInExercise: index,
        repsNumber: reps,
        weight: kg,
        restDuration: Duration(seconds: rest),
      ),
    ),
  ),
);

AmrapExercise _amrapExercise(
  int order,
  String name, {
  required int reps,
  double kg = 0,
}) => AmrapExercise.forCreation(
  orderInSession: order,
  name: name,
  templateParameters: AmrapExerciseParameters(repsNumber: reps, weight: kg),
);

EmomExercise _emomExercise(
  int order,
  String name, {
  required int reps,
  required int seconds,
  double kg = 0,
}) => EmomExercise.forCreation(
  orderInSession: order,
  name: name,
  templateParameters: EmomExerciseParameters(
    duration: Duration(seconds: seconds),
    repsNumber: reps,
    weight: kg,
  ),
);

HiitExercise _hiitExercise(
  int order,
  String name, {
  required int effort,
  required int recover,
}) => HiitExercise.forCreation(
  orderInSession: order,
  name: name,
  templateParameters: HiitExerciseParameters(
    effortDuration: Duration(seconds: effort),
    restDuration: Duration(seconds: recover),
    weight: 0,
  ),
);
