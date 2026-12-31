import 'package:trainer_backend/models/api/create_session_log_response.dart';
import 'package:trainer_backend/trainer_backend.dart';

/// Records sessions at chosen dates with chosen performances, for the record
/// rules of a note's content.
///
/// The sessions must already be stored (see `SessionLogHelper.storedSession`).
/// Cleanup is left to the caller.
class RecordsHelper {
  RecordsHelper._();

  /// The weight a skipped element of [recordRounds] holds, as its last
  /// target: heavier than any weight the tests perform.
  static const double skippedTarget = 200;

  /// The moment [days] days before now: sessions are compared by date, so
  /// each test places its sessions in the past, oldest first.
  static DateTime daysAgo(int days) =>
      DateTime.now().subtract(Duration(days: days));

  /// A set of [reps] repetitions at [weight] kg, numbered [number] in its
  /// exercise.
  static SetLog set(
    double weight,
    int reps, {
    int number = 1,
    bool skipped = false,
  }) => SetLog(
    number: number,
    weight: weight,
    reps: reps,
    restDuration: const Duration(minutes: 1),
    isSkipped: skipped,
  );

  /// Sets numbered from 1, one per `(weight, reps)` pair.
  static List<SetLog> sets(List<(double, int)> performances) => <SetLog>[
    for (int i = 0; i < performances.length; i++)
      set(performances[i].$1, performances[i].$2, number: i + 1),
  ];

  /// The snapshot of [session] with [places][i] as the `(weight, reps)` sets
  /// planned at its i-th planned exercise, numbered from 1 like
  /// [sets].
  static PlannedSessionSnapshot<ClassicExerciseParameters> classicSnapshot(
    ClassicSession session,
    List<List<(double, int)>> places,
  ) => PlannedSessionSnapshot<ClassicExerciseParameters>(
    exercises: <PlannedExerciseSnapshot<ClassicExerciseParameters>>[
      for (int i = 0; i < places.length; i++)
        PlannedExerciseSnapshot<ClassicExerciseParameters>(
          sessionExerciseId: session.exercises[i].id,
          orderInSession: i,
          name: session.exercises[i].name,
          objective: ClassicExerciseParameters(
            sets: <ClassicExerciseSet>[
              for (int s = 0; s < places[i].length; s++)
                ClassicExerciseSet(
                  orderInExercise: s + 1,
                  repsNumber: places[i][s].$2,
                  weight: places[i][s].$1,
                  restDuration: const Duration(minutes: 1),
                ),
            ],
          ),
        ),
    ],
  );

  /// Records [session] on [on], with [places][i] as the sets performed at the
  /// session's i-th planned exercise. A place left out, or `null`, is not
  /// recorded. [snapshot] is the planned session snapshot sent with it, and
  /// [localDay] its local day, the date of [on] by default.
  static Future<CreateSessionLogResponse> recordClassic(
    ClassicSession session, {
    required DateTime on,
    required List<List<SetLog>?> places,
    DateTime? localDay,
    PlannedSessionSnapshot<ClassicExerciseParameters>? snapshot,
  }) => HistoryService.createSessionLog(
    ClassicSessionLog.forCreation(
      sessionId: session.id,
      name: session.name,
      startedAt: on,
      endedAt: on.add(const Duration(hours: 1)),
      localDay: localDay ?? on,
      rounds: <RoundLog<ClassicExerciseLog>>[
        RoundLog<ClassicExerciseLog>.forCreation(
          roundNumber: 1,
          exercises: <ClassicExerciseLog>[
            for (int i = 0; i < places.length; i++)
              if (places[i] case final List<SetLog> sets)
                ClassicExerciseLog.forCreation(
                  sessionExerciseId: session.exercises[i].id,
                  orderInRoundLog: i,
                  sets: sets,
                ),
          ],
        ),
      ],
      plannedSessionSnapshot: snapshot,
    ),
  );

