import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/firebase/confirm_write.dart';
import 'package:kaammitra_mobile/features/notifications/domain/repositories/device_repository.dart';

/// The app writes this itself, limited by the database rules. Nobody can read
/// it back.
class FirestoreDeviceRepository implements DeviceRepository {
  const FirestoreDeviceRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _device(String uid, String id) =>
      _firestore.doc('users/$uid/devices/$id');

  @override
  Future<void> save(
    String uid, {
    required String deviceId,
    required String token,
  }) => confirmWrite(
    _device(uid, deviceId).set(<String, Object?>{
      'token': token,
      'platform': 'android',
      'appVersion': appVersion,
      'lastSeenAt': FieldValue.serverTimestamp(),
      'schemaVersion': 1,
    }),
  );

  @override
  Future<void> remove(String uid, String deviceId) =>
      confirmWrite(_device(uid, deviceId).delete());
}
