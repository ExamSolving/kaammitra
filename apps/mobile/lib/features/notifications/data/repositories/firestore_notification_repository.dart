import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/firebase/confirm_write.dart';
import 'package:kaammitra_mobile/features/notifications/data/models/notification_model.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/notifications/domain/repositories/notification_repository.dart';

class FirestoreNotificationRepository implements NotificationRepository {
  const FirestoreNotificationRepository(this._firestore);

  static const int _shown = 50;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _all(String uid) =>
      _firestore.collection('users/$uid/notifications');

  @override
  Stream<List<AppNotification>> watch(String uid) => _all(uid)
      .orderBy('createdAt', descending: true)
      .limit(_shown)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> result) => result.docs
            .map(
              (QueryDocumentSnapshot<Map<String, dynamic>> document) =>
                  notificationFromData(
                    document.id,
                    document.data(),
                    hasPendingWrites: document.metadata.hasPendingWrites,
                  ),
            )
            .nonNulls
            .toList(),
      )
      .handleError(
        (Object error) => throw error is FirebaseException
            ? mapBackendError(status: error.code)
            : error,
      );

  @override
  Future<void> markRead(String uid, Iterable<String> notificationIds) async {
    final WriteBatch batch = _firestore.batch();
    for (final String id in notificationIds) {
      batch.update(_all(uid).doc(id), <String, Object?>{
        'readAt': FieldValue.serverTimestamp(),
      });
    }
    await confirmWrite(batch.commit());
  }

  @override
  Future<void> delete(String uid, Iterable<String> notificationIds) async {
    final WriteBatch batch = _firestore.batch();
    for (final String id in notificationIds) {
      batch.delete(_all(uid).doc(id));
    }
    await confirmWrite(batch.commit());
  }
}
