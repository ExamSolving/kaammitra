import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';

abstract interface class NotificationRepository {
  /// The newest first.
  Stream<List<AppNotification>> watch(String uid);

  Future<void> markRead(String uid, Iterable<String> notificationIds);
}
