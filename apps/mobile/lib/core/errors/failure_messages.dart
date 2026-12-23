import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';

/// Turns any error into a sentence a person can act on.
String failureMessage(AppLocalizations l10n, Object error) {
  return switch (error) {
    OfflineFailure() => l10n.errorOffline,
    PermissionFailure() => l10n.errorPermission,
    DataFailure() => l10n.errorData,
    _ => l10n.errorUnexpected,
  };
}
