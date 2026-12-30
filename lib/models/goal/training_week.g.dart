// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'training_week.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TrainingWeekOverview _$TrainingWeekOverviewFromJson(
  Map<String, dynamic> json,
) => TrainingWeekOverview(
  today: const CalendarDayConverter().fromJson(json['today'] as String),
  goal: json['goal'] == null
      ? null
      : WeeklyGoal.fromJson(json['goal'] as Map<String, dynamic>),
  currentWeek: TrainingWeek.fromJson(
    json['current_week'] as Map<String, dynamic>,
  ),
  pastWeeks: (json['past_weeks'] as List<dynamic>)
      .map((e) => TrainingWeek.fromJson(e as Map<String, dynamic>))
      .toList(),
  streak: (json['streak'] as num?)?.toInt(),
  nextSessions: (json['next_sessions'] as List<dynamic>)
      .map((e) => NextSession.fromJson(e as Map<String, dynamic>))
      .toList(),
  hasProgram: json['has_program'] as bool,
);

Map<String, dynamic> _$TrainingWeekOverviewToJson(
  TrainingWeekOverview instance,
) => <String, dynamic>{
  'today': const CalendarDayConverter().toJson(instance.today),
  'goal': instance.goal?.toJson(),
  'current_week': instance.currentWeek.toJson(),
  'past_weeks': instance.pastWeeks.map((e) => e.toJson()).toList(),
  'streak': instance.streak,
  'next_sessions': instance.nextSessions.map((e) => e.toJson()).toList(),
  'has_program': instance.hasProgram,
};

NextSession _$NextSessionFromJson(Map<String, dynamic> json) => NextSession(
  day: const CalendarDayConverter().fromJson(json['day'] as String),
  sessionId: (json['session_id'] as num).toInt(),
  sessionName: json['session_name'] as String,
  programId: (json['program_id'] as num).toInt(),
  programName: json['program_name'] as String,
);

Map<String, dynamic> _$NextSessionToJson(NextSession instance) =>
    <String, dynamic>{
      'day': const CalendarDayConverter().toJson(instance.day),
      'session_id': instance.sessionId,
      'session_name': instance.sessionName,
      'program_id': instance.programId,
      'program_name': instance.programName,
    };

TrainingWeek _$TrainingWeekFromJson(Map<String, dynamic> json) => TrainingWeek(
  days: (json['days'] as List<dynamic>)
      .map((e) => TrainingWeekDay.fromJson(e as Map<String, dynamic>))
      .toList(),
  doneCount: (json['done_count'] as num).toInt(),
  targetCount: (json['target_count'] as num).toInt(),
  extraCount: (json['extra_count'] as num).toInt(),
  verdict: $enumDecodeNullable(
    _$TrainingWeekVerdictEnumMap,
    json['verdict'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  startsNextWeek: json['starts_next_week'] as bool,
  streakLength: (json['streak_length'] as num).toInt(),
);

Map<String, dynamic> _$TrainingWeekToJson(TrainingWeek instance) =>
    <String, dynamic>{
      'days': instance.days.map((e) => e.toJson()).toList(),
      'done_count': instance.doneCount,
      'target_count': instance.targetCount,
      'extra_count': instance.extraCount,
      'verdict': _$TrainingWeekVerdictEnumMap[instance.verdict],
      'starts_next_week': instance.startsNextWeek,
      'streak_length': instance.streakLength,
    };

const _$TrainingWeekVerdictEnumMap = {
  TrainingWeekVerdict.inProgress: 'in_progress',
  TrainingWeekVerdict.met: 'met',
  TrainingWeekVerdict.missed: 'missed',
  TrainingWeekVerdict.excused: 'excused',
  TrainingWeekVerdict.noGoal: 'no_goal',
};

TrainingWeekDay _$TrainingWeekDayFromJson(Map<String, dynamic> json) =>
    TrainingWeekDay(
      day: const CalendarDayConverter().fromJson(json['day'] as String),
      joker: $enumDecodeNullable(
        _$JokerReasonEnumMap,
        json['joker'],
        unknownValue: JokerReason.other,
      ),
      sessions: (json['sessions'] as List<dynamic>)
          .map((e) => TrainingWeekSession.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$TrainingWeekDayToJson(TrainingWeekDay instance) =>
    <String, dynamic>{
      'day': const CalendarDayConverter().toJson(instance.day),
      'joker': _$JokerReasonEnumMap[instance.joker],
      'sessions': instance.sessions.map((e) => e.toJson()).toList(),
    };

const _$JokerReasonEnumMap = {
  JokerReason.vacation: 'vacation',
  JokerReason.work: 'work',
  JokerReason.family: 'family',
  JokerReason.rest: 'rest',
  JokerReason.other: 'other',
};

TrainingWeekSession _$TrainingWeekSessionFromJson(Map<String, dynamic> json) =>
    TrainingWeekSession(
      sessionId: (json['session_id'] as num?)?.toInt(),
      sessionName: json['session_name'] as String?,
      programId: (json['program_id'] as num?)?.toInt(),
      programName: json['program_name'] as String?,
      state: $enumDecode(_$TrainingWeekSessionStateEnumMap, json['state']),
      plannedDay: _$JsonConverterFromJson<String, DateTime>(
        json['planned_day'],
        const CalendarDayConverter().fromJson,
      ),
      doneDay: _$JsonConverterFromJson<String, DateTime>(
        json['done_day'],
        const CalendarDayConverter().fromJson,
      ),
      sessionLogId: (json['session_log_id'] as num?)?.toInt(),
      isHidden: json['is_hidden'] as bool,
    );

Map<String, dynamic> _$TrainingWeekSessionToJson(
  TrainingWeekSession instance,
) => <String, dynamic>{
  'session_id': instance.sessionId,
  'session_name': instance.sessionName,
  'program_id': instance.programId,
  'program_name': instance.programName,
  'state': _$TrainingWeekSessionStateEnumMap[instance.state]!,
  'planned_day': _$JsonConverterToJson<String, DateTime>(
    instance.plannedDay,
    const CalendarDayConverter().toJson,
  ),
  'done_day': _$JsonConverterToJson<String, DateTime>(
    instance.doneDay,
    const CalendarDayConverter().toJson,
  ),
  'session_log_id': instance.sessionLogId,
  'is_hidden': instance.isHidden,
};

const _$TrainingWeekSessionStateEnumMap = {
  TrainingWeekSessionState.done: 'done',
  TrainingWeekSessionState.doneAnotherDay: 'done_another_day',
  TrainingWeekSessionState.today: 'today',
  TrainingWeekSessionState.upcoming: 'upcoming',
  TrainingWeekSessionState.toCatchUp: 'to_catch_up',
  TrainingWeekSessionState.notDone: 'not_done',
  TrainingWeekSessionState.excused: 'excused',
  TrainingWeekSessionState.startsNextWeek: 'starts_next_week',
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
