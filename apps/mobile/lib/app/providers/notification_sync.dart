import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/router/app_router.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/app/router/notification_target.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/notifications/application/device_registrar.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shows short messages from outside a screen.
final messengerKeyProvider = Provider<GlobalKey<ScaffoldMessengerState>>(
  (ref) => GlobalKey<ScaffoldMessengerState>(),
);

/// Everything about messages that belongs to the whole app.
final notificationSyncProvider = Provider<void>((ref) {
  _registerPhone(ref);
  _openTappedMessages(ref);
  _announceNewMessages(ref);
});

/// Keeps the address for push messages up to date.
void _registerPhone(Ref ref) {
  final ErrorReporter reporter = ref.read(errorReporterProvider);

  Future<void> register(String? uid) async {
    if (uid == null) {
      return;
    }
    try {
      await ref.read(deviceRegistrarProvider).register(uid);
    } on Object catch (error, stack) {
      // For example without Google Play services. The list still works.
      reporter.record(error, stack, fatal: false);
    }
  }

  ref.listen<String?>(
    currentProfileProvider.select((UserProfile? profile) => profile?.uid),
    (String? previous, String? uid) => unawaited(register(uid)),
    fireImmediately: true,
  );
  final StreamSubscription<String> changes = ref
      .read(pushServiceProvider)
      .tokenChanges()
      .listen(
        (_) => unawaited(register(ref.read(currentProfileProvider)?.uid)),
        onError: (Object error, StackTrace stack) =>
            reporter.record(error, stack, fatal: false),
      );
  ref.onDispose(changes.cancel);
}

void _openTappedMessages(Ref ref) {
  final ErrorReporter reporter = ref.read(errorReporterProvider);
  final StreamSubscription<PushTap> taps = ref
      .read(pushServiceProvider)
      .taps()
      .listen(
        (PushTap tap) => _open(
          ref,
          tap.notificationId,
          kind: tap.kind,
          targetId: tap.targetId,
        ),
        onError: (Object error, StackTrace stack) =>
            reporter.record(error, stack, fatal: false),
      );
  ref.onDispose(taps.cancel);
}

void _open(
  Ref ref,
  String notificationId, {
  required String kind,
  required String targetId,
}) {
  final GoRouter router = ref.read(appRouterProvider);
  if (!openNotificationTarget(ref, router, kind, targetId)) {
    unawaited(router.push<void>(AppRoutes.notifications));
  }
  if (notificationId.isNotEmpty) {
    unawaited(ref.read(markReadProvider)(<String>[notificationId]));
  }
}

/// Android shows no push message while the app is open, so the app does it.
void _announceNewMessages(Ref ref) {
  final DateTime openedAt = DateTime.now();
  final Set<String> announced = <String>{};
  ref.listen<AsyncValue<List<AppNotification>>>(notificationsProvider, (
    AsyncValue<List<AppNotification>>? previous,
    AsyncValue<List<AppNotification>> next,
  ) {
    final AppNotification? newest = next.value?.firstOrNull;
    if (newest == null ||
        newest.isRead ||
        newest.createdAt.isBefore(openedAt) ||
        !announced.add(newest.id)) {
      return;
    }
    final ScaffoldMessengerState? messenger = ref
        .read(messengerKeyProvider)
        .currentState;
    if (messenger == null) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
          content: _Announcement(
            item: newest,
            onOpen: () {
              messenger.hideCurrentSnackBar();
              _open(
                ref,
                newest.id,
                kind: newest.kind,
                targetId: newest.targetId,
              );
            },
          ),
        ),
      );
  });
}

class _Announcement extends StatelessWidget {
  const _Announcement({required this.item, required this.onOpen});

  final AppNotification item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            item.title.resolve(language),
            style: text.bodyMedium?.copyWith(color: AppColors.surface),
          ),
        ),
        TextButton(
          onPressed: onOpen,
          child: Text(
            AppLocalizations.of(context).notificationsOpen,
            style: text.labelLarge?.copyWith(color: AppColors.amber),
          ),
        ),
      ],
    );
  }
}
