// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_log_with_records.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SessionLogWithRecords _$SessionLogWithRecordsFromJson(
  Map<String, dynamic> json,
) => SessionLogWithRecords(
  sessionLog: SessionLog.fromJson(json['session_log'] as Map<String, dynamic>),
  records: SessionLogRecords.fromJson(json['records'] as Map<String, dynamic>),
);

Map<String, dynamic> _$SessionLogWithRecordsToJson(
  SessionLogWithRecords instance,
) => <String, dynamic>{
  'session_log': instance.sessionLog.toJson(),
  'records': instance.records.toJson(),
};
