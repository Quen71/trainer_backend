import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'session_measures.g.dart';

/// The session measures kept with a recorded session.
///
/// Copied from Apple Health after the session is recorded, then frozen: the
/// server keeps the first measures written for a log. Each measure can be missing: an iPhone without a watch only estimates
/// [activeKcal]. A session log without any measure carries no
/// [SessionMeasures] at all.
@JsonSerializable(fieldRename: FieldRename.snake)
@CopyWith()
class SessionMeasures {
  /// Creates a [SessionMeasures].
  const SessionMeasures({
    this.activeKcal,
    this.totalKcal,
    this.avgHeartRate,
    this.maxHeartRate,
    this.heartRateCurve,
    this.healthWorkoutUuid,
  });

  /// Creates a [SessionMeasures] from a JSON object.
  factory SessionMeasures.fromJson(Map<String, dynamic> json) =>
      _$SessionMeasuresFromJson(json);

  /// The length of one slice of [heartRateCurve].
  static const Duration heartRateCurveStep = Duration(seconds: 10);

  /// Active energy burned, in kcal.
  final int? activeKcal;

  /// Total energy burned (active + basal), in kcal.
  final int? totalKcal;

  /// Average heart rate, in bpm.
  final int? avgHeartRate;

  /// Maximum heart rate, in bpm.
  final int? maxHeartRate;

  /// Heart rate in bpm, one value per [heartRateCurveStep] slice since the
  /// session's `startedAt`; `null` for a slice without a measure.
  final List<int?>? heartRateCurve;

  /// The UUID of the workout saved in Apple Health, used to catch measures up.
  final String? healthWorkoutUuid;

  /// Converts this [SessionMeasures] to a JSON object.
  Map<String, dynamic> toJson() => _$SessionMeasuresToJson(this);
}
