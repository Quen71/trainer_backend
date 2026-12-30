// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weekly_goal.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WeeklyGoal _$WeeklyGoalFromJson(Map<String, dynamic> json) => WeeklyGoal(
  sessions: (json['sessions'] as List<dynamic>)
      .map((e) => WeeklyGoalSession.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$WeeklyGoalToJson(WeeklyGoal instance) =>
    <String, dynamic>{
      'sessions': instance.sessions.map((e) => e.toJson()).toList(),
    };

WeeklyGoalSession _$WeeklyGoalSessionFromJson(Map<String, dynamic> json) =>
    WeeklyGoalSession(
      weekday: (json['weekday'] as num).toInt(),
      sessionId: (json['session_id'] as num).toInt(),
      sessionName: json['session_name'] as String,
      programId: (json['program_id'] as num).toInt(),
      programName: json['program_name'] as String,
      placedOn: const CalendarDayConverter().fromJson(
        json['placed_on'] as String,
      ),
    );

Map<String, dynamic> _$WeeklyGoalSessionToJson(WeeklyGoalSession instance) =>
    <String, dynamic>{
      'weekday': instance.weekday,
      'session_id': instance.sessionId,
      'session_name': instance.sessionName,
      'program_id': instance.programId,
      'program_name': instance.programName,
      'placed_on': const CalendarDayConverter().toJson(instance.placedOn),
    };

WeeklyGoalPlacement _$WeeklyGoalPlacementFromJson(Map<String, dynamic> json) =>
    WeeklyGoalPlacement(
      weekday: (json['weekday'] as num).toInt(),
      sessionId: (json['session_id'] as num).toInt(),
    );

Map<String, dynamic> _$WeeklyGoalPlacementToJson(
  WeeklyGoalPlacement instance,
) => <String, dynamic>{
  'weekday': instance.weekday,
  'session_id': instance.sessionId,
};
