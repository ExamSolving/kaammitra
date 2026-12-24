import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';

/// Opens the page that a message is about, in the right mode. Returns false
/// when this version of the app does not know the kind.
bool openNotificationTarget(Ref ref, GoRouter router, String kind) {
  switch (kind) {
    case 'worker':
      // The guard only lets worker pages open in worker mode.
      ref.read(appPreferencesProvider.notifier).setMode(AppMode.worker);
      router.go(AppRoutes.workerProfile);
      return true;
    default:
      return false;
  }
}
