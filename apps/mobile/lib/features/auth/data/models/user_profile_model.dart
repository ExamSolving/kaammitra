import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';

abstract final class UserProfileModel {
  static UserProfile fromMap(String uid, Map<String, Object?> data) {
    final Object? name = data['displayName'];
    final Object? accepted = data['acceptedVersions'];
    final Object? homeAreaId = data['homeAreaId'];
    final Object? defaultAddressId = data['defaultAddressId'];
    int version(String id) {
      final Object? value = accepted is Map<Object?, Object?>
          ? accepted[id]
          : null;
      return value is num ? value.toInt() : 0;
    }

    return UserProfile(
      uid: uid,
      displayName: name is String ? name : '',
      isActive: data['accountStatus'] == 'active',
      privacyVersion: version('privacy'),
      termsVersion: version('terms'),
      homeAreaId: homeAreaId is String ? homeAreaId : null,
      defaultAddressId: defaultAddressId is String ? defaultAddressId : null,
      marketingOptIn: data['marketingOptIn'] == true,
      block: _block(data['block']),
    );
  }

  static AccountBlock? _block(Object? value) {
    if (value is! Map<Object?, Object?>) {
      return null;
    }
    final Object? until = value['until'];
    return (
      reason:
          BlockReason.values
              .where((BlockReason item) => item.code == value['reasonCode'])
              .firstOrNull ??
          BlockReason.other,
      until: until is Timestamp ? until.toDate() : null,
    );
  }

  /// See packages/contracts/samples/bootstrap_user_request.json.
  static Map<String, Object?> createPayload({
    required String displayName,
    required String languageCode,
    required String activeMode,
    required int privacyVersion,
    required int termsVersion,
  }) {
    return <String, Object?>{
      'displayName': displayName,
      'language': languageCode,
      'activeMode': activeMode,
      'acceptedVersions': _versions(privacyVersion, termsVersion),
      'isAdult': true,
    };
  }

  /// See packages/contracts/samples/record_consent_request.json.
  static Map<String, Object?> consentPayload({
    required String languageCode,
    required int privacyVersion,
    required int termsVersion,
  }) {
    return <String, Object?>{
      'acceptedVersions': _versions(privacyVersion, termsVersion),
      'language': languageCode,
    };
  }

  static Map<String, Object?> _versions(int privacy, int terms) =>
      <String, Object?>{'privacy': privacy, 'terms': terms};
}
