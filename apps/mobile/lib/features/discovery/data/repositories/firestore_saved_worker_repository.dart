import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/firebase/confirm_write.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/saved_worker_repository.dart';

/// The app writes this list itself, limited by the database rules.
class FirestoreSavedWorkerRepository implements SavedWorkerRepository {
  const FirestoreSavedWorkerRepository(this._firestore);

  static const int _shown = 50;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _saved(String uid) =>
      _firestore.collection('users/$uid/favourites');

  @override
  Stream<List<SavedWorker>> watch(String uid) => _saved(uid)
      .orderBy('addedAt', descending: true)
      .limit(_shown)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> result) => <SavedWorker>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> document
              in result.docs)
            SavedWorker(
              workerId: document.id,
              name: switch (document.data()['workerName']) {
                final String name => name,
                _ => '',
              },
            ),
        ],
      )
      .handleError(
        (Object error) => throw error is FirebaseException
            ? mapBackendError(status: error.code)
            : error,
      );

  @override
  Future<SaveStatus> add(String uid, ListedWorker worker) => confirmWrite(
    _saved(uid).doc(worker.id).set(<String, Object?>{
      'workerName': worker.displayName,
      'serviceId': worker.serviceIds.firstOrNull ?? '',
      'addedAt': FieldValue.serverTimestamp(),
      'schemaVersion': 1,
    }),
  );

  @override
  Future<SaveStatus> remove(String uid, String workerId) =>
      confirmWrite(_saved(uid).doc(workerId).delete());
}
