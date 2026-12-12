import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:trainer_backend/models/auth/enums/session_measures_consent_status.dart';

part 'session_measures_consent.g.dart';

/// The athlete's recorded answer to the session measures consent.
///
/// Kept on the profile as GDPR art. 7(1) proof: what was answered, when, and
/// under which privacy policy version. A profile without an answer carries no
/// [SessionMeasuresConsent] at all.
@JsonSerializable(fieldRename: FieldRename.snake)
@CopyWith()
class SessionMeasuresConsent {
  /// Creates a [SessionMeasuresConsent].
  const SessionMeasuresConsent({
    required this.status,
    required this.answeredAt,
    required this.policyVersion,
  });

  /// Creates a [SessionMeasuresConsent] from a JSON object.
  factory SessionMeasuresConsent.fromJson(Map<String, dynamic> json) =>
      _$SessionMeasuresConsentFromJson(json);

  /// Whether the consent is granted or refused.
  final SessionMeasuresConsentStatus status;

  /// When the server recorded the answer.
  final DateTime answeredAt;

  /// The privacy policy version in force when the athlete answered.
  final String policyVersion;

  /// Whether Trainer may keep session measures with this account.
  bool get isGranted => status == SessionMeasuresConsentStatus.granted;

  /// Converts this [SessionMeasuresConsent] to a JSON object.
  Map<String, dynamic> toJson() => _$SessionMeasuresConsentToJson(this);
}
