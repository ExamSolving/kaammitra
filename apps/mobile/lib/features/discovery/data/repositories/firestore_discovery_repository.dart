import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/features/discovery/data/models/listed_worker_model.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/discovery_repository.dart';

typedef _Document = QueryDocumentSnapshot<Map<String, dynamic>>;

class FirestoreDiscoveryRepository implements DiscoveryRepository {
  const FirestoreDiscoveryRepository(this._firestore, this._backend);

  /// The same word as in functions/src/workers/worker_listing.ts.
  static const String _anyService = 'any';

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  @override
  Future<WorkerPage> search({
    required String areaId,
    String? serviceId,
    Object? after,
    int pageSize = 20,
  }) => _read(() async {
    Query<Map<String, dynamic>> query = _firestore
        .collection('workers')
        .where(
          'searchKeys',
          arrayContains: '${serviceId ?? _anyService}|$areaId',
        )
        .where('isListed', isEqualTo: true)
        .orderBy('rankScore', descending: true)
        .limit(pageSize);
    if (after is _Document) {
      query = query.startAfterDocument(after);
    }
    final QuerySnapshot<Map<String, dynamic>> result = await query.get();
    // Offline, an unknown search looks empty. That is not "no workers".
    if (result.docs.isEmpty && result.metadata.isFromCache) {
      throw const OfflineFailure('search');
    }
    return WorkerPage(
      workers: <ListedWorker>[
        for (final _Document document in result.docs)
          ListedWorkerModel.fromMap(document.id, document.data()),
      ],
      next: result.docs.length < pageSize ? null : result.docs.last,
    );
  });

  @override
  Future<ListedWorker?> getWorker(String workerId) => _read(() async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snapshot = await _firestore
          .doc('workers/$workerId')
          .get();
      final Map<String, dynamic>? data = snapshot.data();
      if (data == null && snapshot.metadata.isFromCache) {
        throw const OfflineFailure('worker');
      }
      return data == null || data['isListed'] != true
          ? null
          : ListedWorkerModel.fromMap(workerId, data);
    } on FirebaseException catch (error) {
      // The rules hide workers who are not listed.
      if (error.code == 'permission-denied') {
        return null;
      }
      rethrow;
    }
  });

  @override
  Future<List<WorkerPhoto>> getPhotos(String workerId) => _read(() async {
    final QuerySnapshot<Map<String, dynamic>> result = await _firestore
        .collection('workers/$workerId/portfolio')
        .where('status', isEqualTo: 'visible')
        .get();
    // Sorted here, which saves an index for at most 20 photos.
    final List<_Document> documents = result.docs.toList()
      ..sort((_Document a, _Document b) => _order(b).compareTo(_order(a)));
    return <WorkerPhoto>[
      for (final _Document document in documents)
        ListedWorkerModel.photoFromMap(document.id, document.data()),
    ];
  });

  @override
  Future<WorkerContact> getContact(
    String workerId,
    ContactChannel channel,
  ) async {
    final Map<String, Object?> result = await _backend.call(
      'getWorkerContact',
      payload: contactPayload(workerId, channel),
    );
    return ListedWorkerModel.contactFromMap(result) ??
        (throw const DataFailure('contact without phone'));
  }

  static Map<String, Object?> contactPayload(
    String workerId,
    ContactChannel channel,
  ) => <String, Object?>{'workerId': workerId, 'channel': channel.name};

  static num _order(_Document document) {
    final Object? order = document.data()['sortOrder'];
    return order is num ? order : 0;
  }

  static Future<T> _read<T>(Future<T> Function() load) async {
    try {
      return await load();
    } on FirebaseException catch (error) {
      throw mapBackendError(status: error.code);
    }
  }
}
