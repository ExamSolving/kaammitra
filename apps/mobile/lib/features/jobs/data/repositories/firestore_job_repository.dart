import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/features/jobs/data/models/job_models.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/repositories/job_repository.dart';

typedef _Snapshot = DocumentSnapshot<Map<String, dynamic>>;

/// Reads directly, limited by the database rules. Cloud Functions make every
/// change.
class FirestoreJobRepository implements JobRepository {
  const FirestoreJobRepository(this._firestore, this._backend);

  static const int _shown = 50;

  /// A picture can take a while on a slow connection.
  static const Duration _uploadTimeout = Duration(minutes: 2);

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  @override
  Stream<List<Enquiry>> watchSent(String uid) => _watch('customerId', uid);

  @override
  Stream<List<Enquiry>> watchReceived(String uid) => _watch('workerId', uid);

  Stream<List<Enquiry>> _watch(String field, String uid) => _firestore
      .collection('enquiries')
      .where(field, isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(_shown)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> result) => result.docs
            .map(
              (QueryDocumentSnapshot<Map<String, dynamic>> document) =>
                  JobModels.enquiry(document.id, document.data()),
            )
            .nonNulls
            .toList(),
      )
      .handleError(_rethrow);

  @override
  Stream<Enquiry?> watchEnquiry(String id) => _firestore
      .doc('enquiries/$id')
      .snapshots(includeMetadataChanges: true)
      // Offline, an unknown enquiry looks missing.
      .where(
        (_Snapshot snapshot) =>
            snapshot.exists || !snapshot.metadata.isFromCache,
      )
      .map((_Snapshot snapshot) {
        final Map<String, dynamic>? data = snapshot.data();
        return data == null ? null : JobModels.enquiry(id, data);
      })
      .handleError(_rethrow);

  @override
  Future<JobContact?> getContact(String id) async {
    try {
      final _Snapshot snapshot = await _firestore
          .doc('bookings/$id/contact/details')
          .get();
      final Map<String, dynamic>? data = snapshot.data();
      return data == null ? null : JobModels.contact(data);
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        // The rules hide it some days after the work.
        return null;
      }
      throw mapBackendError(status: error.code);
    }
  }

  @override
  Future<String> savePhoto(
    Uint8List image, {
    required String requestId,
  }) async => _id(
    await _backend.call(
      'saveEnquiryPhoto',
      payload: <String, Object?>{'image': base64Encode(image)},
      requestId: requestId,
      timeout: _uploadTimeout,
    ),
    'photoId',
  );

  @override
  Future<({String id, bool isExisting})> send(
    EnquiryDraft draft, {
    required String requestId,
  }) async {
    final Map<String, Object?> result = await _backend.call(
      'createEnquiry',
      payload: JobModels.payload(draft),
      requestId: requestId,
    );
    return (
      id: _id(result, 'enquiryId'),
      isExisting: result['isExisting'] == true,
    );
  }

  @override
  Future<void> accept(String id) => _backend.call(
    'respondToEnquiry',
    payload: <String, Object?>{'action': 'accept', 'enquiryId': id},
  );

  @override
  Future<void> decline(String id, DeclineReason reason) => _backend.call(
    'respondToEnquiry',
    payload: <String, Object?>{
      'action': 'decline',
      'enquiryId': id,
      'reasonCode': reason.code,
    },
  );

  @override
  Future<void> cancel(String id, CancelReason reason) => _backend.call(
    'cancelEnquiry',
    payload: <String, Object?>{'enquiryId': id, 'reasonCode': reason.code},
  );

  static String _id(Map<String, Object?> result, String field) =>
      switch (result[field]) {
        final String id => id,
        _ => throw UnexpectedFailure('$field is missing'),
      };

  static Never _rethrow(Object error) => throw error is FirebaseException
      ? mapBackendError(status: error.code)
      : error;
}