  /// Records [session] (AMRAP, EMOM or HIIT) on [on], one round per entry of
  /// [weights], each round holding the session's first planned exercise at
  /// that weight; a `null` weight is an element the athlete skipped, holding a
  /// heavy last target ([skippedTarget]) that must never count. [reps] gives
  /// the repetitions of each round (AMRAP and EMOM); by default 15 in AMRAP
  /// and 12 in EMOM. [snapshot] is the planned session snapshot sent with
  /// it, of the session's format. Its local day is the date of [on].
  static Future<CreateSessionLogResponse> recordRounds(
    Session session, {
    required DateTime on,
    required List<double?> weights,
    List<int>? reps,
    PlannedSessionSnapshot<Object>? snapshot,
  }) {
    final DateTime endedAt = on.add(const Duration(hours: 1));
    RoundLog<T> round<T extends ExerciseLog>(int index, T exercise) =>
        RoundLog<T>.forCreation(
          roundNumber: index + 1,
          exercises: <T>[exercise],
        );
    final SessionLog log = switch (session) {
      AmrapSession() => AmrapSessionLog.forCreation(
        sessionId: session.id,
        name: session.name,
        startedAt: on,
        endedAt: endedAt,
        localDay: on,
        rounds: <RoundLog<AmrapExerciseLog>>[
          for (int i = 0; i < weights.length; i++)
            round(
              i,
              AmrapExerciseLog.forCreation(
                sessionExerciseId: session.exercises.first.id,
                orderInRoundLog: 0,
                repsNumber: reps?[i] ?? 15,
                weight: weights[i] ?? skippedTarget,
              ).copyWith(isSkipped: weights[i] == null),
            ),
        ],
        plannedSessionSnapshot:
            snapshot as PlannedSessionSnapshot<AmrapExerciseParameters>?,
      ),
      EmomSession() => EmomSessionLog.forCreation(
        sessionId: session.id,
        name: session.name,
        startedAt: on,
        endedAt: endedAt,
        localDay: on,
        rounds: <RoundLog<EmomExerciseLog>>[
          for (int i = 0; i < weights.length; i++)
            round(
              i,
              EmomExerciseLog.forCreation(
                sessionExerciseId: session.exercises.first.id,
                orderInRoundLog: 0,
                duration: const Duration(seconds: 40),
                repsNumber: reps?[i] ?? 12,
                weight: weights[i] ?? skippedTarget,
              ).copyWith(isSkipped: weights[i] == null),
            ),
        ],
        plannedSessionSnapshot:
            snapshot as PlannedSessionSnapshot<EmomExerciseParameters>?,
      ),
      HiitSession() => HiitSessionLog.forCreation(
        sessionId: session.id,
        name: session.name,
        startedAt: on,
        endedAt: endedAt,
        localDay: on,
        rounds: <RoundLog<HiitExerciseLog>>[
          for (int i = 0; i < weights.length; i++)
            round(
              i,
              HiitExerciseLog.forCreation(
                sessionExerciseId: session.exercises.first.id,
                orderInRoundLog: 0,
                effortDuration: const Duration(seconds: 30),
                restDuration: const Duration(seconds: 15),
                weight: weights[i] ?? skippedTarget,
              ).copyWith(isSkipped: weights[i] == null),
            ),
        ],
        plannedSessionSnapshot:
            snapshot as PlannedSessionSnapshot<HiitExerciseParameters>?,
      ),
      _ => throw ArgumentError('Not a round-based session: $session'),
    };
    return HistoryService.createSessionLog(log);
  }

  /// The planned duration [amrapLog] gives the snapshot by default.
  static const Duration amrapDuration = Duration(minutes: 20);

  /// [session] (AMRAP) recorded on [on], one round per entry of [rounds]:
  /// the repetitions performed at each of the session's planned exercises in
  /// turn, at 20 kg; a `null` is an exercise the athlete skipped, holding its
  /// last target. The last round is unfinished when [lastRoundUnfinished]:
  /// it holds only the exercises reached before the end of the time.
  ///
  /// The planned session snapshot sent with it has the AMRAP [duration] and
  /// the planned exercises the rounds reach, each with an objective of 15
  /// repetitions at 20 kg; a `null` [duration] sends no snapshot. [localDay]
  /// is its local day, the date of [on] by default.
  static AmrapSessionLog amrapLog(
    AmrapSession session, {
    required DateTime on,
    required List<List<int?>> rounds,
    bool lastRoundUnfinished = false,
    Duration? duration = amrapDuration,
    DateTime? localDay,
  }) {
    final int placeCount = rounds.fold(
      0,
      (int count, List<int?> round) =>
          round.length > count ? round.length : count,
    );
    return AmrapSessionLog.forCreation(
      sessionId: session.id,
      name: session.name,
      startedAt: on,
      endedAt: on.add(amrapDuration),
      localDay: localDay ?? on,
      rounds: <RoundLog<AmrapExerciseLog>>[
        for (int i = 0; i < rounds.length; i++)
          RoundLog<AmrapExerciseLog>.forCreation(
            roundNumber: i + 1,
            isCompleted: !(lastRoundUnfinished && i == rounds.length - 1),
            exercises: <AmrapExerciseLog>[
              for (int j = 0; j < rounds[i].length; j++)
                AmrapExerciseLog.forCreation(
                  sessionExerciseId: session.exercises[j].id,
                  orderInRoundLog: j,
                  repsNumber: rounds[i][j] ?? 15,
                  weight: 20,
                ).copyWith(isSkipped: rounds[i][j] == null),
            ],
          ),
      ],
      plannedSessionSnapshot: duration == null
          ? null
          : PlannedSessionSnapshot<AmrapExerciseParameters>(
              duration: duration,
              exercises: <PlannedExerciseSnapshot<AmrapExerciseParameters>>[
                for (int j = 0; j < placeCount; j++)
                  PlannedExerciseSnapshot<AmrapExerciseParameters>(
                    sessionExerciseId: session.exercises[j].id,
                    orderInSession: j,
                    name: session.exercises[j].name,
                    objective: const AmrapExerciseParameters(
                      repsNumber: 15,
                      weight: 20,
                    ),
                  ),
              ],
            ),
    );
  }

  /// Records [amrapLog] with the same arguments.
  static Future<CreateSessionLogResponse> recordAmrap(
    AmrapSession session, {
    required DateTime on,
    required List<List<int?>> rounds,
    bool lastRoundUnfinished = false,
    Duration? duration = amrapDuration,
    DateTime? localDay,
  }) => HistoryService.createSessionLog(
    amrapLog(
      session,
      on: on,
      rounds: rounds,
      lastRoundUnfinished: lastRoundUnfinished,
      duration: duration,
      localDay: localDay,
    ),
  );
}
