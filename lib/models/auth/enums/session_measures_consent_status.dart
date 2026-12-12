import 'package:json_annotation/json_annotation.dart';

/// The athlete's answer to the session measures consent.
@JsonEnum(fieldRename: FieldRename.snake)
enum SessionMeasuresConsentStatus {
  /// The athlete lets Trainer keep session measures with their account.
  granted,

  /// The athlete refused, or withdrew, the consent: no measure is kept.
  refused,
}
