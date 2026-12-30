import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/goal/weekly_goal.dart';
import 'package:trainer_backend/models/history/converters/calendar_day_converter.dart';

part 'training_week.g.dart';

/// What the You screen shows of the athlete's training week, judged by the
/// server (ADR 0005 and 0007 in the app repository).
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class TrainingWeekOverview {
  /// Creates a [TrainingWeekOverview].
  const TrainingWeekOverview({
    required this.today,
    this.goal,
    required this.currentWeek,
    required this.hasProgram,
  });

  /// Creates a [TrainingWeekOverview] from a JSON object.
  factory TrainingWeekOverview.fromJson(Map<String, dynamic> json) =>
      _$TrainingWeekOverviewFromJson(json);

  /// The day the server judged the week on: the date the phone sent, or the
  /// date in Paris when the phone's was too far from it.
  @CalendarDayConverter()
  final DateTime today;

  /// The Objectif de la semaine as last saved; `null` without one.
  final WeeklyGoal? goal;

  /// The week holding [today].
  final TrainingWeek currentWeek;

  /// Whether the athlete has at least one program.
  final bool hasProgram;

  /// Converts this [TrainingWeekOverview] to a JSON object.
  Map<String, dynamic> toJson() => _$TrainingWeekOverviewToJson(this);
}

/// One week of the athlete.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class TrainingWeek {
  /// Creates a [TrainingWeek].
  const TrainingWeek({
    required this.days,
    required this.doneCount,
    required this.targetCount,
    required this.extraCount,
    this.verdict,
  });

  /// Creates a [TrainingWeek] from a JSON object.
  factory TrainingWeek.fromJson(Map<String, dynamic> json) =>
      _$TrainingWeekFromJson(json);

  /// The seven days, from the first day of the week the phone sent.
  final List<TrainingWeekDay> days;

  /// How many placed sessions are done (« 2 » in « 2 sur 3 séances »).
  final int doneCount;

  /// How many are to be done (« 3 »); 0 without an Objectif de la semaine, or
  /// when it [startsNextWeek].
  final int targetCount;

  /// How many Séances en plus were done (« +1 »): every session done that is
  /// not one of [doneCount].
  final int extraCount;

  /// How the server judges the week; `null` for a verdict this package does
  /// not know, so that a rule added on the server never breaks an older app.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final TrainingWeekVerdict? verdict;

  /// Whether the whole Objectif de la semaine starts the following week:
  /// every session was placed on a day already passed, and none is done.
  bool get startsNextWeek =>
      verdict == TrainingWeekVerdict.noGoal &&
      days.any(
        (TrainingWeekDay day) => day.sessions.any(
          (TrainingWeekSession session) =>
              session.state == TrainingWeekSessionState.startsNextWeek,
        ),
      );

  /// Converts this [TrainingWeek] to a JSON object.
  Map<String, dynamic> toJson() => _$TrainingWeekToJson(this);
}

/// The verdict of a week.
@JsonEnum(valueField: 'jsonValue')
enum TrainingWeekVerdict {
  /// The week is not over, nor réussie yet.
  inProgress('in_progress'),

  /// Semaine réussie: every session to be done is done.
  met('met'),

  /// The week has no Objectif de la semaine, or one that only starts the
  /// following week ([TrainingWeek.startsNextWeek]): it is not judged.
  noGoal('no_goal');

  const TrainingWeekVerdict(this.jsonValue);

  /// The verdict as the server writes it.
  final String jsonValue;
}

/// One day of a [TrainingWeek].
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class TrainingWeekDay {
  /// Creates a [TrainingWeekDay].
  const TrainingWeekDay({required this.day, required this.sessions});

  /// Creates a [TrainingWeekDay] from a JSON object. A session in a state
  /// this package does not know is left out, so that a rule added on the
  /// server never breaks an older app.
  factory TrainingWeekDay.fromJson(Map<String, dynamic> json) =>
      _$TrainingWeekDayFromJson(<String, dynamic>{
        ...json,
        'sessions': <dynamic>[
          for (final dynamic session in json['sessions'] as List<dynamic>)
            if (TrainingWeekSessionState.values.any(
              (TrainingWeekSessionState s) =>
                  s.jsonValue == (session as Map<String, dynamic>)['state'],
            ))
              session,
        ],
      });

  /// The date of this day.
  @CalendarDayConverter()
  final DateTime day;

  /// The placed sessions of this day in the order they were placed, then the
  /// other sessions done on it in the order they were done.
  ///
  /// A placed session done on another day is in both: here as
  /// [TrainingWeekSessionState.doneAnotherDay], and as
  /// [TrainingWeekSessionState.done] on the day it was done.
  final List<TrainingWeekSession> sessions;

  /// Whether this is a Jour de repos: no session placed, none done.
  bool get isRestDay => sessions.isEmpty;

  /// Converts this [TrainingWeekDay] to a JSON object.
  Map<String, dynamic> toJson() => _$TrainingWeekDayToJson(this);
}

/// A session of a [TrainingWeekDay]: placed there by the Objectif de la
/// semaine, done there, or both.
@JsonSerializable(fieldRename: FieldRename.snake)
class TrainingWeekSession {
  /// Creates a [TrainingWeekSession].
  const TrainingWeekSession({
    this.sessionId,
    required this.sessionName,
    this.programId,
    required this.programName,
    required this.state,
    this.plannedDay,
    this.doneDay,
    this.sessionLogId,
  });

  /// Creates a [TrainingWeekSession] from a JSON object.
  factory TrainingWeekSession.fromJson(Map<String, dynamic> json) =>
      _$TrainingWeekSessionFromJson(json);

  /// The program session; `null` once it is deleted.
  final int? sessionId;

  /// The name of the session: on the day it was done, otherwise the current
  /// one.
  final String sessionName;

  /// The program of the session; `null` once the session is deleted.
  final int? programId;

  /// The name of the program, as [sessionName].
  final String programName;

  /// Where the session stands.
  final TrainingWeekSessionState state;

  /// The day the session is placed on, before or after [doneDay] when it was
  /// caught up or done early; `null` for a Séance en plus.
  @CalendarDayConverter()
  final DateTime? plannedDay;

  /// The local day the session was done on; `null` when it is not done.
  @CalendarDayConverter()
  final DateTime? doneDay;

  /// The note of the session; `null` when it is not done.
  final int? sessionLogId;

  /// Converts this [TrainingWeekSession] to a JSON object.
  Map<String, dynamic> toJson() => _$TrainingWeekSessionToJson(this);
}

/// Where a session of a week stands.
@JsonEnum(valueField: 'jsonValue')
enum TrainingWeekSessionState {
  /// Recorded on this day with at least one performed element.
  done('done'),

  /// Placed on this day, and done early or caught up on another one of the
  /// week, its [TrainingWeekSession.doneDay].
  doneAnotherDay('done_another_day'),

  /// Placed today, not done yet.
  today('today'),

  /// Placed on a day to come.
  upcoming('upcoming'),

  /// Séance à rattraper: its day has passed without it being done.
  toCatchUp('to_catch_up'),

  /// Placed on a day already passed, and not done by then: it starts the
  /// following week. Never to catch up, nor counted in
  /// [TrainingWeek.targetCount].
  startsNextWeek('starts_next_week');

  const TrainingWeekSessionState(this.jsonValue);

  /// The state as the server writes it.
  final String jsonValue;
}
