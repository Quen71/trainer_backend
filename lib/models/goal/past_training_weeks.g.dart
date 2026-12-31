// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'past_training_weeks.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PastTrainingWeeks _$PastTrainingWeeksFromJson(Map<String, dynamic> json) =>
    PastTrainingWeeks(
      weeks: (json['weeks'] as List<dynamic>)
          .map((e) => TrainingWeek.fromJson(e as Map<String, dynamic>))
          .toList(),
      isLastPage: json['is_last_page'] as bool,
    );

Map<String, dynamic> _$PastTrainingWeeksToJson(PastTrainingWeeks instance) =>
    <String, dynamic>{
      'weeks': instance.weeks.map((e) => e.toJson()).toList(),
      'is_last_page': instance.isLastPage,
    };
