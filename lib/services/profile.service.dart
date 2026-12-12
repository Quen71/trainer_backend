import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/clients/trainer.api.dart';
import 'package:trainer_backend/exceptions/exceptions.export.dart';
import 'package:trainer_backend/models/auth/enums/session_measures_consent_status.dart';
import 'package:trainer_backend/models/auth/session_measures_consent.dart';
import 'package:trainer_backend/utils/rpc.guard.dart';

/// Manages the signed-in athlete's profile settings.
///
/// Today it records the athlete's answer to the session measures consent: the
/// consent Trainer asks before keeping session measures (kcal, heart rate)
/// with the account. The answer is given once, and can be withdrawn at any
/// time; withdrawing erases every session measure already kept. The profile
/// keeps the latest answer, and the server appends every answer to a consent
/// journal (`session_measures_consent_events`) as GDPR art. 7(1) proof.
///
/// All methods normalize Supabase errors into [TrainerBackendException]
/// subclasses via [RpcGuard].
class ProfileService {
  /// The constructor is private to prevent instantiation of the class.
  const ProfileService._();

  /// A private getter for the Supabase client instance.
  static SupabaseClient get _client => TrainerAPI.client;

  /// Records that the athlete grants the session measures consent.
  ///
  /// - [policyVersion]: The privacy policy version shown to the athlete.
  ///
  /// Returns the recorded [SessionMeasuresConsent], dated by the server.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<SessionMeasuresConsent> grantSessionMeasuresConsent({
    required String policyVersion,
  }) => _answer(
    operation: 'grantSessionMeasuresConsent',
    status: SessionMeasuresConsentStatus.granted,
    policyVersion: policyVersion,
  );

  /// Records that the athlete refuses the session measures consent.
  ///
  /// Use it for the first answer on the consent screen. Any session measure
  /// already kept on the account is erased in the same transaction.
  ///
  /// - [policyVersion]: The privacy policy version shown to the athlete.
  ///
  /// Returns the recorded [SessionMeasuresConsent], dated by the server.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<SessionMeasuresConsent> refuseSessionMeasuresConsent({
    required String policyVersion,
  }) => _answer(
    operation: 'refuseSessionMeasuresConsent',
    status: SessionMeasuresConsentStatus.refused,
    policyVersion: policyVersion,
  );

  /// Withdraws a previously granted session measures consent.
  ///
  /// Every session measure kept on the account is erased at once, in the same
  /// transaction as the answer, and no measure can be written afterwards until
  /// the consent is granted again.
  ///
  /// - [policyVersion]: The privacy policy version in force.
  ///
  /// Returns the recorded [SessionMeasuresConsent], now refused.
  ///
  /// Throws a [TrainerBackendRpcException] if the RPC call fails.
  /// Throws a [TrainerBackendNetworkException] on network failure.
  /// Throws a [TrainerBackendUnknownException] for any other error.
  static Future<SessionMeasuresConsent> withdrawSessionMeasuresConsent({
    required String policyVersion,
  }) => _answer(
    operation: 'withdrawSessionMeasuresConsent',
    status: SessionMeasuresConsentStatus.refused,
    policyVersion: policyVersion,
  );

  static Future<SessionMeasuresConsent> _answer({
    required String operation,
    required SessionMeasuresConsentStatus status,
    required String policyVersion,
  }) => RpcGuard.run(
    operation: operation,
    body: () async {
      final dynamic data = await _client.rpc(
        'set_session_measures_consent',
        params: <String, dynamic>{
          'p_consent': status.name,
          'p_policy_version': policyVersion,
        },
      );
      return SessionMeasuresConsent.fromJson(data as Map<String, dynamic>);
    },
  );
}
