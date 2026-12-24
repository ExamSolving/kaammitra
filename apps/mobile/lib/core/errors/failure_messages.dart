import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';

/// Turns any error into a sentence a person can act on.
String failureMessage(AppLocalizations l10n, Object error) {
  return switch (error) {
    OfflineFailure() => l10n.errorOffline,
    PermissionFailure() => l10n.errorPermission,
    DataFailure() => l10n.errorData,
    SignInRequiredFailure() => l10n.errorSignIn,
    UnverifiedAppFailure() => l10n.errorUnverifiedApp,
    ProfileRequiredFailure() => l10n.errorProfileRequired,
    AccountBlockedFailure() => l10n.errorAccountBlocked,
    InvalidInputFailure() => l10n.errorInvalidInput,
    TooManyRequestsFailure() => l10n.errorTooManyRequests,
    ConflictFailure() => l10n.errorConflict,
    InvalidPhoneFailure() => l10n.errorPhone,
    WrongCodeFailure() => l10n.errorWrongCode,
    CodeExpiredFailure() => l10n.errorCodeExpired,
    LocationDeniedFailure() => l10n.errorLocationDenied,
    LocationUnavailableFailure() => l10n.errorLocationUnavailable,
    LocationInexactFailure() => l10n.errorLocationInexact,
    _ => l10n.errorUnexpected,
  };
}
