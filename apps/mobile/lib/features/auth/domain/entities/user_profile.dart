/// Why staff stopped an account. The codes are the same as in
/// packages/contracts/operation_rules.json; a test compares them.
enum BlockReason {
  falseEnquiries('false_enquiries'),
  abuse('abuse'),
  noShow('no_show'),
  fraud('fraud'),
  other('other');

  const BlockReason(this.code);

  final String code;
}

/// `until` is null when staff decide again.
typedef AccountBlock = ({BlockReason reason, DateTime? until});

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
    this.block,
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

  /// Set only while staff have stopped the account.
  final AccountBlock? block;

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
      other.marketingOptIn == marketingOptIn &&
      other.block == block;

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
    block,
  );
}
