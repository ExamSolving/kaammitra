import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';

/// Decides whether a visit must go somewhere else. Returns null to continue.
///
/// Guards improve the experience only; the backend checks permission again.
/// Later modules add steps in this order: maintenance, forced update, account
/// status, sign-in, consent, required profile, mode.
String? resolveRedirect({
  required String location,
  required AppPreferences preferences,
}) {
  final String home = switch (preferences.mode) {
    AppMode.customer => AppRoutes.customerHome,
    AppMode.worker => AppRoutes.workerDashboard,
  };

  if (!preferences.startCompleted) {
    return location == AppRoutes.start ? null : AppRoutes.start;
  }
  if (location == AppRoutes.start || location == '/') {
    return home;
  }

  final String otherModePrefix = switch (preferences.mode) {
    AppMode.customer => AppRoutes.workerPrefix,
    AppMode.worker => AppRoutes.customerPrefix,
  };
  return location.startsWith(otherModePrefix) ? home : null;
}
