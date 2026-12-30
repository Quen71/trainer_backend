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
    required this.pastWeeks,
    this.streak,
    required this.nextSessions,
    required this.hasProgram,
  });

  /// Creates a [TrainingWeekOverview] from a JSON object.
  factory TrainingWeekOverview.fromJson(Map<String, dynamic> json) =>
      _$TrainingWeekOverviewFromJson(json);

  /// The day the server judged the weeks on: the date the phone sent, or the
  /// date in Paris when the phone's was too far from it.
  @CalendarDayConverter()
  final DateTime today;

  /// The Objectif de la semaine as last saved; `null` without one.
  final WeeklyGoal? goal;

  /// The week holding [today].
  final TrainingWeek currentWeek;

  /// The last finished weeks, the most recent first: four, or fewer when the
  /// first Objectif de la semaine is more recent, none before its week.
  final List<TrainingWeek> pastWeeks;

  /// The Semaines de suite, [currentWeek] included as soon as it is
  /// [TrainingWeekVerdict.met]; `null` without an Objectif de la semaine. They
  /// count the whole history, whatever the offer of the athlete.
  final int? streak;

  /// The Prochaine séance: the nearest placed session, [today] included,
  /// neither done nor excused by a Joker; if need be, one of the next week.
  /// Empty without an Objectif de la semaine.
  ///
  /// Those of [today] still to do, one or two, in the order they were placed.
  /// Otherwise a single one, on a later [NextSession.day]: what [today] holds
  /// in [currentWeek] then tells a Jour de repos
  /// ([TrainingWeekDay.isRestDay]) from a day whose sessions are done.
  final List<NextSession> nextSessions;

  /// Whether the athlete has at least one program.
  final bool hasProgram;

  /// Converts this [TrainingWeekOverview] to a JSON object.
  Map<String, dynamic> toJson() => _$TrainingWeekOverviewToJson(this);
}

/// A Prochaine séance: a placed session to do on [day].
@JsonSerializable(fieldRename: FieldRename.snake)
class NextSession {
  /// Creates a [NextSession].
  const NextSession({
    required this.day,
    required this.sessionId,
    required this.sessionName,
    required this.programId,
    required this.programName,
  });

  /// Creates a [NextSession] from a JSON object.
  factory NextSession.fromJson(Map<String, dynamic> json) =>
      _$NextSessionFromJson(json);

  /// The day it is placed on, [TrainingWeekOverview.today] or later.
  @CalendarDayConverter()
  final DateTime day;

  /// The program session; it always exists.
  final int sessionId;

  /// Its current name.
  final String sessionName;

  /// Its program.
  final int programId;

  /// The current name of its program.
  final String programName;

  /// Converts this [NextSession] to a JSON object.
  Map<String, dynamic> toJson() => _$NextSessionToJson(this);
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
    required this.streakLength,
  });

  /// Creates a [TrainingWeek] from a JSON object.
  factory TrainingWeek.fromJson(Map<String, dynamic> json) =>
      _$TrainingWeekFromJson(json);

  /// The seven days, from the first day of the week the phone sent.
  final List<TrainingWeekDay> days;

  /// How many placed sessions are done (« 2 » in « 2 sur 3 séances »).
  final int doneCount;

  /// How many are to be done (« 3 »), those excused by a Joker and not done
  /// left out; 0 without an Objectif de la semaine, when it [startsNextWeek],
  /// or when the week is [TrainingWeekVerdict.excused].
  final int targetCount;

  /// How many Séances en plus were done (« +1 »): every session done that is
  /// not one of [doneCount].
  final int extraCount;

  /// How the server judges the week; `null` for a verdict this package does
  /// not know, so that a rule added on the server never breaks an older app.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final TrainingWeekVerdict? verdict;

  /// The length of the Semaines de suite this week belongs to, counted between
  /// two missed weeks; 0 for a missed week, which belongs to none.
  final int streakLength;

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

  /// Semaine réussie: every placed session is done or excused, and at least
  /// one is done.
  met('met'),

  /// Semaine manquée: over without being [met] nor [excused]. The only one
  /// that interrupts the Semaines de suite.
  missed('missed'),

  /// Semaine excusée: every placed session is excused by a Joker and none is
  /// done. It neither interrupts the Semaines de suite nor adds to them.
  excused('excused'),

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
  const TrainingWeekDay({
    required this.day,
    this.joker,
    required this.sessions,
  });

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

  /// The Joker of this day, by its reason; `null` without one.
  ///
  /// A reason this package does not know reads as [JokerReason.other]: the
  /// day is excused all the same.
  @JsonKey(unknownEnumValue: JokerReason.other)
  final JokerReason? joker;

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

/// Why an athlete excuses a day with a Joker. None is about health.
@JsonEnum(valueField: 'jsonValue')
enum JokerReason {
  /// Vacances.
  vacation('vacation'),

  /// Travail.
  work('work'),

  /// Famille.
  family('family'),

  /// Repos.
  rest('rest'),

  /// Autre.
  other('other');

  const JokerReason(this.jsonValue);

  /// The reason as the server writes it.
  final String jsonValue;
}

/// A session of a [TrainingWeekDay]: placed there by the Objectif de la
/// semaine, done there, or both.
@JsonSerializable(fieldRename: FieldRename.snake)
class TrainingWeekSession {
  /// Creates a [TrainingWeekSession].
  const TrainingWeekSession({
    this.sessionId,
    this.sessionName,
    this.programId,
    this.programName,
    required this.state,
    this.plannedDay,
    this.doneDay,
    this.sessionLogId,
  });

  /// Creates a [TrainingWeekSession] from a JSON object.
  factory TrainingWeekSession.fromJson(Map<String, dynamic> json) =>
      _$TrainingWeekSessionFromJson(json);

  /// The program session; `null` once it is deleted, or when the session
  /// [isHidden].
  final int? sessionId;

  /// The name of the session: on the day it was done, otherwise the current
  /// one, or the last one known once it is deleted. `null` when the session
  /// [isHidden].
  final String? sessionName;

  /// The program of the session; `null` as [sessionId].
  final int? programId;

  /// The name of the program, as [sessionName].
  final String? programName;

  /// Where the session stands.
  final TrainingWeekSessionState state;

  /// The day the session is placed on, before or after [doneDay] when it was
  /// caught up or done early; `null` for a Séance en plus.
  @CalendarDayConverter()
  final DateTime? plannedDay;

  /// The local day the session was done on; `null` when it is not done.
  @CalendarDayConverter()
  final DateTime? doneDay;

  /// The note of the session; `null` when it is not done or [isHidden].
  final int? sessionLogId;

  /// Whether the session was done too long ago for the offer of the athlete:
  /// it keeps its [state] and its days, without its name nor its note.
  bool get isHidden => sessionName == null;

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

  /// Séance à rattraper: its day has passed without it being done, and the
  /// week is not over.
  toCatchUp('to_catch_up'),

  /// Not done, in a week that is over.
  notDone('not_done'),

  /// Not done, and excused by the Joker of its day: not counted in
  /// [TrainingWeek.targetCount].
  excused('excused'),

  /// Placed on a day already passed, and not done by then: it starts the
  /// following week. Never to catch up, nor counted in
  /// [TrainingWeek.targetCount].
  startsNextWeek('starts_next_week');

  const TrainingWeekSessionState(this.jsonValue);

  /// The state as the server writes it.
  final String jsonValue;
}
