import 'package:json_annotation/json_annotation.dart';

/// A [JsonConverter] for a calendar day: a date alone, with neither time nor
/// time zone, held in a [DateTime] and stored by Supabase as a `date`.
///
/// Only the year, month and day of the [DateTime] are written
/// (`yyyy-MM-dd`), as they stand: it is never converted to UTC. The day is
/// read back at midnight, local time.
class CalendarDayConverter implements JsonConverter<DateTime, String> {
  /// Creates an instance of [CalendarDayConverter].
  const CalendarDayConverter();

  @override
  DateTime fromJson(String json) => DateTime.parse(json);

  @override
  String toJson(DateTime object) => DateTime.utc(
    object.year,
    object.month,
    object.day,
  ).toIso8601String().substring(0, 10);
}
