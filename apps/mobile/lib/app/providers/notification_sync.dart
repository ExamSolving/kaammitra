import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/providers/push_banner_controller.dart';
import 'package:kaammitra_mobile/app/router/app_router.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/app/router/notification_target.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/notifications/application/device_registrar.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:material_ui/material_ui.dart';

/// Shows short messages from outside a screen.
final messengerKeyProvider = Provider<GlobalKey<ScaffoldMessengerState>>(
  (ref) => GlobalKey<ScaffoldMessengerState>(),
);

/// Everything about messages that belongs to the whole app.
///
/// | The app is | Who shows the message | A tap arrives through |
/// |---|---|---|
/// | open | Android, asked by this app; PushBannerLayer if not allowed | `taps()`, or the banner |
/// | in the background | Android | `taps()` |
/// | closed | Android | `taps()`, right after the start |
final notificationSyncProvider = Provider<void>((ref) {
  _registerPhone(ref);
  final Set<String> known = <String>{};
  _openTappedMessages(ref, known);
  _announceNewMessages(ref, known);
});

/// A phone that stays in use tells the backend at least this often.
const Duration _registerAgainAfter = Duration(hours: 12);

/// Keeps the address for push messages up to date. Without it nothing arrives,
/// so a failure is repaired at the next chance.
void _registerPhone(Ref ref) {
  final ErrorReporter reporter = ref.read(errorReporterProvider);
  DateTime? registeredAt;

  Future<void> register() async {
    final String? uid = ref.read(currentProfileProvider)?.uid;
    if (uid == null) {
      return;
    }
    try {
      await ref.read(deviceRegistrarProvider).register(uid);
      registeredAt = DateTime.now();
    } on Object catch (error, stack) {
      registeredAt = null;
      // For example without internet, or without Google Play services. The list
      // inside the app still works.
      reporter.record(error, stack, fatal: false);
    }
  }

  void registerIfNeeded() {
    final DateTime? last = registeredAt;
    if (last == null ||
        DateTime.now().difference(last).abs() > _registerAgainAfter) {
      unawaited(register());
    }
  }

  final StreamSubscription<String> changes = ref
      .read(pushServiceProvider)
      .tokenChanges()
      .listen(
        (_) => unawaited(register()),
        onError: (Object error, StackTrace stack) =>
            reporter.record(error, stack, fatal: false),
      );
  final AppLifecycleListener lifecycle = AppLifecycleListener(
    onResume: registerIfNeeded,
  );
  ref
    ..listen<String?>(
      currentProfileProvider.select((UserProfile? profile) => profile?.uid),
      (_, _) => unawaited(register()),
      fireImmediately: true,
    )
    ..listen<bool>(isOnlineProvider, (_, bool isOnline) {
      if (isOnline) {
        registerIfNeeded();
      }
    })
    ..onDispose(changes.cancel)
    ..onDispose(lifecycle.dispose);
}

void _openTappedMessages(Ref ref, Set<String> known) {
  final ErrorReporter reporter = ref.read(errorReporterProvider);
  final StreamSubscription<PushTap> taps = ref
      .read(pushServiceProvider)
      .taps()
      .listen(
        (PushTap tap) {
          // It must not appear once more as a banner.
          known.add(tap.notificationId);
          _open(
            ref,
            tap.notificationId,
            kind: tap.kind,
            targetId: tap.targetId,
          );
        },
        onError: (Object error, StackTrace stack) =>
            reporter.record(error, stack, fatal: false),
      );
  ref.onDispose(taps.cancel);
}

/// For a tap on the banner.
final openMessageProvider = Provider<void Function(PushMessage)>(
  (ref) =>
      (PushMessage message) => _open(
        ref,
        message.notificationId,
        kind: message.kind,
        targetId: message.targetId,
      ),
);

void _open(
  Ref ref,
  String notificationId, {
  required String kind,
  required String targetId,
}) {
  final GoRouter router = ref.read(appRouterProvider);
  if (!openNotificationTarget(ref, router, kind, targetId) &&
      _openPath(router) != AppRoutes.notifications) {
    unawaited(router.push<void>(AppRoutes.notifications));
  }
  if (notificationId.isNotEmpty) {
    unawaited(ref.read(markReadProvider)(<String>[notificationId]));
  }
}

/// Empty in the first moment of the start, before there is any page.
String _openPath(GoRouter router) {
  final RouteMatchList pages = router.routerDelegate.currentConfiguration;
  return pages.isEmpty ? '' : pages.last.matchedLocation;
}

/// Firebase shows no message while the app is open, so the app does it.
/// Two ways lead here, and the faster one wins: Google's servers, and the list,
/// which also works on phones without Google Play services.
void _announceNewMessages(Ref ref, Set<String> known) {
  final DateTime openedAt = DateTime.now();
  final ErrorReporter reporter = ref.read(errorReporterProvider);

  Future<void> show(PushMessage message) async {
    final PushService push = ref.read(pushServiceProvider);
    // The open list shows it by itself.
    final bool isInList =
        _openPath(ref.read(appRouterProvider)) == AppRoutes.notifications;
    try {
      if (!isInList && await push.show(message)) {
        return;
      }
    } on Object catch (error, stack) {
      reporter.record(error, stack, fatal: false);
    }
    // Without the permission of the phone, the app uses its own banner.
    if (!isInList) {
      ref.read(pushBannerProvider.notifier).show(message);
    }
    try {
      await push.signal();
    } on Object catch (error, stack) {
      reporter.record(error, stack, fatal: false);
    }
  }

  void announce(PushMessage message) {
    if (!known.add(message.notificationId)) {
      return;
    }
    final AppLifecycleState? state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) {
      // Android has shown it already.
      return;
    }
    unawaited(show(message));
  }

  final StreamSubscription<PushMessage> arrivals = ref
      .read(pushServiceProvider)
      .arrivals()
      .listen(
        announce,
        onError: (Object error, StackTrace stack) =>
            reporter.record(error, stack, fatal: false),
      );
  ref
    ..onDispose(arrivals.cancel)
    ..listen<AsyncValue<List<AppNotification>>>(notificationsProvider, (
      AsyncValue<List<AppNotification>>? previous,
      AsyncValue<List<AppNotification>> next,
    ) {
      final AppNotification? newest = next.value?.firstOrNull;
      if (newest == null ||
          newest.isRead ||
          newest.createdAt.isBefore(openedAt)) {
        return;
      }
      final String language =
          ref.read(appPreferencesProvider).languageCode ??
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      announce(
        PushMessage(
          notificationId: newest.id,
          kind: newest.kind,
          targetId: newest.targetId,
          title: newest.title.resolve(language),
          body: newest.body.resolve(language),
        ),
      );
    });
}
