// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_measures_consent.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$SessionMeasuresConsentCWProxy {
  SessionMeasuresConsent status(SessionMeasuresConsentStatus status);

  SessionMeasuresConsent answeredAt(DateTime answeredAt);

  SessionMeasuresConsent policyVersion(String policyVersion);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `SessionMeasuresConsent(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// SessionMeasuresConsent(...).copyWith(id: 12, name: "My name")
  /// ```
  SessionMeasuresConsent call({
    SessionMeasuresConsentStatus status,
    DateTime answeredAt,
    String policyVersion,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfSessionMeasuresConsent.copyWith(...)` or call `instanceOfSessionMeasuresConsent.copyWith.fieldName(value)` for a single field.
class _$SessionMeasuresConsentCWProxyImpl
    implements _$SessionMeasuresConsentCWProxy {
  const _$SessionMeasuresConsentCWProxyImpl(this._value);

  final SessionMeasuresConsent _value;

  @override
  SessionMeasuresConsent status(SessionMeasuresConsentStatus status) =>
      call(status: status);

  @override
  SessionMeasuresConsent answeredAt(DateTime answeredAt) =>
      call(answeredAt: answeredAt);

  @override
  SessionMeasuresConsent policyVersion(String policyVersion) =>
      call(policyVersion: policyVersion);

  /// Creates a new instance with the provided field values.
  /// Omitted fields keep their values; explicit `null` clears nullable fields.
  /// The public API rejects `null` for non-nullable fields. To update a single field use `SessionMeasuresConsent(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// SessionMeasuresConsent(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  SessionMeasuresConsent call({
    Object? status = const $CopyWithPlaceholder(),
    Object? answeredAt = const $CopyWithPlaceholder(),
    Object? policyVersion = const $CopyWithPlaceholder(),
  }) {
    return SessionMeasuresConsent(
      status: status == const $CopyWithPlaceholder() || status == null
          ? _value.status
          // ignore: cast_nullable_to_non_nullable
          : status as SessionMeasuresConsentStatus,
      answeredAt:
          answeredAt == const $CopyWithPlaceholder() || answeredAt == null
          ? _value.answeredAt
          // ignore: cast_nullable_to_non_nullable
          : answeredAt as DateTime,
      policyVersion:
          policyVersion == const $CopyWithPlaceholder() || policyVersion == null
          ? _value.policyVersion
          // ignore: cast_nullable_to_non_nullable
          : policyVersion as String,
    );
  }
}

extension $SessionMeasuresConsentCopyWith on SessionMeasuresConsent {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfSessionMeasuresConsent.copyWith(...)` or `instanceOfSessionMeasuresConsent.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$SessionMeasuresConsentCWProxy get copyWith =>
      _$SessionMeasuresConsentCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SessionMeasuresConsent _$SessionMeasuresConsentFromJson(
  Map<String, dynamic> json,
) => SessionMeasuresConsent(
  status: $enumDecode(_$SessionMeasuresConsentStatusEnumMap, json['status']),
  answeredAt: DateTime.parse(json['answered_at'] as String),
  policyVersion: json['policy_version'] as String,
);

Map<String, dynamic> _$SessionMeasuresConsentToJson(
  SessionMeasuresConsent instance,
) => <String, dynamic>{
  'status': _$SessionMeasuresConsentStatusEnumMap[instance.status]!,
  'answered_at': instance.answeredAt.toIso8601String(),
  'policy_version': instance.policyVersion,
};

const _$SessionMeasuresConsentStatusEnumMap = {
  SessionMeasuresConsentStatus.granted: 'granted',
  SessionMeasuresConsentStatus.refused: 'refused',
};
