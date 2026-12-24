/// Errors the rest of the app understands. The data layer converts technical
/// exceptions into one of these. [debugMessage] is for logs only and must not
/// contain phone numbers, addresses or other private data.
sealed class AppFailure implements Exception {
  const AppFailure(this.debugMessage);

  final String debugMessage;

  @override
  String toString() => '$runtimeType: $debugMessage';
}

final class OfflineFailure extends AppFailure {
  const OfflineFailure(super.debugMessage);
}

final class PermissionFailure extends AppFailure {
  const PermissionFailure(super.debugMessage);
}

final class DataFailure extends AppFailure {
  const DataFailure(super.debugMessage);
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure(super.debugMessage);
}

/// The person must sign in before this action.
final class SignInRequiredFailure extends AppFailure {
  const SignInRequiredFailure(super.debugMessage);
}

/// This copy of the app could not be confirmed as genuine.
final class UnverifiedAppFailure extends AppFailure {
  const UnverifiedAppFailure(super.debugMessage);
}

final class ProfileRequiredFailure extends AppFailure {
  const ProfileRequiredFailure(super.debugMessage);
}

/// The account is suspended or banned.
final class AccountBlockedFailure extends AppFailure {
  const AccountBlockedFailure(super.debugMessage);
}

final class InvalidInputFailure extends AppFailure {
  const InvalidInputFailure(super.debugMessage, this.fields);

  /// Names of the wrong fields, for example `address.pincode`.
  final List<String> fields;
}

final class TooManyRequestsFailure extends AppFailure {
  const TooManyRequestsFailure(super.debugMessage, this.retryAfter);

  final Duration? retryAfter;
}

/// The item changed in the meantime, so this action no longer fits.
final class ConflictFailure extends AppFailure {
  const ConflictFailure(super.debugMessage, [this.fields = const <String>[]]);

  /// What it was about, for example `openEnquiries`.
  final List<String> fields;
}

final class InvalidPhoneFailure extends AppFailure {
  const InvalidPhoneFailure(super.debugMessage);
}

final class WrongCodeFailure extends AppFailure {
  const WrongCodeFailure(super.debugMessage);
}

/// The code from the SMS is too old. A new one is needed.
final class CodeExpiredFailure extends AppFailure {
  const CodeExpiredFailure(super.debugMessage);
}

final class LocationDeniedFailure extends AppFailure {
  const LocationDeniedFailure(super.debugMessage);
}

/// Location is switched off, or the phone could not find it.
final class LocationUnavailableFailure extends AppFailure {
  const LocationUnavailableFailure(super.debugMessage);
}

/// The position is too vague to save as an address.
final class LocationInexactFailure extends AppFailure {
  const LocationInexactFailure(super.debugMessage);
}
