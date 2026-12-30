import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/notifications/domain/repositories/notification_repository.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) =>
      throw StateError('notificationRepositoryProvider is set in bootstrap.'),
);

/// Empty while nobody is signed in, so that nobody sees the messages of the
/// person before.
final notificationsProvider = StreamProvider.autoDispose<List<AppNotification>>(
  (ref) {
    final String? uid = ref.watch(
      currentProfileProvider.select((UserProfile? profile) => profile?.uid),
    );
    return uid == null
        ? Stream<List<AppNotification>>.value(const <AppNotification>[])
        : ref.watch(notificationRepositoryProvider).watch(uid);
  },
);

final unreadCountProvider = Provider.autoDispose<int>(
  (ref) =>
      ref
          .watch(notificationsProvider)
          .value
          ?.where((AppNotification item) => !item.isRead)
          .length ??
      0,
);

/// Takes messages from the phone's notification bar. Only for tidiness, so a
/// failure is not important.
final clearPushProvider = Provider<Future<void> Function(Iterable<String>)>(
  (ref) => (Iterable<String> ids) async {
    try {
      await ref.read(pushServiceProvider).clear(ids);
    } on Object catch (error, stack) {
      ref.read(errorReporterProvider).record(error, stack, fatal: false);
    }
  },
);

/// Deletes messages for good. Throws when the server refuses.
final deleteNotificationsProvider =
    Provider<Future<void> Function(Iterable<String>)>((ref) {
      return (Iterable<String> ids) async {
        final String? uid = ref.read(currentProfileProvider)?.uid;
        if (uid != null && ids.isNotEmpty) {
          await ref.read(clearPushProvider)(ids);
          await ref.read(notificationRepositoryProvider).delete(uid, ids);
        }
      };
    });

/// Marks messages as read. A failure never disturbs the person.
final markReadProvider = Provider<Future<void> Function(Iterable<String>)>((
  ref,
) {
  return (Iterable<String> ids) async {
    final ErrorReporter reporter = ref.read(errorReporterProvider);
    final NotificationRepository repository = ref.read(
      notificationRepositoryProvider,
    );
    try {
      // After a tap on a push message the login may still be loading.
      final AuthUser? user = await ref.read(authUserProvider.future);
      if (user != null && ids.isNotEmpty) {
        await ref.read(clearPushProvider)(ids);
        await repository.markRead(user.uid, ids);
      }
    } on Object catch (error, stack) {
      reporter.record(error, stack, fatal: false);
    }
  };
});

final pushAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(pushServiceProvider).isAllowed(),
);
