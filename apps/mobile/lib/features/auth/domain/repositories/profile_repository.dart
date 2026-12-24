import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';

/// Every method throws an `AppFailure` on error.
abstract interface class ProfileRepository {
  /// Emits null only when the server confirms that no profile exists.
  Stream<UserProfile?> watchProfile(String uid);

  /// Creates the profile and records consent. The person must have confirmed
  /// that they are an adult.
  Future<void> create({
    required String displayName,
    required String languageCode,
    required String activeMode,
    required int privacyVersion,
    required int termsVersion,
  });

  Future<void> acceptNotices({
    required String languageCode,
    required int privacyVersion,
    required int termsVersion,
  });

  Future<void> savePreferences(
    String uid, {
    required String languageCode,
    required String activeMode,
  });

  /// Changes only the values that are given.
  Future<SaveStatus> updateDetails(
    String uid, {
    String? displayName,
    String? homeAreaId,
    bool? marketingOptIn,
  });
}
