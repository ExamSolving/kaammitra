/// The account of a customer or worker. Only the backend can change the status.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.isActive,
    required this.privacyVersion,
    required this.termsVersion,
    this.homeAreaId,
    this.defaultAddressId,
    this.marketingOptIn = false,
  });

  final String uid;
  final String displayName;

  /// False when the account is suspended, banned or deleted.
  final bool isActive;

  /// The latest texts this person accepted.
  final int privacyVersion;
  final int termsVersion;

  /// The place for searching workers.
  final String? homeAreaId;

  /// The main address for enquiries.
  final String? defaultAddressId;

  /// Offers and news. Messages about jobs do not depend on it.
  final bool marketingOptIn;

  bool hasAccepted({required int privacy, required int terms}) =>
      privacyVersion >= privacy && termsVersion >= terms;

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.uid == uid &&
      other.displayName == displayName &&
      other.isActive == isActive &&
      other.privacyVersion == privacyVersion &&
      other.termsVersion == termsVersion &&
      other.homeAreaId == homeAreaId &&
      other.defaultAddressId == defaultAddressId &&
      other.marketingOptIn == marketingOptIn;

  @override
  int get hashCode => Object.hash(
    uid,
    displayName,
    isActive,
    privacyVersion,
    termsVersion,
    homeAreaId,
    defaultAddressId,
    marketingOptIn,
  );
}
