import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/firebase/confirm_write.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/auth/data/models/user_profile_model.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/profile_repository.dart';

typedef _Snapshot = DocumentSnapshot<Map<String, dynamic>>;

class FirestoreProfileRepository implements ProfileRepository {
  const FirestoreProfileRepository(this._firestore, this._backend);

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  @override
  Stream<UserProfile?> watchProfile(String uid) => _firestore
      .doc('users/$uid')
      // Metadata changes tell us when an empty answer comes from the server.
      .snapshots(includeMetadataChanges: true)
      // Offline, an unknown profile looks missing. Never treat that as "new".
      .where(
        (_Snapshot snapshot) =>
            snapshot.exists || !snapshot.metadata.isFromCache,
      )
      .map((_Snapshot snapshot) {
        final Map<String, dynamic>? data = snapshot.data();
        return data == null ? null : UserProfileModel.fromMap(uid, data);
      })
      .handleError((Object error) => throw _map(error))
      .distinct();

  @override
  Future<void> create({
    required String displayName,
    required String languageCode,
    required String activeMode,
    required int privacyVersion,
    required int termsVersion,
  }) async {
    await _backend.call(
      'bootstrapUser',
      payload: UserProfileModel.createPayload(
        displayName: displayName,
        languageCode: languageCode,
        activeMode: activeMode,
        privacyVersion: privacyVersion,
        termsVersion: termsVersion,
      ),
    );
  }

  @override
  Future<void> acceptNotices({
    required String languageCode,
    required int privacyVersion,
    required int termsVersion,
  }) async {
    await _backend.call(
      'recordConsent',
      payload: UserProfileModel.consentPayload(
        languageCode: languageCode,
        privacyVersion: privacyVersion,
        termsVersion: termsVersion,
      ),
    );
  }

  @override
  Future<void> savePreferences(
    String uid, {
    required String languageCode,
    required String activeMode,
  }) async {
    try {
      await _firestore.doc('users/$uid').update(<String, Object?>{
        'language': languageCode,
        'activeMode': activeMode,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on Object catch (error) {
      throw _map(error);
    }
  }

  @override
  Future<SaveStatus> updateDetails(
    String uid, {
    String? displayName,
    String? homeAreaId,
    bool? marketingOptIn,
  }) => confirmWrite(
    _firestore.doc('users/$uid').update(<String, Object?>{
      'displayName': ?displayName,
      'homeAreaId': ?homeAreaId,
      'marketingOptIn': ?marketingOptIn,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  static Object _map(Object error) =>
      error is FirebaseException ? mapBackendError(status: error.code) : error;
}
