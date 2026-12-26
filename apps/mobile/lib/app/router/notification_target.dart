import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';

/// Opens the page that a message is about, in the right mode. Returns false
/// when this version of the app does not know the kind.
bool openNotificationTarget(Ref ref, GoRouter router, String kind, String id) {
  final (AppMode, String)? target = switch (kind) {
    'worker' => (AppMode.worker, AppRoutes.workerProfile),
    'own_reviews' => (AppMode.worker, AppRoutes.workerReviews),
    'received_enquiry' => (AppMode.worker, AppRoutes.workerJob(id)),
    'sent_enquiry' => (AppMode.customer, AppRoutes.customerJob(id)),
    _ => null,
  };
  if (target == null) {
    return false;
  }
  // The guard only lets pages of the open mode in.
  ref.read(appPreferencesProvider.notifier).setMode(target.$1);
  router.go(target.$2);
  return true;
}
