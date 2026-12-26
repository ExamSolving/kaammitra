import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';

/// Decides whether a visit must go somewhere else. Returns null to continue.
///
/// Guards improve the experience only; the backend checks permission again.
/// The order matters: maintenance, update, first launch, account status,
/// profile, consent, mode.
String? resolveRedirect({
  required Uri uri,
  required AppPreferences preferences,
  required AppConfig config,
  required Session session,
  String installedVersion = appVersion,
}) {
  final String location = uri.path;
  final bool isWorker = preferences.mode == AppMode.worker;
  final String home = isWorker
      ? AppRoutes.workerDashboard
      : AppRoutes.customerHome;
  final String modePrefix = isWorker
      ? AppRoutes.workerPrefix
      : AppRoutes.customerPrefix;

  if (config.maintenance) {
    return location == AppRoutes.maintenance ? null : AppRoutes.maintenance;
  }
  if (config.requiresUpdate(installedVersion)) {
    return location == AppRoutes.update ? null : AppRoutes.update;
  }
  if (!preferences.startCompleted) {
    return location == AppRoutes.start ? null : AppRoutes.start;
  }

  // Only a page of the open mode may be a return address. This also refuses
  // addresses outside the app.
  final String? from = uri.queryParameters['from'];
  final String? returnTo = from != null && from.startsWith(modePrefix)
      ? from
      : null;

  String? goTo(String target) {
    final bool isAllowed =
        location == target ||
        // Both are opened from the welcome screen.
        location == AppRoutes.area ||
        location.startsWith(AppRoutes.legalPrefix);
    if (isAllowed) {
      return null;
    }
    final String? back = location.startsWith(modePrefix) ? location : returnTo;
    return AppRoutes.withReturn(target, back);
  }

  switch (session) {
    case SignedInSession(profile: null):
      return goTo(AppRoutes.welcome);
    case SignedInSession(profile: final UserProfile profile):
      if (!profile.isActive) {
        return location == AppRoutes.help ? null : goTo(AppRoutes.blocked);
      }
      if (!profile.hasAccepted(
        privacy: config.privacyVersion,
        terms: config.termsVersion,
      )) {
        return goTo(AppRoutes.consent);
      }
      if (AppRoutes.accountSteps.contains(location) ||
          location == AppRoutes.login) {
        return returnTo ?? home;
      }
    case GuestSession():
      if (AppRoutes.accountSteps.contains(location)) {
        return home;
      }
      final bool isPrivate = AppRoutes.privatePrefixes.any(location.startsWith);
      if (isPrivate && location.startsWith(modePrefix)) {
        return AppRoutes.withReturn(AppRoutes.login, location);
      }
    case SessionLoading() || SessionProblem():
      break;
  }

  if (AppRoutes.passingScreens.contains(location)) {
    return home;
  }
  final String otherPrefix = isWorker
      ? AppRoutes.customerPrefix
      : AppRoutes.workerPrefix;
  return location.startsWith(otherPrefix) ? home : null;
}
