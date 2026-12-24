import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';

/// [hasPendingWrites] is true while the phone still sends a change. The only
/// change it can make is "read".
AppNotification? notificationFromData(
  String id,
  Map<String, dynamic> data, {
  bool hasPendingWrites = false,
}) {
  if (data case {
    'title': final Map<Object?, Object?> title,
    'body': final Map<Object?, Object?> body,
    'createdAt': final Timestamp createdAt,
  }) {
    return AppNotification(
      id: id,
      title: LocalizedText.fromMap(title),
      body: LocalizedText.fromMap(body),
      kind: switch (data['target']) {
        {'kind': final String kind} => kind,
        _ => '',
      },
      targetId: switch (data['target']) {
        {'id': final String id} => id,
        _ => '',
      },
      createdAt: createdAt.toDate(),
      isRead: hasPendingWrites || data['readAt'] != null,
    );
  }
  // Messages from before the texts were saved.
  return null;
}
